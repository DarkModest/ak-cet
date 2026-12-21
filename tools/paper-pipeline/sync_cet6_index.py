#!/usr/bin/env python3
"""sync_cet6_index.py — refresh CET-6 entries in papers/papers_index.json.

Rebuilds the CET-6 portion of the merged index from the canonical
``papers/cet6/<session>/<id>.txt`` files (via ``cet6_report.build_report`` /
``build_index_entry``) while leaving CET-4 entries, their order, and every
non-derived CET-6 field untouched in position.

Only fields derived from the .txt are refreshed:
  answer_source, has_listening_keys, has_reading_keys, has_ref_writing,
  has_ref_translation, warnings, path, source_mode, listening_mode,
  bili_*, audio_*.

Run after editing any CET-6 KEYS so the index flags and answer_source match
the files the tests check. Deterministic and idempotent.

Usage:
  python tools/paper-pipeline/sync_cet6_index.py [--check]
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import cet6_report as C  # noqa: E402


def load_audio(cet6_dir: Path):
    audio_index = {}
    ap = cet6_dir / "_audio_index.json"
    if ap.exists():
        audio_index = json.loads(ap.read_text(encoding="utf-8"))
    audio_files = {}
    mp = cet6_dir / "audio" / "manifest.json"
    if mp.exists():
        for primary, ent in json.loads(mp.read_text(encoding="utf-8")).items():
            info = {"path": ent.get("path", ""), "duration_s": ent.get("duration_s", 0.0),
                    "size": ent.get("size", 0), "status": ent.get("status", "")}
            for pid in ent.get("pids", [primary]):
                audio_files[pid] = info
    return audio_index, audio_files


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Refresh CET-6 entries in papers_index.json")
    ap.add_argument("--cet6-dir", default=str(C.CET6))
    ap.add_argument("--index", default=str(C.MERGED_INDEX))
    ap.add_argument("--check", action="store_true", help="report drift, do not write")
    args = ap.parse_args(argv)

    cet6_dir = Path(args.cet6_dir)
    index_path = Path(args.index)
    index = json.loads(index_path.read_text(encoding="utf-8"))
    if not isinstance(index, list):
        raise SystemExit("papers_index.json must contain a list")

    audio_index, audio_files = load_audio(cet6_dir)

    fresh: dict[str, dict] = {}
    for txt in sorted(cet6_dir.glob("*/*.txt")):
        if txt.parent.name.startswith("_") or txt.parent.name in C.IGNORED_DIRS:
            continue
        r = C.build_report(txt, audio_index, audio_files, cet6_root=cet6_dir)
        meta, _ = C.parse_paper(txt)
        fresh[r.id] = C.build_index_entry(r, meta)

    out = []
    replaced = 0
    for e in index:
        if isinstance(e, dict) and e.get("level") == "cet6":
            pid = str(e.get("id", "")).strip()
            if pid in fresh:
                merged = dict(e)
                for k, v in fresh[pid].items():
                    merged[k] = v
                out.append(merged)
                replaced += 1
                continue
        out.append(e)

    indexed_ids = {str(e.get("id")) for e in index if isinstance(e, dict)}
    added = 0
    for pid in sorted(fresh):
        if pid not in indexed_ids:
            out.append(fresh[pid])
            added += 1

    print(f"cet6 entries refreshed={replaced} added={added} total_index={len(out)}")
    if args.check:
        return 0

    C._atomic_write_text(
        index_path,
        json.dumps(out, ensure_ascii=False, indent=2) + "\n",
    )
    print(f"wrote {index_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
