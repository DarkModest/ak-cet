"""Tests for the checked-in Bilibili part map used by build_corpus."""

from __future__ import annotations

import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_corpus
from pipeline_paths import DEFAULT_BILI_PARTS_PATH, DEFAULT_HTML_PATH


class BiliPartsTest(unittest.TestCase):
    def test_checked_in_map_loads(self) -> None:
        mapping = build_corpus.load_bili_parts(DEFAULT_BILI_PARTS_PATH)
        self.assertEqual(len(mapping), 49)
        self.assertEqual(mapping[("2015.06", 1)], "50")

    def test_checked_in_map_matches_legacy_html_when_present(self) -> None:
        if not DEFAULT_HTML_PATH.exists():
            self.skipTest("legacy ak-cet4.html not present")
        from_html = build_corpus.extract_bili_parts_from_html(DEFAULT_HTML_PATH)
        self.assertEqual(build_corpus.load_bili_parts(DEFAULT_BILI_PARTS_PATH), from_html)

    def test_missing_file_returns_empty(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(build_corpus.load_bili_parts(Path(tmp) / "nope.json"), {})

    def test_malformed_json_returns_empty(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bad = Path(tmp) / "bad.json"
            bad.write_text("{not json", encoding="utf-8")
            self.assertEqual(build_corpus.load_bili_parts(bad), {})

    def test_ignores_note_and_non_string_values(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "parts.json"
            path.write_text(
                json.dumps({"//": "note", "2016.06:1": "12", "bad": 3}),
                encoding="utf-8",
            )
            self.assertEqual(build_corpus.load_bili_parts(path), {("2016.06", 1): "12"})


if __name__ == "__main__":
    unittest.main()
