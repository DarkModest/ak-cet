"""Assess CET-4 answer PDFs (>= 2016.06) and run RapidOCR on scanned or garbled files."""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
from dataclasses import asdict, dataclass
import json
import os
from pathlib import Path
import re
import time
import pymupdf


from pipeline_paths import DEFAULT_CACHE_ROOT, DEFAULT_SPARSE_ROOT
MIN_SESSION = "2016.06"
CANONICAL_ONLY_SESSIONS = frozenset({"2024.12", "2025.06"})
CANONICAL_RE = re.compile(r"^cet4_.*_ans\.pdf$", re.IGNORECASE)
WATERMARK_TOKENS = ("淘宝店铺", "微信公众号", "掌柜旺旺")

_CJK_RE = re.compile(r"[\u4e00-\u9fff]")
_ASCII_WORD_RE = re.compile(r"[A-Za-z0-9]{2,}")
_JUNK_RE = re.compile(r"[^\x20-\x7e\u4e00-\u9fff\u3000-\u303f\uff00-\uffef\s]")
_CET4_SET_RE = re.compile(r"cet4_\d{4}_\d{2}_([0-9-]+)_ans", re.IGNORECASE)
_ZH_SET_RE = re.compile(r"(?:第|卷)\s*([123一二三])\s*套?|（([一二三123])）")
_ZH_NUM_MAP = {"一": "1", "二": "2", "三": "3"}

_WORKER_OCR = None


@dataclass(frozen=True)
class PdfAssessment:
    """Readability and canonical status for one answer PDF."""

    session: str
    set_id: str
    pdf_path: str
    pdf_stem: str
    pages: int
    non_empty_pages: int
    chars: int
    avg_chars_per_page: float
    cjk_chars: int
    ascii_words: int
    junk_ratio: float
    status: str
    reason: str


@dataclass(frozen=True)
class OcrRecord:
    """Execution record written to ocr_manifest.json."""

    session: str
    set_id: str
    source: str
    output: str | None
    status: str
    pages: int
    chars: int
    elapsed_s: float
    reason: str
    error: str | None = None


def extract_set_id(stem: str) -> str:
    """Extract normalized paper set identifier ('1', '2', '3', '2-3') from PDF stem."""
    m = _CET4_SET_RE.search(stem)
    if m:
        return m.group(1)
    m = _ZH_SET_RE.search(stem)
    if m:
        raw = m.group(1) or m.group(2)
        return _ZH_NUM_MAP.get(raw, raw)
    return stem


def strip_watermark_lines(text: str) -> str:
    """Remove known vendor watermark lines before measuring text density."""
    lines = [
        line
        for line in text.splitlines()
        if not any(token in line for token in WATERMARK_TOKENS)
    ]
    return "\n".join(lines).strip()


