"""Answer-text extractor (v2).

Robust parser for CET-4 answer/explanation OCR text. Extracts:

* ``l_keys``  - listening answer key, question numbers 1-25
* ``r_keys``  - reading answer key, question numbers 26-55
* ``ref_w``   - reference writing essay prose
* ``ref_t``   - reference translation prose

This is ``parse_answers_text`` from
``ak-cet/tools/paper-pipeline/build_corpus.py`` extended with the missing
OCR patterns (range dash variants, wrapped-line joining, explanation header
variants, and the many answer phrasing variants found across papers).
"""

from __future__ import annotations

import re


def strip_control_chars(s: str) -> str:
    """Remove non-printable control characters that OCR occasionally emits."""
    return re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", "", s)


def join_wrapped(parts: list[str]) -> str:
    """Join wrapped prose fragments, repairing hyphenated line breaks."""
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


# ---------------------------------------------------------------------------
# Reference prose extraction (writing / translation)
# ---------------------------------------------------------------------------
def extract_reference_block(lines: list[str], kind: str) -> str:
    """Extract reference essay or translation prose from answer lines."""
    if kind == "writing":
        start_re = re.compile(
            r"^(?:【?(?:(?:参考|高分)?范文)】?|范文\s*[:：]|Suggested\s+Version)\s*$", re.I
        )
        stop_re = re.compile(
            r"^(?:Part\s*(?:II|2)|【?(?:亮点|精彩)?点评|结构框图|\[?1[-–—]5\]?|1\s*[\.．、]|Listening)",
            re.I,
        )
    else:
        start_re = re.compile(
            r"^(?:【?翻译?参考译文】?|参考译文\s*[:：]|Part\s*(?:IV|4)\s*Translation)\s*$", re.I
        )
        stop_re = re.compile(
            r"^(?:【?(?:难点|词汇|解析|点评)|20\d{2}[-年]|===)", re.I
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
        # Keep predominantly English prose (strip inline [1] / (1) markers)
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


# ---------------------------------------------------------------------------
# Answer key parsing
# ---------------------------------------------------------------------------
# Answer phrasing variants seen across CET-4 answer files.  Each pattern MUST
# expose the answer letter in group(1).
_ANSWER_PATTERNS = [
    # 【答案】A  /  【答案】D】  /  【答案】[G]  /  【答案】B)  /  [答案]C
    # Tolerates the stray closing bracket typo (``D】``/``B】``/``K】``) and the
    # bracketed segment letter (``[G]``) used by the 2019.06 Match section.
    r"[【\[［]\s*(?:正确)?答案\s*[】\]］]\s*[\[［]?\s*([A-Oa-o])\s*[\]】\)\）]?",
    # 【正确答案】D / [正确答案] A / bare 正确答案D (separate line, e.g. 2016.06 Match)
    r"(?:【|\[)?\s*正确答案\s*(?:】|\])?\s*[\[［]?\s*([A-Oa-o])\s*[\]】\)\）]?",
    # 【答案解析】A  /  [答案解析] A  /  ［答案解析］G  /  bare 答案解析C
    r"[【\[［]?\s*答案解析\s*[】\]］]?\s*\[?([A-Oa-o])\]?",
    # 因此，答案为C  /  故答案选D  /  正确答案是A  /  答案为 B
    r"(?:因此|故|所以)?\s*[,，]?\s*(?:正确)?答案(?:是|为|选)\s*\[?([A-Oa-o])\]?\s*(?:项|）|\))?",
    # 故 A 项为正确答案
    r"故\s*([A-Oa-o])\s*项\s*为正确答案",
    # 选 A 项
    r"选\s*([A-Oa-o])\s*项",
    # 选项 A 与文章/原文/对话/听力/题干 内容一致
    r"选项\s*([A-Oa-o])\s*与(?:文章|原文|对话|听力|题干)?内容一致",
    # A 项与此信息/原文/文章一致
    r"([A-Oa-o])\s*项与(?:此信息|原文|文章)一致",
    # A 项为此信息一致 / D 项为此信息一致
    r"([A-Oa-o])\s*项为此信息一致",
    # 所以答案为 A 项 / 所以答案是 D 项
    r"所以答案[为是]\s*([A-Da-d])\s*项",
    # 因此确定本题答案为 A） / 由此确定答案为 C)
    r"(?:因此|所以)?\s*[,，]?\s*(?:确定)?(?:本题)?答案为\s*\[?([A-Oa-o])\]?\s*[）\)]?",
    # generic 答案为 X
    r"答案(?:为|是|选)\s*\[?([A-Oa-o])\]?\s*[）\)]?",
    # X）【语法判断】 / X）【精析】 / B】【精析】 / D【精析】
    r"^([A-Oa-o])\s*[）\)】]?\s*【(?:语法判断|语法|精析|解析|考点)",
    # standalone answer letter on its own line: "C)" / "（C）" / "D）"
    r"^\s*[（(]?\s*([A-Oa-o])\s*[）)]\s*$",
    # "1. C)" numbered answer line
    r"^\d{1,2}\s*[\.．、]\s*([A-Oa-o])\s*[）)]",
    # 故选项C正确 / 故选 C 项正确 / 故本题选D / 故选C / 只有选项C表达的意思
    r"(?:故|因此|所以)?\s*选项?\s*([A-Oa-o])\s*项?\s*正确",
    r"(?:故|因此|所以)\s*(?:本题)?\s*选\s*([A-Oa-o])(?![A-Za-z])",
    r"只有选项\s*([A-Da-d])\s*表达",
]


def _norm_q_prefix(line: str) -> str:
    """Repair OCR ``Q`` + ``l``/``I`` question-number prefixes.

    ``Ql:`` -> ``1.``, ``Qll:`` -> ``11.``, ``Q2l:`` -> ``21.``, ``Q5 :`` -> ``5.``.
    Applies to a leading ``Q<num>[:：]`` header only.
    """
    m = re.match(r"^Q\s*([0-9Il]{1,2})\s*[:：]", line)
    if m:
        tok = m.group(1)
        fixed = tok.translate(str.maketrans({"I": "1", "l": "1"}))
        return fixed + "." + line[m.end():]
    return line


def _norm_header_line(line: str) -> str:
    """Normalise OCR artefacts in a potential question-header line.

    Repairs common digit mis-reads in the leading question number, e.g.
    ``l1.`` / ``I2.`` / ``4l.`` / ``lo.`` -> ``11.`` / ``12.`` / ``41.`` / ``10.``.
    ``I``/``l`` map to ``1`` and ``O``/``o`` map to ``0``.
    """
    m = re.match(r"^([0-9IlOo]{1,3})(\s*[\.．、:：]+)", line)
    if m:
        tok = m.group(1)
        fixed = tok.translate(str.maketrans({"I": "1", "l": "1", "O": "0", "o": "0"}))
        if fixed.isdigit() and fixed != tok:
            return fixed + m.group(2) + line[m.end():]
    return line


# Embedded question headers that got glued mid-line after OCR column merges,
# e.g. "...research21.Q:What did..." -> split before "21.Q:".
_EMBEDDED_HEADER_RE = re.compile(r"(?=(?<!\d)\d{1,2}\s*[\.．、]\s*Q\s*[:：])")


def _split_embedded_headers(line: str) -> list[str]:
    parts = [p for p in _EMBEDDED_HEADER_RE.split(line) if p]
    return parts if parts else [line]


def parse_answers_text_v2(text: str) -> tuple[dict[int, str], dict[int, str], str, str]:
    """Parse listening keys (1-25), reading keys (26-55), ref writing, ref translation."""
    l_keys: dict[int, str] = {}
    r_keys: dict[int, str] = {}
    # OCR sometimes renders the Match segment label ``[I]`` as ``[1]`` (e.g.
    # 2019.06 Q36 ``【答案】[1]``).  Repair it before scanning.
    text = re.sub(r"【答案】\s*\[\s*[1lI]\s*\]", "【答案】[I]", text)
    lines = [strip_control_chars(l).strip() for l in text.splitlines()]

    def store_key(qn: int, letter: str) -> None:
        letter = letter.upper()
        if 1 <= qn <= 25 and letter in "ABCD":
            l_keys.setdefault(qn, letter)
        elif 26 <= qn <= 35 and letter in "ABCDEFGHIJKLMNO":
            r_keys.setdefault(qn, letter)
        elif 36 <= qn <= 45 and letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
            r_keys.setdefault(qn, letter)
        elif 46 <= qn <= 55 and letter in "ABCD":
            r_keys.setdefault(qn, letter)

    # 1. Range compact lines: [1-5] CABDA / {11-15] DAABA / 1-5: C B A D B
    #    Accept all dash variants including full-width ～ and tilde ~.
    range_re = re.compile(
        r"[\[\{]?\s*(\d{1,2})\s*[-–—~～]\s*(\d{1,2})\s*[\]\}]?\s*[:：]?\s*([A-Oa-o\s]{3,})"
    )
    for ln in lines:
        for m in range_re.finditer(ln):
            s_num, e_num = int(m.group(1)), int(m.group(2))
            letters = re.sub(r"\s+", "", m.group(3)).upper()
            if e_num >= s_num and len(letters) == (e_num - s_num + 1):
                for idx, ch in enumerate(letters):
                    store_key(s_num + idx, ch)

    # 2. Column tables: row of numbers followed by row of letters
    #    (e.g. 2024.06, 2024.12, 2025.06) and PyMuPDF cell-per-line layouts.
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
        # PyMuPDF often splits each table cell onto its own line:
        # "1\n2\n...\n13\nB\nA\n..."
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
                if re.match(
                    rf"^\s*{qn}\s*[\.．、]\s*(?:【|\[?{ch}\]?(?:\s|$|\)|）|。))", ln
                ) or (f"{qn}." in ln and len(ln) < 80):
                    store_key(qn, ch)

    # 4. Per-question prose block scanner.
    #    Supports a 2-line sliding window so wrapped Chinese answer lines such
    #    as "因此，答案\n为C)" / "由此确定本题答案\n为 B" are matched.
    header_re = re.compile(r"^(?:Q\s*)?(\d{1,2})\s*(?:[\.．、:：，,]+|(?=【))\s*(.*)$")
    # Answer placed directly on the header line, e.g. "26.【答案解析】O",
    # "29.答案解析C", "26. F） impact", "3. 【答案】A".
    inline_after_header_re = re.compile(
        r"^(?:【(?:正确)?答案】|[【\[［]?答案解析[】\]］]?|答案解析|答案\s*[:：])?\s*"
        r"\[?([A-Oa-o])\]?(?=\s*[\)）\.．、。】]|\s*$|[\u4e00-\u9fff])"
    )

    scan_lines = [
        _norm_q_prefix(_norm_header_line(part))
        for ln in lines
        for part in _split_embedded_headers(ln)
    ]
    cur_q: int | None = None
    pending_qs: list[int] = []

    def _answered(qn: int | None) -> bool:
        return qn is not None and (qn in l_keys or qn in r_keys)

    def _assign(letter: str) -> None:
        """Store an answer letter, honouring any queued unanswered questions.

        Two-column OCR files interleave question headers so that ``cur_q`` may
        already own an answer while earlier questions are still unanswered.  If
        ``cur_q`` already has an answer, or a queued question is unanswered, the
        earliest pending unanswered question receives the letter instead.
        """
        pending_unans = [q for q in pending_qs if not _answered(q)]
        if _answered(cur_q) or pending_unans:
            if pending_unans:
                target = pending_unans[0]
                try:
                    pending_qs.remove(target)
                except ValueError:
                    pass
                store_key(target, letter)
            elif cur_q is not None:
                store_key(cur_q, letter)
        elif cur_q is not None:
            store_key(cur_q, letter)

    for i, ln in enumerate(scan_lines):
        mq = header_re.match(ln)
        if mq:
            qn = int(mq.group(1))
            if 1 <= qn <= 55:
                # A new header appearing while the previous question is still
                # unanswered means the columns are interleaved: queue the
                # orphaned question so a later explanation line can claim it.
                if (
                    cur_q is not None
                    and qn != cur_q
                    and not _answered(cur_q)
                    and cur_q not in pending_qs
                ):
                    pending_qs.append(cur_q)
                    if len(pending_qs) > 3:
                        pending_qs.pop(0)
                cur_q = qn
                rest = mq.group(2).strip()
                m_ans = inline_after_header_re.search(rest)
                if m_ans:
                    store_key(cur_q, m_ans.group(1))
                    if cur_q in pending_qs:
                        pending_qs.remove(cur_q)
                continue
        if cur_q is not None:
            # Build a 2-line window, but never swallow the next header line.
            nxt = ""
            if i + 1 < len(scan_lines) and not header_re.match(scan_lines[i + 1]):
                nxt = scan_lines[i + 1]
            window = ln + nxt
            for pat in _ANSWER_PATTERNS:
                ma = re.search(pat, ln) or (re.search(pat, window) if nxt else None)
                if ma:
                    _assign(ma.group(1))
                    break

    ref_w = extract_reference_block(lines, kind="writing")
    ref_t = extract_reference_block(lines, kind="translation")
    return l_keys, r_keys, ref_w, ref_t


if __name__ == "__main__":  # tiny manual smoke test
    import sys

    if len(sys.argv) > 1:
        data = open(sys.argv[1], encoding="utf-8", errors="ignore").read()
        l, r, w, t = parse_answers_text_v2(data)
        print("listening:", len(l), sorted(l.items()))
        print("reading:", len(r), sorted(r.items()))
        print("writing chars:", len(w), "translation chars:", len(t))
