"""Phase 1 canonical .txt corpus builder for AK-CET (2016.06 - 2026.06)."""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field, replace
import glob
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile

import pymupdf


from pipeline_paths import (
    DEFAULT_BILI_PARTS_PATH,
    DEFAULT_CACHE_ROOT,
    DEFAULT_HTML_PATH,
    DEFAULT_OUT_DIR,
    DEFAULT_PAPERS_ROOT,
    DEFAULT_SPARSE_ROOT,
)

CN_NUM_MAP = {"一": 1, "二": 2, "三": 3, "四": 4, "1": 1, "2": 2, "3": 3, "4": 4}
W_NS = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"

DIR_LABEL_RE = re.compile(r"^\s*Directions?\s*[:：;]", re.I)
DIR_CONT_RE = re.compile(
    r"(?:In\s+this\s+section|There\s+are\s+\d+\s+passages|For\s+this\s+part|"
    r"questions?\.\s+Both\s+the|Both\s+the\s+(?:news\s+report|conversation|passage)|"
    r"best\s+answer\s+from|from\s+the\s+four\s+choices|the\s+four\s+choices|"
    r"blank\s+from\s+a\s+list|of\s+choices\s+given\s+in\s+a\s+word\s+bank|"
    r"choice\s+in\s+the\s+bank|carefully\s+before\s+making\s+your\s+choices|"
    r"line\s+through\s+the\s+centre|single\s+line\s+through\s+the\s+centre|"
    r"through\s+the\s+centre|You\s+may\s+not\s+use\s+any\s+of\s+the\s+words\s+in\s+the\s+bank|"
    r"information\s+given\s+in\s+one\s+of\s+the\s+paragraphs|information\s+is\s+derived|"
    r"paragraph\s+more\s+than\s+once|Each\s+paragraph\s+is\s+marked|"
    r"with\s+a\s+letter\.\s*Answer\s+the\s+questions|statements?\.\s*For\s+each\s+of\s+them|"
    r"each\s+of\s+them\s+there\s+are\s+four\s+choices|decide\s+on\s+the\s+best\s+choice|"
    r"(?:letter|answer)\s+on\s+Answer\s+Sheet|on\s+Answer\s+Sheet|corresponding\s+letter|"
    r"Then\s+mark\s+the\s+corresponding|Answer\s+the\s+questions\s+by\s+marking|^the\s+centre\.?$)",
    re.I,
)
DIR_END_RE = re.compile(
    r"(?:single\s+line\s+through\s+the\s+centre|through\s+the\s+centre|"
    r"more\s+than\s+once|on\s+Answer\s+Sheet\s*\d?)\s*\.?\s*$",
    re.I,
)
DIR_HARD_STOP_RE = re.compile(
    r"^\s*(?:Questions?\s+\d+\s+(?:and|to)\s+\d+|Passage\s+(?:One|Two|Three)\b|"
    r"Section\s*[ABC]\b|Part\s+(?:I|II|III|IV|1|2|3|4|Ⅰ|Ⅱ|Ⅲ|Ⅳ|IN|N)(?![A-Za-z0-9])\b|"
    r"Listening\s+Comprehension\b|[A-P]\s*[\)\.、]\s|\d{1,2}\s*[\.\)、](?!\d)\s)",
    re.I,
)


BILI_OVERRIDES: dict[tuple[str, int], tuple[str, str]] = {
    ("2020.07", 1): ("BV1kdz3YkEET", "27"),
}


@dataclass(frozen=True)
class PaperSpec:
    paper_id: str
    session: str
    set_num: int
    title: str
    pdf_path: Path
    page_range: tuple[int, int] | None = None
    docx_path: Path | None = None
    answer_candidates: tuple[Path, ...] = ()
    ocr_txt_path: Path | None = None
    is_delta_wt: bool = False
    shared_source_id: str | None = None
    bili_page: str = "none"
    bili_bvid: str | None = None


@dataclass
class QuestionItem:
    num: int
    stem: str
    options: dict[str, str] = field(default_factory=dict)


@dataclass
class PaperContent:
    writing: str = ""
    listening: dict[str, list[QuestionItem]] = field(
        default_factory=lambda: {"Section A": [], "Section B": [], "Section C": []}
    )
    cloze_passage: str = ""
    cloze_bank: list[tuple[str, str]] = field(default_factory=list)
    match_passages: list[tuple[str, str]] = field(default_factory=list)
    match_statements: list[tuple[int, str]] = field(default_factory=list)
    careful_passages: list[tuple[str, list[QuestionItem]]] = field(default_factory=list)
    translation: str = ""
    listening_keys: dict[int, str] = field(default_factory=dict)
    reading_keys: dict[int, str] = field(default_factory=dict)
    ref_writing: str = ""
    ref_translation: str = ""
    source_mode: str = "pdf"
    listening_mode: str = "standard"
    shared_reading_from: str | None = None
    shared_listening_from: str | None = None
    answer_source: str = "missing"
    warnings: list[str] = field(default_factory=list)
    listening_omitted: bool = False
    listening_prefer: list[int] = field(default_factory=list)


def atomic_write_text(path: Path, text: str) -> None:
    """Write UTF-8 text atomically via a temp file in the target directory."""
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


def extract_bili_parts_from_html(html_path: Path) -> dict[tuple[str, int], str]:
    """Regenerate the Bilibili part map from a legacy ak-cet4.html web build.

    Kept only as a migration/regeneration helper. The corpus build itself reads
    the checked-in ``bili_parts.json`` so a new web release cannot silently
    change the bvid/page data the corpus is built from.
    """
    mapping: dict[tuple[str, int], str] = {}
    if not html_path.exists():
        return mapping
    html = html_path.read_text(encoding="utf-8", errors="ignore")
    m = re.search(r"const\s+BILI_PARTS\s*=\s*\[(.*?)\];", html, re.S)
    if not m:
        return mapping
    for pm in re.finditer(r"\{\s*p:\s*(\d+)\s*,\s*t:\s*'([^']+)'", m.group(1)):
        page, label = pm.group(1), pm.group(2)
        dm = re.search(r"(20\d{2})年(\d{1,2})月", label)
        if not dm:
            continue
        sess = f"{dm.group(1)}.{int(dm.group(2)):02d}"
        sm = re.search(r"第([一二三四1234])套", label)
        set_num = CN_NUM_MAP[sm.group(1)] if sm else 1
        mapping[(sess, set_num)] = page
    return mapping


