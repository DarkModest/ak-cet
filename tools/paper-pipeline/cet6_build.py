"""CET-6 canonical corpus builder for AK-CET (reuses the CET-4 pipeline).

This converts the CET-6 (六级) exam papers bundled in the upstream
``0609x/CET46-Resources`` repository into the *same* canonical ``=== SECTION ===``
``.txt`` schema used by ``papers/`` (CET-4), so the ak-cet code can parse both
levels with one parser.

Design notes
------------
* The CET-6 papers are read from the clean ``真题Word`` sources (downloaded into
  ``papers/cet6/raw/<session>/<id>_src.docx``).  Legacy ``.doc`` files are first
  converted to ``.docx`` with LibreOffice.
* Parsing/render reuse ``build_corpus`` verbatim, except that the Listening
  section ranges are patched to the CET-6 layout:
      Section A = Q1-8 (two long conversations)
      Section B = Q9-15 (two passages)
      Section C = Q16-25 (three lectures/talks)
  (CET-4 is A=1-7, B=8-15.)  ``listening_extractor.SECTION_RANGES`` is a module
  global, so patching it before parsing is sufficient.
* An extra META field ``level: cet6`` is injected after ``set:`` so downstream
  code can distinguish levels while the rest of the layout stays identical.
* Answers / listening transcripts are *not* fabricated.  Where a reliable answer
  key can be derived from the accompanying ``答案解析`` PDF it is attached;
  otherwise the paper is emitted without KEYS and the gap is recorded in the
  completeness report.

CLI::

    python cet6_build.py --raw ../../papers/cet6/raw --out ../../papers/cet6
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

_HERE = Path(__file__).resolve().parent
if str(_HERE) not in sys.path:
    sys.path.insert(0, str(_HERE))

import listening_extractor  # noqa: E402
from level_profiles import CET6_PROFILE, prefixed_id  # noqa: E402

# --- CET-6 listening layout (patch before importing/using build_corpus helpers) ---
# The ranges come from level_profiles so the builder and the validator agree.
CET6_SECTION_RANGES = {
    name.replace("LISTENING:", ""): (lo, hi)
    for name, lo, hi in CET6_PROFILE.listening_sections
}
listening_extractor.SECTION_RANGES = dict(CET6_SECTION_RANGES)

import build_corpus as bc  # noqa: E402

LEVEL = "cet6"
FORCE_OCR_SESSIONS: set[str] = set()


# ---------------------------------------------------------------------------
# .doc -> .docx
# ---------------------------------------------------------------------------
def resolve_soffice() -> str:
    exe = shutil.which("soffice.COM") or shutil.which("soffice") or shutil.which("libreoffice")
    if exe:
        return exe
    for var in ("PROGRAMFILES", "PROGRAMFILES(X86)"):
        base = Path(__import__("os").environ.get(var, "")) if __import__("os").environ.get(var) else None
        if base:
            cand = base / "LibreOffice" / "program" / "soffice.COM"
            if cand.is_file():
                return str(cand)
    return "soffice"


def doc_to_docx(doc_path: Path, workdir: Path) -> Path:
    """Convert a legacy .doc to .docx using LibreOffice headless."""
    out_dir = workdir / "docx_cache"
    out_dir.mkdir(parents=True, exist_ok=True)
    expected = out_dir / (doc_path.stem + ".docx")
    if expected.exists():
        return expected
    env = dict(__import__("os").environ)
    env.setdefault("HOME", str(workdir))
    cmd = [
        resolve_soffice(), "--headless", "--norestore", "--convert-to", "docx",
        "--outdir", str(out_dir), str(doc_path),
    ]
    subprocess.run(cmd, check=True, capture_output=True, timeout=180, env=env)
    if not expected.exists():
        raise RuntimeError(
            f"LibreOffice did not produce expected output {expected} for {doc_path}"
        )
    return expected


# ---------------------------------------------------------------------------
# Text extraction + parse
# ---------------------------------------------------------------------------
def _tesseract_bin() -> str:
    import os
    import shutil as _sh
    for var in ("TESSERACT_CMD",):
        if os.environ.get(var):
            return os.environ[var]
    exe = _sh.which("tesseract")
    if exe:
        return exe
    base = os.environ.get("PROGRAMFILES")
    if base:
        cand = Path(base) / "Tesseract-OCR" / "tesseract.exe"
        if cand.is_file():
            return str(cand)
    return "tesseract"


def ocr_pdf_lines(pdf_path: Path, workdir: Path, dpi: int = 300, lang: str = "eng+chi_sim") -> list[str]:
    """OCR every page of a scanned PDF with Tesseract, returning reading-order lines."""
    import pymupdf
    cache_dir = workdir / "ocr_cache"
    cache_dir.mkdir(parents=True, exist_ok=True)
    cache = cache_dir / (pdf_path.stem + ".ocr.txt")
    if cache.exists():
        text = cache.read_text(encoding="utf-8")
    else:
        doc = pymupdf.open(str(pdf_path))
        chunks: list[str] = []
        for pi, page in enumerate(doc):
            pix = page.get_pixmap(dpi=dpi)
            img = cache_dir / f"{pdf_path.stem}.p{pi}.png"
            pix.save(str(img))
            try:
                res = subprocess.run(
                    [_tesseract_bin(), str(img), "stdout", "-l", lang],
                    capture_output=True, timeout=180,
                )
                txt = res.stdout.decode("utf-8", errors="replace")
            finally:
                img.unlink(missing_ok=True)
            chunks.append(txt)
        text = "\n".join(chunks)
        bc.atomic_write_text(cache, text)
    lines: list[str] = []
    for ln in text.splitlines():
        s = ln.strip()
        if s:
            lines.append(s)
    return lines


def pdf_has_text(pdf_path: Path) -> bool:
    import pymupdf
    try:
        doc = pymupdf.open(str(pdf_path))
        total = sum(len(pg.get_text("text").strip()) for pg in doc)
    except Exception:
        return False
    return total >= 800


def read_paper_lines(src: Path, workdir: Path) -> list[str]:
    suffix = src.suffix.lower()
    if suffix == ".docx":
        return preprocess_lines(bc.extract_docx_lines(src))
    if suffix == ".doc":
        dx = doc_to_docx(src, workdir)
        return preprocess_lines(bc.extract_docx_lines(dx))
    if suffix == ".pdf":
        if src.parent.name in FORCE_OCR_SESSIONS or not pdf_has_text(src):
            return preprocess_lines(ocr_pdf_lines(src, workdir))
        return preprocess_lines(bc.extract_pdf_lines(src))
    raise ValueError(f"unsupported source: {src}")


def pdftotext_layout_lines(pdf_path: Path) -> list[str]:
    """Extract text with poppler ``pdftotext -layout`` (preserves 2-column order well)."""
    import os
    import tempfile
    fd, tmp = tempfile.mkstemp(suffix=".txt")
    os.close(fd)
    try:
        subprocess.run(
            ["pdftotext", "-layout", str(pdf_path), tmp],
            check=True, capture_output=True, timeout=180,
        )
        txt = Path(tmp).read_text(encoding="utf-8", errors="replace")
    finally:
        Path(tmp).unlink(missing_ok=True)
    return [ln.rstrip() for ln in txt.splitlines()]


def _merge_contents(a: "bc.PaperContent", b: "bc.PaperContent") -> "bc.PaperContent":
    """Merge two parses of the same paper, taking the fuller value per field.

    ``a`` is the pymupdf parse (best for CJK / translation), ``b`` the
    pdftotext -layout parse (best for column order / matching statements).
    """
    def cjk(s: str) -> int:
        return len(re.findall(r"[\u4e00-\u9fff]", s or ""))

    def blanks(p: str) -> int:
        return len(re.findall(r"\[(?:2[6-9]|3[0-5])\]", p or ""))

    def qcount(passages) -> int:
        return sum(len(qs) for _, qs in passages)

    # Listening: union by question number (prefer `a`'s wording).
    merged_listen: dict[str, list] = {}
    for sec in set(a.listening) | set(b.listening):
        bynum: dict[int, object] = {}
        for q in a.listening.get(sec, []):
            bynum[q.num] = q
        for q in b.listening.get(sec, []):
            bynum.setdefault(q.num, q)
        merged_listen[sec] = [bynum[n] for n in sorted(bynum)]
    a.listening = merged_listen

    if len(b.cloze_bank) > len(a.cloze_bank):
        a.cloze_bank = b.cloze_bank
    if blanks(b.cloze_passage) > blanks(a.cloze_passage):
        a.cloze_passage = b.cloze_passage
    if len(b.match_passages) > len(a.match_passages):
        a.match_passages = b.match_passages
    if len(b.match_statements) > len(a.match_statements):
        a.match_statements = b.match_statements
    if qcount(b.careful_passages) > qcount(a.careful_passages):
        a.careful_passages = b.careful_passages
    if cjk(b.translation) > cjk(a.translation):
        a.translation = b.translation
    if len(b.writing) > len(a.writing):
        a.writing = b.writing
    if not a.ref_writing and b.ref_writing:
        a.ref_writing = b.ref_writing
    if not a.ref_translation and b.ref_translation:
        a.ref_translation = b.ref_translation
    if not a.listening_keys and b.listening_keys:
        a.listening_keys = b.listening_keys
        a.reading_keys = b.reading_keys
    a.warnings = sorted(set(a.warnings) | set(b.warnings))
    return a


_ROMAN_RE = re.compile(r"^[IVX]{1,4}$")
_PARTNAME = {"Writing", "Listening", "Reading", "Translation", "Comprehension"}
_MINUTES_RE = re.compile(r"^\(?\s*\d+\s*minutes?\s*\)?$", re.I)


_PART_NAME_NUM = {"Writing": "I", "Listening": "II", "Reading": "III", "Translation": "IV"}
_PART_HDR_RE = re.compile(
    r"^\s*Part\s+(?:\S{1,4}\s+){0,2}(Writing|Listening|Reading|Translation)\b",
    re.I,
)


def _normalize_part_headers(lines: list[str]) -> list[str]:
    """Canonicalise OCR-garbled Part numerals using the part name.

    Tesseract sometimes reads ``Part I`` as ``Part |`` and ``Part II`` as
    ``Part J``.  Because Writing=I, Listening=II, Reading=III and
    Translation=IV are fixed, we rewrite any noisy ``Part <junk> <Name>``
    header to the canonical ``Part <num> <Name>``.
    """
    fixed: list[str] = []
    for l in lines:
        s = l
        m = _PART_HDR_RE.match(s)
        if m and len(s) < 70:
            name = m.group(1).capitalize()
            num = _PART_NAME_NUM[name]
            # keep a trailing part-name suffix like "Comprehension" if present
            rest = s[m.end():].strip()
            if name == "Listening" and rest.lower().startswith("comprehension"):
                s = f"Part {num} Listening Comprehension"
            elif name == "Reading" and rest.lower().startswith("comprehension"):
                s = f"Part {num} Reading Comprehension"
            else:
                s = f"Part {num} {name}"
        fixed.append(s)
    return fixed


def _normalize_separators(lines: list[str]) -> list[str]:
    """Strip decorative middle-dot / symbol separators from Part/Section headers.

    Some born-digital CET-6 PDFs render `Part III · Reading Comprehension` or
    `Section A · Banked Cloze`, where the `·` breaks the Part/Section regexes.
    We only normalise header lines so body text (which may legitimately contain
    `·`) is untouched.
    """
    fixed: list[str] = []
    for l in lines:
        s = l
        if re.match(r"^\s*(?:Part|Section)\b", s, re.I):
            s = re.sub(r"[\u00b7\u2022\u270d\u30fb\ufe52\u2027]", " ", s)
            s = re.sub(r"\s{2,}", " ", s).strip()
        fixed.append(s)
    return fixed


def preprocess_lines(lines: list[str]) -> list[str]:
    """Rejoin Word layouts that split a Part header across several paragraphs.

    Some `.docx` sources store ``Part`` / ``II`` / ``Listening`` /
    ``Comprehension`` as separate paragraphs (e.g. 2018.06).  Joining them back
    into one header lets ``split_major_parts`` recognise the section boundary.
    """
    lines = _normalize_separators(lines)
    lines = _normalize_part_headers(lines)
    # OCR sometimes reads "Part III Reading" as "Part I ”Reading"; repair it so
    # the part split recognises the reading boundary (2025.06 set 3).
    lines = [
        re.sub(r"^(\s*Part\s+)(?:I|1|Ⅰ)\s*[”\"'’]?\s*(Reading\s+Comprehension)",
               r"\1III \2", l, flags=re.I)
        for l in lines
    ]
    # Some PDFs prefix matching statements with an extra list number: "1. 36. ...".
    lines = [re.sub(r"^\s*\d{1,2}\.\s+(3[6-9]|4[0-5])\.\s+", r"\1. ", l) for l in lines]
    out: list[str] = []
    i = 0
    n = len(lines)
    while i < n:
        s = lines[i].strip()
        if s == "Part" and i + 1 < n and _ROMAN_RE.match(lines[i + 1].strip()):
            merged = ["Part", lines[i + 1].strip()]
            j = i + 2
            while j < n:
                t = lines[j].strip()
                if t in _PARTNAME or _MINUTES_RE.match(t) or re.match(r"^Comprehension$", t):
                    merged.append(t)
                    j += 1
                    if t in _PARTNAME or t == "Comprehension":
                        continue
                    else:
                        break
                else:
                    break
            # Only treat as a header if it captured a part name.
            if any(m in _PARTNAME or m == "Comprehension" for m in merged[2:]):
                out.append(" ".join(merged))
                i = j
                continue
        out.append(lines[i])
        i += 1
    return out


def parse_paper(src: Path, workdir: Path) -> "bc.PaperContent":
    suffix = src.suffix.lower()
    if suffix == ".pdf":
        if src.parent.name in FORCE_OCR_SESSIONS or not pdf_has_text(src):
            content = bc.extract_paper_from_lines(
                preprocess_lines(ocr_pdf_lines(src, workdir))
            )
            content.source_mode = "ocr"
        else:
            cp = bc.extract_paper_from_lines(preprocess_lines(bc.extract_pdf_lines(src)))
            try:
                ct = bc.extract_paper_from_lines(preprocess_lines(pdftotext_layout_lines(src)))
            except Exception as exc:  # poppler can choke on some valid PDFs
                cp.warnings.append(f"pdftotext_failed:{type(exc).__name__}")
                content = cp
            else:
                content = _merge_contents(cp, ct)
            content.source_mode = "pdf-merged"
    else:
        lines = read_paper_lines(src, workdir)
        content = bc.extract_paper_from_lines(lines)
        content.source_mode = "docx"
    total_l = sum(len(v) for v in content.listening.values())
    if total_l == 25:
        content.listening_mode = "standard"
    elif total_l == 0:
        content.listening_mode = "none"
    else:
        content.listening_mode = "standard"
        content.warnings.append(f"partial_listening:{total_l}/25")
    return content


# ---------------------------------------------------------------------------
# Title / id helpers
# ---------------------------------------------------------------------------
def parse_session(session: str) -> tuple[int, int]:
    y, m = session.split(".")
    return int(y), int(m)


def make_title(session: str, set_num: int) -> str:
    y, m = parse_session(session)
    if session == "2020.07":
        tail = "全1套"
    else:
        tail = f"第{set_num}套"
    return f"{y}年{m}月大学英语六级真题（{tail}）"


def make_id(session: str, set_num: int) -> str:
    return prefixed_id(f"{session.replace('.', '_')}_{set_num}", CET6_PROFILE.level)


# ---------------------------------------------------------------------------
# Rendering (build_corpus.render_canonical_txt + level:cet6 injection)
# ---------------------------------------------------------------------------
def render_cet6(spec: "bc.PaperSpec", content: "bc.PaperContent") -> str:
    text = bc.render_canonical_txt(spec, content)
    # Inject `level: cet6` right after the `set:` line inside the META block.
    if "level: " not in text.split("=== WRITING ===", 1)[0]:
        text = text.replace(
            f"set: {spec.set_num}\n", f"set: {spec.set_num}\nlevel: {LEVEL}\n", 1
        )
    return text


# ---------------------------------------------------------------------------
# Answer / transcript extraction (conservative, never fabricate)
# ---------------------------------------------------------------------------
_TRANSCRIPT_START_RE = re.compile(
    r"(?:听力原文|听力材料|听力文本|录音原文|听力录音|Listening\s+Transcript)", re.I
)
_TRANSCRIPT_STOP_RE = re.compile(
    r"(?:阅读理解|Part\s*(?:III|3|Ⅲ)|Reading\s+Comprehension|参考(?:译文|范文)|答案详解|【解析】)", re.I
)
_SPEAKER_RE = re.compile(r"(?:^|\n)\s*(?:M|W|Man|Woman|Q)\s*[:：]")


def extract_transcript_from_text(text: str) -> str:
    """Best-effort: pull a listening-transcript block out of answer-PDF text.

    Only returns a transcript when a clear block with speaker turn markers is
    present; otherwise returns "" so callers record the transcript as missing.
    """
    m = _TRANSCRIPT_START_RE.search(text)
    if not m:
        return ""
    tail = text[m.end():]
    stop = _TRANSCRIPT_STOP_RE.search(tail)
    block = tail[: stop.start()] if stop else tail[:8000]
    if len(_SPEAKER_RE.findall(block)) < 6:
        return ""
    # Keep only reasonably clean lines (drop pure-Chinese explanation lines).
    kept: list[str] = []
    for ln in block.splitlines():
        s = ln.strip()
        if not s:
            continue
        cjk = len(re.findall(r"[\u4e00-\u9fff]", s))
        if cjk > len(s) * 0.4:
            continue
        kept.append(s)
    return "\n".join(kept).strip()


def extract_keys_from_answer_pdf(pdf_path: Path):
    """Return (l_keys, r_keys) only if the parsed set looks complete & sane."""
    import pymupdf

    doc = pymupdf.open(str(pdf_path))
    text = "\n".join(pg.get_text("text") for pg in doc)
    try:
        lk, rk, rw, rt = bc.parse_answers_text(text)
    except Exception:
        return {}, {}, "", ""
    # Reject implausibly uniform (all-identical) key sets — a classic parse bug.
    def plausible(keys: dict[int, str], lo: int, hi: int, allowed: str) -> bool:
        if sorted(keys) != list(range(lo, hi + 1)):
            return False
        if any(v not in allowed for v in keys.values()):
            return False
        if len({keys[q] for q in keys}) <= 1:
            return False
        return True

    if not (plausible(lk, 1, 25, "ABCD") and plausible(rk, 26, 45, "ABCDEFGHIJKLMNO") and
            all(rk.get(q) in "ABCD" for q in range(46, 56)) and sorted(rk) == list(range(26, 56))):
        return {}, {}, "", ""
    return lk, rk, rw, rt


# ---------------------------------------------------------------------------
# Build driver
# ---------------------------------------------------------------------------
@dataclass
class Built:
    paper_id: str
    session: str
    set_num: int
    txt_path: Path
    content: "bc.PaperContent"
    counts: dict = field(default_factory=dict)


def quality_counts(content: "bc.PaperContent") -> dict:
    l_total = sum(len(v) for v in content.listening.values())
    l_complete = 0
    l_nums = []
    for sec in ("Section A", "Section B", "Section C"):
        for q in content.listening.get(sec, []):
            l_nums.append(q.num)
            if all(q.options.get(o, "").strip() for o in "ABCD"):
                l_complete += 1
    cloze_bank = len(content.cloze_bank)
    careful = [len(qs) for _, qs in content.careful_passages]
    return {
        "listening_q": l_total,
        "listening_opts_complete": l_complete,
        "listening_nums": sorted(l_nums),
        "cloze_bank": cloze_bank,
        "cloze_blank_markers": len(re.findall(r"\[(2[6-9]|3[0-5])\]", content.cloze_passage)),
        "match_paras": len(content.match_passages),
        "match_stmts": len(content.match_statements),
        "careful": careful,
        "careful_total": sum(careful),
        "translation_chars": len(re.findall(r"[\u4e00-\u9fff]", content.translation)),
        "writing_chars": len(content.writing),
        "has_l_keys": len(content.listening_keys),
        "has_r_keys": len(content.reading_keys),
        "has_transcript": bool(getattr(content, "transcript", "")),
    }


def _listening_score(content: "bc.PaperContent") -> int:
    return sum(len(v) for v in content.listening.values())


def _reading_score(content: "bc.PaperContent") -> int:
    if not content.cloze_passage and not content.match_passages and not content.careful_passages:
        return 0
    return len(content.cloze_bank) + len(content.match_statements) + sum(len(q) for _, q in content.careful_passages)


def _has_listening(content: "bc.PaperContent") -> bool:
    return _listening_score(content) > 0


def _has_reading(content: "bc.PaperContent") -> bool:
    return bool(content.cloze_passage) or bool(content.match_passages) or bool(content.careful_passages)


def _copy_listening(dst: "bc.PaperContent", src: "bc.PaperContent") -> None:
    dst.listening = {k: [bc.QuestionItem(num=q.num, stem=q.stem, options=dict(q.options)) for q in v]
                     for k, v in src.listening.items()}
    dst.listening_mode = "standard"


def _copy_reading(dst: "bc.PaperContent", src: "bc.PaperContent") -> None:
    dst.cloze_passage = src.cloze_passage
    dst.cloze_bank = list(src.cloze_bank)
    dst.match_passages = list(src.match_passages)
    dst.match_statements = list(src.match_statements)
    dst.careful_passages = [
        (prose, [bc.QuestionItem(num=q.num, stem=q.stem, options=dict(q.options)) for q in qs])
        for prose, qs in src.careful_passages
    ]


def apply_shared_inheritance(session: str, parsed: dict[int, "bc.PaperContent"]) -> dict[int, list[str]]:
    """Fill listening / reading that a delta set omits, from sibling sets.

    CET multi-set sessions reuse listening (and sometimes reading) across sets;
    the per-set Word file only carries the parts that differ and notes the rest
    is identical to another set.  We materialise those shared blocks from the
    nearest sibling that has them, so every emitted paper is self-contained.
    Returns {set_num: [inherited_component, ...]} for provenance warnings.
    """
    notes: dict[int, list[str]] = {n: [] for n in parsed}
    nums = sorted(parsed)
    changed = True
    while changed:
        changed = False
        for n in nums:
            c = parsed[n]
            if not _has_listening(c):
                # Prefer the sibling named by the source note ("与第X套相同"),
                # then the nearest set.
                prefs = c.listening_prefer or []
                order = sorted((m for m in nums if m != n),
                               key=lambda m: (0 if m in prefs else 1, abs(m - n), m > n, m))
                for m in order:
                    if _has_listening(parsed[m]):
                        _copy_listening(c, parsed[m])
                        notes[n].append(f"inherited_listening_from:{make_id(session, m)}")
                        changed = True
                        break
            if not _has_reading(c):
                order = sorted((m for m in nums if m != n),
                               key=lambda m2: (abs(m2 - n), m2 > n, m2))
                for m in order:
                    if _has_reading(parsed[m]):
                        _copy_reading(c, parsed[m])
                        notes[n].append(f"inherited_reading_from:{make_id(session, m)}")
                        changed = True
                        break
    return notes


def build_all(raw_dir: Path, out_dir: Path, workdir: Path, sessions: list[str] | None,
              index_extra: dict | None = None) -> list[Built]:
    out_dir.mkdir(parents=True, exist_ok=True)
    built: list[Built] = []
    answer_index = index_extra or {}
    for sess_dir in sorted(p for p in raw_dir.iterdir() if p.is_dir()):
        session = sess_dir.name
        if sessions and session not in sessions:
            continue
        srcs = sorted(list(sess_dir.glob("*_src.docx")) + list(sess_dir.glob("*_src.doc")) +
                      list(sess_dir.glob("*_src.pdf")))
        parsed: dict[int, "bc.PaperContent"] = {}
        src_by_set: dict[int, Path] = {}
        for src in srcs:
            m = re.match(r"(\d{4}_\d{2})_(\d)_src\.", src.name)
            if not m:
                continue
            set_num = int(m.group(2))
            if src.stat().st_size < 2000:
                continue  # empty/failed download
            try:
                parsed[set_num] = parse_paper(src, workdir)
                src_by_set[set_num] = src
            except Exception as exc:  # noqa: BLE001
                print(f"  !! parse failed {src.name}: {exc}")
        inherit_notes = apply_shared_inheritance(session, parsed)
        for set_num, content in sorted(parsed.items()):
            pid = make_id(session, set_num)
            # answers / transcript (best-effort)
            content.listening_keys = {}
            content.reading_keys = {}
            content.answer_source = "missing"
            info = answer_index.get(pid)
            if info:
                ans_pdfs = [Path(p) for p in info.get("answer_pdfs", []) if Path(p).exists()]
                for ap in ans_pdfs:
                    lk, rk, rw, rt = extract_keys_from_answer_pdf(ap)
                    if lk and rk and not content.listening_keys:
                        content.listening_keys = lk
                        content.reading_keys = rk
                        content.ref_writing = rw or content.ref_writing
                        content.ref_translation = rt or content.ref_translation
                        content.answer_source = f"CET46-Resources/{session}/答案解析/{ap.name}"
                if not content.listening_keys:
                    import pymupdf
                    for ap in ans_pdfs:
                        txt = "\n".join(pg.get_text("text") for pg in pymupdf.open(str(ap)))
                        tr = extract_transcript_from_text(txt)
                        if tr:
                            content.transcript = tr
                            break
            spec = bc.PaperSpec(
                paper_id=pid, session=session, set_num=set_num,
                title=make_title(session, set_num), pdf_path=src_by_set[set_num],
                bili_page=str(info.get("bili_page", "none")) if info else "none",
                bili_bvid=info.get("bili_bvid") if info else None,
            )
            text = render_cet6(spec, content)
            notes = inherit_notes.get(set_num, [])
            if notes:
                text = text.replace(
                    "\n\n=== WRITING ===",
                    "\nshared: " + ", ".join(notes) + "\n\n=== WRITING ===",
                    1,
                )
            tr = getattr(content, "transcript", "")
            if tr:
                text = text.rstrip() + "\n\n=== TRANSCRIPT ===\n" + tr.strip() + "\n"
            session_dir_name = session.replace(".", "_")
            txt_path = out_dir / session_dir_name / f"{pid}.txt"
            txt_path.parent.mkdir(parents=True, exist_ok=True)
            bc.atomic_write_text(txt_path, text)
            b = Built(pid, session, set_num, txt_path, content, quality_counts(content))
            b.counts["inherit"] = inherit_notes.get(set_num, [])
            built.append(b)
    return built


def _existing_protected_outputs(
    out_dir: Path, sessions: list[str] | None = None
) -> list[Path]:
    """Return existing output .txt files that carry KEYS: or bili_bvid metadata."""
    if not out_dir.exists():
        return []
    wanted_dirs = (
        {s.replace(".", "_") for s in sessions} | set(sessions)
        if sessions
        else None
    )
    protected: list[Path] = []
    for txt in sorted(out_dir.rglob("*.txt")):
        rel_parts = txt.relative_to(out_dir).parts
        if any(part in ("raw", "_work") for part in rel_parts[:-1]):
            continue
        if wanted_dirs is not None and (
            len(rel_parts) < 2 or rel_parts[0] not in wanted_dirs
        ):
            continue
        try:
            content = txt.read_text(encoding="utf-8")
        except OSError:
            continue
        if re.search(r"(?m)^(?:===\s*KEYS:|bili_bvid\s*:)", content):
            protected.append(txt)
    return protected


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve()
    repo = here.parents[2]
    ap = argparse.ArgumentParser(description="Build CET-6 canonical corpus.")
    ap.add_argument("--raw", default=str(repo / "papers" / "cet6" / "raw"))
    ap.add_argument("--out", default=str(repo / "papers" / "cet6"))
    ap.add_argument("--sessions", nargs="*", default=None)
    ap.add_argument("--answers-json", default=None)
    ap.add_argument(
        "--allow-missing-answers",
        action="store_true",
        help="Allow rebuilding even when --answers-json lacks answer_pdfs entries.",
    )
    ap.add_argument("--force-ocr", nargs="*", default=None)
    args = ap.parse_args(argv)

    raw_dir = Path(args.raw)
    out_dir = Path(args.out)
    if args.force_ocr:
        FORCE_OCR_SESSIONS.update(args.force_ocr)
    answer_index = {}
    if args.answers_json:
        answers_path = Path(args.answers_json)
        if not answers_path.exists():
            print(f"ERROR: --answers-json not found: {answers_path}", file=sys.stderr)
            return 1
        answer_index = json.loads(answers_path.read_text(encoding="utf-8"))
        has_answer_pdfs = isinstance(answer_index, dict) and any(
            isinstance(v, dict) and v.get("answer_pdfs")
            for v in answer_index.values()
        )
        if not has_answer_pdfs:
            msg = (
                f"--answers-json ({answers_path}) contains no 'answer_pdfs' entries; "
                "rebuilding would wipe existing KEYS:* sections from output .txt files"
            )
            if not args.allow_missing_answers:
                print(
                    f"ERROR: {msg}. Pass --allow-missing-answers to override.",
                    file=sys.stderr,
                )
                return 1
            print(f"WARNING: {msg}.", file=sys.stderr)
    else:
        protected = _existing_protected_outputs(out_dir, args.sessions)
        if protected:
            msg = (
                f"--answers-json was omitted and {len(protected)} existing output "
                f"file(s) contain KEYS: or bili_bvid metadata "
                f"(e.g. {protected[0].relative_to(out_dir).as_posix()}); "
                "rebuilding would overwrite them"
            )
            if not args.allow_missing_answers:
                print(
                    f"ERROR: {msg}. Pass --allow-missing-answers to override.",
                    file=sys.stderr,
                )
                return 1
            print(f"WARNING: {msg}.", file=sys.stderr)
    workdir = repo / ".cache" / "cet6_build"
    workdir.mkdir(parents=True, exist_ok=True)
    built = build_all(raw_dir, out_dir, workdir, args.sessions, answer_index)
    for b in built:
        c = b.counts
        print(f"{b.paper_id}: L={c['listening_q']}/25 (opts {c['listening_opts_complete']}) "
              f"clozeBank={c['cloze_bank']}/15 blanks={c['cloze_blank_markers']}/10 "
              f"match={c['match_paras']}p/{c['match_stmts']}s careful={c['careful']} "
              f"trans_zh={c['translation_chars']} keysL/R={c['has_l_keys']}/{c['has_r_keys']}"
              + ("" if c["listening_nums"] == list(range(1, 26)) else f" !!Lnums={c['listening_nums']}"))
    print(f"\nBuilt {len(built)} papers into {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
