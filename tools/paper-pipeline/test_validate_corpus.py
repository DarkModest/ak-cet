"""Tests for the proofread report's platform-independent size measurement."""

from __future__ import annotations

import argparse
import json
import os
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


def _read_report(root: Path) -> str:
    """Read whichever report file this run wrote (auto vs per-level)."""
    for name in (
        "proofread_report.md",
        "proofread_report_cet6.md",
        "proofread_report_cet4.md",
    ):
        path = root / name
        if path.exists():
            return path.read_text(encoding="utf-8")
    raise FileNotFoundError(f"no proofread report under {root}")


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


def _paper_text(
    paper_id: str,
    *,
    title: str = "Synthetic Modern Paper",
    session: str = "2026.06",
    set_num: int = 9,
    shared_reading_from: str | None = None,
    include_reading: bool = True,
    cloze: str | None = None,
    match_count: int = 9,
) -> str:
    bank_lines = [f"{chr(ord('A') + i)}) word{chr(ord('a') + i)}" for i in range(15)]
    match_passages = [
        f"{chr(ord('A') + i)}) Paragraph {chr(ord('A') + i)} sample content for validation."
        for i in range(match_count)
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
            report = _read_report(root)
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
            report = _read_report(root)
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
                    report = _read_report(root)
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
            report = _read_report(root)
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
            report = _read_report(root)
            self.assertIn("Index/META mismatch for title", report)

    def test_path_escape_fails(self) -> None:
        for bad_path in ("../outside.txt", str(Path.cwd() / "outside.txt")):
            with self.subTest(path=bad_path):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    entry = _entry("2026_06_1", bad_path)
                    self._write_index(root, [entry])
                    self.assertEqual(self._run(root), 1)
                    report = _read_report(root)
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
                    report = _read_report(root)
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
            report = _read_report(root)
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
            report = _read_report(root)
            self.assertIn("KEYS:Reading missing/invalid Qs: [36]", report)

    def test_eighteen_match_paragraphs_a_to_r_are_accepted(self) -> None:
        """A genuine A)-R) (18-paragraph) match section must validate.

        Real CET-6 papers can print up to 18 match paragraphs; the reader must
        accept A-Z letters while still enforcing contiguity and >=9 paragraphs.
        """
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            self._write(root, entry, _paper_text("2026_06_1", match_count=18))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root), 0)

    def test_match_paragraph_gap_still_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            text = _paper_text("2026_06_1", match_count=18).replace(
                "K) Paragraph K sample content for validation.\n", ""
            )
            self._write(root, entry, text)
            self._write_index(root, [entry])
            self.assertEqual(self._run(root), 1)
            report = _read_report(root)
            self.assertIn("non-contiguous", report)


# --- CET-6 validation coverage ---------------------------------------------
#
# Reading (26-35 cloze, 36-45 matching, 46-55 careful), writing and translation
# are shared with CET-4. Only the listening section layout and the META level
# marker differ, so these fixtures exercise those two differences.

_CET6_LISTENING_QS = {
    "LISTENING:Section A": list(range(1, 9)),
    "LISTENING:Section B": list(range(9, 16)),
    "LISTENING:Section C": list(range(16, 26)),
}