def assess_pdf(session: str, pdf_path: Path) -> PdfAssessment:
    """Classify a single PDF as readable, scanned, garbled, or non-canonical."""
    set_id = extract_set_id(pdf_path.stem)
    if session in CANONICAL_ONLY_SESSIONS and not CANONICAL_RE.match(pdf_path.name):
        return PdfAssessment(
            session=session,
            set_id=set_id,
            pdf_path=str(pdf_path),
            pdf_stem=pdf_path.stem,
            pages=0,
            non_empty_pages=0,
            chars=0,
            avg_chars_per_page=0.0,
            cjk_chars=0,
            ascii_words=0,
            junk_ratio=0.0,
            status="skipped_non_canonical",
            reason="non_canonical_in_2024_12_or_2025_06",
        )

    pymupdf.TOOLS.mupdf_display_errors(False)
    doc = pymupdf.open(pdf_path)
    try:
        pages = len(doc)
        non_empty_pages = 0
        page_texts: list[str] = []
        for page in doc:
            cleaned = strip_watermark_lines(page.get_text("text"))
            if len(cleaned) >= 20:
                non_empty_pages += 1
            page_texts.append(cleaned)
    finally:
        doc.close()

    full_text = "\n".join(page_texts).strip()
    chars = len(full_text)
    avg_chars = round(chars / max(pages, 1), 2)
    cjk_chars = len(_CJK_RE.findall(full_text))
    ascii_words = len(_ASCII_WORD_RE.findall(full_text))
    junk_chars = len(_JUNK_RE.findall(full_text))
    junk_ratio = round(junk_chars / max(chars, 1), 4)

    if chars < 100 or avg_chars < 80 or non_empty_pages < pages // 2:
        status = "needs_ocr_scanned"
        reason = f"low_text(chars={chars},avg={avg_chars},non_empty={non_empty_pages}/{pages})"
    elif junk_ratio > 0.08 or cjk_chars < 10 or (cjk_chars + ascii_words) / max(chars, 1) < 0.05:
        status = "needs_ocr_garbled"
        reason = f"garbled(junk_ratio={junk_ratio},cjk={cjk_chars},ascii_words={ascii_words})"
    else:
        status = "readable"
        reason = f"readable(chars={chars},cjk={cjk_chars},junk_ratio={junk_ratio})"

    return PdfAssessment(
        session=session,
        set_id=set_id,
        pdf_path=str(pdf_path),
        pdf_stem=pdf_path.stem,
        pages=pages,
        non_empty_pages=non_empty_pages,
        chars=chars,
        avg_chars_per_page=avg_chars,
        cjk_chars=cjk_chars,
        ascii_words=ascii_words,
        junk_ratio=junk_ratio,
        status=status,
        reason=reason,
    )


def discover_and_assess(sparse_root: Path, min_session: str = MIN_SESSION) -> list[PdfAssessment]:
    """Assess all answer PDFs >= min_session and mark scanned duplicates with readable twins."""
    if not sparse_root.is_dir():
        raise FileNotFoundError(f"Sparse root not found: {sparse_root}")

    assessments: list[PdfAssessment] = []
    for session_dir in sorted(sparse_root.iterdir()):
        if not session_dir.is_dir() or session_dir.name < min_session:
            continue
        ans_dir = session_dir / "答案解析"
        if not ans_dir.is_dir():
            continue
        for pdf_path in sorted(ans_dir.glob("*.pdf")):
            assessments.append(assess_pdf(session_dir.name, pdf_path))

    readable_keys = {
        (a.session, a.set_id) for a in assessments if a.status == "readable"
    }
    resolved: list[PdfAssessment] = []
    for a in assessments:
        if a.status.startswith("needs_ocr_") and (a.session, a.set_id) in readable_keys:
            resolved.append(
                PdfAssessment(
                    **{
                        **asdict(a),
                        "status": "skipped_duplicate_readable",
                        "reason": f"readable_counterpart_exists_for_({a.session},{a.set_id})",
                    }
                )
            )
        else:
            resolved.append(a)
    return resolved


def _init_worker() -> None:
    """Initialize one RapidOCR instance per worker process."""
    global _WORKER_OCR
    os.environ.setdefault("OMP_NUM_THREADS", "2")
    os.environ.setdefault("MKL_NUM_THREADS", "2")
    pymupdf.TOOLS.mupdf_display_errors(False)
    from rapidocr_onnxruntime import RapidOCR

    _WORKER_OCR = RapidOCR()


def _cache_meta_path(cache_path: Path) -> Path:
    return cache_path.with_name(cache_path.name + ".meta.json")


def _is_valid_cache(
    cache_path: Path,
    pdf_path: Path,
    pages: int,
    dpi: int,
) -> bool:
    """Return True when cached OCR output matches the PDF, page count, and DPI."""
    if not cache_path.is_file() or cache_path.stat().st_size == 0:
        return False
    if cache_path.stat().st_mtime < pdf_path.stat().st_mtime:
        return False
    meta_path = _cache_meta_path(cache_path)
    if not meta_path.is_file():
        return False
    try:
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    if int(meta.get("dpi", 0)) != int(dpi):
        return False
    text = cache_path.read_text(encoding="utf-8", errors="ignore")
    return f"=== OCR PAGE {pages} ===" in text


