"""Regression tests for cet6_audio, cet6_build, and cet6_report fixes."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import cet6_audio
import cet6_build
import cet6_report


class Cet6AudioTests(unittest.TestCase):
    def test_session_from_id_returns_underscore_dir(self) -> None:
        self.assertEqual(cet6_audio.session_from_id("cet6_2015_06_1"), "2015_06")
        self.assertEqual(cet6_audio.session_from_id("cet4_2026_06_2"), "2026_06")
        self.assertEqual(cet6_audio.session_from_id("2020_07_1"), "2020_07")

    def test_main_returns_nonzero_when_job_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            idx_path = root / "_audio_index.json"
            idx_path.write_text(
                json.dumps(
                    {
                        "cet6_2025_12_1": {
                            "bili_bvid": "BV1test",
                            "bili_page": "1",
                            "audio_dur": 100,
                        }
                    }
                ),
                encoding="utf-8",
            )
            out_dir = root / "audio"
            with mock.patch.object(
                cet6_audio, "fetch_view", side_effect=RuntimeError("network down")
            ):
                rc = cet6_audio.main(
                    ["--index", str(idx_path), "--out", str(out_dir), "--workers", "1"]
                )
            self.assertEqual(rc, 1)
            manifest = json.loads((out_dir / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["cet6_2025_12_1"]["status"], "failed")
            self.assertTrue(
                manifest["cet6_2025_12_1"]["path"].endswith("2025_12/cet6_2025_12_1.mp3")
            )


class Cet6BuildGuardTests(unittest.TestCase):
    def test_omitted_answers_json_refuses_overwrite_of_keyed_output(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            raw_dir = root / "raw"
            raw_dir.mkdir()
            out_dir = root / "cet6"
            existing = out_dir / "2025_12" / "cet6_2025_12_1.txt"
            existing.parent.mkdir(parents=True)
            existing.write_text(
                "=== META ===\nid: cet6_2025_12_1\nbili_bvid: BV1test\n\n"
                "=== KEYS:Listening ===\n1: A\n",
                encoding="utf-8",
            )
            rc = cet6_build.main(["--raw", str(raw_dir), "--out", str(out_dir)])
            self.assertEqual(rc, 1)
            # Passing --allow-missing-answers overrides the guard.
            with mock.patch.object(cet6_build, "build_all", return_value=[]):
                rc_override = cet6_build.main(
                    [
                        "--raw",
                        str(raw_dir),
                        "--out",
                        str(out_dir),
                        "--allow-missing-answers",
                    ]
                )
            self.assertEqual(rc_override, 0)

    def test_build_all_normalizes_dotted_session_dir_to_underscore(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            raw_dir = root / "raw"
            sess_dir = raw_dir / "2015.06"
            sess_dir.mkdir(parents=True)
            src_file = sess_dir / "2015_06_1_src.docx"
            src_file.write_bytes(b"x" * 3000)
            out_dir = root / "out"
            workdir = root / "work"
            fake_content = cet6_build.bc.PaperContent()
            with mock.patch.object(cet6_build, "parse_paper", return_value=fake_content):
                built = cet6_build.build_all(raw_dir, out_dir, workdir, None, {})
            self.assertEqual(len(built), 1)
            self.assertEqual(built[0].txt_path, out_dir / "2015_06" / "cet6_2015_06_1.txt")
            self.assertTrue(built[0].txt_path.is_file())


class Cet6ReportTests(unittest.TestCase):
    def test_match_p_translation_30_keys_refs_and_cet6_prefix(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cet6_dir = root / "cet6"
            paper = cet6_dir / "2025_12" / "cet6_2025_12_1.txt"
            paper.parent.mkdir(parents=True)
            raw_paper = cet6_dir / "raw" / "2025_12" / "scratch.txt"
            raw_paper.parent.mkdir(parents=True)
            raw_paper.write_text("=== META ===\nid: scratch\n", encoding="utf-8")
            passages = "\n".join(f"{chr(ord('A') + i)}) Para {i}" for i in range(16))
            trans_30 = "中" * 30
            l_keys = "\n".join(f"{i}: A" for i in range(1, 26))
            r_keys = "\n".join(f"{i}: A" for i in range(26, 55))  # 29/30 (partial)
            paper.write_text(
                "=== META ===\n"
                "id: cet6_2025_12_1\n"
                "title: Test CET-6\n"
                "session: 2025.12\n"
                "set: 1\n"
                "level: cet6\n"
                "source_mode: docx\n"
                "listening_mode: standard\n"
                "answer_source: exam_db+repo_pdf\n\n"
                "=== READING:Match:Passages ===\n"
                f"{passages}\n\n"
                "=== TRANSLATION ===\n"
                f"{trans_30}\n\n"
                "=== REFERENCE:Writing ===\nSample essay.\n\n"
                "=== REFERENCE:Translation ===\nSample translation.\n\n"
                "=== KEYS:Listening ===\n"
                f"{l_keys}\n\n"
                "=== KEYS:Reading ===\n"
                f"{r_keys}\n",
                encoding="utf-8",
            )
            out_json = root / "out" / "completeness.json"
            rc = cet6_report.main(["--cet6-dir", str(cet6_dir), "--out", str(out_json)])
            self.assertEqual(rc, 0)
            rows = json.loads(out_json.read_text(encoding="utf-8"))
            self.assertEqual(len(rows), 1)
            row = rows[0]
            self.assertEqual(row["match_passages"], 16)
            self.assertTrue(row["translation"])
            self.assertEqual(row["path"], "cet6/2025_12/cet6_2025_12_1.txt")
            self.assertTrue(row["has_listening_keys"])
            self.assertTrue(row["has_reading_keys"])
            self.assertEqual(row["listening_keys_count"], 25)
            self.assertEqual(row["reading_keys_count"], 29)
            self.assertEqual(row["keys_state"], "partial")
            self.assertIn("keys_listening=25/25", row["flags"])
            self.assertIn("keys_reading=29/30", row["flags"])
            self.assertTrue(row["has_ref_writing"])
            self.assertTrue(row["has_ref_translation"])
            self.assertFalse((cet6_dir / "papers_index.json").exists())

    def test_refuses_to_overwrite_merged_papers_index(self) -> None:
        rc = cet6_report.main(["--out", str(cet6_report.MERGED_INDEX)])
        self.assertEqual(rc, 1)


if __name__ == "__main__":
    unittest.main()