def _cet6_reading_lines() -> list[str]:
    bank_lines = [f"{chr(ord('A') + i)}) word{chr(ord('a') + i)}" for i in range(15)]
    match_passages = [
        f"{chr(ord('A') + i)}) Paragraph {chr(ord('A') + i)} sample content for validation."
        for i in range(9)
    ]
    match_statements = [f"{n}. Statement {n} sample." for n in range(36, 46)]

    def careful(index: int, start_q: int) -> list[str]:
        prose = (
            f"Passage {index} prose content repeated to exceed the minimum length "
            "requirement for careful reading validation across modern CET-6 papers. "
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

    return [
        "=== READING:Cloze ===",
        "Sample [26] [27] [28] [29] [30] [31] [32] [33] [34] [35] end.",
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


def _listening_lines(
    sections: dict[str, list[int]], *, drop_option_for: tuple[int, ...] = ()
) -> list[str]:
    lines: list[str] = []
    for name, qs in sections.items():
        lines.append(f"=== {name} ===")
        for q in qs:
            lines.append(f"{q}.")
            opts = ["A) Option A", "B) Option B", "C) Option C", "D) Option D"]
            if q in drop_option_for:
                opts = opts[:3]
            lines.extend(opts)
        lines.append("")
    return lines


def _cet6_paper(
    paper_id: str = "2025_12_6_1",
    *,
    level: str | None = "cet6",
    listening_mode: str = "standard",
    listening_sections: dict[str, list[int]] | None = None,
    drop_option_for: tuple[int, ...] = (),
) -> str:
    if listening_sections is None:
        listening_sections = _CET6_LISTENING_QS
    meta = [
        "=== META ===",
        f"id: {paper_id}",
        "title: Synthetic CET-6 Paper",
        "session: 2025.12",
        "set: 1",
        "format: modern",
        "source_mode: pdf",
        f"listening_mode: {listening_mode}",
        "bili_page: 1",
        "answer_source: synthetic",
    ]
    if level is not None:
        meta.append(f"level: {level}")
    parts = [
        *meta,
        "",
        "=== WRITING ===",
        "Write an essay on the importance of lifelong learning. You should write at least "
        "150 words but no more than 200 words. Make your essay coherent and well structured.",
        "",
    ]
    if listening_mode == "standard":
        parts.extend(_listening_lines(listening_sections, drop_option_for=drop_option_for))
    parts.extend(_cet6_reading_lines())
    parts.extend(
        [
            "=== TRANSLATION ===",
            "中国近年来在科技创新和高等教育领域取得了显著成就，越来越多年轻人积极参与社会建设与发展。",
            "",
            "=== KEYS:Listening ===",
            *[f"{n}: A" for n in range(1, 26)],
            "",
            "=== KEYS:Reading ===",
            *[f"{n}: {chr(ord('A') + (n - 26))}" for n in range(26, 36)],
            *[f"{n}: {chr(ord('A') + (n - 36))}" for n in range(36, 45)],
            "45: A",
            *[f"{n}: A" for n in range(46, 56)],
        ]
    )
    return "\n".join(parts) + "\n"


def _cet6_entry(
    paper_id: str = "2025_12_6_1",
    path: str = "2025_12/2025_12_6_1.txt",
    *,
    level: str | None = "cet6",
    listening_mode: str = "standard",
) -> dict[str, object]:
    entry: dict[str, object] = {
        "id": paper_id,
        "title": "Synthetic CET-6 Paper",
        "session": "2025.12",
        "set": 1,
        "format": "modern",
        "source_mode": "pdf",
        "listening_mode": listening_mode,
        "bili_page": "1",
        "answer_source": "synthetic",
        "path": path,
    }
    if level is not None:
        entry["level"] = level
    return entry


class CET6ValidationTests(unittest.TestCase):
    def _run(self, root: Path, level: str = "auto") -> int:
        return validate_corpus.run_validation(
            argparse.Namespace(papers_dir=str(root), strict=True, level=level)
        )

    def _write(self, root: Path, entry: dict[str, object], text: str) -> None:
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def _write_index(self, root: Path, entries: list[dict[str, object]]) -> None:
        (root / "papers_index.json").write_text(json.dumps(entries), encoding="utf-8")

    def _report(self, root: Path) -> str:
        return _read_report(root)

    def _assert_fails(
        self,
        text: str,
        needle: str,
        *,
        level: str = "cet6",
        entry_level: str | None = "cet6",
    ) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry(level=entry_level)
            self._write(root, entry, text)
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level=level), 1)
            self.assertIn(needle, self._report(root))

    def test_cet6_run_does_not_overwrite_cet4_report(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry()
            self._write(root, entry, _cet6_paper())
            self._write_index(root, [entry])
            sentinel = "# CET-4 report sentinel\n"
            (root / "proofread_report.md").write_text(sentinel, encoding="utf-8")
            self.assertEqual(self._run(root, level="cet6"), 0)
            self.assertEqual(
                (root / "proofread_report.md").read_text(encoding="utf-8"), sentinel
            )
            self.assertIn(
                "AK-CET6 Phase 1",
                (root / "proofread_report_cet6.md").read_text(encoding="utf-8"),
            )

    def test_valid_cet6_paper_passes_under_auto(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry()
            self._write(root, entry, _cet6_paper())
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="auto"), 0)
            self.assertIn("AK-CET6 Phase 1", self._report(root))

    def test_valid_cet6_paper_passes_under_explicit_level(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry()
            self._write(root, entry, _cet6_paper())
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="cet6"), 0)

    def test_missing_listening_question_fails(self) -> None:
        sections = dict(_CET6_LISTENING_QS)
        sections["LISTENING:Section A"] = list(range(1, 8))  # drop Q8
        self._assert_fails(_cet6_paper(listening_sections=sections), "Listening missing Qs: [8]")

    def test_skipped_listening_question_fails(self) -> None:
        sections = dict(_CET6_LISTENING_QS)
        sections["LISTENING:Section B"] = [9, 10, 11, 12, 13, 15]  # skip Q14
        self._assert_fails(_cet6_paper(listening_sections=sections), "Listening missing Qs: [14]")

    def test_cet4_listening_layout_rejected_under_cet6(self) -> None:
        sections = {
            "LISTENING:Section A": list(range(1, 8)),
            "LISTENING:Section B": list(range(8, 16)),
            "LISTENING:Section C": list(range(16, 26)),
        }
        self._assert_fails(
            _cet6_paper(listening_sections=sections),
            "LISTENING:Section B expects Qs 9-15; out-of-range: [8]",
        )

    def test_wrong_section_name_fails(self) -> None:
        sections = {
            "LISTENING:SectionA": list(range(1, 9)),
            "LISTENING:Section B": list(range(9, 16)),
            "LISTENING:Section C": list(range(16, 26)),
        }
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry()
            self._write(root, entry, _cet6_paper(listening_sections=sections))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="cet6"), 1)
            report = self._report(root)
            self.assertIn("Missing section: LISTENING:Section A", report)
            self.assertIn("Unexpected listening section: LISTENING:SectionA", report)

    def test_missing_option_fails(self) -> None:
        self._assert_fails(
            _cet6_paper(drop_option_for=(3,)),
            "Listening incomplete A-D options for Qs: [3]",
        )

    def test_reading_question_number_wrong_fails(self) -> None:
        text = _cet6_paper().replace("55. Question 55 stem?\n", "")
        self._assert_fails(text, "READING:Careful:Passage 2 missing Qs: [55]")

    def test_meta_level_value_wrong_fails(self) -> None:
        self._assert_fails(
            _cet6_paper(level="cet4"),
            "META level must be 'cet6', got 'cet4'",
            level="cet6",
            entry_level="cet4",
        )

    def test_meta_level_missing_fails(self) -> None:
        self._assert_fails(
            _cet6_paper(level=None),
            "META missing field: level",
            level="cet6",
            entry_level=None,
        )

    def test_cet4_paper_stays_cet4_under_auto(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            self._write(root, entry, _paper_text("2026_06_1"))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="auto"), 0)
            self.assertIn("AK-CET Phase 1", self._report(root))


