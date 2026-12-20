"""Download the CET-6 listening audio for each unique (BVID, page) segment.

Bilibili's ``playurl`` returns a DASH audio list whose primary ``baseUrl`` sits
on a local edge host (``cn-jsnj-fx-*``) that may be unreachable; the
``backupUrl`` entries (``upos-sz-*``) are reachable.  This module fetches the
view/playurl metadata, picks the highest-bandwidth audio stream, downloads it
from the first reachable CDN (preferring the backup hosts) with curl, remuxes it
to mp3 with ffmpeg, verifies the duration against ``_audio_index.json`` and
records a manifest.

Audio binaries are large and are gitignored; only the manifest is committed.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.request import Request, urlopen

UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0 Safari/537.36")
REFERER = "https://www.bilibili.com/"
REPO = Path(__file__).resolve().parents[2]


def session_from_id(paper_id: str) -> str:
    """Derive ``YYYY_MM`` session folder from a prefixed or bare paper id."""
    stem = paper_id
    for prefix in ("cet6_", "cet4_"):
        if stem.startswith(prefix):
            stem = stem[len(prefix):]
            break
    base = stem.rsplit("_", 1)[0]
    if len(base) >= 7 and base[4] == "_":
        return f"{base[:4]}_{base[5:7]}"
    raise ValueError(f"cannot derive session from paper id: {paper_id!r}")


def _manifest_path_str(dest: Path) -> str:
    try:
        return dest.resolve().relative_to(REPO.resolve()).as_posix()
    except ValueError:
        return dest.as_posix()


def _atomic_write_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def _api(url: str) -> dict:
    for attempt in range(4):
        try:
            req = Request(url, headers={"User-Agent": UA, "Referer": REFERER})
            with urlopen(req, timeout=30) as resp:
                data = json.load(resp)
            if data.get("code") != 0:
                raise RuntimeError(f"api code {data.get('code')}: {data.get('message')}")
            return data["data"]
        except Exception:
            if attempt == 3:
                raise
            time.sleep(1.5 * (attempt + 1))
    raise RuntimeError("unreachable")


def fetch_view(bvid: str) -> dict[int, dict]:
    data = _api(f"https://api.bilibili.com/x/web-interface/view?bvid={bvid}")
    return {p["page"]: p for p in data["pages"]}


def audio_urls(bvid: str, cid: int) -> list[str]:
    data = _api(
        f"https://api.bilibili.com/x/player/playurl?bvid={bvid}&cid={cid}"
        "&fnval=16&fnver=0&fourk=1"
    )
    audio = data.get("dash", {}).get("audio") or []
    if not audio:
        raise RuntimeError("no dash audio")
    best = max(audio, key=lambda a: a.get("bandwidth", 0))
    urls = [best["baseUrl"], *best.get("backupUrl", [])]
    # Prefer the reachable upos-sz hosts first, keep the rest as fallback.
    urls.sort(key=lambda u: (0 if "upos-sz-" in u else 1))
    return urls


def ffprobe_duration(path: Path) -> float:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=nw=1:nk=1", str(path)],
        capture_output=True, text=True,
    )
    try:
        return float(out.stdout.strip())
    except ValueError:
        return 0.0


def download(urls: list[str], dest: Path) -> str:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".m4s")
    last = "no-url"
    for u in urls:
        for attempt in range(2):
            if tmp.exists():
                tmp.unlink()
            cmd = [
                "curl", "-sL", "--fail", "--retry", "2", "--max-time", "300",
                "-H", f"Referer: {REFERER}", "-H", f"User-Agent: {UA}",
                "-o", str(tmp), u,
            ]
            r = subprocess.run(cmd, capture_output=True, text=True)
            if r.returncode == 0 and tmp.exists() and tmp.stat().st_size > 20000:
                host = u.split("/")[2]
                return host
            last = f"curl rc={r.returncode} size={tmp.stat().st_size if tmp.exists() else 0}"
            time.sleep(1.0 * (attempt + 1))
    raise RuntimeError(f"download failed: {last}")


def convert(tmp_m4s: Path, out_mp3: Path) -> None:
    out_mp3.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(
        prefix=f".{out_mp3.stem}.", suffix=".tmp.mp3", dir=str(out_mp3.parent)
    )
    os.close(fd)
    tmp_mp3 = Path(tmp_name)
    try:
        cmd = [
            "ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp_m4s),
            "-vn", "-c:a", "libmp3lame", "-q:a", "4", str(tmp_mp3),
        ]
        subprocess.run(cmd, check=True, capture_output=True, text=True)
        os.replace(tmp_mp3, out_mp3)
    except Exception:
        tmp_mp3.unlink(missing_ok=True)
        raise
    tmp_m4s.unlink(missing_ok=True)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--workers", type=int, default=7)
    ap.add_argument("--index", default=str(REPO / "papers" / "cet6" / "_audio_index.json"))
    ap.add_argument("--out", default=str(REPO / "papers" / "cet6" / "audio"))
    ap.add_argument("--only", nargs="*", default=None, help="subset of pids to (re)download")
    ap.add_argument("--limit", type=int, default=0)
    args = ap.parse_args(argv)

    index = json.loads(Path(args.index).read_text(encoding="utf-8"))
    out_root = Path(args.out)
    out_root.mkdir(parents=True, exist_ok=True)

    # Group papers by unique (bvid, page); the lowest-set paper is the "primary"
    # whose file is written; delta sets reference it.
    by_part: dict[tuple[str, str], list[str]] = {}
    for pid, m in index.items():
        by_part.setdefault((m["bili_bvid"], m["bili_page"]), []).append(pid)
    jobs = []
    for (bvid, page), pids in by_part.items():
        pids = sorted(pids)
        primary = pids[0]
        jobs.append({"bvid": bvid, "page": page, "primary": primary, "pids": pids,
                     "dur": index[primary].get("audio_dur", 0)})
    if args.only:
        wanted = set(args.only)
        jobs = [j for j in jobs if any(p in wanted for p in j["pids"])]
    jobs.sort(key=lambda j: (j["bvid"], int(j["page"])))
    if args.limit:
        jobs = jobs[: args.limit]
    print(f"unique segments: {len(jobs)} (from {len(index)} papers)", flush=True)

    views_cache: dict[str, dict[int, dict]] = {}
    cache_lock = threading.Lock()

    def views_for(bvid: str) -> dict[int, dict]:
        with cache_lock:
            if bvid in views_cache:
                return views_cache[bvid]
        v = fetch_view(bvid)
        with cache_lock:
            views_cache[bvid] = v
        return v

    manifest_path = out_root / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {}
    lock = threading.Lock()
    done = 0

    def work(job: dict) -> None:
        nonlocal done
        bvid, page, primary = job["bvid"], int(job["page"]), job["primary"]
        session = session_from_id(primary)
        dest = out_root / session / f"{primary}.mp3"
        expected = job.get("dur") or 0
        entry = {
            "primary": primary, "pids": job["pids"], "bvid": bvid, "page": page,
            "path": _manifest_path_str(dest), "duration_s": 0.0, "size": 0,
            "source_host": "", "status": "failed", "error": "",
        }
        if dest.exists() and dest.stat().st_size > 20000:
            d = ffprobe_duration(dest)
            entry.update(duration_s=round(d, 1), size=dest.stat().st_size, status="ok")
            if d <= 0:
                entry["status"] = "failed"
                entry["error"] = "ffprobe returned 0s"
            elif expected and abs(d - expected) > 20:
                entry["status"] = "duration_mismatch"
                entry["error"] = f"expected {expected}s got {d:.0f}s"
        else:
            try:
                cid = views_for(bvid)[page]["cid"]
                urls = audio_urls(bvid, cid)
                host = download(urls, dest)
                tmp = dest.with_suffix(dest.suffix + ".m4s")
                convert(tmp, dest)
                d = ffprobe_duration(dest)
                entry.update(duration_s=round(d, 1), size=dest.stat().st_size,
                             source_host=host, status="ok")
                if d <= 0:
                    entry["status"] = "failed"
                    entry["error"] = "ffprobe returned 0s"
                elif expected and abs(d - expected) > 20:
                    entry["status"] = "duration_mismatch"
                    entry["error"] = f"expected {expected}s got {d:.0f}s"
            except Exception as exc:  # noqa: BLE001
                entry["error"] = str(exc)[:200]
        with lock:
            manifest[primary] = entry
            done += 1
            print(f"[{done}/{len(jobs)}] {primary} {entry['status']} "
                  f"{entry['duration_s']}s {entry['size']}B {entry['error']}", flush=True)
            _atomic_write_text(
                manifest_path,
                json.dumps(manifest, ensure_ascii=False, indent=1),
            )

    t0 = time.time()
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        list(pool.map(work, jobs))
    print(f"finished {len(jobs)} jobs in {time.time()-t0:.0f}s", flush=True)
    ok = sum(1 for v in manifest.values() if v["status"] == "ok")
    failed = [
        j["primary"]
        for j in jobs
        if manifest.get(j["primary"], {}).get("status") in ("failed", "duration_mismatch")
    ]
    print(f"manifest ok={ok}/{len(manifest)}")
    if failed:
        print(
            f"ERROR: {len(failed)} audio job(s) failed or mismatched duration: {', '.join(failed)}",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
