#!/usr/bin/env python3
"""Fetch CET-6 exam sources from the upstream 0609x/CET46-Resources repo.

Downloads the Word/PDF exam files (and optionally the answer-analysis PDFs)
for the target sessions into ``papers/cet6/raw/<session>/<id>_src.<ext>`` so
``cet6_build.py`` can convert them.  Sources are never committed; only the
converted ``.txt`` corpus is.

The upstream tree is enumerated from ``cet6_tree_snapshot.json`` (paths are
relative to the ``六级真题`` subtree: ``<session>/<category>/<file>``).

Usage::

    python tools/paper-pipeline/cet6_fetch.py            # exam files only
    python tools/paper-pipeline/cet6_fetch.py --answers  # + 答案解析 PDFs
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SNAPSHOT = Path(__file__).resolve().parent / "cet6_tree_snapshot.json"
BASE = "https://raw.githubusercontent.com/0609x/CET46-Resources/main/"
SUBTREE = "六级真题/"

TARGET_SESSIONS = [
    "2015.06", "2015.12", "2016.06", "2016.12", "2017.06", "2017.12",
    "2018.06", "2018.12", "2019.06", "2019.12", "2020.07", "2020.09",
    "2020.12", "2021.06", "2022.06", "2022.09", "2022.12", "2023.06",
    "2023.12", "2024.06", "2024.12", "2025.06", "2025.12", "2026.06",
]

_CN = {"一": 1, "二": 2, "三": 3, "1": 1, "2": 2, "3": 3}


def _set_num(name: str) -> int:
    stem = Path(name).stem
    m = re.search(r"第\s*([一二三1-3])\s*套", stem) or re.search(r"cet6_20\d{2}_\d{2}_(\d)", stem)
    if m:
        return _CN.get(m.group(1), 1)
    m = re.search(r"(\d)\s*$", stem)
    return int(m.group(1)) if m else 1


def _plan(answer: bool) -> list[tuple[str, str]]:
    tree = json.loads(SNAPSHOT.read_text(encoding="utf-8"))
    blobs = [t for t in tree["tree"] if t["type"] == "blob"]
    by_sess: dict[str, dict[str, list[tuple[str, int]]]] = {}
    for b in blobs:
        parts = b["path"].split("/")
        if len(parts) == 3 and parts[0] in TARGET_SESSIONS:
            by_sess.setdefault(parts[0], {}).setdefault(parts[1], []).append((parts[2], b["size"]))

    plan: list[tuple[str, str]] = []
    for sess in TARGET_SESSIONS:
        cats = by_sess.get(sess, {})
        word = cats.get("真题Word", [])
        pdf = cats.get("真题PDF", [])
        chosen = word if word else pdf
        seen: set[int] = set()
        for name, _size in sorted(chosen):
            st = _set_num(name)
            if st in seen:
                continue
            seen.add(st)
            ext = Path(name).suffix.lower() or ".pdf"
            pid = f"{sess.replace('.', '_')}_{st}"
            url = BASE + urllib.parse.quote(SUBTREE + f"{sess}/{ '真题Word' if word else '真题PDF'}/{name}")
            dest = f"papers/cet6/raw/{sess}/{pid}_src{ext}"
            plan.append((url, dest))
        if answer:
            for name, size in sorted(cats.get("答案解析", [])):
                if not name.lower().endswith(".pdf") or size > 12 * 1024 * 1024:
                    continue
                st = _set_num(name)
                url = BASE + urllib.parse.quote(SUBTREE + f"{sess}/答案解析/{name}")
                dest = f"papers/cet6/raw/{sess}/answer/{st}_{Path(name).stem[:50]}.pdf"
                plan.append((url, dest))
    return plan


def _download(url: str, dest: str, retries: int = 4) -> bool:
    p = REPO / dest
    p.parent.mkdir(parents=True, exist_ok=True)
    if p.exists() and p.stat().st_size > 0:
        return True
    tmp = p.with_suffix(p.suffix + ".part")
    for attempt in range(retries):
        try:
            tmp.unlink(missing_ok=True)
            with urllib.request.urlopen(url, timeout=120) as resp, tmp.open("wb") as fh:
                while chunk := resp.read(1 << 20):
                    fh.write(chunk)
            if tmp.stat().st_size > 0:
                os.replace(tmp, p)
                return True
            tmp.unlink(missing_ok=True)
        except Exception:
            tmp.unlink(missing_ok=True)
            time.sleep(2 + attempt * 2)
    return False


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--answers", action="store_true", help="also fetch 答案解析 PDFs")
    ap.add_argument("--jobs", type=int, default=8)
    args = ap.parse_args(argv)

    plan = _plan(args.answers)
    print(f"{len(plan)} files planned", flush=True)
    ok = 0
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        futs = {pool.submit(_download, url, dest): (url, dest) for url, dest in plan}
        for fut in futs:
            url, dest = futs[fut]
            if fut.result():
                ok += 1
            else:
                print(f"FAILED {url}", flush=True)
    print(f"{ok}/{len(plan)} downloaded into papers/cet6/raw", flush=True)
    return 0 if ok == len(plan) else 1


if __name__ == "__main__":
    raise SystemExit(main())