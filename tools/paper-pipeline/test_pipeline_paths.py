"""Tests for repository-relative and environment-overridable pipeline paths."""

from __future__ import annotations

import importlib
import inspect
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import build_corpus
import convert_docs
import ocr_answers
import pipeline_paths


BANNED_USER_TOKENS = (
    "Dark_" + "Modest",
    "C:\\" + "Users",
    "C:/" + "Users",
    ".gemini" + "\\antigravity",
)
BANNED_REPO_TOKEN = "c:\\" + "git-repo"


class PipelinePathsTests(unittest.TestCase):
    def _clean_env(self) -> dict[str, str]:
        env = dict(os.environ)
        for key in (
            "AK_CET4_PAPERS_ROOT",
            "AK_CET4_CACHE_ROOT",
            "AK_CET4_SPARSE_ROOT",
            "AK_CET4_SOFFICE",
            "SOFFICE_BIN",
        ):
            env.pop(key, None)
        return env

    def test_defaults_resolve_relative_to_repo_root(self) -> None:
        expected_root = Path(__file__).resolve().parents[2]
        with mock.patch.dict(os.environ, self._clean_env(), clear=True):
            importlib.reload(pipeline_paths)
            importlib.reload(build_corpus)
            importlib.reload(convert_docs)
            importlib.reload(ocr_answers)

            self.assertEqual(pipeline_paths.REPO_ROOT, expected_root)
            repo_paths = [
                build_corpus.DEFAULT_PAPERS_ROOT,
                build_corpus.DEFAULT_HTML_PATH,
                build_corpus.DEFAULT_OUT_DIR,
                build_corpus.DEFAULT_CACHE_ROOT,
                build_corpus.DEFAULT_SPARSE_ROOT,
                convert_docs.DEFAULT_CACHE_ROOT,
                convert_docs.DEFAULT_SPARSE_ROOT,
                ocr_answers.DEFAULT_CACHE_ROOT,
                ocr_answers.DEFAULT_SPARSE_ROOT,
            ]
            for path in repo_paths:
                self.assertTrue(path.is_relative_to(expected_root), f"{path} not under {expected_root}")
                # Only the path relative to the checkout can reveal a hardcoded
                # user or machine token. The absolute form always contains the
                # checkout root, which itself may live under a user profile.
                rel_lower = str(path.relative_to(expected_root)).lower()
                for token in (*BANNED_USER_TOKENS, BANNED_REPO_TOKEN, ".gemini"):
                    self.assertNotIn(token.lower(), rel_lower)

            soffice_lower = str(convert_docs.DEFAULT_SOFFICE).lower()
            for token in (*BANNED_USER_TOKENS, ".gemini", BANNED_REPO_TOKEN):
                self.assertNotIn(token.lower(), soffice_lower)

        importlib.reload(pipeline_paths)
        importlib.reload(build_corpus)
        importlib.reload(convert_docs)
        importlib.reload(ocr_answers)

    def test_env_overrides_respected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            custom_papers = Path(tmp) / "custom_papers"
            custom_cache = Path(tmp) / "custom_cache"
            custom_sparse = Path(tmp) / "custom_sparse"
            custom_soffice = Path(tmp) / "custom_soffice"
            overrides = {
                "AK_CET4_PAPERS_ROOT": str(custom_papers),
                "AK_CET4_CACHE_ROOT": str(custom_cache),
                "AK_CET4_SPARSE_ROOT": str(custom_sparse),
                "AK_CET4_SOFFICE": str(custom_soffice),
            }
            with mock.patch.dict(os.environ, overrides, clear=False):
                importlib.reload(pipeline_paths)
                self.assertEqual(pipeline_paths.DEFAULT_PAPERS_ROOT, custom_papers)
                self.assertEqual(pipeline_paths.DEFAULT_CACHE_ROOT, custom_cache)
                self.assertEqual(pipeline_paths.DEFAULT_SPARSE_ROOT, custom_sparse)
                self.assertEqual(pipeline_paths.resolve_default_soffice(), custom_soffice)

        importlib.reload(pipeline_paths)

    def test_build_single_paper_uses_cache_root_argument(self) -> None:
        sig = inspect.signature(build_corpus.build_single_paper)
        self.assertIn("cache_root", sig.parameters)
        self.assertEqual(sig.parameters["cache_root"].default, build_corpus.DEFAULT_CACHE_ROOT)

        with tempfile.TemporaryDirectory() as tmp:
            cache_root = Path(tmp)
            ocr_dir = cache_root / "ocr"
            ocr_dir.mkdir(parents=True, exist_ok=True)
            repair_payload = {
                "2021_06_1": {
                    "1": [
                        "Directions: In this section, there is a passage with ten blanks.",
                        "Sample cloze text 26.___.",
                        "A) sample",
                        "Section B",
                        "Part IV Translation",
                        "这是来自自定义缓存目录的翻译内容。",
                    ]
                }
            }
            (ocr_dir / "2021_06_repair.json").write_text(
                json.dumps(repair_payload),
                encoding="utf-8",
            )

            spec = build_corpus.PaperSpec(
                paper_id="2021_06_1",
                session="2021.06",
                set_num=1,
                title="2021.06 Set 1",
                pdf_path=Path(tmp) / "dummy.pdf",
            )
            with (
                mock.patch.object(build_corpus, "extract_pdf_lines", return_value=["Part I Writing", "Prompt"]),
                mock.patch.object(
                    build_corpus,
                    "resolve_answers",
                    return_value=({}, {}, "", "", "none", []),
                ),
            ):
                content = build_corpus.build_single_paper(
                    spec,
                    skip_missing_ocr=True,
                    cache_root=cache_root,
                )

            self.assertIn("Sample cloze text", content.cloze_passage)
            self.assertIn("这是来自自定义缓存目录的翻译内容。", content.translation)

    def test_verify_script_uses_the_documented_flutter_order(self) -> None:
        repo = Path(__file__).resolve().parents[2]
        script = (
            repo
            / ".agents"
            / "skills"
            / "verify-ak-cet4"
            / "scripts"
            / "verify.ps1"
        ).read_text(encoding="utf-8")
        self.assertNotIn("'bin\\flutter'", script)
        self.assertIn(
            "$env:FLUTTER_STORAGE_BASE_URL = "
            "'https://mirrors.cloud.tencent.com/flutter'",
            script,
        )
        self.assertIn(
            "$env:PUB_HOSTED_URL = "
            "'https://mirrors.tuna.tsinghua.edu.cn/dart-pub'",
            script,
        )
        self.assertEqual(script.count("if ($indexedCount -ne 138)"), 2)
        self.assertIn("Cleanup requires proof artifact", script)

        driver = (
            repo
            / ".agents"
            / "skills"
            / "verify-ak-cet4"
            / "scripts"
            / "verify_ak_cet4_test.dart"
        ).read_text(encoding="utf-8")
        self.assertIn("expect(indexedPaperCount, 138);", driver)
        self.assertIn("snapshotContainsPersistedSession': snapshotRow != null", driver)
        self.assertIn("AppDatabase(NativeDatabase(snapshot))", driver)

    def test_pubspec_locks_are_tracked_and_pin_sqlite3(self) -> None:
        repo = Path(__file__).resolve().parents[2]
        gitignore = (repo / ".gitignore").read_text(encoding="utf-8")
        self.assertNotIn("**/pubspec.lock", gitignore.splitlines())
        pubspec = (repo / "apps" / "ak_cet4" / "pubspec.yaml").read_text(
            encoding="utf-8"
        )
        self.assertIn("sqlite3: 3.9.2", pubspec)
        lock = (repo / "apps" / "ak_cet4" / "pubspec.lock").read_text(
            encoding="utf-8"
        )
        self.assertRegex(
            lock,
            r"\n  sqlite3:\n(?:.*\n)*?    version: \"3\.9\.2\"",
        )
        self.assertTrue(
            (repo / "packages" / "cet_core" / "pubspec.lock").is_file()
        )

    def test_partial_build_keeps_entries_outside_its_sessions(self) -> None:
        existing = [{"id": f"2025_06_{n}", "path": f"2025_06/2025_06_{n}.txt"} for n in range(1, 4)]
        rebuilt = [{"id": "2026_06_1", "path": "2026_06/2026_06_1.txt"}]

        merged = build_corpus.merge_index_entries(existing, rebuilt)

        self.assertEqual(
            [entry["id"] for entry in merged],
            ["2025_06_1", "2025_06_2", "2025_06_3", "2026_06_1"],
        )

    def test_discover_paper_specs_missing_papers_root_raises(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            missing_papers = Path(tmp) / "missing_papers"
            with self.assertRaises(FileNotFoundError) as ctx:
                build_corpus.discover_paper_specs(
                    papers_root=missing_papers,
                    sparse_root=Path(tmp) / "sparse",
                    cache_root=Path(tmp) / "cache",
                    bili_parts={},
                )
            self.assertIn("AK_CET4_PAPERS_ROOT", str(ctx.exception))

    def test_no_hardcoded_user_or_machine_paths_in_pipeline_or_verify_skill(self) -> None:
        repo_root = pipeline_paths.REPO_ROOT
        verify_root = repo_root / ".agents" / "skills" / "verify-ak-cet4"
        targets: list[Path] = []

        for path in verify_root.rglob("*"):
            if path.is_file() and "receipts" not in path.parts:
                targets.append(path)

        targets.extend(sorted(PIPELINE_DIR.glob("*.py")))

        forbidden = (*BANNED_USER_TOKENS, BANNED_REPO_TOKEN)
        violations: list[str] = []
        for path in targets:
            text = path.read_text(encoding="utf-8", errors="ignore")
            lower = text.lower()
            for token in forbidden:
                if token.lower() in lower:
                    violations.append(f"{path.relative_to(repo_root)} contains {token!r}")

        self.assertEqual(violations, [], "\n".join(violations))


if __name__ == "__main__":
    unittest.main()