def _ocr_single_pdf(task: tuple[str, str, str, str, int, str]) -> OcrRecord:
    """Render all pages of one PDF at target DPI, run RapidOCR, and atomically write cache."""
    session, set_id, pdf_path_str, out_path_str, dpi, reason = task
    pdf_path = Path(pdf_path_str)
    out_path = Path(out_path_str)
    t0 = time.perf_counter()

    try:
        doc = pymupdf.open(pdf_path)
        pages = len(doc)
        chunks: list[str] = []
        try:
            for idx, page in enumerate(doc, start=1):
                pix = page.get_pixmap(dpi=dpi, alpha=False)
                result, _ = _WORKER_OCR(pix.tobytes("png"))
                lines = [item[1] for item in (result or []) if len(item) >= 2 and item[1]]
                page_body = "\n".join(lines)
                chunks.append(f"=== OCR PAGE {idx} ===\n{page_body}")
        finally:
            doc.close()

        full_text = "\n\n".join(chunks).strip() + "\n"
        out_path.parent.mkdir(parents=True, exist_ok=True)
        tmp_path = out_path.with_name(out_path.name + ".tmp")
        tmp_path.write_text(full_text, encoding="utf-8")
        tmp_path.replace(out_path)
        meta_path = _cache_meta_path(out_path)
        meta_tmp = meta_path.with_name(meta_path.name + ".tmp")
        meta_tmp.write_text(json.dumps({"dpi": dpi}), encoding="utf-8")
        meta_tmp.replace(meta_path)
        elapsed = round(time.perf_counter() - t0, 3)

        return OcrRecord(
            session=session,
            set_id=set_id,
            source=pdf_path_str,
            output=out_path_str,
            status="ocr_done",
            pages=pages,
            chars=len(full_text),
            elapsed_s=elapsed,
            reason=reason,
        )
    except Exception as exc:
        elapsed = round(time.perf_counter() - t0, 3)
        return OcrRecord(
            session=session,
            set_id=set_id,
            source=pdf_path_str,
            output=out_path_str,
            status="failed",
            pages=0,
            chars=0,
            elapsed_s=elapsed,
            reason=reason,
            error=repr(exc),
        )