class LevelProfileGateTests(unittest.TestCase):
    """Session window and bundle ceiling follow the level, not CET-4's defaults."""

    def _run(self, root: Path, level: str) -> int:
        return validate_corpus.run_validation(
            argparse.Namespace(papers_dir=str(root), strict=True, level=level)
        )

    def _write_2015_paper(self, root: Path) -> dict[str, object]:
        entry = _cet6_entry(
            paper_id="cet6_2015_06_1",
            path="2015_06/cet6_2015_06_1.txt",
        )
        entry["session"] = "2015.06"
        text = _cet6_paper(paper_id="cet6_2015_06_1").replace(
            "session: 2025.12", "session: 2015.06", 1
        )
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        (root / "papers_index.json").write_text(json.dumps([entry]), encoding="utf-8")
        return entry

    def test_cet6_accepts_2015_sessions(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_2015_paper(root)
            self.assertEqual(self._run(root, "cet6"), 0)
            report = _read_report(root)
            self.assertNotIn("Session out of range", report)

    def test_cet4_rejects_2015_sessions(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_2015_paper(root)
            self.assertEqual(self._run(root, "cet4"), 1)
            report = _read_report(root)
            self.assertIn("pre-2016.06", report)

    def test_zip_ceiling_is_per_level(self) -> None:
        from level_profiles import CET4_PROFILE, CET6_PROFILE

        self.assertEqual(CET4_PROFILE.max_zip_bytes, int(0.7 * 1024 * 1024))
        self.assertGreaterEqual(CET6_PROFILE.max_zip_bytes, 1.5 * 1024 * 1024 - 1)
        self.assertEqual(CET6_PROFILE.session_min, "2015.06")
        self.assertEqual(CET4_PROFILE.session_min, "2016.06")


class CheckModeAndIgnoredDirsTests(unittest.TestCase):
    def _write_minimal_corpus(self, root: Path) -> dict[str, object]:
        entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(_paper_text("2026_06_1"), encoding="utf-8")
        (root / "papers_index.json").write_text(json.dumps([entry]), encoding="utf-8")
        return entry

    def test_check_flag_does_not_create_report(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_minimal_corpus(root)
            rc = validate_corpus.run_validation(
                argparse.Namespace(papers_dir=str(root), strict=True, check=True)
            )
            self.assertEqual(rc, 0)
            self.assertFalse((root / "proofread_report.md").exists())

    def test_check_flag_does_not_overwrite_existing_report(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_minimal_corpus(root)
            report_path = root / "proofread_report.md"
            report_path.write_text("KEEP ME\n", encoding="utf-8")
            rc = validate_corpus.run_validation(
                argparse.Namespace(papers_dir=str(root), strict=True, check=True)
            )
            self.assertEqual(rc, 0)
            self.assertEqual(report_path.read_text(encoding="utf-8"), "KEEP ME\n")

    def test_parse_args_accepts_check(self) -> None:
        args = validate_corpus.parse_args(["--level", "cet4", "--strict", "--check"])
        self.assertTrue(args.check)
        self.assertTrue(args.strict)
        self.assertEqual(args.level, "cet4")

    def test_parse_args_accepts_known_failures_and_print_errors(self) -> None:
        args = validate_corpus.parse_args(
            ["--level", "cet6", "--strict", "--check", "--known-failures", "base.txt", "--print-errors"]
        )
        self.assertEqual(args.known_failures, "base.txt")
        self.assertTrue(args.print_errors)

    def _write_failing_corpus(self, root: Path) -> str:
        entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
        text = _paper_text("2026_06_1").replace(
            "Write an essay discussing the role of technology in modern higher education for at least sixty chars.\n",
            "",
        )
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        (root / "papers_index.json").write_text(json.dumps([entry]), encoding="utf-8")
        return str(entry["id"])

    def test_known_failures_baseline_suppresses_listed_paper(self) -> None:
        with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryDirectory() as btmp:
            root = Path(tmp)
            failing_id = self._write_failing_corpus(root)
            baseline = Path(btmp) / "known.txt"
            baseline.write_text(f"# baseline\n{failing_id}\n", encoding="utf-8")
            without = validate_corpus.run_validation(
                argparse.Namespace(papers_dir=str(root), strict=True, check=True)
            )
            self.assertEqual(without, 1)
            with_baseline = validate_corpus.run_validation(
                argparse.Namespace(
                    papers_dir=str(root), strict=True, check=True, known_failures=str(baseline)
                )
            )
            self.assertEqual(with_baseline, 0)

    def test_known_failures_baseline_flags_new_failure(self) -> None:
        with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryDirectory() as btmp:
            root = Path(tmp)
            self._write_failing_corpus(root)
            baseline = Path(btmp) / "known.txt"
            baseline.write_text("# nothing known-failing here\n", encoding="utf-8")
            rc = validate_corpus.run_validation(
                argparse.Namespace(
                    papers_dir=str(root), strict=True, check=True, known_failures=str(baseline)
                )
            )
            self.assertEqual(rc, 1)

    def test_skips_raw_and_work_dirs_in_validation_and_zip(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._write_minimal_corpus(root)
            base_zip = validate_corpus.compute_zip_bytes(root)
            for ignored in ("raw/sub/scratch.txt", "_work/tmp.txt", "cet6/raw/x.txt", "cet6/_work/y.txt"):
                p = root / ignored
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text("ignored scratch content " * 50, encoding="utf-8")
            self.assertEqual(validate_corpus.compute_zip_bytes(root), base_zip)
            rc = validate_corpus.run_validation(
                argparse.Namespace(papers_dir=str(root), strict=True, check=True)
            )
            self.assertEqual(rc, 0)

    def test_cet4_multilevel_index_skips_cet6_2015_session_window(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cet4_entry = _entry("2026_06_1", "cet4/2026_06/2026_06_1.txt")
            cet4_path = root / str(cet4_entry["path"])
            cet4_path.parent.mkdir(parents=True, exist_ok=True)
            cet4_path.write_text(_paper_text("2026_06_1"), encoding="utf-8")

            cet6_entry = _cet6_entry(
                paper_id="cet6_2015_06_1",
                path="cet6/2015_06/cet6_2015_06_1.txt",
            )
            cet6_entry["session"] = "2015.06"
            cet6_path = root / str(cet6_entry["path"])
            cet6_path.parent.mkdir(parents=True, exist_ok=True)
            cet6_path.write_text(
                _cet6_paper(paper_id="cet6_2015_06_1").replace(
                    "session: 2025.12", "session: 2015.06", 1
                ),
                encoding="utf-8",
            )
            (root / "papers_index.json").write_text(
                json.dumps([cet4_entry, cet6_entry]), encoding="utf-8"
            )
            rc = validate_corpus.run_validation(
                argparse.Namespace(
                    papers_dir=str(root), level="cet4", strict=True, check=True
                )
            )
            self.assertEqual(rc, 0)
            self.assertFalse((root / "proofread_report.md").exists())

    def test_contained_paper_path_rejects_directories(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            subdir = root / "cet4" / "2026_06"
            subdir.mkdir(parents=True)
            self.assertIsNone(validate_corpus._contained_paper_path(root, "."))
            self.assertIsNone(validate_corpus._contained_paper_path(root, ""))
            self.assertIsNone(validate_corpus._contained_paper_path(root, "cet4/2026_06"))
            missing = validate_corpus._contained_paper_path(root, "cet4/2026_06/missing.txt")
            self.assertEqual(missing, (root / "cet4" / "2026_06" / "missing.txt").resolve())

    def test_directory_index_entry_fails_validation_cleanly(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "cet4" / "2026_06").mkdir(parents=True)
            entry = _entry("2026_06_1", "cet4/2026_06")
            (root / "papers_index.json").write_text(json.dumps([entry]), encoding="utf-8")
            rc = validate_corpus.run_validation(
                argparse.Namespace(papers_dir=str(root), strict=True)
            )
            self.assertEqual(rc, 1)
            report = _read_report(root)
            self.assertIn("Index path escapes papers directory: cet4/2026_06", report)

    def test_multilevel_scope_entries_follow_path_prefix(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cet4_entry = _entry("2026_06_1", "cet4/2026_06/2026_06_1.txt")
            cet4_entry["level"] = "cet6"  # mismatched metadata; path prefix must govern
            cet4_path = root / str(cet4_entry["path"])
            cet4_path.parent.mkdir(parents=True, exist_ok=True)
            cet4_path.write_text(_paper_text("2026_06_1"), encoding="utf-8")

            cet6_entry = _cet6_entry(
                paper_id="cet6_2025_12_1",
                path="cet6/2025_12/cet6_2025_12_1.txt",
            )
            cet6_path = root / str(cet6_entry["path"])
            cet6_path.parent.mkdir(parents=True, exist_ok=True)
            cet6_path.write_text(_cet6_paper(paper_id="cet6_2025_12_1"), encoding="utf-8")

            entries = [cet4_entry, cet6_entry]
            (root / "papers_index.json").write_text(json.dumps(entries), encoding="utf-8")

            captured: list[tuple[list[dict[str, object]] | None, str | None]] = []
            real_compute = validate_corpus.compute_zip_bytes

            def spy_compute(papers_dir, *, entries=None, level=None):
                captured.append((entries, level))
                return real_compute(papers_dir, entries=entries, level=level)

            from unittest import mock

            with mock.patch.object(validate_corpus, "compute_zip_bytes", side_effect=spy_compute):
                rc = validate_corpus.run_validation(
                    argparse.Namespace(
                        papers_dir=str(root), level="cet4", strict=True, check=True
                    )
                )
            self.assertEqual(rc, 0)
            self.assertEqual(len(captured), 1)
            scoped, scoped_level = captured[0]
            self.assertEqual(scoped_level, "cet4")
            self.assertEqual([e["id"] for e in (scoped or [])], ["2026_06_1"])


class ValidatorEnhancementTests(unittest.TestCase):
    """New structural checks: garbage banks, duplicate letters/headers, dupes."""

    def _run(self, root: Path, level: str = "cet6", **kwargs) -> int:
        return validate_corpus.run_validation(
            argparse.Namespace(papers_dir=str(root), strict=True, level=level, **kwargs)
        )

    def _write(self, root: Path, entry: dict[str, object], text: str) -> None:
        path = root / str(entry["path"])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def _write_index(self, root: Path, entries: list[dict[str, object]]) -> None:
        (root / "papers_index.json").write_text(json.dumps(entries), encoding="utf-8")

    def _single(self, root: Path, text: str | None = None) -> dict[str, object]:
        entry = _cet6_entry()
        self._write(root, entry, text if text is not None else _cet6_paper())
        self._write_index(root, [entry])
        return entry

    def _keep_first(self, text: str, old: str, new: str) -> str:
        return text.replace(old, new, 1)

    def test_cloze_duplicate_answer_letters_fail_cet6(self) -> None:
        text = _cet6_paper()
        for n in range(27, 36):
            text = self._keep_first(
                text, f"{n}: {chr(ord('A') + (n - 26))}", f"{n}: A"
            )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            self.assertIn(
                "Cloze 26-35 duplicate answer letters", self._report(root)
            )

    def test_cet4_duplicate_cloze_letters_not_enforced(self) -> None:
        # CET-4 golden papers legitimately repeat cloze letters; the check is
        # CET-6 only and must not start failing the CET-4 corpus.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            self._write(root, entry, _paper_text("2026_06_1"))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="cet4"), 0)

    def test_clozenbank_garbage_entry_fails(self) -> None:
        text = self._keep_first(
            _cet6_paper(), "H) wordh", "H) wordhexclusivelyinnovatedword"
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            self.assertIn("ClozeBank corrupted entries", self._report(root))

    def test_duplicate_section_header_fails(self) -> None:
        text = self._keep_first(
            _cet6_paper(),
            "=== TRANSLATION ===",
            "=== WRITING ===\n\n=== TRANSLATION ===",
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            self.assertIn("Duplicate section headers", self._report(root))

    def test_duplicate_of_paper_is_excluded_from_gate(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            primary = _cet6_entry(
                paper_id="cet6_2025_12_1", path="2025_12/cet6_2025_12_1.txt"
            )
            self._write(root, primary, _cet6_paper(paper_id="cet6_2025_12_1"))
            dup = _cet6_entry(
                paper_id="cet6_2025_12_2", path="2025_12/cet6_2025_12_2.txt"
            )
            dup["duplicate_of"] = "cet6_2025_12_1"
            broken = _cet6_paper(paper_id="cet6_2025_12_2").replace(
                "Write an essay on the importance of lifelong learning. You should write at least 150 words but no more than 200 words. Make your essay coherent and well structured.",
                "short",
            )
            self._write(root, dup, broken)
            self._write_index(root, [primary, dup])
            # The duplicate's WRITING error must not fail the gate.
            self.assertEqual(self._run(root), 0)

    def test_duplicate_of_missing_target_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _cet6_entry(
                paper_id="cet6_2025_12_2", path="2025_12/cet6_2025_12_2.txt"
            )
            entry["duplicate_of"] = "does_not_exist"
            self._write(root, entry, _cet6_paper(paper_id="cet6_2025_12_2"))
            self._write_index(root, [entry])
            self.assertEqual(self._run(root), 1)
            self.assertIn("duplicate_of target missing", self._report(root))

    def test_identical_objective_sections_warn_without_failing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            first = _cet6_entry(
                paper_id="cet6_2025_12_1", path="2025_12/cet6_2025_12_1.txt"
            )
            second = _cet6_entry(
                paper_id="cet6_2025_12_2", path="2025_12/cet6_2025_12_2.txt"
            )
            self._write(root, first, _cet6_paper(paper_id="cet6_2025_12_1"))
            self._write(root, second, _cet6_paper(paper_id="cet6_2025_12_2"))
            self._write_index(root, [first, second])
            self.assertEqual(self._run(root), 0)
            self.assertIn("Objective sections identical", self._report(root))

    def test_provenance_via_missing_file_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root)
            # Mount a source root that exists but does not contain the named file,
            # so the existence check runs on every platform (CI has no F: mounts).
            self._prov_root("unrelated.txt")
            prov_dir = root / "cet6" / "_meta"
            prov_dir.mkdir(parents=True, exist_ok=True)
            (prov_dir / "answer_provenance.json").write_text(
                json.dumps(
                    {
                        "2025_12_6_1": {
                            "1": {"via": "aron0525_repo:answers/__missing__.json"}
                        }
                    }
                ),
                encoding="utf-8",
            )
            self.assertEqual(self._run(root), 1)
            self.assertIn("provenance via source missing", self._report(root))

    def test_provenance_via_existing_file_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root)
            # Mount a source root that contains the named file so the check passes
            # without relying on machine-specific absolute paths.
            self._prov_root("2017-12_01.json")
            prov_dir = root / "cet6" / "_meta"
            prov_dir.mkdir(parents=True, exist_ok=True)
            (prov_dir / "answer_provenance.json").write_text(
                json.dumps(
                    {
                        "2025_12_6_1": {
                            "1": {"via": "aron0525_repo:answers/2017-12_01.json"}
                        }
                    }
                ),
                encoding="utf-8",
            )
            self.assertEqual(self._run(root), 0)

    # --- option-text pollution (CET-6) -----------------------------------

    def test_option_pollution_rubric_line_fails(self) -> None:
        text = self._keep_first(
            _cet6_paper(),
            "A) Option A",
            "A) Then mark the corresponding letter on Answer Sheet 1.",
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            self.assertIn("polluted", self._report(root))

    def test_option_pollution_directions_and_group_glue_fails(self) -> None:
        text = self._keep_first(
            _cet6_paper(),
            "D) Option D",
            "D) Being misunderstood by people around. Directions: In this section, "
            "you will hear ... Questions 23 t025 are based on the recording.",
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            report = self._report(root)
            self.assertIn("Directions:", report)
            self.assertIn("Questions N to M", report)

    def test_option_pollution_conversation_tail_fails(self) -> None:
        text = self._keep_first(
            _cet6_paper(),
            "D) Option D",
            "D) Consult financial experts. Conversation Two",
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root, text)
            self.assertEqual(self._run(root), 1)
            self.assertIn("Conversation Two", self._report(root))

    def test_option_pollution_not_checked_for_cet4(self) -> None:
        # The same rubric-line defect exists in frozen CET-4 papers; the new
        # check is CET-6 only and must not move the CET-4 gate.
        text = _paper_text("2026_06_1").replace(
            "A) Option A",
            "A) Then mark the corresponding letter on Answer Sheet 1.",
            1,
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = _entry("2026_06_1", "2026_06/2026_06_1.txt")
            self._write(root, entry, text)
            self._write_index(root, [entry])
            self.assertEqual(self._run(root, level="cet4"), 0)

    # --- provenance suffix-less and spaced OCR tails ---------------------

    def _prov_root(self, filename: str) -> tuple[tempfile.TemporaryDirectory, Path]:
        tmp = tempfile.TemporaryDirectory()
        src = Path(tmp.name)
        (src / filename).write_text("x", encoding="utf-8")
        self.addCleanup(tmp.cleanup)
        self.addCleanup(os.environ.pop, "CET_SOURCE_ROOTS", None)
        os.environ["CET_SOURCE_ROOTS"] = str(src)
        return tmp, src

    def test_provenance_suffixless_ocr_book_resolves(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root)
            self._prov_root("2016.06_2.txt")
            prov_dir = root / "cet6" / "_meta"
            prov_dir.mkdir(parents=True, exist_ok=True)
            (prov_dir / "answer_provenance.json").write_text(
                json.dumps(
                    {"2025_12_6_1": {"1": {"via": "ocr_answer_book:2016.06_2"}}}
                ),
                encoding="utf-8",
            )
            self.assertEqual(self._run(root), 0)

    def test_provenance_suffixless_ocr_book_missing_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root)
            self._prov_root("unrelated.txt")
            prov_dir = root / "cet6" / "_meta"
            prov_dir.mkdir(parents=True, exist_ok=True)
            (prov_dir / "answer_provenance.json").write_text(
                json.dumps(
                    {"2025_12_6_1": {"1": {"via": "ocr_answer_book:2016.06_9"}}}
                ),
                encoding="utf-8",
            )
            self.assertEqual(self._run(root), 1)
            self.assertIn("provenance via source missing", self._report(root))

    def test_provenance_spaced_set_tail_normalises(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self._single(root)
            self._prov_root("2019.12_2.txt")
            prov_dir = root / "cet6" / "_meta"
            prov_dir.mkdir(parents=True, exist_ok=True)
            (prov_dir / "answer_provenance.json").write_text(
                json.dumps(
                    {"2025_12_6_1": {"1": {"via": "ocr_answer_analysis:2019.12 set2"}}}
                ),
                encoding="utf-8",
            )
            self.assertEqual(self._run(root), 0)

    # --- duplicate_of objective fingerprint ------------------------------

    def test_duplicate_of_objective_mismatch_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            primary = _cet6_entry(
                paper_id="cet6_2025_12_1", path="2025_12/cet6_2025_12_1.txt"
            )
            self._write(root, primary, _cet6_paper(paper_id="cet6_2025_12_1"))
            dup = _cet6_entry(
                paper_id="cet6_2025_12_2", path="2025_12/cet6_2025_12_2.txt"
            )
            dup["duplicate_of"] = "cet6_2025_12_1"
            altered = _cet6_paper(paper_id="cet6_2025_12_2").replace(
                "A) Option A", "A) A different option body", 1
            )
            self._write(root, dup, altered)
            self._write_index(root, [primary, dup])
            self.assertEqual(self._run(root), 1)
            self.assertIn("objective sections differ", self._report(root))

    def _report(self, root: Path) -> str:
        return _read_report(root)


class ModelInferenceSourceTests(unittest.TestCase):
    """model_inference sources must carry inline helium verification."""

    def test_model_inference_requires_helium_verification(self) -> None:
        self.assertIsNotNone(
            validate_corpus.answer_source_allowed_error(
                "repo_pdf+model_inference:gemini-4-neon"
            )
        )

    def test_model_inference_with_helium_verification_is_allowed(self) -> None:
        self.assertIsNone(
            validate_corpus.answer_source_allowed_error(
                "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium"
            )
        )
        self.assertIsNone(
            validate_corpus.answer_source_allowed_error("repo_pdf+exam_db")
        )

    def test_model_inference_rejects_substring_verifier_token(self) -> None:
        # A verifier-looking substring hidden inside another token must not
        # satisfy the check, e.g. "+note:verified_by:gemini-helium".
        self.assertIsNotNone(
            validate_corpus.answer_source_allowed_error(
                "repo_pdf+model_inference:gemini-4-neon+note:verified_by:gemini-helium"
            )
        )


if __name__ == "__main__":
    unittest.main()
