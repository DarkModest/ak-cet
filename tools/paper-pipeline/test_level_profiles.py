"""The Python level profiles and the Dart ExamProfile must agree.

Either side may be edited, so this test reads the Dart source and compares the
numbers that exist in both places; a silent drift on one side fails here.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from level_profiles import CET4_PROFILE, CET6_PROFILE  # noqa: E402

REPO_ROOT = PIPELINE_DIR.parents[1]
DART_PROFILE = REPO_ROOT / "packages" / "cet4_core" / "lib" / "src" / "model" / "exam_profile.dart"


def _dart_block(name: str) -> str:
    text = DART_PROFILE.read_text(encoding="utf-8")
    start = text.index(f"static const ExamProfile {name} = ExamProfile(")
    end = text.index("\n  );", start)
    return text[start:end]


def _int_after(block: str, field: str) -> int:
    match = re.search(rf"{field}: (\d+)", block)
    assert match is not None, f"missing {field} in Dart profile"
    return int(match.group(1))


def _millis_after(block: str, field: str) -> int:
    match = re.search(rf"{field}: Millis\((\d+)\)", block)
    assert match is not None, f"missing {field} in Dart profile"
    return int(match.group(1))


def _section_ranges(block: str) -> tuple[tuple[int, int], ...]:
    firsts = [int(v) for v in re.findall(r"firstQuestion: (\d+)", block)]
    lasts = [int(v) for v in re.findall(r"lastQuestion: (\d+)", block)]
    return tuple(zip(firsts, lasts))


class LevelProfileAlignmentTests(unittest.TestCase):
    def test_python_matches_dart_values(self) -> None:
        for name, profile in (("cet4", CET4_PROFILE), ("cet6", CET6_PROFILE)):
            block = _dart_block(name)
            self.assertEqual(
                profile.listening_minutes,
                _millis_after(block, "listeningLimit") // 60_000,
                f"{name} listening minutes drift",
            )
            self.assertEqual(
                profile.writing_words,
                (
                    _int_after(block, "writingWordsMin"),
                    _int_after(block, "writingWordsMax"),
                ),
                f"{name} writing word range drift",
            )
            self.assertEqual(
                profile.translation_chars,
                (
                    _int_after(block, "translationCharsMin"),
                    _int_after(block, "translationCharsMax"),
                ),
                f"{name} translation character range drift",
            )
            self.assertEqual(
                tuple((lo, hi) for _name, lo, hi in profile.listening_sections),
                _section_ranges(block),
                f"{name} listening section ranges drift",
            )

    def test_cet6_has_its_own_prefix(self) -> None:
        self.assertEqual(CET4_PROFILE.id_prefix, "")
        self.assertEqual(CET6_PROFILE.id_prefix, "cet6_")


if __name__ == "__main__":
    unittest.main()
