"""Tests for CET-6 corpus answer-key metadata and KEYS parsing."""

from __future__ import annotations

import json
from pathlib import Path
import sys
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import validate_corpus

REPO_ROOT = PIPELINE_DIR.parents[1]
PAPERS_DIR = REPO_ROOT / "papers"


class Cet6KeysTests(unittest.TestCase):
    def test_parse_keys_section_supports_partial_concrete_keys(self) -> None:
        self.assertEqual(
            validate_corpus.parse_keys_section("1: A\n25: D\n52: C\n"),
            {1: "A", 25: "D", 52: "C"},
        )

    def test_index_flags_and_meta_agree_with_written_keys(self) -> None:
        index = json.loads((PAPERS_DIR / "papers_index.json").read_text(encoding="utf-8"))
        cet6 = [e for e in index if e.get("level") == "cet6"]
        self.assertEqual(len(cet6), 68)
        prov_path = PAPERS_DIR / "cet6" / "_meta" / "answer_provenance.json"
        provenance = (
            json.loads(prov_path.read_text(encoding="utf-8"))
            if prov_path.exists()
            else {}
        )
        for entry in cet6:
            text = (PAPERS_DIR / entry["path"]).read_text(encoding="utf-8")
            sections = validate_corpus.parse_sections(text)
            meta = validate_corpus.parse_meta(sections.get("META", ""))
            listening = validate_corpus.parse_keys_section(
                sections.get("KEYS:Listening", "")
            )
            reading = validate_corpus.parse_keys_section(
                sections.get("KEYS:Reading", "")
            )
            self.assertEqual(entry["has_listening_keys"], len(listening) > 0, entry["id"])
            self.assertEqual(entry["has_reading_keys"], len(reading) > 0, entry["id"])
            self.assertEqual(
                entry["listening_keys_count"], len(listening), entry["id"]
            )
            self.assertEqual(entry["reading_keys_count"], len(reading), entry["id"])
            if not listening and not reading:
                expected_state = "none"
            elif len(listening) == 25 and len(reading) == 30:
                expected_state = "full"
            else:
                expected_state = "partial"
            self.assertEqual(entry["keys_state"], expected_state, entry["id"])
            self.assertEqual(entry["answer_source"], meta.get("answer_source"), entry["id"])
            for q, answer in listening.items():
                self.assertIn(q, range(1, 26), entry["id"])
                self.assertIn(answer, "ABCD", entry["id"])
            for q, answer in reading.items():
                self.assertIn(q, range(26, 56), entry["id"])
                if 26 <= q <= 35:
                    self.assertIn(answer, "ABCDEFGHIJKLMNO", entry["id"])
                elif 36 <= q <= 45:
                    self.assertIn(answer, "ABCDEFGHIJKLMNOPQRSTUVWXYZ", entry["id"])
                else:
                    self.assertIn(answer, "ABCD", entry["id"])
            if listening or reading:
                self.assertNotEqual(entry["answer_source"], "missing", entry["id"])
                families = validate_corpus.source_families(entry["answer_source"])
                if len(families) < 2:
                    # A single source family is allowed only for an auditable
                    # family, and only when per-question provenance covers every
                    # written key. A same-family string such as
                    # ``guojiya_web:<urlA>+guojiya_web:<urlB>`` counts as ONE
                    # family (two pages of the same site), not as a
                    # cross-checked multi-source consensus.
                    family = families[0] if families else ""
                    self.assertIn(
                        family,
                        ("repo_pdf", "aron0525_repo", "guojiya_web", "model_inference"),
                        entry["id"],
                    )
                    if family == "model_inference":
                        # Model inference is accepted only when a second model
                        # independently verified it; the verifier must be
                        # recorded inline in the source string.
                        self.assertIn(
                            "verified_by:gemini-helium",
                            entry["answer_source"],
                            entry["id"],
                        )
                    if family == "guojiya_web":
                        urls = [
                            p.split(":", 1)[1]
                            for p in entry["answer_source"].split("+")
                            if p.strip().startswith("guojiya_web:")
                        ]
                        self.assertTrue(
                            urls and all(u.strip() for u in urls),
                            f"{entry['id']}: guojiya_web source missing URL",
                        )
                    covered = set(provenance.get(entry["id"], {}))
                    written = {str(q) for q in {**listening, **reading}}
                    self.assertTrue(
                        written <= covered,
                        f"{entry['id']}: single-source {family} lacks provenance for "
                        f"{sorted(written - covered)}",
                    )
            else:
                self.assertEqual(entry["answer_source"], "missing", entry["id"])

    def test_source_families_treats_same_site_urls_as_one_family(self) -> None:
        self.assertEqual(
            validate_corpus.source_families(
                "guojiya_web:https://a/answers+guojiya_web:https://b/answers"
            ),
            ["guojiya_web"],
        )
        self.assertEqual(
            validate_corpus.source_families("repo_pdf+exam_db"),
            ["repo_pdf", "exam_db"],
        )
        self.assertEqual(
            validate_corpus.source_families("guojiya_web:https://a/answers"),
            ["guojiya_web"],
        )

    def test_completeness_counts_match_keys(self) -> None:
        rows = json.loads(
            (PAPERS_DIR / "cet6" / "completeness.json").read_text(encoding="utf-8")
        )
        self.assertEqual(len(rows), 68)
        for row in rows:
            text = (PAPERS_DIR / "cet6" / row["session"].replace(".", "_") / f"{row['id']}.txt").read_text(encoding="utf-8")
            sections = validate_corpus.parse_sections(text)
            listening = validate_corpus.parse_keys_section(
                sections.get("KEYS:Listening", "")
            )
            reading = validate_corpus.parse_keys_section(
                sections.get("KEYS:Reading", "")
            )
            self.assertEqual(row["answers"], bool(listening or reading), row["id"])
            if listening:
                self.assertIn(f"keys_listening={len(listening)}/25", row["flags"])
            if reading:
                self.assertIn(f"keys_reading={len(reading)}/30", row["flags"])


if __name__ == "__main__":
    unittest.main()
