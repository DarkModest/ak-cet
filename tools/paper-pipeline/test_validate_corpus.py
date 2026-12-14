"""Tests for the proofread report's platform-independent size measurement."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
import tempfile
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import validate_corpus


def _write_paper(papers_dir: Path, name: str, body: str, newline: str) -> None:
    target = papers_dir / name
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(body.replace("\n", newline).encode("utf-8"))


class ComputeZipBytesTests(unittest.TestCase):
    def test_crlf_and_lf_checkouts_report_identical_sizes(self) -> None:
        """A CRLF checkout must not inflate the measured bundle size.

        ``core.autocrlf`` rewrites the corpus on Windows, which previously made
        the committed report disagree with the Linux CI run for the same commit.
        """
        body = "=== META ===\nid: 2021_06_1\ntitle: sample\n" + "line\n" * 200

        with tempfile.TemporaryDirectory() as tmp:
            lf_root = Path(tmp) / "lf"
            crlf_root = Path(tmp) / "crlf"
            _write_paper(lf_root, "2021_06/2021_06_1.txt", body, "\n")
            _write_paper(crlf_root, "2021_06/2021_06_1.txt", body, "\r\n")

            lf_size = validate_corpus.compute_zip_bytes(lf_root)
            crlf_size = validate_corpus.compute_zip_bytes(crlf_root)

        self.assertEqual(lf_size, crlf_size)

    def test_index_file_is_normalized_too(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "papers_index.json").write_bytes(b'[{"id": "a"}]\r\n')
            _write_paper(root, "2021_06/2021_06_1.txt", "=== META ===\nid: a\n", "\r\n")

            with_index = validate_corpus.compute_zip_bytes(root)

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "papers_index.json").write_bytes(b'[{"id": "a"}]\n')
            _write_paper(root, "2021_06/2021_06_1.txt", "=== META ===\nid: a\n", "\n")

            lf_only = validate_corpus.compute_zip_bytes(root)

        self.assertEqual(with_index, lf_only)


if __name__ == "__main__":
    unittest.main()


def _paper_text(
    paper_id: str,
    *,
    title: str = "Synthetic Modern Paper",
    session: str = "2026.06",
    set_num: int = 9,
    shared_reading_from: str | None = None,
    include_reading: bool = True,
    cloze: str | None = None,
) -> str:
    bank_lines = [f"{chr(ord('A') + i)}) word{chr(ord('a') + i)}" for i in range(15)]
    match_passages = [
        f"{chr(ord('A') + i)}) Paragraph {chr(ord('A') + i)} sample content for validation."
        for i in range(9)
    ]
    match_statements = [f"{n}. Statement {n} sample." for n in range(36, 46)]

    def careful(index: int, start_q: int) -> list[str]:
        prose = (
            f"Passage {index} prose content repeated to exceed the minimum length "
            "requirement for careful reading validation across modern CET-4 papers. "
            "Additional sentences ensure at least one hundred and fifty characters."
        )
        lines = [f"=== READING:Careful:Passage {index} ===", prose]
        for q in range(start_q, start_q + 5):
            lines.extend(
                [
                    f"{q}. Question {q} stem?",
                    "A) Option A",
                    "B) Option B",
                    "C) Option C",
                    "D) Option D",
                ]
            )
        return lines

    meta = [
        "=== META ===",
        f"id: {paper_id}",
        f"title: {title}",
        f"session: {session}",
        f"set: {set_num}",
        "format: modern",
        "source_mode: pdf",
        "listening_mode: none",
        "bili_page: 1",
        "answer_source: synthetic",
    ]
    if shared_reading_from:
        meta.append(f"shared_reading_from: {shared_reading_from}")
    parts = [
        *meta,
        "",
        "=== WRITING ===",
        "Write an essay discussing the role of technology in modern higher education for at least sixty chars.",
        "",
    ]
    if include_reading:
        parts.extend(
            [
                "=== READING:Cloze ===",
                cloze
                or "Sample [26] [27] [28] [29] [30] [31] [32] [33] [34] [35] end.",
                "",
                "=== READING:ClozeBank ===",
                *bank_lines,
                "",
                "=== READING:Match:Passages ===",
                *match_passages,
                "",
                "=== READING:Match:Statements ===",
                *match_statements,
                "",
                *careful(1, 46),
                "",
                *careful(2, 51),
                "",
            ]
        )
    parts.extend(
        [
            "=== TRANSLATION ===",
            "中国近年来在科技创新和高等教育领域取得了显著成就，越来越多年轻人积极参与社会建设与发展。",
            "",
            "=== KEYS:Reading ===",
            *[f"{n}: A" for n in range(26, 56)],
        ]
    )
    return "\n".join(parts) + "\n"


def _entry(
    paper_id: str,
    path: str,
    *,
    title: str = "Synthetic Modern Paper",
    session: str = "2026.06",
    set_num: int = 9,
    listening_mode: str = "none",
    shared_reading_from: str | None = None,
) -> dict[str, object]:
    return {
        "id": paper_id,
        "title": title,
        "session": session,
        "set": set_num,
        "format": "modern",
        "source_mode": "pdf",
        "listening_mode": listening_mode,
        "shared_reading_from": shared_reading_from,
        "bili_page": "1",
        "answer_source": "synthetic",
        "path": path,
    }


class StrictIndexValidationTests(unittest.TestCase):
    def _run(self, root: Path) -> int:
        return validate_corpus.run_validation(
            argparse.Namespace(papers_dir=str(root), strict=True)
        )

    def _write(self, root: Path, entry: dict[str, object], text: str) -> None:
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def _write_index(self, root: Path, entries: list[dict[str, object]]) -> None:
        (root / "papers_index.json").write_text(
            json.dumps(entries), encoding="utf-8"
        )

    def test_empty_index_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_index(root, [])
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("no entries", report)

    def test_unindexed_paper_text_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            self._write(root, entry, _paper_text("2026_06_1"))
            self._write_index(root, [entry])
            (root / "2026_06" / "2026_06_2.txt").write_text(
                _paper_text("2026_06_2"), encoding="utf-8"
            )
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("Unindexed paper text", report)

    def test_missing_runtime_fields_fail(self) -> None:
        for field in ("title", "set", "listening_mode"):
            with self.subTest(field=field):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
                    entry.pop(field)
                    self._write(root, entry, _paper_text("2026_06_1"))
                    self._write_index(root, [entry])
                    self.assertEqual(self._run(root), 1)
                    report = (root / "proofread_report.md").read_text(encoding="utf-8")
                    self.assertIn(f"missing required field: {field}", report)

    def test_duplicate_ids_fail(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            first = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            second = _entry("2026_06_1", "2026_06/2026_06_2.txt")
            self._write(root, first, _paper_text("2026_06_1"))
            self._write(root, second, _paper_text("2026_06_1"))
            self._write_index(root, [first, second])
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("Duplicate index id", report)

    def test_index_meta_mismatch_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry(
                "2026_06_1",
                "2026_06/2026_06_1.txt",
                title="Different Title",
            )
            self._write(root, entry, _paper_text("2026_06_1"))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("Index/META mismatch for title", report)

    def test_path_escape_fails(self) -> None:
        for bad_path in ("../outside.txt", str(Path.cwd() / "outside.txt")):
            with self.subTest(path=bad_path):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    entry = _entry("2026_06_1", bad_path)
                    self._write_index(root, [entry])
                    self.assertEqual(self._run(root), 1)
                    report = (root / "proofread_report.md").read_text(encoding="utf-8")
                    self.assertIn("Index path escapes papers directory", report)

    def test_shared_reading_self_loop_and_cycle_fail(self) -> None:
        cases = (
            {"2026_06_1": "2026_06_1"},
            {"2026_06_1": "2026_06_2", "2026_06_2": "2026_06_1"},
        )
        for links in cases:
            with self.subTest(links=links):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    entries = []
                    for pid, target in links.items():
                        entry = _entry(
                            pid,
                            f"2026_06/{pid}.txt",
                            shared_reading_from=target,
                        )
                        self._write(root, entry, _paper_text(pid, shared_reading_from=target))
                        entries.append(entry)
                    self._write_index(root, entries)
                    self.assertEqual(self._run(root), 1)
                    report = (root / "proofread_report.md").read_text(encoding="utf-8")
                    self.assertIn("Cyclic shared_reading_from chain", report)

    def test_shared_reading_source_without_reading_content_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = _entry("2026_06_2", "2026_06/2026_06_2.txt")
            shared = _entry(
                "2026_06_1",
                "2026_06/2026_06_1.txt",
                shared_reading_from="2026_06_2",
            )
            self._write(
                root,
                source,
                _paper_text("2026_06_2", include_reading=False),
            )
            self._write(
                root,
                shared,
                _paper_text("2026_06_1", shared_reading_from="2026_06_2", include_reading=False),
            )
            self._write_index(root, [source, shared])
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("Cloze blanks must be 26-35 exactly once", report)

    def test_shared_reading_chain_to_complete_paper_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = _entry("2026_06_2", "2026_06/2026_06_2.txt")
            shared = _entry(
                "2026_06_1",
                "2026_06/2026_06_1.txt",
                shared_reading_from="2026_06_2",
            )
            self._write(root, source, _paper_text("2026_06_2"))
            self._write(
                root,
                shared,
                _paper_text("2026_06_1", shared_reading_from="2026_06_2", include_reading=False),
            )
            self._write_index(root, [source, shared])
            self.assertEqual(self._run(root), 0)

    def test_match_key_must_name_an_existing_paragraph(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            text = _paper_text("2026_06_1").replace("36: A", "36: Z")
            self._write(root, entry, text)
            self._write_index(root, [entry])
            self.assertEqual(self._run(root), 1)
            report = (root / "proofread_report.md").read_text(encoding="utf-8")
            self.assertIn("KEYS:Reading missing/invalid Qs: [36]", report)
