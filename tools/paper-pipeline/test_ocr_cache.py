"""Regression tests for OCR cache identity."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import ocr_answers


class OcrCacheDpiTests(unittest.TestCase):
    def test_cache_key_includes_dpi(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pdf = root / "answer.pdf"
            pdf.write_bytes(b"pdf")
            cache = root / "answer.ocr.txt"
            cache.write_text("=== OCR PAGE 2 ===\ntext\n", encoding="utf-8")
            meta = ocr_answers._cache_meta_path(cache)
            meta.write_text('{"dpi": 180}', encoding="utf-8")

            self.assertTrue(ocr_answers._is_valid_cache(cache, pdf, 2, 180))
            self.assertFalse(ocr_answers._is_valid_cache(cache, pdf, 2, 300))

    def test_missing_metadata_invalidates_old_cache(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pdf = root / "answer.pdf"
            pdf.write_bytes(b"pdf")
            cache = root / "answer.ocr.txt"
            cache.write_text("=== OCR PAGE 1 ===\ntext\n", encoding="utf-8")

            self.assertFalse(ocr_answers._is_valid_cache(cache, pdf, 1, 180))


if __name__ == "__main__":
    unittest.main()