def run_ocr_pipeline(
    sparse_root: Path,
    cache_root: Path,
    dpi: int = 180,
    workers: int = 6,
    force: bool = False,
) -> dict:
    """Assess answer PDFs, run parallel RapidOCR on non-readable PDFs, and write manifest."""
    t_start = time.perf_counter()
    ocr_dir = cache_root / "ocr"
    ocr_dir.mkdir(parents=True, exist_ok=True)

    for stale_tmp in ocr_dir.glob("*.tmp"):
        stale_tmp.unlink(missing_ok=True)

    assessments = discover_and_assess(sparse_root)
    records: list[OcrRecord] = []
    pending_tasks: list[tuple[int, tuple[str, str, str, str, int, str]]] = []

    for a in assessments:
        pdf_path = Path(a.pdf_path)
        if a.status in ("skipped_non_canonical", "skipped_duplicate_readable"):
            records.append(
                OcrRecord(
                    session=a.session,
                    set_id=a.set_id,
                    source=a.pdf_path,
                    output=None,
                    status=a.status,
                    pages=a.pages,
                    chars=0,
                    elapsed_s=0.0,
                    reason=a.reason,
                )
            )
            continue

        if a.status == "readable":
            records.append(
                OcrRecord(
                    session=a.session,
                    set_id=a.set_id,
                    source=a.pdf_path,
                    output=None,
                    status="skipped_readable",
                    pages=a.pages,
                    chars=a.chars,
                    elapsed_s=0.0,
                    reason=a.reason,
                )
            )
            continue

        out_path = ocr_dir / f"{a.session}__{a.pdf_stem}.ocr.txt"
        if not force and _is_valid_cache(out_path, pdf_path, a.pages, dpi):
            cached_text = out_path.read_text(encoding="utf-8", errors="ignore")
            records.append(
                OcrRecord(
                    session=a.session,
                    set_id=a.set_id,
                    source=a.pdf_path,
                    output=str(out_path),
                    status="cached",
                    pages=a.pages,
                    chars=len(cached_text),
                    elapsed_s=0.0,
                    reason=a.reason,
                )
            )
            continue

        task = (a.session, a.set_id, a.pdf_path, str(out_path), dpi, a.reason)
        pending_tasks.append((a.pages, task))

    pending_tasks.sort(key=lambda item: item[0], reverse=True)
    if pending_tasks:
        max_workers = min(workers, len(pending_tasks))
        with ProcessPoolExecutor(max_workers=max_workers, initializer=_init_worker) as pool:
            futures = [pool.submit(_ocr_single_pdf, task) for _, task in pending_tasks]
            for fut in as_completed(futures):
                rec = fut.result()
                records.append(rec)
                print(
                    f"[{rec.status}] {rec.session} {Path(rec.source).name} "
                    f"pages={rec.pages} chars={rec.chars} elapsed={rec.elapsed_s}s",
                    flush=True,
                )

    records.sort(key=lambda r: (r.session, r.set_id, Path(r.source).name))
    total_elapsed = round(time.perf_counter() - t_start, 3)

    counts: dict[str, int] = {}
    for r in records:
        counts[r.status] = counts.get(r.status, 0) + 1

    manifest = {
        "sparse_root": str(sparse_root),
        "cache_root": str(cache_root),
        "min_session": MIN_SESSION,
        "dpi": dpi,
        "workers": workers,
        "total_pdfs": len(records),
        "counts": counts,
        "ocr_pages_processed": sum(r.pages for r in records if r.status == "ocr_done"),
        "ocr_chars_total": sum(r.chars for r in records if r.status in ("ocr_done", "cached")),
        "elapsed_s": total_elapsed,
        "records": [asdict(r) for r in records],
    }

    manifest_path = cache_root / "ocr_manifest.json"
    tmp_manifest = manifest_path.with_suffix(".json.tmp")
    tmp_manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp_manifest.replace(manifest_path)
    return manifest


def parse_args() -> argparse.Namespace:
    """Parse CLI arguments."""
    parser = argparse.ArgumentParser(description="OCR scanned or garbled CET-4 answer PDFs.")
    parser.add_argument("--sparse-root", type=Path, default=DEFAULT_SPARSE_ROOT)
    parser.add_argument("--cache-root", type=Path, default=DEFAULT_CACHE_ROOT)
    parser.add_argument("--dpi", type=int, default=180)
    parser.add_argument("--workers", type=int, default=6)
    parser.add_argument("--force", action="store_true", help="Re-OCR even if cached output exists.")
    parser.add_argument("--dry-run", action="store_true", help="Assess PDFs without running OCR.")
    return parser.parse_args()


def main() -> int:
    """CLI entry point."""
    args = parse_args()
    if args.dry_run:
        assessments = discover_and_assess(args.sparse_root)
        by_status: dict[str, int] = {}
        ocr_pages = 0
        for a in assessments:
            by_status[a.status] = by_status.get(a.status, 0) + 1
            if a.status.startswith("needs_ocr_"):
                ocr_pages += a.pages
            print(f"{a.session} | set={a.set_id} | {a.status} | p={a.pages} | {a.pdf_stem} | {a.reason}")
        print(f"Summary: total={len(assessments)} counts={by_status} ocr_pages={ocr_pages}")
        return 0

    manifest = run_ocr_pipeline(
        args.sparse_root,
        args.cache_root,
        dpi=args.dpi,
        workers=args.workers,
        force=args.force,
    )
    print(
        f"OCR pipeline complete: total={manifest['total_pdfs']} "
        f"counts={manifest['counts']} ocr_pages={manifest['ocr_pages_processed']} "
        f"elapsed={manifest['elapsed_s']}s"
    )
    return 1 if manifest["counts"].get("failed", 0) > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
