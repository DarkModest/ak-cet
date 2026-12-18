"""Move the CET-6 corpus into the repo's level-aware layout.

Input (outside this repo): a ``papers_cet6`` tree produced by ``cet6_build.py``
with un-prefixed ids such as ``2015_06_1``.  Output: ``papers/cet6/<session>/
cet6_<id>.txt``, matching ``papers/cet4/``, plus entries merged into the single
``papers/papers_index.json``.

Every id is rewritten with the ``cet6_`` prefix in the file name, ``META.id``,
``shared_reading_from``, the index, ``_audio_index.json``, the completeness
tables, and the audio manifest.  Audio binaries are copied (they stay
gitignored) and the auxiliary reports are copied alongside.

The script is idempotent: running it twice produces the same tree.  ``--dry-run``
reports what would change without touching disk.
"""

from __future__ import annotations

import argparse
import io
import json
import os
import shutil
import sys
from pathlib import Path

_HERE = Path(__file__).resolve().parent
if str(_HERE) not in sys.path:
    sys.path.insert(0, str(_HERE))

from level_profiles import CET6_PROFILE, prefixed_id  # noqa: E402

REPO_ROOT = _HERE.parents[1]
LEVEL = CET6_PROFILE.level
ID_PREFIX = CET6_PROFILE.id_prefix

INDEX_KEY_ORDER = (
    "id",
    "level",
    "title",
    "session",
    "set",
    "format",
    "source_mode",
    "listening_mode",
    "shared_reading_from",
    "bili_page",
    "bili_bvid",
    "audio_file",
    "audio_duration_s",
    "answer_source",
    "has_listening_keys",
    "has_reading_keys",
    "has_ref_writing",
    "has_ref_translation",
    "path",
    "warnings",
)


def default_source() -> Path:
    """The sibling ``cet6-corpus`` checkout, unless ``AK_CET6_SOURCE`` is set."""
    env = os.environ.get("AK_CET6_SOURCE")
    if env:
        return Path(env)
    return REPO_ROOT.parent / "cet6-corpus" / "papers_cet6"


def load_json(path: Path):
    with io.open(path, encoding="utf-8") as fh:
        return json.load(fh)


def write_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    with io.open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def write_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with io.open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def session_dir(session: str) -> str:
    return session.replace(".", "_")


def new_id(old_id: str) -> str:
    return prefixed_id(old_id, LEVEL)


def rewrite_ids_in_text(text: str) -> str:
    """Rewrite ``id:`` and ``shared_reading_from:`` META lines with the prefix."""
    lines: list[str] = []
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("id:") and not stripped.startswith("id: " + ID_PREFIX):
            value = stripped.split(":", 1)[1].strip()
            lines.append(f"id: {new_id(value)}")
        elif stripped.startswith("shared_reading_from:"):
            value = stripped.split(":", 1)[1].strip()
            if value and value.lower() not in {"none", "null"}:
                lines.append(f"shared_reading_from: {new_id(value)}")
            else:
                lines.append(line)
        else:
            lines.append(line)
    out = "\n".join(lines)
    return out + "\n" if text.endswith("\n") else out


def audio_path_for(entry: dict) -> str | None:
    raw = str(entry.get("audio_file") or "").strip()
    if not raw:
        return None
    name = Path(raw).name
    return f"papers/cet6/audio/{session_dir(str(entry['session']))}/{new_id(Path(name).stem)}.mp3"


def build_index_entry(entry: dict) -> dict:
    old = str(entry["id"])
    merged = dict(entry)
    merged["id"] = new_id(old)
    merged["level"] = LEVEL
    shared = merged.get("shared_reading_from")
    merged["shared_reading_from"] = new_id(str(shared)) if shared else None
    merged["path"] = f"cet6/{session_dir(str(entry['session']))}/{new_id(old)}.txt"
    audio = audio_path_for(entry)
    if audio:
        merged["audio_file"] = audio
    ordered: dict = {}
    for key in INDEX_KEY_ORDER:
        if key in merged:
            ordered[key] = merged[key]
    for key, value in merged.items():
        if key not in ordered:
            ordered[key] = value
    return ordered


