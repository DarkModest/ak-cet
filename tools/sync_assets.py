"""Sync canonical papers into apps/ak_cet4/assets/papers/.

The source tree is grouped by exam level and session:
``papers/<level>/<session>/<paper>.txt``. Every session directory needs its
own Flutter asset entry, so the check walks both levels instead of assuming
that every directory directly under ``papers/`` is a session.
"""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import re
import shutil
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = REPO_ROOT / "papers"
DST_DIR = REPO_ROOT / "apps" / "ak_cet4" / "assets" / "papers"
PUBSPEC_PATH = REPO_ROOT / "apps" / "ak_cet4" / "pubspec.yaml"
IGNORED_DIRS = frozenset({"raw", "_work"})


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _is_ignored(path: Path) -> bool:
    return any(part in IGNORED_DIRS for part in path.relative_to(SRC_DIR).parts[:-1])


def collect_sources() -> list[Path]:
    files = [SRC_DIR / "papers_index.json"]
    files.extend(p for p in sorted(SRC_DIR.rglob("*.txt")) if not _is_ignored(p))
    return [p for p in files if p.is_file()]


def _level_session_dirs() -> list[Path]:
    """Session directories under ``papers/<level>/``."""
    sessions: list[Path] = []
    for level_dir in sorted(SRC_DIR.iterdir()):
        if not level_dir.is_dir() or level_dir.name in IGNORED_DIRS:
            continue
        for session_dir in sorted(level_dir.iterdir()):
            if session_dir.name in IGNORED_DIRS:
                continue
            # Only session directories hold papers; skip audio/, _meta/, raw/, _work/, etc.
            if session_dir.is_dir() and any(session_dir.glob("*.txt")):
                sessions.append(session_dir)
    return sessions


def _strip_yaml_comment(value: str) -> str:
    """Strip an unquoted trailing YAML comment from a scalar value."""
    in_quote: str | None = None
    escaped = False
    for i, ch in enumerate(value):
        if in_quote == '"':
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_quote = None
        elif in_quote == "'":
            if ch == "'":
                in_quote = None
        elif ch in ("'", '"'):
            in_quote = ch
        elif ch == "#" and (i == 0 or value[i - 1].isspace()):
            return value[:i].strip()
    return value.strip()


def parse_flutter_assets(pubspec_text: str) -> set[str]:
    """Extract declared entries from ``flutter.assets`` in a pubspec.yaml."""
    assets: set[str] = set()
    in_flutter = False
    flutter_key_indent: int | None = None
    in_assets = False
    assets_item_indent: int | None = None

    for raw in pubspec_text.splitlines():
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(raw) - len(raw.lstrip(" "))

        if indent == 0:
            in_flutter = bool(re.match(r"^flutter\s*:", stripped))
            flutter_key_indent = None
            in_assets = False
            assets_item_indent = None
            continue

        if not in_flutter:
            continue

        if flutter_key_indent is None:
            flutter_key_indent = indent

        if indent == flutter_key_indent:
            if (
                in_assets
                and re.match(r"^-\s+(.+)$", stripped)
                and (assets_item_indent is None or indent == assets_item_indent)
            ):
                assets_item_indent = indent
            else:
                in_assets = bool(re.match(r"^assets\s*:", stripped))
                assets_item_indent = None
                continue

        if not in_assets:
            continue

        if indent < flutter_key_indent:
            in_assets = False
            assets_item_indent = None
            continue

        if assets_item_indent is None:
            assets_item_indent = indent

        if indent >= assets_item_indent:
            m = re.match(r"^-\s+(.+)$", stripped)
            if m:
                item = _strip_yaml_comment(m.group(1))
                if len(item) >= 2 and item[0] == item[-1] and item[0] in ("'", '"'):
                    item = item[1:-1]
                if item:
                    assets.add(item)

    return assets


def _missing_asset_dirs() -> list[str]:
    """Level/session directories whose Flutter asset entry is absent."""
    declared = parse_flutter_assets(PUBSPEC_PATH.read_text(encoding="utf-8"))
    missing: list[str] = []
    for session_dir in _level_session_dirs():
        entry = f"assets/papers/{session_dir.parent.name}/{session_dir.name}/"
        if entry not in declared:
            missing.append(entry)
    return missing


def _source_error() -> str | None:
    if not (SRC_DIR / "papers_index.json").is_file():
        return f"missing source index: {SRC_DIR / 'papers_index.json'}"
    if not any(p for p in SRC_DIR.rglob("*.txt") if not _is_ignored(p)):
        return f"no paper text files under {SRC_DIR}"
    return None


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args(argv)
    source_error = _source_error()
    if source_error is not None:
        print(f"SOURCE ERROR: {source_error}")
        return 1
    sources = collect_sources()
    expected = {p.relative_to(SRC_DIR): p for p in sources}
    missing_assets = _missing_asset_dirs()
    if missing_assets:
        print(f"PUBSPEC MISSING ASSETS: {', '.join(missing_assets)}")
        return 1
    if args.check:
        stale = [str(r) for r, s in expected.items() if not (DST_DIR / r).is_file() or sha256(DST_DIR / r) != sha256(s)]
        extra = [str(p.relative_to(DST_DIR)) for p in DST_DIR.rglob("*") if p.is_file() and p.relative_to(DST_DIR) not in expected]
        if stale or extra:
            print(f"OUT OF SYNC: stale={len(stale)}, extra={len(extra)}")
            return 1
        print(f"SYNC OK: {len(expected)} files")
        return 0
    staging = DST_DIR.parent / f".{DST_DIR.name}_staging"
    backup = DST_DIR.parent / f".{DST_DIR.name}_backup"
    if staging.exists():
        shutil.rmtree(staging)
    if backup.exists():
        shutil.rmtree(backup)
    try:
        for rel, src in expected.items():
            dst = staging / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
        moved_old = False
        if DST_DIR.exists():
            DST_DIR.rename(backup)
            moved_old = True
        try:
            staging.rename(DST_DIR)
        except Exception:
            if moved_old and backup.exists() and not DST_DIR.exists():
                try:
                    backup.rename(DST_DIR)
                except OSError as rollback_exc:
                    print(
                        f"WARNING: failed to restore backup {backup}: {rollback_exc}",
                        file=sys.stderr,
                    )
            raise
        if backup.exists():
            try:
                shutil.rmtree(backup)
            except PermissionError as exc:
                print(
                    f"WARNING: sync succeeded, but failed to remove backup {backup}: {exc}",
                    file=sys.stderr,
                )
    finally:
        if staging.exists():
            shutil.rmtree(staging)
    print(f"Synced {len(expected)} files to {DST_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
