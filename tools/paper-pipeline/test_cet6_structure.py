"""Regression tests for the CET-6 reading-structure repairs."""

from __future__ import annotations

import re
import sys
from pathlib import Path
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import validate_corpus

REPO_ROOT = PIPELINE_DIR.parents[1]
PAPERS = REPO_ROOT / "papers" / "cet6"


class Cet6StructureTests(unittest.TestCase):
    def _sections(self, pid: str) -> dict[str, str]:
        session = "_".join(pid.split("_")[1:3])
        return validate_corpus.parse_sections(
            (PAPERS / session / f"{pid}.txt").read_text(encoding="utf-8")
        )

    def test_repaired_papers_have_complete_cloze_match_and_careful(self) -> None:
        for pid in ("cet6_2015_06_1", "cet6_2015_06_2", "cet6_2015_06_3",
                    "cet6_2019_12_1", "cet6_2022_09_1"):
            sections = self._sections(pid)
            self.assertEqual(
                len(re.findall(r"(?m)^[A-O]\)", sections["READING:ClozeBank"])),
                15,
                pid,
            )
            self.assertEqual(
                len(re.findall(r"\[(?:2[6-9]|3[0-5])\]", sections["READING:Cloze"])),
                10,
                pid,
            )
            self.assertEqual(
                len(re.findall(r"(?m)^(?:3[6-9]|4[0-5])[\.\)]", sections["READING:Match:Statements"])),
                10,
                pid,
            )
            careful = sum(
                len(validate_corpus.parse_questions_section(sections.get(f"READING:Careful:Passage {i}", "")))
                for i in (1, 2)
            )
            self.assertEqual(careful, 10, pid)

    def test_selected_papers_keep_all_listening_questions_in_range(self) -> None:
        sections = self._sections("cet6_2022_09_1")
        counts = [len(validate_corpus.parse_questions_section(sections[f"LISTENING:Section {s}"]))
                  for s in "ABC"]
        self.assertEqual(counts, [8, 7, 10])


if __name__ == "__main__":
    unittest.main()