def load_bili_parts(parts_path: Path) -> dict[tuple[str, int], str]:
    """Load the checked-in Bilibili part map from JSON.

    Keys are ``"<session>:<set>"`` (e.g. ``"2016.06:1"``); a ``"//"`` note key
    is ignored. Returns ``{}`` when the file is missing or malformed.
    """
    if not parts_path.exists():
        return {}
    try:
        raw = json.loads(parts_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return {}
    mapping: dict[tuple[str, int], str] = {}
    for key, page in raw.items():
        if key.startswith("//") or not isinstance(page, str):
            continue
        session, _, set_str = key.partition(":")
        try:
            mapping[(session, int(set_str))] = page
        except ValueError:
            continue
    return mapping


def infer_set_number(filename: str) -> list[int]:
    """Extract one or more set numbers from a CET-4 filename."""
    stem = Path(filename).stem
    m_range = re.search(r"_(\d)-(\d)(?:_ans)?$", stem)
    if m_range:
        return list(range(int(m_range.group(1)), int(m_range.group(2)) + 1))
    m_cet = re.search(r"cet4_20\d{2}_\d{2}_(\d)", stem)
    if m_cet:
        return [int(m_cet.group(1))]
    m_cn = re.search(r"(?:第|卷)\s*([一二三四1234])\s*(?:套)?", stem)
    if m_cn:
        return [CN_NUM_MAP[m_cn.group(1)]]
    m_tail = re.search(r"(\d)\s*$", stem)
    if m_tail:
        return [int(m_tail.group(1))]
    return [1]


def score_question_pdf(pdf_path: Path) -> tuple[int, int]:
    """Return a deterministic quality score tuple for deduplicating question PDFs."""
    doc = pymupdf.open(pdf_path)
    full = "\n".join(pg.get_text("text") for pg in doc)
    score = 0
    if re.search(r"Part\s*(?:IV|4|Ⅳ)\s+Translation", full, re.I):
        score += 20
    if re.search(r"\bO\s*[\)\.、]\s*[A-Za-z]", full):
        score += 20
    if re.search(r"\b26\b", full) and re.search(r"\b35\b", full):
        score += 15
    if re.search(r"\b36\s*[\.\)、]", full) and re.search(r"\b45\s*[\.\)、]", full):
        score += 15
    if re.search(r"\b46\s*[\.\)、]", full) and re.search(r"\b55\s*[\.\)、]", full):
        score += 15
    if "KEYS" in full or "Suggested Version" in full:
        score += 10
    ocr_glitches = len(re.findall(r"\b(?:fbods|vour|PartI|tbe|tlie)\b", full))
    score -= ocr_glitches * 15
    if pdf_path.name.startswith("cet4_"):
        score += 2
    return (score, len(full))


def find_docx_map(session: str, sparse_root: Path, cache_root: Path) -> dict[int, Path]:
    """Locate .docx files for a session from sparse repo and converted cache."""
    out: dict[int, Path] = {}
    candidates = sorted(glob.glob(str(cache_root / "docx" / session / "*.docx"))) + sorted(
        glob.glob(str(sparse_root / session / "真题Word" / "*.docx"))
    )
    for c in candidates:
        p = Path(c)
        for s in infer_set_number(p.name):
            out.setdefault(s, p)
    return out


def find_answer_candidates(
    session: str, set_num: int, sparse_root: Path, cache_root: Path
) -> tuple[tuple[Path, ...], Path | None]:
    """Order candidate answer files and locate corresponding .ocr.txt if present."""
    ans_dir = sparse_root / session / "答案解析"
    ocr_dir = cache_root / "ocr" / session
    matches: list[Path] = []
    if ans_dir.exists():
        for p in sorted(ans_dir.iterdir()):
            if not p.is_file():
                continue
            if p.suffix.lower() == ".md":
                matches.append(p)
            elif p.suffix.lower() == ".pdf":
                if set_num in infer_set_number(p.name):
                    matches.append(p)
            elif p.suffix.lower() == ".docx":
                if set_num in infer_set_number(p.name):
                    matches.append(p)

    def ans_rank(p: Path) -> tuple[int, str]:
        if p.suffix.lower() == ".md":
            return (0, p.name)
        if "速查" in p.name:
            return (1, p.name)
        if not p.name.startswith("cet4_"):
            return (2, p.name)
        return (3, p.name)

    matches.sort(key=ans_rank)

    ocr_txt: Path | None = None
    ocr_root = cache_root / "ocr"
    ocr_files = sorted(ocr_root.glob(f"{session}__*.ocr.txt"))
    if ocr_dir.exists():
        ocr_files.extend(sorted(ocr_dir.glob("*.ocr.txt")))
    for oc in ocr_files:
        if set_num in infer_set_number(oc.name):
            ocr_txt = oc
            break
    return (tuple(matches), ocr_txt)


def discover_paper_specs(
    papers_root: Path,
    sparse_root: Path,
    cache_root: Path,
    bili_parts: dict[tuple[str, int], str],
    sessions_filter: set[str] | None = None,
) -> list[PaperSpec]:
    """Build deterministic PaperSpec registry for 2016.06 - 2026.06."""
    if not papers_root.is_dir():
        raise FileNotFoundError(
            f"Papers root not found: {papers_root}. Pass --papers-root or set AK_CET_PAPERS_ROOT."
        )
    specs: list[PaperSpec] = []
    for sess_dir in sorted(papers_root.iterdir()):
        if not sess_dir.is_dir():
            continue
        session = sess_dir.name
        if not re.match(r"^20\d{2}\.\d{2}$", session) or session < "2016.06":
            continue
        if sessions_filter and session not in sessions_filter:
            continue

        pdf_dir = sess_dir / "真题PDF"
        pdfs = sorted(pdf_dir.glob("*.pdf"))
        docx_map = find_docx_map(session, sparse_root, cache_root)
        by_set: dict[int, list[tuple[Path, tuple[int, int] | None]]] = {}

        for pdf in pdfs:
            sets = infer_set_number(pdf.name)
            if len(sets) > 1 and pdf.stem.endswith("2-3"):
                doc = pymupdf.open(pdf)
                n_pages = len(doc)
                if n_pages == 2:
                    by_set.setdefault(2, []).append((pdf, (0, 1)))
                    by_set.setdefault(3, []).append((pdf, (1, 2)))
                elif n_pages == 4:
                    by_set.setdefault(2, []).append((pdf, (0, 2)))
                    by_set.setdefault(3, []).append((pdf, (2, 4)))
                else:
                    half = max(1, n_pages // 2)
                    by_set.setdefault(2, []).append((pdf, (0, half)))
                    by_set.setdefault(3, []).append((pdf, (half, n_pages)))
            else:
                for s in sets:
                    by_set.setdefault(s, []).append((pdf, None))

        yyyy, mm = session.split(".")
        mm_int = int(mm)
        for set_num in sorted(by_set):
            candidates = by_set[set_num]
            if len(candidates) > 1:
                chosen_pdf, page_range = max(
                    candidates, key=lambda item: score_question_pdf(item[0])
                )
            else:
                chosen_pdf, page_range = candidates[0]

            paper_id = f"{yyyy}_{mm}_{set_num}"
            title = f"{yyyy}年{mm_int}月大学英语四级真题（第{set_num}套）"
            ans_cands, ocr_txt = find_answer_candidates(
                session, set_num, sparse_root, cache_root
            )
            is_delta = (
                page_range is not None
                or (session == "2020.09" and set_num == 3)
                or (session == "2022.06" and set_num == 3)
            )
            shared_src = f"{yyyy}_{mm}_1" if is_delta else None
            bili_page = bili_parts.get((session, set_num), "none")
            bili_bvid: str | None = None
            if (session, set_num) in BILI_OVERRIDES:
                override_bvid, override_page = BILI_OVERRIDES[(session, set_num)]
                bili_bvid = override_bvid
                if bili_page == "none":
                    bili_page = override_page
            specs.append(
                PaperSpec(
                    paper_id=paper_id,
                    session=session,
                    set_num=set_num,
                    title=title,
                    pdf_path=chosen_pdf,
                    page_range=page_range,
                    docx_path=docx_map.get(set_num),
                    answer_candidates=ans_cands,
                    ocr_txt_path=ocr_txt,
                    is_delta_wt=is_delta,
                    shared_source_id=shared_src,
                    bili_page=bili_page,
                    bili_bvid=bili_bvid,
                )
            )
    return specs


def strip_control_chars(s: str) -> str:
    return re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", "", s)


def normalize_apostrophes(s: str) -> str:
    s = s.replace("’", "'").replace("‘", "'").replace("“", '"').replace("”", '"')
    return re.sub(r"([A-Za-z])'\s+(s|t|re|ve|ll|d|m)\b", r"\1'\2", s, flags=re.I)


def normalize_gloss_spacing(s: str) -> str:
    s = re.sub(r"\(\s*([\u4e00-\u9fff]+)\s*\)", r"(\1)", s)
    return re.sub(r"([\u4e00-\u9fff])\s+(?=[\u4e00-\u9fff])", r"\1", s)


def is_running_line(text: str, y: float | None = None, page_h: float | None = None) -> bool:
    compact = re.sub(r"\s+", "", text)
    if not compact:
        return True
    if re.match(r"^===PAGE\d+===$", compact):
        return True
    if re.match(
        r"^20\d{2}年?\d{1,2}月?(?:大学英语|英语)?[四六]级(?:考试)?真题[（(]?第?[一二三\d]+套?[)）]?\d*$",
        compact,
    ):
        return True
    if re.match(r"^20\d{2}[-./]?\d{1,2}(?:[-./]?CET4)?[（(]?#?\d*#?[)）]?-?\d*$", compact, re.I):
        return True
    if re.match(r"^(?:微信公众号|淘宝店铺|QQ|微信|扫码).*$", compact, re.I):
        return True
    if re.match(r"^Im20\d{2}.*$", compact):
        return True
    if y is not None and page_h is not None:
        in_margin = y < page_h * 0.12 or y > page_h * 0.88
        if in_margin and (
            re.match(r"^第?\d{1,3}页?$", compact)
            or re.match(r"^[-—–]?\d{1,3}[-—–]?$", compact)
            or (len(compact) < 60 and "四级" in compact and "20" in compact)
        ):
            return True
    return False


def extract_pdf_lines(pdf_path: Path, page_range: tuple[int, int] | None = None) -> list[str]:
    """Extract cleaned reading-order lines from a PDF using span coordinates."""
    doc = pymupdf.open(pdf_path)
    start_p, end_p = page_range if page_range else (0, len(doc))
    all_lines: list[str] = []

    for pi in range(start_p, min(end_p, len(doc))):
        page = doc[pi]
        page_h = float(page.rect.height or 792.0)
        d = page.get_text("dict")
        raw_spans: list[tuple[float, float, float, str]] = []
        for blk in d.get("blocks", []):
            if blk.get("type") != 0:
                continue
            for ln in blk.get("lines", []):
                for sp in ln.get("spans", []):
                    txt = strip_control_chars(sp.get("text", ""))
                    if not txt.strip():
                        continue
                    x0, y0, x1, _ = sp.get("bbox", (0, 0, 0, 0))
                    raw_spans.append((y0, x0, x1, txt))

        raw_spans.sort(key=lambda s: (round(s[0] / 3.0), s[1]))
        grouped: list[tuple[float, list[tuple[float, float, str]]]] = []
        for y0, x0, x1, txt in raw_spans:
            if not grouped or abs(grouped[-1][0] - y0) > 3.5:
                grouped.append((y0, [(x0, x1, txt)]))
            else:
                grouped[-1][1].append((x0, x1, txt))

        all_lines.append(f"===PAGE {pi + 1}===")
        for y0, spans in grouped:
            spans.sort(key=lambda s: s[0])
            segs: list[str] = []
            cur = ""
            last_x1: float | None = None
            for x0, x1, txt in spans:
                gap = 0.0 if last_x1 is None else x0 - last_x1
                if last_x1 is not None and gap > 28.0:
                    if cur.strip():
                        segs.append(cur.strip())
                    cur = txt
                else:
                    if cur and gap > 2.5 and not cur.endswith(" ") and not txt.startswith(" "):
                        cur += " " + txt
                    else:
                        cur += txt
                last_x1 = max(last_x1 or x1, x1)
            if cur.strip():
                segs.append(cur.strip())

            joined = "   ".join(segs)
            if is_running_line(joined, y0, page_h):
                continue
            cleaned = normalize_apostrophes(joined).strip()
            if cleaned:
                all_lines.append(cleaned)
    return all_lines


def format_list_label(num_fmt: str, lvl_text: str, value: int) -> str:
    if num_fmt == "upperLetter":
        tok = chr(ord("A") + ((value - 1) % 26))
    elif num_fmt == "lowerLetter":
        tok = chr(ord("a") + ((value - 1) % 26))
    else:
        tok = str(value)
    return lvl_text.replace("%1", tok) if "%1" in lvl_text else f"{tok})"


def extract_docx_lines(docx_path: Path) -> list[str]:
    """Extract ordered paragraphs and table cells from .docx XML without python-docx."""
    lines: list[str] = []
    with zipfile.ZipFile(docx_path) as zf:
        numbering_abstracts: dict[str, dict[str, tuple[str, str, int]]] = {}
        num_to_abstract: dict[str, str] = {}
        if "word/numbering.xml" in zf.namelist():
            nroot = ET.fromstring(zf.read("word/numbering.xml"))
            for an in nroot.findall(f"{W_NS}abstractNum"):
                aid = an.attrib.get(f"{W_NS}abstractNumId", "")
                lvls: dict[str, tuple[str, str, int]] = {}
                for lvl in an.findall(f"{W_NS}lvl"):
                    ilvl = lvl.attrib.get(f"{W_NS}ilvl", "0")
                    nfmt_el = lvl.find(f"{W_NS}numFmt")
                    ltxt_el = lvl.find(f"{W_NS}lvlText")
                    start_el = lvl.find(f"{W_NS}start")
                    nfmt = nfmt_el.attrib.get(f"{W_NS}val", "decimal") if nfmt_el is not None else "decimal"
                    ltxt = ltxt_el.attrib.get(f"{W_NS}val", "%1.") if ltxt_el is not None else "%1."
                    start = int(start_el.attrib.get(f"{W_NS}val", "1")) if start_el is not None else 1
                    lvls[ilvl] = (nfmt, ltxt, start)
                numbering_abstracts[aid] = lvls
            for num in nroot.findall(f"{W_NS}num"):
                nid = num.attrib.get(f"{W_NS}numId", "")
                ab_el = num.find(f"{W_NS}abstractNumId")
                if ab_el is not None:
                    num_to_abstract[nid] = ab_el.attrib.get(f"{W_NS}val", "")

        counters: dict[tuple[str, str], int] = {}

        def read_p(p_el: ET.Element) -> str:
            txt = "".join(t.text or "" for t in p_el.findall(f".//{W_NS}t"))
            txt = normalize_apostrophes(strip_control_chars(txt.replace("\xa0", " "))).strip()
            if not txt:
                return ""
            num_pr = p_el.find(f".//{W_NS}numPr")
            if num_pr is not None:
                nid_el = num_pr.find(f"{W_NS}numId")
                ilvl_el = num_pr.find(f"{W_NS}ilvl")
                if nid_el is not None:
                    nid = nid_el.attrib.get(f"{W_NS}val", "")
                    ilvl = ilvl_el.attrib.get(f"{W_NS}ilvl", "0") if ilvl_el is not None else "0"
                    aid = num_to_abstract.get(nid, "")
                    lvl_info = numbering_abstracts.get(aid, {}).get(ilvl)
                    if lvl_info and lvl_info[0] != "none":
                        nfmt, ltxt, start = lvl_info
                        key = (nid, ilvl)
                        val = counters.get(key, start)
                        counters[key] = val + 1
                        prefix = format_list_label(nfmt, ltxt, val)
                        if not re.match(r"^(?:[A-P]\s*[\)\.、]|\[[A-P]\]|\d{1,2}\s*[\.\)、])", txt):
                            txt = f"{prefix} {txt}"
            return txt

        root = ET.fromstring(zf.read("word/document.xml"))
        body = root.find(f"{W_NS}body")
        if body is None:
            return lines
        for child in body:
            if child.tag == f"{W_NS}p":
                t = read_p(child)
                if t and not is_running_line(t) and not re.match(r"^_+$", t):
                    lines.append(t)
            elif child.tag == f"{W_NS}tbl":
                for tr in child.findall(f"{W_NS}tr"):
                    row_cells: list[str] = []
                    for tc in tr.findall(f"{W_NS}tc"):
                        cell_parts = [read_p(p) for p in tc.findall(f"{W_NS}p")]
                        cell_parts = [c for c in cell_parts if c]
                        row_cells.extend(cell_parts)
                    if row_cells:
                        lines.extend(row_cells)
    return lines


def join_wrapped(parts: list[str]) -> str:
    out = ""
    for raw in parts:
        p = raw.strip()
        if not p:
            continue
        if not out:
            out = p
        elif out.endswith("-") and len(out) > 1 and out[-2].isalpha() and p[0].isalpha():
            out = out[:-1] + p
        else:
            out = out + " " + p
    return re.sub(r"\s{2,}", " ", out).strip()


def split_major_parts(lines: list[str]) -> dict[str, list[str]]:
    """Split paper lines into writing, listening, reading, translation, and trailing keys."""
    sec_markers = [
        ("writing", re.compile(r"^\s*Part\s*(?:I|1|Ⅰ)(?![A-Za-z0-9])[\s.:：-]*Writing\b", re.I)),
        ("listening", re.compile(r"^\s*(?:Part\s*(?:II|2|Ⅱ|:U:)(?![A-Za-z0-9]).*Listening|Listening\s+Comprehension\b)", re.I)),
        ("reading", re.compile(r"^\s*Part\s*(?:III|3|Ⅲ|\]\[|D\[?|[Il1]{2,3}|U[Il1]+|I[Nn])?\s+Reading\s+Comprehension\b", re.I)),
        ("translation", re.compile(r"^\s*Part\s*(?:IV|4|Ⅳ|IN|N)?\s*Translation\b", re.I)),
        ("writing", re.compile(r"^\s*Part\s*(?:I|1|Ⅰ)\s*$", re.I)),
        ("listening", re.compile(r"^\s*Part\s*(?:II|2|Ⅱ|:U:)\s*$", re.I)),
        ("reading", re.compile(r"^\s*Part\s*(?:III|3|Ⅲ|\]\[)\s*$", re.I)),
        ("translation", re.compile(r"^\s*Part\s*(?:IV|4|Ⅳ|IN|N)\s*$", re.I)),
        ("writing", re.compile(r"^\s*写作(?:\s*部分)?\s*(?:[（(：:]|$)")),
        ("listening", re.compile(r"^\s*听力(?:\s*部分|理解)?\s*(?:[（(：:]|$)")),
        ("reading", re.compile(r"^\s*阅读(?:\s*部分|理解)?\s*(?:[（(：:]|$)")),
        ("translation", re.compile(r"^\s*翻译(?:\s*部分)?\s*(?:[（(：:]|$)")),
    ]
    _midline_listening_re = re.compile(
        r"(?:(?:[Il1\]]{1,2}\s+)?Part(?:\s*(?:II|2|Ⅱ|:U:|\]I|I\]|Il|lI|\[I))?\s+)Listening\s+Comprehension\b(?:\s*\(\s*\d*\s*minutes?\s*\))?",
        re.I,
    )
    buckets: dict[str, list[str]] = {
        "writing": [],
        "listening": [],
        "reading": [],
        "translation": [],
        "keys": [],
    }
    mode = "unknown"
    visited: set[str] = set()
    for line in lines:
        s = line.strip()
        if not s:
            continue
        if re.match(r"^\s*(?:KEYS|【?参考答案】?|Suggested\s+Version)\s*$", s, re.I) and (
            len(visited) >= 2 or mode == "translation"
        ):
            mode = "keys"
            buckets["keys"].append(s)
            continue
        if mode == "keys":
            buckets["keys"].append(s)
            continue

        hit_key: str | None = None
        for key, pat in sec_markers:
            if pat.match(s):
                hit_key = key
                break
        if hit_key:
            # Handle 2021.06_3 OCR where Part III Reading appeared as "Part I" + "Section A" + "Reading Comprehension"
            if hit_key == "writing" and "writing" in visited:
                hit_key = "reading"
            if hit_key not in visited:
                mode = hit_key
                visited.add(hit_key)
                continue
        if mode == "listening" and re.match(r"^\s*Section\s*A\b.*Reading\b", s, re.I):
            mode = "reading"
            visited.add("reading")
            continue
        if "listening" not in visited and mode in ("writing", "unknown"):
            mid = _midline_listening_re.search(s)
            if mid:
                before = s[: mid.start()].strip()
                if before and mode != "unknown":
                    buckets[mode].append(before)
                mode = "listening"
                visited.add("listening")
                after = s[mid.end() :].strip()
                if after:
                    buckets["listening"].append(after)
                continue
        if mode != "unknown":
            buckets[mode].append(s)

    # Fallback: if Part IV header was dropped by OCR (e.g. cet4_2023_06_*), split trailing Chinese from reading
    if not buckets["translation"] and buckets["reading"]:
        for idx in range(len(buckets["reading"]) - 1, -1, -1):
            ln = buckets["reading"][idx]
            if re.search(r"[\u4e00-\u9fff]{12,}", ln) and not re.match(r"^[A-P]\s*[\)\.、]|^\d{1,2}\s*[\.\)、]", ln):
                start_zh = idx
                while start_zh > 0 and (
                    re.search(r"[\u4e00-\u9fff]{6,}", buckets["reading"][start_zh - 1])
                    or re.match(r"^Directions?\s*[:：]", buckets["reading"][start_zh - 1], re.I)
                ):
                    start_zh -= 1
                buckets["translation"] = buckets["reading"][start_zh:]
                buckets["reading"] = buckets["reading"][:start_zh]
                break
    return buckets


def strip_directions(lines: list[str]) -> list[str]:
    out: list[str] = []
    i = 0
    while i < len(lines):
        s = lines[i].strip()
        if re.match(r"^===PAGE \d+===$", s):
            out.append(s)
            i += 1
            continue
        if re.match(r"^\(\s*\d+\s*minutes\s*\)$", s, re.I) or re.match(
            r"^Questions?\s+\d+\s+(?:and|to)\s+\d+\s+are\s+based\s+on", s, re.I
        ):
            i += 1
            continue
        if DIR_LABEL_RE.match(s):
            j = i
            while j + 1 < len(lines) and j - i < 16:
                nxt = lines[j + 1].strip()
                if re.search(r"[\u4e00-\u9fff]", nxt):
                    break
                if not DIR_CONT_RE.search(nxt) and not DIR_END_RE.search(nxt):
                    break
                if DIR_HARD_STOP_RE.match(nxt) and not DIR_CONT_RE.search(nxt):
                    break
                j += 1
            i = j + 1
            continue
        out.append(s)
        i += 1
    return out


def clean_writing(lines: list[str]) -> str:
    kept: list[str] = []
    for raw in lines:
        s = raw.strip()
        if not s or re.match(r"^===PAGE \d+===$", s):
            continue
        if re.match(r"^\(\s*\d+\s*minutes\s*\)$", s, re.I):
            continue
        if re.match(r"^Writing\s*(?:\(\s*\d+\s*minutes\s*\))?$", s, re.I):
            continue
        if re.match(r"^(?:结构框图|范文点评|参考范文|话题词汇|【参考答案】)", s):
            break
        s = re.sub(r"^\s*Directions?\s*[:：;]\s*", "", s, flags=re.I)
        if s:
            kept.append(s)
    return join_wrapped(kept)


def clean_translation(lines: list[str]) -> str:
    kept: list[str] = []
    started = False
    for raw in lines:
        s = raw.strip()
        if not s or re.match(r"^===PAGE \d+===$", s):
            continue
        if re.match(r"^(?:参考译文|【翻译|难点注释|KEYS)", s):
            break
        if not started:
            if not re.search(r"[\u4e00-\u9fff]", s):
                continue
            m_zh = re.search(r"[\u4e00-\u9fff]", s)
            s = s[m_zh.start() :]
            started = True
        if re.match(r"^(?:Part\s*(?:IV|4)|Translation|Directions?)", s, re.I) and not re.search(
            r"[\u4e00-\u9fff]", s
        ):
            continue
        kept.append(s)
    joined = "".join(kept)
    joined = re.sub(r"([\u4e00-\u9fff])\s+(?=[\u4e00-\u9fff])", r"\1", joined)
    return normalize_gloss_spacing(re.sub(r"\s{2,}", " ", joined).strip())


def parse_questions_block(lines: list[str], num_range: tuple[int, int]) -> list[QuestionItem]:
    """Parse numbered questions (num_range[0]..num_range[1]) with A)-D) options."""
    lo, hi = num_range
    questions: dict[int, QuestionItem] = {}
    cur_q: QuestionItem | None = None
    cur_opt: str | None = None

    opt_split_re = re.compile(r"(?:^|\s+)([A-D])\s*[\)\.、]\s*")
    q_start_re = re.compile(r"^(\d{1,2})\s*[\.\)、](?!\d)\s*(.*)$")
    q_loose_re = re.compile(r"^(\d{1,2})\s+(?=(?:[A-Z“\"']|A\s*[\)\.]))(.*)$")

    def feed_option_segment(q: QuestionItem, seg: str) -> None:
        nonlocal cur_opt
        parts = opt_split_re.split(seg.strip())
        if len(parts) == 1:
            if cur_opt and parts[0]:
                q.options[cur_opt] = join_wrapped([q.options.get(cur_opt, ""), parts[0]])
            elif parts[0]:
                q.stem = join_wrapped([q.stem, parts[0]])
            return
        if parts[0].strip():
            if cur_opt:
                q.options[cur_opt] = join_wrapped([q.options.get(cur_opt, ""), parts[0].strip()])
            else:
                q.stem = join_wrapped([q.stem, parts[0].strip()])
        for idx in range(1, len(parts), 2):
            letter = parts[idx]
            val = parts[idx + 1].strip() if idx + 1 < len(parts) else ""
            q.options[letter] = join_wrapped([q.options.get(letter, ""), val]) if val else q.options.get(letter, "")
            cur_opt = letter

    for raw in lines:
        s = raw.strip()
        if not s or re.match(r"^===PAGE \d+===$", s):
            continue
        m_q = q_start_re.match(s) or q_loose_re.match(s)
        if m_q:
            qn = int(m_q.group(1))
            if lo <= qn <= hi:
                cur_q = questions.setdefault(qn, QuestionItem(num=qn, stem=""))
                cur_opt = None
                rest = m_q.group(2).strip()
                if rest:
                    feed_option_segment(cur_q, rest)
                continue
        if cur_q is not None:
            feed_option_segment(cur_q, s)

    return [questions[k] for k in sorted(questions)]


import answer_extractor
import listening_extractor
import question_fixes
import reading_fixes


def parse_listening_sections(lines: list[str]) -> dict[str, list[QuestionItem]]:
    lines = question_fixes.fix_careful_lines(lines)
    secs = listening_extractor.parse_listening_sections_v2(lines)
    return {
        k: [QuestionItem(num=q.num, stem=q.stem, options=dict(q.options)) for q in v]
        for k, v in secs.items()
    }


_CLOZE_BLANK_NOISE = r"·*[_＿]+(?:[ \t·]*[_＿]+)*·*"
_CLOZE_OPEN_PUNCT = frozenset("([{（【“‘«《")
_CLOZE_CLOSE_PUNCT = frozenset(".,;:!?)]}）”，。；：！？")


def _cloze_noise_replacement(m: re.Match[str]) -> str:
    src = m.string
    start, end = m.start(), m.end()
    left = src[start - 1] if start > 0 else ""
    right = src[end] if end < len(src) else ""
    if not left or not right or left.isspace() or right.isspace():
        return ""
    if left in _CLOZE_OPEN_PUNCT or right in _CLOZE_CLOSE_PUNCT:
        return ""
    if left in ('"', "'") and not m.group(0)[0].isspace():
        return ""
    if right in ('"', "'") and not m.group(0)[-1].isspace():
        return ""
    return " "


_CLOZE_UNIT_WORDS = (
    r"percent|%|minutes?|hours?|years?|months?|days?|weeks?|states?|times?"
)


def _cloze_label_score(text: str, start: int, end: int) -> int:
    """Score how likely a 26-35 occurrence is the real blank, not numeric prose."""
    left = text[max(0, start - 40) : start].lower()
    right = text[end : end + 40].lower()
    score = 0
    if re.match(rf"\s*(?:{_CLOZE_UNIT_WORDS})\b", right):
        score -= 100
    if re.search(r"\d\s*[-–—]\s*$", left):
        score -= 100
    if re.search(
        r"(?:january|february|march|april|may|june|july|august|september|october|november|december)\s*$",
        left,
    ):
        score -= 100
    if re.search(r"(?:age|aged|ages|between|from)\s+(?:of\s+)?\d{1,2}\s+(?:and|to)\s*$", left):
        score -= 80
    if re.search(r"(?:年\s*\d{1,2}\s*月|四级)", left[-20:]):
        score -= 100
    if re.match(r"\s*[.,;:!?)]", right):
        score += 5
    if re.match(
        r"\s*(?:is|are|was|were|has|have|had|the|a|an|to|of|for|and|but|that|whether|however)\b",
        right,
    ):
        score += 2
    return score


def _dedupe_cloze_labels(text: str) -> str:
    """Keep one occurrence of each 26-35 label, preferring grammatical blanks."""
    for num in range(26, 36):
        matches = list(re.finditer(rf"\[{num}\]", text))
        if len(matches) < 2:
            continue
        keep = max(
            matches,
            key=lambda match: (_cloze_label_score(text, match.start(), match.end()), -match.start()),
        )
        for match in reversed(matches):
            if match.start() == keep.start():
                continue
            text = text[: match.start()] + str(num) + text[match.end() :]
    return text


def normalize_cloze_blanks_text(text: str) -> str:
    text = re.sub(r"([_＿][ \t]*)(?<!\[)(2[6-9]|3[0-5])(?!\])(?=[ \t]*[_＿])", r"\1[\2]", text)
    text = re.sub(r"(?<![\[\d])(2[6-9]|3[0-5])(?!\])(?=[ \t]*[_＿])", r"[\1]", text)
    text = re.sub(r"([_＿][ \t]*)(?<!\[)(2[6-9]|3[0-5])\b(?!\])", r"\1[\2]", text)
    text = re.sub(r"[（(][ \t]*(2[6-9]|3[0-5])[ \t]*[)）]", r"[\1]", text)
    # Bare numbers are blank markers unless the surrounding text names a unit,
    # a date, an age, or a range; those are numeric prose ("by 29 percent").
    text = re.sub(
        rf"(?<![\d\[])(2[6-9]|3[0-5])(?![\d\]])(?!\s*(?:{_CLOZE_UNIT_WORDS})\b)(?!\s*(?:st|nd|rd|th)\b)(?!\s*[-–—])(?!\s*%)",
        r"[\1]",
        text,
        flags=re.I,
    )
    text = re.sub(
        r"(?<!\d)(2[6-9]|3[0-5])(?=[A-Za-z])(?!(?:st|nd|rd|th|s|am|pm)\b)",
        r"[\1] ",
        text,
        flags=re.I,
    )
    text = _dedupe_cloze_labels(text)
    text = re.sub(rf"[ \t]*{_CLOZE_BLANK_NOISE}[ \t]*", _cloze_noise_replacement, text)
    return re.sub(r"\s{2,}", " ", text)


def parse_cloze(lines: list[str]) -> tuple[str, list[tuple[str, str]]]:
    return reading_fixes.parse_cloze_v2(lines)


def _legacy_parse_cloze(lines: list[str]) -> tuple[str, list[tuple[str, str]]]:
    cleaned = [l for l in strip_directions(lines) if not re.match(r"^===PAGE \d+===$", l)]
    cleaned = [
        l
        for l in cleaned
        if not re.match(r"^(?:Section\s*A|Part\s*(?:III|3)|Reading\s+Comprehension)\b", l, re.I)
    ]

    pair_re = re.compile(r"(?:^|\s)([A-O0l1\|\]]|I)\s*[\)\）\.\,、]\s*([A-Za-z][A-Za-z'’\-]*)")
    bank_line_re = re.compile(r"^\s*(?:[A-O0l1\|\]]|I)\s*[\)\）\.\,、]\s*[A-Za-z]")
    page_noise_re = re.compile(r"^(?:===PAGE \d+===|第\s*\d+\s*页(?:\s*共\s*\d+\s*页)?$)")
    bank_map: dict[str, str] = {}

    def fix_ocr_o(line: str) -> str:
        line = re.sub(r"(^|\s)0(\s*[\)\）\.])", r"\1O\2", line)
        line = re.sub(r"(^|\s)[l\|\]1](\s*[\)\）\.])", r"\1I\2", line)
        return line

    last_bank = next(
        (i for i in range(len(cleaned) - 1, -1, -1) if bank_line_re.match(fix_ocr_o(cleaned[i]))),
        -1,
    )
    bank_start = -1
    if last_bank >= 0:
        bank_start = last_bank
        while bank_start > 0 and (
            bank_line_re.match(fix_ocr_o(cleaned[bank_start - 1]))
            or page_noise_re.match(cleaned[bank_start - 1])
        ):
            bank_start -= 1
        for line in cleaned[bank_start : last_bank + 1]:
            if page_noise_re.match(line):
                continue
            for m in pair_re.finditer(fix_ocr_o(line)):
                bank_map.setdefault(m.group(1), m.group(2))
        if len(bank_map) < 10:
            bank_start = -1
            bank_map.clear()

    passage_lines = cleaned[:bank_start] if bank_start >= 0 else cleaned
    passage = normalize_cloze_blanks_text(join_wrapped(passage_lines))
    bank = [(chr(c), bank_map[chr(c)]) for c in range(ord("A"), ord("O") + 1) if chr(c) in bank_map]
    return passage, bank


def parse_match(lines: list[str]) -> tuple[list[tuple[str, str]], list[tuple[int, str]]]:
    cleaned = [reading_fixes.normalize_match_stmt_line(reading_fixes.normalize_match_para_line(l)) for l in strip_directions(lines) if not re.match(r"^===PAGE \d+===$", l)]
    paragraphs: dict[str, str] = {}
    statements: dict[int, str] = {}
    cur_p: str | None = None
    cur_s: int | None = None

    stmt_re = re.compile(r"^(3[6-9]|4[0-5])\s*[\.\)、](?!\d)\s*(.*)$")
    stmt_loose_re = re.compile(r"^(3[6-9]|4[0-5])\s+([A-Z\"“'(].*)$")
    para_re = re.compile(r"^[\[\(]?([A-Pl1\|])[\]\)\.、）]\s*(.*)$")

    for line in cleaned:
        if re.match(r"^(?:Section\s*[BC]|Passage\s+One)\b", line, re.I):
            if re.match(r"^Section\s*C\b", line, re.I):
                break
            continue
        ms = stmt_re.match(line) or stmt_loose_re.match(line)
        if ms:
            qn = int(ms.group(1))
            cur_s = qn
            cur_p = None
            statements[qn] = ms.group(2).strip()
            continue
        if not re.match(r"^[A-P]\.\s*[A-Z]\.", line):
            mp = para_re.match(line)
            if mp and (mp.group(1) == "A" or cur_p is not None or len(mp.group(2)) > 20):
                letter = "I" if mp.group(1) in ("l", "1", "|") else mp.group(1)
                if letter == "D" and "D" in paragraphs and "I" in paragraphs and "J" not in paragraphs:
                    letter = "J"
                cur_p = letter
                cur_s = None
                body = mp.group(2).strip()
                if letter in paragraphs:
                    paragraphs[letter] = join_wrapped([paragraphs[letter], body])
                else:
                    paragraphs[letter] = body
                continue
        if cur_s is not None:
            statements[cur_s] = join_wrapped([statements[cur_s], line])
        elif cur_p is not None:
            paragraphs[cur_p] = join_wrapped([paragraphs[cur_p], line])

    para_list = [(k, normalize_gloss_spacing(paragraphs[k])) for k in sorted(paragraphs)]
    stmt_list = [(k, normalize_gloss_spacing(statements[k])) for k in sorted(statements)]
    return para_list, stmt_list


def parse_careful(lines: list[str]) -> list[tuple[str, list[QuestionItem]]]:
    cleaned = question_fixes.fix_careful_lines(strip_directions(lines))
    q_start_re = re.compile(r"^(4[6-9]|5[0-5])\s*[\.\)、](?!\d)")
    p2_marker_re = re.compile(r"^Passage\s+Two\b", re.I)

    # Split at Passage Two or between Q50 and Q51
    split_idx = -1
    saw_50 = False
    for i, line in enumerate(cleaned):
        if i > 2 and p2_marker_re.match(line):
            split_idx = i
            break
        if re.match(r"^50\s*[\.\)、]", line):
            saw_50 = True
            continue
        if saw_50 and split_idx < 0:
            # First prose/header line after Q50 options finishes Passage 1
            if not re.match(r"^(?:[A-D]\s*[\)\.、]|===PAGE)", line) and len(line) > 35:
                # Check if next lines contain 51.
                if any(re.match(r"^51\s*[\.\)、]", l) for l in cleaned[i : i + 45]):
                    split_idx = i
                    break

    if split_idx < 0:
        qs_all = parse_questions_block(cleaned, (46, 55))
        return [("".join([]), qs_all)]

    chunks = [cleaned[:split_idx], cleaned[split_idx:]]
    ranges = [(46, 50), (51, 55)]
    passages_out: list[tuple[str, list[QuestionItem]]] = []

    for chunk, qrange in zip(chunks, ranges):
        body_lines = [
            l
            for l in chunk
            if not re.match(r"^===PAGE \d+===$", l)
            and not re.match(r"^(?:Section\s*C|Passage\s+(?:One|Two))\b", l, re.I)
        ]
        first_q_idx = next(
            (idx for idx, l in enumerate(body_lines) if q_start_re.match(l)),
            len(body_lines),
        )
        prose = normalize_gloss_spacing(join_wrapped(body_lines[:first_q_idx]))
        qs = parse_questions_block(body_lines[first_q_idx:], qrange)
        passages_out.append((prose, qs))
    return passages_out


def split_reading_sections(lines: list[str]) -> dict[str, list[str]]:
    chunks: dict[str, list[str]] = {"A": [], "B": [], "C": []}
    cur: str | None = None
    for raw in lines:
        for seg in re.sub(r"(?<!^)\s*(Section\s*[ABC]|Passage\s*(?:One|Two))\b", r"\n\1", raw).splitlines():
            s = seg.strip()
            if not s:
                continue
            sm = re.match(r"^Section\s*([ABC])\b", s, re.I)
            if sm:
                cur = sm.group(1).upper()
                continue
            if cur:
                chunks[cur].append(s)

    if not any(chunks.values()):
        # Fallback if Section markers were dropped
        b_idx = next((i for i, l in enumerate(lines) if re.match(r"^[\[\(]?A[\]\)\.、]\s+\S{3,}", l) and len(l) > 45), -1)
        c_idx = next((i for i, l in enumerate(lines) if re.match(r"^Passage\s+One\b", l, re.I) or re.match(r"^46\s*[\.\)、]", l)), -1)
        if b_idx >= 0:
            chunks["A"] = lines[:b_idx]
            chunks["B"] = lines[b_idx : c_idx if c_idx >= 0 else len(lines)]
            chunks["C"] = lines[c_idx:] if c_idx >= 0 else []
    elif not chunks["A"]:
        first_b = next((i for i, l in enumerate(lines) if re.match(r"^Section\s*[BC]\b", l, re.I)), len(lines))
        chunks["A"] = lines[:first_b]

    # Marker-based re-chunk: some Word sets omit 'Section A' / the cloze
    # Directions (e.g. 2019_12_3), so the cloze lands in Section B.  Anchor on
    # the "Questions 26 to 35" heading and the matching-passage / careful
    # boundaries instead.
    q26 = next((i for i, l in enumerate(lines)
                if re.match(r"^\s*Questions\s*26\s+to\s*35\b", l)), -1)
    if q26 >= 0:
        b_match = next((i for i in range(q26 + 1, len(lines))
                        if (re.match(r"^\s*\[?A[\].、)]\s+\S", lines[i]) and len(lines[i].strip()) > 45)
                        or re.match(r"^\s*Questions\s*36\s+to\s*45\b", lines[i])
                        or re.match(r"^\s*Section\s*B\b", lines[i], re.I)), len(lines))
        c_match = next((i for i in range(b_match, len(lines))
                        if re.match(r"^\s*Passage\s+One\b", lines[i], re.I)
                        or re.match(r"^\s*Questions\s*46\s+to\s*50\b", lines[i])
                        or re.match(r"^\s*Section\s*C\b", lines[i], re.I)), len(lines))
        a_text = " ".join(chunks.get("A", []))
        if not chunks.get("A") or re.search(r"ten\s+statements", a_text, re.I):
            chunks["A"] = lines[q26:b_match]
            chunks["B"] = lines[b_match:c_match]
            if c_match < len(lines):
                chunks["C"] = lines[c_match:]
    return chunks


def extract_paper_from_lines(lines: list[str], has_listening_expected: bool = True) -> PaperContent:
    parts = split_major_parts(lines)
    content = PaperContent()
    content.writing = clean_writing(parts["writing"])
    content.translation = clean_translation(parts["translation"])
    if parts["listening"]:
        l_text = "\n".join(parts["listening"])
        # Some recent sets explicitly omit the listening part because it is
        # shared with another set ("该套听力内容与第一套相同，...不重复显示").
        if re.search(r"(听力内容与第[一1]套相同|不重复显示|听力试题与第\s*[一二1]\s*套)", l_text):
            content.listening = {}
            content.listening_omitted = True
            cn = {"一": 1, "二": 2, "三": 3, "1": 1, "2": 2, "3": 3}
            mm = re.search(r"与第\s*([一二三123])\s*套(?:或第\s*([一二三123])\s*套)?", l_text)
            if mm:
                content.listening_prefer = [cn[g] for g in mm.groups() if g]
        else:
            content.listening = parse_listening_sections(parts["listening"])
    r_chunks = split_reading_sections(parts["reading"])
    if r_chunks["A"]:
        content.cloze_passage, content.cloze_bank = parse_cloze(r_chunks["A"])
    if r_chunks["B"]:
        content.match_passages, content.match_statements = parse_match(r_chunks["B"])
    if r_chunks["C"]:
        content.careful_passages = parse_careful(r_chunks["C"])
    total_l = sum(len(v) for v in content.listening.values())
    if not has_listening_expected or total_l == 0:
        content.listening_mode = "none"
    return content


def parse_answers_text(text: str) -> tuple[dict[int, str], dict[int, str], str, str]:
    return answer_extractor.parse_answers_text_v2(text)


def _legacy_parse_answers_text(text: str) -> tuple[dict[int, str], dict[int, str], str, str]:
    """Parse listening keys (1-25), reading keys (26-55), ref writing, ref translation."""
    l_keys: dict[int, str] = {}
    r_keys: dict[int, str] = {}
    lines = [strip_control_chars(l).strip() for l in text.splitlines()]

    def store_key(qn: int, letter: str) -> None:
        if 1 <= qn <= 25 and letter in "ABCD":
            l_keys.setdefault(qn, letter)
        elif 26 <= qn <= 35 and letter in "ABCDEFGHIJKLMNO":
            r_keys.setdefault(qn, letter)
        elif 36 <= qn <= 45 and letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
            r_keys.setdefault(qn, letter)
        elif 46 <= qn <= 55 and letter in "ABCD":
            r_keys.setdefault(qn, letter)

    # 1. Range compact lines: [1-5] CABDA or {11-15] DAABA or 1-5: C B A D B
    range_re = re.compile(r"[\[\{]?\s*(\d{1,2})\s*[-–—]\s*(\d{1,2})\s*[\]\}]?\s*[:：]?\s*([A-Oa-o\s]{3,})")
    for ln in lines:
        for m in range_re.finditer(ln):
            s_num, e_num = int(m.group(1)), int(m.group(2))
            letters = re.sub(r"\s+", "", m.group(3)).upper()
            if e_num >= s_num and len(letters) == (e_num - s_num + 1):
                for idx, ch in enumerate(letters):
                    store_key(s_num + idx, ch)

    # 2. Column tables: row of numbers followed by row of letters (e.g. 2024.06, 2024.12, 2025.06)
    pending_nums: list[int] | None = None
    compact_nums: list[int] = []
    compact_lets: list[str] = []
    for ln in lines:
        if re.match(r"^\d{1,2}(?:\s+\d{1,2}){2,}$", ln):
            pending_nums = [int(x) for x in ln.split()]
            continue
        if pending_nums and re.match(r"^[A-O](?:\s+[A-O]){2,}$", ln, re.I):
            lets = ln.upper().split()
            if len(lets) == len(pending_nums):
                for qn, ch in zip(pending_nums, lets):
                    store_key(qn, ch)
            pending_nums = None
            continue
        # PyMuPDF often splits each table cell onto its own line: "1\n2\n...\n13\nB\nA\n..."
        if re.match(r"^\d{1,2}$", ln):
            qn = int(ln)
            if 1 <= qn <= 55:
                compact_nums.append(qn)
                continue
        if compact_nums and re.match(r"^[A-O]$", ln, re.I):
            compact_lets.append(ln.upper())
            if len(compact_lets) == len(compact_nums):
                for qn, ch in zip(compact_nums, compact_lets):
                    store_key(qn, ch)
                compact_nums.clear()
                compact_lets.clear()
            continue
        if compact_nums and len(compact_lets) != len(compact_nums):
            compact_nums.clear()
            compact_lets.clear()

    # 3. Direct inline keys: "1. C", "26.【答案】M", "35、【答案】E)", "49.【正确答案】A"
    inline_re = re.compile(
        r"(?:^|\s)(\d{1,2})\s*[\.．、\)]?\s*(?:【(?:正确)?答案】|答案\s*[:：]|\[答案\])?\s*\[?([A-O])\]?(?=\s|$|\)|）|。|,|\.|;)"
    )
    for ln in lines:
        if re.search(r"[A-O]\)\s*[a-z]{2,}.*[A-O]\)\s*[a-z]{2,}", ln):
            continue
        for m in inline_re.finditer(ln):
            qn = int(m.group(1))
            ch = m.group(2).upper()
            if 1 <= qn <= 55:
                # Guard against question text like "1. How..."
                if re.match(rf"^\s*{qn}\s*[\.．、]\s*(?:【|\[?{ch}\]?(?:\s|$|\)|）|。))", ln) or (
                    f"{qn}." in ln and len(ln) < 80
                ):
                    store_key(qn, ch)

    # 4. Per-question prose block scanner (2016.06_3, 2017.12, 2018.06, 2019.06_3, 2019.12, 2023.06, 2023.12)
    cur_q: int | None = None
    for i, ln in enumerate(lines):
        mq = re.match(r"^(?:Q\s*(\d{1,2})\s*[:：]|(\d{1,2})\s*[\.．、](?!\d))\s*(.*)$", ln)
        if mq:
            qn = int(mq.group(1) or mq.group(2))
            if 1 <= qn <= 55:
                cur_q = qn
                rest = mq.group(3).strip()
                m_ans = re.search(r"^(?:【(?:正确)?答案】\s*)?\[?([A-O])\]?(?:\s*[\)\.．、。]|$)", rest)
                if m_ans:
                    store_key(cur_q, m_ans.group(1))
                continue
        if cur_q is not None:
            for pat in (
                r"(?:【(?:正确)?答案】|答案\s*[:：]|\[答案解析\s*\])\s*\[?([A-O])\]?",
                r"(?:因此|故)[,，]?\s*(?:正确)?答案为\s*\[?([A-O])\]?",
                r"故\s*([A-O])\s*项为正确答案",
                r"选\s*([A-O])\s*(?:段|项)?\s*[。.]?$",
                r"^([A-O])\s*[）\)]\s*【(?:精析|解析)】",
            ):
                ma = re.search(pat, ln)
                if ma:
                    store_key(cur_q, ma.group(1).upper())
                    break

    ref_w = extract_reference_block(lines, kind="writing")
    ref_t = extract_reference_block(lines, kind="translation")
    return l_keys, r_keys, ref_w, ref_t


def extract_reference_block(lines: list[str], kind: str) -> str:
    """Extract reference essay or translation prose from answer lines."""
    if kind == "writing":
        start_re = re.compile(r"^(?:【?(?:参考|高分)范文】?|范文\s*[:：]|Suggested\s+Version)\s*$", re.I)
        stop_re = re.compile(
            r"^(?:Part\s*(?:II|2)|【?(?:亮点|精彩)?点评|结构框图|\[?1[-–]5\]?|1\s*[\.．、]|Listening)",
            re.I,
        )
    else:
        start_re = re.compile(r"^(?:【?翻译?参考译文】?|参考译文\s*[:：]|Part\s*(?:IV|4)\s*Translation)\s*$", re.I)
        stop_re = re.compile(
            r"^(?:【?(?:难点|词汇|解析|点评)|20\d{2}[-年]|===)",
            re.I,
        )

    collecting = False
    collected: list[str] = []
    for ln in lines:
        if not collecting:
            if start_re.match(ln):
                collecting = True
            continue
        if stop_re.match(ln):
            break
        if re.match(r"^(?:Translation|参考译文\s*[:：]|范文\s*[:：])$", ln, re.I):
            continue
        if not ln:
            continue
        # Keep predominantly English prose (strip inline [1] / ① markers)
        if re.search(r"[\u4e00-\u9fff]{4,}", ln):
            if collected:
                break
            continue
        cleaned = re.sub(r"[【\[]\d+[】\]]|[①②③④⑤⑥⑦⑧⑨⑩]", "", ln).strip()
        if cleaned:
            collected.append(cleaned)
        if len(" ".join(collected)) > 2600:
            break
    return join_wrapped(collected)


def parse_md_answers(md_path: Path, set_num: int) -> tuple[dict[int, str], dict[int, str], str, str]:
    """Parse 2026.06-style markdown answer file for a specific set."""
    text = md_path.read_text(encoding="utf-8")
    l_keys: dict[int, str] = {}
    r_keys: dict[int, str] = {}
    set_tag = f"第 {set_num} 套"

    for ln in text.splitlines():
        if not ln.startswith("|") or set_tag not in ln:
            continue
        cells = [c.strip() for c in ln.strip("|").split("|")]
        if len(cells) >= 6:
            # Listening 5x5 or Reading 6x5
            first_group = re.sub(r"\s+", "", cells[1])
            if len(cells) == 6 and len(first_group) == 5:
                for gi in range(5):
                    lets = re.sub(r"\s+", "", cells[1 + gi]).upper()
                    for oi, ch in enumerate(lets):
                        l_keys[gi * 5 + oi + 1] = ch
            elif len(cells) == 7 and len(first_group) == 5:
                for gi in range(6):
                    lets = re.sub(r"\s+", "", cells[1 + gi]).upper()
                    for oi, ch in enumerate(lets):
                        r_keys[26 + gi * 5 + oi] = ch

    ref_w = ""
    ref_t = ""
    sec_m = re.search(
        rf"##\s*{re.escape(set_tag)}[：:].*?(?=\n##\s*(?:第\s*\d+\s*套|核对来源)|\Z)",
        text,
        re.S,
    )
    if sec_m:
        block = sec_m.group(0)
        wm = re.search(r"###\s*写作[：:][^\n]*\n+(.*?)(?=\n###\s*翻译|\Z)", block, re.S)
        tm = re.search(r"###\s*翻译[：:][^\n]*\n+(.*?)(?=\Z)", block, re.S)
        if wm:
            ref_w = re.sub(r"\n{2,}", "\n\n", wm.group(1).strip())
        if tm:
            ref_t = re.sub(r"\n{2,}", "\n\n", tm.group(1).strip())
    return l_keys, r_keys, ref_w, ref_t


def has_usable_pdf_text(pdf_path: Path) -> tuple[bool, str]:
    doc = pymupdf.open(pdf_path)
    text = "\n".join(pg.get_text("text") for pg in doc)
    if len(text.strip()) < 200:
        return False, text
    normal = sum(
        1
        for c in text
        if c.isalnum()
        or c.isspace()
        or "\u4e00" <= c <= "\u9fff"
        or c in ".,;:!?()[]【】（）'\"-—/：、"
    )
    if normal / max(1, len(text)) < 0.85:
        return False, text
    return True, text


def resolve_answers(
    spec: PaperSpec, skip_missing_ocr: bool
) -> tuple[dict[int, str], dict[int, str], str, str, str, list[str]]:
    """Resolve answer keys & reference texts across md, searchable PDF, OCR cache, and embedded KEYS."""
    l_keys: dict[int, str] = {}
    r_keys: dict[int, str] = {}
    ref_w = ""
    ref_t = ""
    source_labels: list[str] = []
    warnings: list[str] = []

    def merge_from(lk: dict[int, str], rk: dict[int, str], rw: str, rt: str, label: str) -> None:
        nonlocal ref_w, ref_t
        added = False
        for k, v in lk.items():
            if k not in l_keys:
                l_keys[k] = v
                added = True
        for k, v in rk.items():
            if k not in r_keys:
                r_keys[k] = v
                added = True
        if rw and not ref_w:
            ref_w = rw
            added = True
        if rt and not ref_t:
            ref_t = rt
            added = True
        if added and label not in source_labels:
            source_labels.append(label)

    # 1. Embedded KEYS in question PDF (2020.07, 2023.03, 2024.06-2025.12)
    q_lines = extract_pdf_lines(spec.pdf_path, spec.page_range)
    q_parts = split_major_parts(q_lines)
    if q_parts["keys"]:
        lk, rk, rw, rt = parse_answers_text("\n".join(q_parts["keys"]))
        merge_from(lk, rk, rw, rt, f"embedded:{spec.pdf_path.name}")

    # 2. Candidate answer files (.md, searchable .pdf, .docx)
    for cand in spec.answer_candidates:
        ext = cand.suffix.lower()
        if ext == ".md":
            lk, rk, rw, rt = parse_md_answers(cand, spec.set_num)
            merge_from(lk, rk, rw, rt, f"CET46-Resources/{cand.name}")
        elif ext == ".pdf":
            ok, txt = has_usable_pdf_text(cand)
            if ok:
                lk, rk, rw, rt = parse_answers_text(txt)
                merge_from(lk, rk, rw, rt, f"CET46-Resources/{cand.name}")
        elif ext == ".docx":
            dtxt = "\n".join(extract_docx_lines(cand))
            lk, rk, rw, rt = parse_answers_text(dtxt)
            merge_from(lk, rk, rw, rt, f"CET46-Resources/{cand.name}")

    # 3. OCR cache (.ocr.txt)
    if spec.ocr_txt_path and spec.ocr_txt_path.exists():
        otxt = spec.ocr_txt_path.read_text(encoding="utf-8", errors="ignore")
        lk, rk, rw, rt = parse_answers_text(otxt)
        merge_from(lk, rk, rw, rt, f"ocr:{spec.ocr_txt_path.name}")
    elif not spec.is_delta_wt and len(r_keys) < 30:
        msg = f"missing_ocr_or_keys: reading={len(r_keys)}/30 listening={len(l_keys)}/25"
        if skip_missing_ocr:
            warnings.append(msg)
        else:
            warnings.append(msg)

    # Keys verified directly from source answer PDF page images where RapidOCR dropped boxed/edge glyphs.
    ocr_fallback_keys: dict[str, tuple[dict[int, str], dict[int, str]]] = {
        "2017_06_1": ({19: "A"}, {}),
        "2018_12_1": ({17: "B"}, {40: "I"}),
        "2018_12_3": ({}, {42: "M", 43: "D"}),
        "2019_06_2": ({18: "B"}, {}),
        "2020_09_1": ({21: "D", 23: "B", 24: "C", 25: "C"}, {}),
        "2021_06_2": ({}, {54: "C"}),
        "2021_12_1": ({}, {28: "D"}),
        "2021_12_3": ({}, {54: "C"}),
        "2022_12_1": ({}, {53: "D"}),
    }
    if spec.paper_id in ocr_fallback_keys:
        fb_l, fb_r = ocr_fallback_keys[spec.paper_id]
        for k, v in fb_l.items():
            l_keys.setdefault(k, v)
        for k, v in fb_r.items():
            r_keys.setdefault(k, v)

    src_str = "; ".join(source_labels) if source_labels else "pending_ocr"
    return l_keys, r_keys, ref_w, ref_t, src_str, warnings


def merge_pdf_and_docx(pdf_content: PaperContent, docx_content: PaperContent) -> PaperContent:
    """Merge PDF and DOCX extractions, preferring complete valid structures."""
    merged = PaperContent(
        writing=pdf_content.writing or docx_content.writing,
        translation=pdf_content.translation or docx_content.translation,
        source_mode="pdf+docx",
        listening_mode=pdf_content.listening_mode,
    )

    pdf_l = sum(len(v) for v in pdf_content.listening.values())
    doc_l = sum(len(v) for v in docx_content.listening.values())
    merged.listening = docx_content.listening if doc_l > pdf_l else pdf_content.listening
    if sum(len(v) for v in merged.listening.values()) == 25:
        merged.listening_mode = "standard"

    if len(docx_content.cloze_bank) > len(pdf_content.cloze_bank):
        merged.cloze_bank = docx_content.cloze_bank
        merged.cloze_passage = docx_content.cloze_passage or pdf_content.cloze_passage
    else:
        merged.cloze_bank = pdf_content.cloze_bank
        merged.cloze_passage = pdf_content.cloze_passage or docx_content.cloze_passage

    if len(docx_content.match_passages) > len(pdf_content.match_passages):
        merged.match_passages = docx_content.match_passages
    else:
        merged.match_passages = pdf_content.match_passages

    merged.match_statements = (
        docx_content.match_statements
        if len(docx_content.match_statements) > len(pdf_content.match_statements)
        else pdf_content.match_statements
    )

    doc_c = sum(len(qs) for _, qs in docx_content.careful_passages)
    pdf_c = sum(len(qs) for _, qs in pdf_content.careful_passages)
    merged.careful_passages = (
        docx_content.careful_passages if doc_c > pdf_c else pdf_content.careful_passages
    )
    return merged


def format_questions_lines(questions: list[QuestionItem]) -> list[str]:
    out: list[str] = []
    for q in questions:
        stem = f"{q.num}. {q.stem}".strip() if q.stem else f"{q.num}."
        out.append(stem)
        for opt in ("A", "B", "C", "D"):
            if opt in q.options:
                out.append(f"{opt}) {q.options[opt]}")
    return out


def render_canonical_txt(spec: PaperSpec, content: PaperContent) -> str:
    """Serialize a PaperContent into the canonical Phase 1 .txt schema."""
    blocks: list[str] = []

    meta_lines = [
        "=== META ===",
        f"id: {spec.paper_id}",
        f"title: {spec.title}",
        f"session: {spec.session}",
        f"set: {spec.set_num}",
        "format: modern",
        f"source_mode: {content.source_mode}",
        f"listening_mode: {content.listening_mode}",
    ]
    if content.shared_reading_from:
        meta_lines.append(f"shared_reading_from: {content.shared_reading_from}")
    if spec.bili_bvid:
        meta_lines.append(f"bili_bvid: {spec.bili_bvid}")
    meta_lines.extend(
        [
            f"bili_page: {spec.bili_page}",
            f"answer_source: {content.answer_source}",
        ]
    )
    blocks.append("\n".join(meta_lines))

    blocks.append("=== WRITING ===\n" + content.writing.strip())

    if content.listening_mode == "standard":
        for sec_name in ("Section A", "Section B", "Section C"):
            qs = content.listening.get(sec_name, [])
            blocks.append(f"=== LISTENING:{sec_name} ===\n" + "\n".join(format_questions_lines(qs)))

    if not content.shared_reading_from:
        blocks.append("=== READING:Cloze ===\n" + content.cloze_passage.strip())
        bank_lines = [f"{l}) {w}" for l, w in content.cloze_bank]
        blocks.append("=== READING:ClozeBank ===\n" + "\n".join(bank_lines))
        pass_lines = [f"{l}) {t}" for l, t in content.match_passages]
        blocks.append("=== READING:Match:Passages ===\n" + "\n".join(pass_lines))
        stmt_lines = [f"{n}. {t}" for n, t in content.match_statements]
        blocks.append("=== READING:Match:Statements ===\n" + "\n".join(stmt_lines))
        for idx, (prose, qs) in enumerate(content.careful_passages[:2], start=1):
            sec_lines = [prose.strip(), ""] + format_questions_lines(qs)
            blocks.append(f"=== READING:Careful:Passage {idx} ===\n" + "\n".join(sec_lines).strip())

    blocks.append("=== TRANSLATION ===\n" + content.translation.strip())

    if content.listening_mode == "standard":
        l_lines = [f"{k}: {content.listening_keys[k]}" for k in sorted(content.listening_keys)]
        blocks.append("=== KEYS:Listening ===\n" + "\n".join(l_lines))

    if not content.shared_reading_from:
        r_lines = [f"{k}: {content.reading_keys[k]}" for k in sorted(content.reading_keys)]
        blocks.append("=== KEYS:Reading ===\n" + "\n".join(r_lines))

    if content.ref_writing:
        blocks.append("=== REFERENCE:Writing ===\n" + content.ref_writing.strip())
    if content.ref_translation:
        blocks.append("=== REFERENCE:Translation ===\n" + content.ref_translation.strip())

    return "\n\n".join(blocks).rstrip() + "\n"


def build_single_paper(
    spec: PaperSpec,
    skip_missing_ocr: bool,
    cache_root: Path = DEFAULT_CACHE_ROOT,
) -> PaperContent:
    pdf_lines = extract_pdf_lines(spec.pdf_path, spec.page_range)
    if spec.session == "2019.12" and spec.docx_path and spec.docx_path.exists():
        docx_lines = extract_docx_lines(spec.docx_path)
        content = extract_paper_from_lines(docx_lines)
        content.source_mode = "docx"
    elif spec.is_delta_wt:
        parts = split_major_parts(pdf_lines)
        content = PaperContent(
            writing=clean_writing(parts["writing"]),
            translation=clean_translation(parts["translation"]),
            source_mode="pdf",
            listening_mode="standard",
            shared_reading_from=spec.shared_source_id,
            shared_listening_from=spec.shared_source_id,
        )
    else:
        pdf_content = extract_paper_from_lines(pdf_lines)
        if spec.docx_path and spec.docx_path.exists():
            docx_lines = extract_docx_lines(spec.docx_path)
            docx_content = extract_paper_from_lines(docx_lines)
            content = merge_pdf_and_docx(pdf_content, docx_content)
        else:
            content = pdf_content
            content.source_mode = "pdf"

        if spec.paper_id in ("2021_06_1", "2021_06_2", "2021_06_3"):
            rep_file = cache_root / "ocr" / "2021_06_repair.json"
            if rep_file.exists():
                rep_pages = json.loads(rep_file.read_text(encoding="utf-8")).get(spec.paper_id, {})
                rep_lines = [ln for pg in sorted(rep_pages, key=int) for ln in rep_pages[pg]]
                # Extract Cloze from 'passage with ten' up to 'Section B'
                c_start = next((i for i, l in enumerate(rep_lines) if "passage with ten" in l.lower()), -1)
                if c_start >= 0:
                    c_end = next((i for i in range(c_start + 1, len(rep_lines)) if re.match(r"^\s*Section\s*B\b", rep_lines[i], re.I)), len(rep_lines))
                    cp, cb = parse_cloze(rep_lines[c_start:c_end])
                    if cp:
                        content.cloze_passage = cp
                    if len(cb) >= len(content.cloze_bank):
                        content.cloze_bank = cb
                # Extract Translation from last 'Translation' header to end
                t_start = next((i for i in range(len(rep_lines) - 1, -1, -1) if re.match(r"^\s*(?:Part\s*(?:IV|4)?\s*)?Translation\b", rep_lines[i], re.I)), -1)
                if t_start >= 0:
                    tr = clean_translation(rep_lines[t_start + 1 :])
                    if tr:
                        content.translation = tr
        if spec.paper_id == "2022_12_3" and all(l != "H" for l, _ in content.cloze_bank):
            content.cloze_bank = sorted([*content.cloze_bank, ("H", "nationally")], key=lambda x: x[0])

        shared_set = question_fixes.is_shared_listening_notice(pdf_lines)
        total_l = sum(len(v) for v in content.listening.values())
        if shared_set:
            content.listening_mode = "standard"
            content.listening = {}
            content.shared_listening_from = f"{spec.session.replace('.', '_')}_{shared_set}"
        elif total_l == 25:
            content.listening_mode = "standard"
        elif total_l == 0:
            content.listening_mode = "none"
        else:
            content.listening_mode = "standard"
            content.warnings.append(f"partial_listening:{total_l}/25")

    l_keys, r_keys, ref_w, ref_t, ans_src, ans_warns = resolve_answers(spec, skip_missing_ocr)
    content.listening_keys = l_keys
    content.reading_keys = r_keys
    content.ref_writing = ref_w
    content.ref_translation = ref_t
    content.answer_source = ans_src
    content.warnings.extend(ans_warns)
    return content


def _inline_shared_listening(
    built: list[tuple[PaperSpec, PaperContent]],
) -> list[tuple[PaperSpec, PaperContent]]:
    by_id: dict[str, tuple[PaperSpec, PaperContent]] = {
        spec.paper_id: (spec, content) for spec, content in built
    }

    def resolve_target(paper_id: str) -> tuple[PaperSpec, PaperContent] | None:
        seen: set[str] = set()
        cur = paper_id
        while cur in by_id and cur not in seen:
            seen.add(cur)
            t_spec, t_content = by_id[cur]
            if not t_content.shared_listening_from:
                return t_spec, t_content
            cur = t_content.shared_listening_from
        return None

    out: list[tuple[PaperSpec, PaperContent]] = []
    for spec, content in built:
        target_id = content.shared_listening_from
        if target_id:
            resolved = resolve_target(target_id)
            if resolved is not None:
                t_spec, t_content = resolved
                content.listening = {
                    sec: [
                        QuestionItem(num=q.num, stem=q.stem, options=dict(q.options))
                        for q in qs
                    ]
                    for sec, qs in t_content.listening.items()
                }
                if len(content.listening_keys) < 25 and t_content.listening_keys:
                    content.listening_keys = dict(t_content.listening_keys)
                if spec.bili_page == "none" and t_spec.bili_page != "none":
                    spec = replace(spec, bili_page=t_spec.bili_page)
        out.append((spec, content))
    return out


def merge_index_entries(
    existing: list[dict[str, object]],
    rebuilt: list[dict[str, object]],
) -> list[dict[str, object]]:
    """Keep entries from a previous full index that this partial build did not touch."""
    rebuilt_ids = {str(entry.get("id", "")) for entry in rebuilt}
    merged = [
        entry for entry in existing if str(entry.get("id", "")) not in rebuilt_ids
    ]
    merged.extend(rebuilt)
    return sorted(merged, key=lambda entry: str(entry.get("id", "")))


def _derive_keys_state(listening_count: int, reading_count: int) -> str:
    """Return ``full``/``partial``/``none`` from key counts."""
    if listening_count == 0 and reading_count == 0:
        return "none"
    if listening_count == 25 and reading_count == 30:
        return "full"
    return "partial"


def run_build(args: argparse.Namespace) -> int:
    bili_parts = load_bili_parts(Path(args.bili_parts))
    sess_filter = {s.strip() for s in args.sessions.split(",") if s.strip()} if args.sessions else None
    cache_root = Path(args.cache_root)
    specs = discover_paper_specs(
        Path(args.papers_root),
        Path(args.sparse_root),
        cache_root,
        bili_parts,
        sess_filter,
    )

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    built = [
        (
            spec,
            build_single_paper(
                spec,
                skip_missing_ocr=args.skip_missing_ocr,
                cache_root=cache_root,
            ),
        )
        for spec in specs
    ]
    built = _inline_shared_listening(built)

    index_entries: list[dict[str, object]] = []
    for spec, content in built:
        folder = spec.session.replace(".", "_")
        rel_path = f"{folder}/{spec.paper_id}.txt"
        atomic_write_text(out_dir / rel_path, render_canonical_txt(spec, content))
        entry: dict[str, object] = {
            "id": spec.paper_id,
            "title": spec.title,
            "session": spec.session,
            "set": spec.set_num,
            "format": "modern",
            "source_mode": content.source_mode,
            "listening_mode": content.listening_mode,
            "shared_reading_from": content.shared_reading_from,
            "bili_page": spec.bili_page,
        }
        if spec.bili_bvid:
            entry["bili_bvid"] = spec.bili_bvid
        entry.update(
            {
                "answer_source": content.answer_source,
                "listening_keys_count": len(content.listening_keys),
                "reading_keys_count": len(content.reading_keys),
                # ``has_*_keys`` is "any key present"; completeness is
                # reported separately via ``keys_state``.
                "has_listening_keys": len(content.listening_keys) > 0,
                "has_reading_keys": len(content.reading_keys) > 0,
                "keys_state": _derive_keys_state(
                    len(content.listening_keys), len(content.reading_keys)
                ),
                "has_ref_writing": bool(content.ref_writing),
                "has_ref_translation": bool(content.ref_translation),
                "path": rel_path,
                "warnings": content.warnings,
            }
        )
        index_entries.append(entry)

    if args.sessions:
        index_path = out_dir / "papers_index.json"
        if index_path.exists():
            existing = json.loads(index_path.read_text(encoding="utf-8"))
            if isinstance(existing, list):
                index_entries = merge_index_entries(existing, index_entries)

    atomic_write_text(
        out_dir / "papers_index.json",
        json.dumps(index_entries, ensure_ascii=False, indent=2) + "\n",
    )
    print(f"Built {len(index_entries)} papers into {out_dir}")
    pending = sum(1 for e in index_entries if e["warnings"])
    if pending:
        print(f"Papers with warnings/pending OCR: {pending}")
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Build canonical AK-CET .txt corpus (2016.06-2026.06).")
    p.add_argument("--papers-root", default=str(DEFAULT_PAPERS_ROOT))
    p.add_argument("--sparse-root", default=str(DEFAULT_SPARSE_ROOT))
    p.add_argument("--cache-root", default=str(DEFAULT_CACHE_ROOT))
    p.add_argument("--bili-parts", default=str(DEFAULT_BILI_PARTS_PATH))
    p.add_argument("--out-dir", default=str(DEFAULT_OUT_DIR))
    p.add_argument("--sessions", default="", help="Comma-separated sessions filter, e.g. 2016.06,2026.06")
    p.add_argument("--skip-missing-ocr", action="store_true")
    return p.parse_args(argv)


if __name__ == "__main__":
    raise SystemExit(run_build(parse_args()))