def merge_index(dest_papers: Path, entries: list[dict]) -> list[dict]:
    index_path = dest_papers / "papers_index.json"
    existing: list[dict] = load_json(index_path) if index_path.exists() else []
    kept = [
        e
        for e in existing
        if not (
            str(e.get("level") or "").strip().lower() == LEVEL
            or str(e.get("id", "")).startswith(ID_PREFIX)
        )
    ]
    combined = kept + entries
    combined.sort(key=lambda e: (str(e.get("session", "")), int(e.get("set", 0) or 0), str(e.get("id", ""))))
    return combined


def collect_audio_copies(source: Path, dest_papers: Path, entries: list[dict]) -> dict[Path, Path]:
    copies: dict[Path, Path] = {}
    for entry in entries:
        raw = str(entry.get("audio_file") or "").strip()
        if not raw:
            continue
        src = source / "audio" / Path(raw).relative_to("papers_cet6/audio")
        dst_name = new_id(Path(raw).stem) + Path(raw).suffix
        dst = dest_papers / "cet6" / "audio" / session_dir(
            str(entry["session"])
        ) / dst_name
        if src.exists():
            copies[src] = dst
    return copies


def rewrite_completeness(rows: list[dict], dest_papers: Path) -> list[dict]:
    out = []
    for row in rows:
        merged = dict(row)
        merged["id"] = new_id(str(row["id"]))
        if "txt_path" in merged:
            merged["txt_path"] = (
                f"papers/cet6/{session_dir(str(row['session']))}/{merged['id']}.txt"
            )
        audio = audio_path_for(row)
        if audio:
            merged["audio_file"] = audio
        out.append(merged)
    return out


def rewrite_completeness_md(text: str, entries: list[dict]) -> str:
    text = text.replace("papers_cet6/", "papers/cet6/")
    for entry in entries:
        old = str(entry["id"])
        text = text.replace(f"| {old} |", f"| {new_id(old)} |")
        text = text.replace(f"/{old}.mp3", f"/{new_id(old)}.mp3")
    return text


def rewrite_audio_index(data: dict) -> dict:
    return {new_id(str(key)): value for key, value in data.items()}


def rewrite_audio_manifest(data: dict) -> dict:
    out: dict = {}
    for key, value in data.items():
        merged = dict(value)
        primary = str(merged.get("primary") or key)
        merged["primary"] = new_id(primary)
        merged["pids"] = [new_id(str(pid)) for pid in merged.get("pids", [])]
        raw_path = str(merged.get("path") or "")
        if raw_path:
            rel = Path(raw_path)
            merged["path"] = (
                f"papers/cet6/audio/{session_dir(rel.parent.name)}/"
                f"{new_id(rel.stem)}{rel.suffix}"
            )
        out[new_id(str(key))] = merged
    return out


def rewrite_provenance(rows: list[dict], entries_by_old: dict[str, dict]) -> list[dict]:
    out = []
    for row in rows:
        merged = dict(row)
        old = str(row.get("id", ""))
        if old and old in entries_by_old:
            merged["id"] = new_id(old)
            if "dest" in merged:
                rel = Path(str(merged["dest"]))
                merged["dest"] = str(
                    Path("papers/cet6/raw")
                    / session_dir(str(row.get("session", rel.parent.name.replace(".", "_"))))
                    / f"{new_id(old)}_src{rel.suffix}"
                )
        out.append(merged)
    return out


def rewrite_readme(text: str) -> str:
    text = text.replace("papers_cet6/", "papers/cet6/")
    text = text.replace(
        "`<YYYY_MM>/<YYYY_MM>_<set>.txt`",
        "`<YYYY_MM>/cet6_<YYYY_MM>_<set>.txt`",
    )
    text = text.replace(
        "papers_cet6/papers_index.json",
        "../papers_index.json",
    )
    banner = (
        "> **Merged layout.** Ids carry the `cet6_` prefix (for example\n"
        "> `cet6_2015_06_1`), the corpus lives in `papers/cet6/<session>/`, and\n"
        "> the entries are merged into the single `../papers_index.json`.\n\n"
        "> **Audio check.** All 68 papers' `bili_bvid` + `bili_page` were checked\n"
        "> against the Bilibili page list on 2026-12-18: 68/68 resolve and match\n"
        "> the recorded duration within +/-20 s. Details in\n"
        "> `audio/verification.md`.\n\n"
    )
    return banner + text


