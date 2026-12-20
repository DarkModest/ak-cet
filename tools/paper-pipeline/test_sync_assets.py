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

    def test_ignores_raw_and_work_dirs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("=== META ===\nid: 2026_06_1\n", encoding="utf-8")
            for ignored in (
                src / "cet6" / "raw" / "2026_06" / "scratch.txt",
                src / "cet6" / "_work" / "draft.txt",
                src / "raw" / "tmp.txt",
                src / "_work" / "tmp.txt",
            ):
                ignored.parent.mkdir(parents=True, exist_ok=True)
                ignored.write_text("scratch", encoding="utf-8")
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
                self.assertEqual(sync_assets.main(["--check"]), 0)
                self.assertFalse((dst / "cet6" / "raw").exists())
                self.assertFalse((dst / "cet6" / "_work").exists())
                self.assertFalse((dst / "raw").exists())
                self.assertFalse((dst / "_work").exists())

    def test_pubspec_parser_ignores_comments_and_other_sections(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("=== META ===\nid: 2026_06_1\n", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            pubspec.write_text(
                "other:\n"
                "  assets:\n"
                "    - assets/papers/cet4/2026_06/\n"
                "flutter:\n"
                "  assets:\n"
                "    # - assets/papers/cet4/2026_06/\n",
                encoding="utf-8",
            )
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
            ):
                self.assertEqual(sync_assets.main(["--check"]), 1)

    def test_swap_restores_backup_if_staging_rename_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("new content", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            dst.mkdir(parents=True)
            sentinel = dst / "sentinel.txt"
            sentinel.write_text("original", encoding="utf-8")
            pubspec.write_text(
                "flutter:\n  assets:\n    - assets/papers/cet4/2026_06/ # inline note\n",
                encoding="utf-8",
            )
            real_rename = Path.rename

            def failing_rename(self_path: Path, target: Path) -> Path:
                if self_path.name == f".{dst.name}_staging":
                    raise OSError("simulated rename failure")
                return real_rename(self_path, target)

            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
                mock.patch.object(Path, "rename", failing_rename),
            ):
                with self.assertRaises(OSError):
                    sync_assets.main([])
            self.assertEqual(sentinel.read_text(encoding="utf-8"), "original")
            self.assertFalse((dst.parent / f".{dst.name}_backup").exists())
            self.assertFalse((dst.parent / f".{dst.name}_staging").exists())

    def test_parse_flutter_assets_accepts_unindented_sequence_items(self) -> None:
        pubspec_text = (
            "flutter:\n"
            "  assets:\n"
            "  - assets/papers/cet4/2026_06/\n"
            "  - assets/papers/cet6/2026_06/ # inline\n"
            "  fonts:\n"
            "  - family: NotAnAsset\n"
        )
        self.assertEqual(
            sync_assets.parse_flutter_assets(pubspec_text),
            {"assets/papers/cet4/2026_06/", "assets/papers/cet6/2026_06/"},
        )

    def test_strip_yaml_comment_handles_escaped_double_quotes(self) -> None:
        self.assertEqual(
            sync_assets._strip_yaml_comment('"assets/a\\" # still quoted" # trailing'),
            '"assets/a\\" # still quoted"',
        )
        self.assertEqual(
            sync_assets._strip_yaml_comment('"assets/plain" # comment'),
            '"assets/plain"',
        )

    def test_backup_rmtree_permission_error_warns_without_failing(self) -> None:
        import io
        from contextlib import redirect_stderr

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("new content", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            dst.mkdir(parents=True)
            (dst / "old.txt").write_text("old", encoding="utf-8")
            pubspec.write_text(
                "flutter:\n  assets:\n    - assets/papers/cet4/2026_06/\n",
                encoding="utf-8",
            )
            real_rmtree = sync_assets.shutil.rmtree

            def locked_backup_rmtree(path: Path, *args, **kwargs):
                if Path(path).name == f".{dst.name}_backup":
                    raise PermissionError("locked by antivirus")
                return real_rmtree(path, *args, **kwargs)

            err_buf = io.StringIO()
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
                mock.patch.object(sync_assets.shutil, "rmtree", side_effect=locked_backup_rmtree),
                redirect_stderr(err_buf),
            ):
                self.assertEqual(sync_assets.main([]), 0)
            self.assertEqual(
                (dst / "cet4" / "2026_06" / "2026_06_1.txt").read_text(encoding="utf-8"),
                "new content",
            )
            self.assertIn("WARNING:", err_buf.getvalue())

    def test_rollback_failure_does_not_mask_primary_rename_error(self) -> None:
        import io
        from contextlib import redirect_stderr

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src, dst, pubspec = self._roots(root)
            paper = src / "cet4" / "2026_06" / "2026_06_1.txt"
            paper.parent.mkdir(parents=True)
            paper.write_text("new content", encoding="utf-8")
            (src / "papers_index.json").write_text("[]", encoding="utf-8")
            dst.mkdir(parents=True)
            (dst / "sentinel.txt").write_text("original", encoding="utf-8")
            pubspec.write_text(
                "flutter:\n  assets:\n    - assets/papers/cet4/2026_06/\n",
                encoding="utf-8",
            )
            real_rename = Path.rename

            def failing_rename(self_path: Path, target: Path) -> Path:
                if self_path.name == f".{dst.name}_staging":
                    raise RuntimeError("primary staging failure")
                if self_path.name == f".{dst.name}_backup":
                    raise PermissionError("rollback failed")
                return real_rename(self_path, target)

            err_buf = io.StringIO()
            with (
                mock.patch.object(sync_assets, "SRC_DIR", src),
                mock.patch.object(sync_assets, "DST_DIR", dst),
                mock.patch.object(sync_assets, "PUBSPEC_PATH", pubspec),
                mock.patch.object(Path, "rename", failing_rename),
                redirect_stderr(err_buf),
            ):
                with self.assertRaisesRegex(RuntimeError, "primary staging failure"):
                    sync_assets.main([])
            self.assertIn("WARNING: failed to restore backup", err_buf.getvalue())


if __name__ == "__main__":
    unittest.main()
