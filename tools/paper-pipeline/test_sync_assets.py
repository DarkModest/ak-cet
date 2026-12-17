"""Regression tests for canonical paper asset syncing."""

from __future__ import annotations

import sys
from pathlib import Path
import tempfile
import unittest
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT / "tools") not in sys.path:
    sys.path.insert(0, str(REPO_ROOT / "tools"))

import sync_assets


class SyncAssetsTests(unittest.TestCase):
    def _roots(self, root: Path) -> tuple[Path, Path, Path]:
        return (
            root / "papers",
            root / "assets" / "papers",
            root / "pubspec.yaml",
        )

    def test_empty_source_fails_and_keeps_destination_sentinel(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            src.mkdir()
            dst.mkdir(parents=True)
            sentinel = dst / "sentinel.txt"
            sentinel.write_text("keep", encoding="utf-8")
            pubspec.write_text("", encoding="utf-8")
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main([]), 1)
            self.assertEqual(sentinel.read_text(encoding="utf-8"), "keep")

    def test_index_without_text_files_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            src.mkdir()
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            pubspec.write_text("", encoding="utf-8")
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main(["--check"]), 1)

    def test_syncs_nested_session_dirs_and_requires_pubspec_entry(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("=== META ===\nid: 2026_06_1\n", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            pubspec.write_text(
                "flutter:\n  assets:\n    - assets/papers/cet4/2026_06/\n",
                encoding="utf-8",
            )
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main([]), 0)
                self.assertTrue((dst / "cet4" / "2026_06" / "2026_06_1.txt").is_file())
                self.assertEqual(sync_assets.main(["--check"]), 0)

    def test_missing_pubspec_asset_entry_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("=== META ===\nid: 2026_06_1\n", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            pubspec.write_text("flutter:\n", encoding="utf-8")
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main(["--check"]), 1)

    def test_check_rejects_extra_destination_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("=== META ===\nid: 2026_06_1\n", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            pubspec.write_text(
                "flutter:\n  assets:\n    - assets/papers/cet4/2026_06/\n",
                encoding="utf-8",
            )
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main([]), 0)
                (dst / "extra.txt").write_text("extra", encoding="utf-8")
                self.assertEqual(sync_assets.main(["--check"]), 1)


if __name__ == "__main__":
    unittest.main()