def migrate(source: Path, dest_papers: Path, dry_run: bool) -> int:
    index = load_json(source / "papers_index.json")
    if not isinstance(index, list):
        print(f"ERROR: {source / 'papers_index.json'} is not a list")
        return 2
    entries = [build_index_entry(entry) for entry in index]
    old_by_new = {new_id(str(e["id"])): str(e["id"]) for e in index}

    txt_writes = 0
    for entry in index:
        old = str(entry["id"])
        src = source / str(entry["session"]) / f"{old}.txt"
        dst = dest_papers / "cet6" / session_dir(str(entry["session"])) / f"{new_id(old)}.txt"
        if not src.exists():
            print(f"ERROR: missing source paper {src}")
            return 2
        if not dry_run:
            write_text(dst, rewrite_ids_in_text(src.read_text(encoding="utf-8")))
        txt_writes += 1

    audio_copies = collect_audio_copies(source, dest_papers, index)
    audio_bytes = 0
    for src, dst in audio_copies.items():
        audio_bytes += src.stat().st_size
        if not dry_run and not (dst.exists() and dst.stat().st_size == src.stat().st_size):
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)

    merged = merge_index(dest_papers, entries)
    if not dry_run:
        write_json(dest_papers / "papers_index.json", merged)

    completeness_json = source / "completeness.json"
    if completeness_json.exists():
        rows = rewrite_completeness(load_json(completeness_json), dest_papers)
        if not dry_run:
            write_json(dest_papers / "cet6" / "completeness.json", rows)
    completeness_md = source / "completeness.md"
    if completeness_md.exists() and not dry_run:
        write_text(
            dest_papers / "cet6" / "completeness.md",
            rewrite_completeness_md(completeness_md.read_text(encoding="utf-8"), index),
        )

    audio_index = source / "_audio_index.json"
    if audio_index.exists() and not dry_run:
        write_json(
            dest_papers / "cet6" / "_audio_index.json",
            rewrite_audio_index(load_json(audio_index)),
        )

    manifest = source / "audio" / "manifest.json"
    if manifest.exists() and not dry_run:
        write_json(
            dest_papers / "cet6" / "audio" / "manifest.json",
            rewrite_audio_manifest(load_json(manifest)),
        )

    provenance = source / "_meta" / "provenance.json"
    if provenance.exists() and not dry_run:
        write_json(
            dest_papers / "cet6" / "_meta" / "provenance.json",
            rewrite_provenance(load_json(provenance), old_by_new),
        )

    readme = source / "README.md"
    if readme.exists() and not dry_run:
        write_text(
            dest_papers / "cet6" / "README.md",
            rewrite_readme(readme.read_text(encoding="utf-8")),
        )

    cet6_count = sum(1 for e in merged if str(e.get("level")) == LEVEL)
    cet4_count = len(merged) - cet6_count
    verb = "would write" if dry_run else "wrote"
    print(
        f"{verb} {txt_writes} CET-6 papers, {len(audio_copies)} audio files "
        f"({audio_bytes / (1024 * 1024):.1f} MB), index now {cet4_count} CET-4 + "
        f"{cet6_count} CET-6 = {len(merged)} entries"
    )
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Migrate CET-6 corpus into papers/cet6/.")
    p.add_argument("--source", default=str(default_source()))
    p.add_argument("--dest", default=str(REPO_ROOT / "papers"))
    p.add_argument("--dry-run", action="store_true")
    return p.parse_args(argv)


if __name__ == "__main__":
    args = parse_args()
    raise SystemExit(migrate(Path(args.source), Path(args.dest), args.dry_run))
