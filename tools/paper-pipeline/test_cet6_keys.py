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
MODEL_INFERENCE_DIR = PAPERS_DIR / "cet6" / "_meta" / "model_inference"


def load_model_inference_written() -> dict[str, set[str]]:
    """Map paper_id -> question numbers answered via model inference.

    Only records actually written into the corpus count. A reserved record
    with ``written: false`` (the disputed 2016_12_3 Q44) is excluded so the
    per-question provenance check does not demand a provenance entry for a
    question it never supplied.
    """
    written: dict[str, set[str]] = {}
    for path in sorted(MODEL_INFERENCE_DIR.glob("*.json")):
        record = json.loads(path.read_text(encoding="utf-8"))
        if record.get("written") is False:
            continue
        written.setdefault(record["paper_id"], set()).add(str(record["question"]))
    return written


class Cet6KeysTests(unittest.TestCase):
    def test_parse_keys_section_supports_partial_concrete_keys(self) -> None:
        self.assertEqual(
            validate_corpus.parse_keys_section("1: A\n25: D\n52: C\n"),
            {1: "A", 25: "D", 52: "C"},
        )

    def test_index_flags_and_meta_agree_with_written_keys(self) -> None:
        index = json.loads((PAPERS_DIR / "papers_index.json").read_text(encoding="utf-8"))
        provenance = json.loads(
            (PAPERS_DIR / "cet6" / "_meta" / "answer_provenance.json").read_text(
                encoding="utf-8"
            )
        )
        mi_written = load_model_inference_written()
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
                prov_by_q = provenance.get(entry["id"], {})
                written = {str(q) for q in {**listening, **reading}}
                self._assert_answer_source_policy(
                    entry["id"],
                    entry["answer_source"],
                    written,
                    prov_by_q,
                    mi_written.get(entry["id"], set()),
                )
            else:
                self.assertEqual(entry["answer_source"], "missing", entry["id"])

    def _assert_answer_source_policy(
        self,
        paper_id: str,
        answer_source: str,
        written: set,
        prov_by_q: dict,
        mi_keys: set,
    ) -> None:
        """Enforce the CET-6 answer-source rules for one paper.

        A single source family is allowed only for an auditable family. A
        ``model_inference`` family is allowed at ANY family count, but it must
        always carry an inline ``verified_by:gemini-helium`` token and a
        per-question provenance entry for every question model inference
        actually wrote. A same-family string such as
        ``guojiya_web:<urlA>+guojiya_web:<urlB>`` counts as ONE family (two
        pages of the same site), not as a cross-checked multi-source
        consensus.
        """
        families = validate_corpus.source_families(answer_source)
        covered = set(prov_by_q)
        if "model_inference" in families:
            # Model inference is accepted only when a second model
            # independently verified it; the verifier must be its own inline
            # ``+``-delimited token (a substring such as
            # ``note:verified_by:gemini-helium`` does not count).
            self.assertIn(
                "verified_by:gemini-helium",
                {p.strip() for p in answer_source.split("+")},
                paper_id,
            )
            # Every question model inference actually wrote must carry a
            # per-question provenance entry naming the helium verifier, no
            # matter how many other source families the paper has.
            self.assertTrue(
                mi_keys,
                f"{paper_id}: answer_source claims model_inference but no "
                f"model_inference record exists",
            )
            for q in sorted(mi_keys, key=int):
                self.assertIn(
                    q,
                    written,
                    f"{paper_id}: model_inference Q{q} is not a written key",
                )
                self.assertIn(
                    q,
                    covered,
                    f"{paper_id}: model_inference Q{q} lacks provenance",
                )
                self.assertEqual(
                    prov_by_q[q].get("verified_by"),
                    "gemini-helium",
                    f"{paper_id}: model_inference Q{q} not helium-verified",
                )
                self.assertIn(
                    "model_inference",
                    prov_by_q[q].get("families") or [],
                    f"{paper_id}: provenance Q{q} is not a model_inference family",
                )
        if len(families) < 2:
            family = families[0] if families else ""
            self.assertIn(
                family,
                ("repo_pdf", "aron0525_repo", "guojiya_web", "model_inference"),
                paper_id,
            )
            if family == "guojiya_web":
                urls = [
                    p.split(":", 1)[1]
                    for p in answer_source.split("+")
                    if p.strip().startswith("guojiya_web:")
                ]
                self.assertTrue(
                    urls and all(u.strip() for u in urls),
                    f"{paper_id}: guojiya_web source missing URL",
                )
            self.assertTrue(
                written <= covered,
                f"{paper_id}: single-source {family} lacks provenance for "
                f"{sorted(written - covered)}",
            )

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

    def test_model_inference_policy_applies_at_any_family_count(self) -> None:
        # Regression: the model_inference check used to live inside the
        # ``len(families) < 2`` branch, so multi-family papers (all six in this
        # batch) were never checked. It must fire at any family count.
        helium_entry = {"verified_by": "gemini-helium", "families": ["model_inference"]}
        # Multi-family source with model_inference and helium verification, and
        # a per-question provenance entry for the model_inference key, passes.
        self._assert_answer_source_policy(
            "multi_ok",
            "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium",
            {"15"},
            {"15": helium_entry},
            {"15"},
        )
        # Non-model_inference keys need no provenance entry; only the keys model
        # inference actually wrote must be covered (this is the cet6_2023_06_2
        # case: extra source families, sparse provenance).
        self._assert_answer_source_policy(
            "multi_partial_provenance",
            "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium",
            {"15", "42"},
            {"15": helium_entry},
            {"15"},
        )
        # ...but a multi-family source missing the verifier token is rejected.
        with self.assertRaises(AssertionError):
            self._assert_answer_source_policy(
                "multi_no_verifier",
                "repo_pdf+model_inference:gemini-4-neon",
                {"15"},
                {"15": helium_entry},
                {"15"},
            )
        # ...and one missing per-question provenance is rejected too.
        with self.assertRaises(AssertionError):
            self._assert_answer_source_policy(
                "multi_no_provenance",
                "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium",
                {"15"},
                {},
                {"15"},
            )
        # ...and a provenance entry that is not helium-verified is rejected.
        with self.assertRaises(AssertionError):
            self._assert_answer_source_policy(
                "multi_wrong_verifier",
                "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium",
                {"15"},
                {"15": {"verified_by": "someone-else", "families": ["model_inference"]}},
                {"15"},
            )
        # ...and claiming model_inference with no backing record is rejected.
        with self.assertRaises(AssertionError):
            self._assert_answer_source_policy(
                "multi_no_record",
                "repo_pdf+model_inference:gemini-4-neon+verified_by:gemini-helium",
                {"15"},
                {"15": helium_entry},
                set(),
            )
        # A substring verifier (note:...) does not satisfy the token check.
        with self.assertRaises(AssertionError):
            self._assert_answer_source_policy(
                "multi_substring_verifier",
                "repo_pdf+model_inference:gemini-4-neon+note:verified_by:gemini-helium",
                {"15"},
                {"15": helium_entry},
                {"15"},
            )


if __name__ == "__main__":
    unittest.main()
