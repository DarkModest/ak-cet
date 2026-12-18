"""Reading-section parser fixes for Translation, ClozeBank and Match passages.

This module provides drop-in replacements for the corresponding helpers in
``tools/paper-pipeline/build_corpus.py`` that repair the
OCR artifacts found in several 2020-2022 papers:

* ``split_major_parts_v2``  - recognises ``Part   Translation`` headers that
  carry no Roman numeral (e.g. ``2021_06_1..3``).
* ``parse_cloze_v2``        - reconstructs word-bank pairs from glued / mis-OCR'd
  bank lines (``D) exploring.I) properly``, ``H) pressureM) suspicion``,
  ``QO) word`` and ``HD word``).
* ``normalize_match_para_line`` - repairs a single Match-passage paragraph line
  (``HD ...`` and ``l|1) ...`` markers).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

# ---------------------------------------------------------------------------
# Import the canonical implementation from the paper-pipeline package.
# ---------------------------------------------------------------------------
_PIPELINE_DIR = Path(__file__).resolve().parent
if str(_PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(_PIPELINE_DIR))

_TRANSLATION_HEADER_RE = re.compile(
    r"^\s*Part\s*(?:IV|4|Ⅳ|IN|N)?\s*Translation\b", re.I
)
_TRANSLATION_HEADER_WITH_NUMERAL_RE = re.compile(
    r"^\s*Part\s*(?:IV|4|Ⅳ|IN|N)(?![A-Za-z0-9])", re.I
)


def split_major_parts_v2(lines: list[str]) -> dict[str, list[str]]:
    """Split paper lines into writing/listening/reading/translation/keys buckets.

    Wraps :func:`build_corpus.split_major_parts` after normalising Translation
    headers that lost their Roman numeral during OCR.
    """
    from build_corpus import split_major_parts
    normalised: list[str] = []
    for line in lines:
        if _TRANSLATION_HEADER_RE.match(line) and not _TRANSLATION_HEADER_WITH_NUMERAL_RE.match(
            line
        ):
            # Insert a numeral so the canonical helper recognises the part.
            line = re.sub(r"^(\s*Part)\s*", r"\1 IV ", line, count=1, flags=re.I)
        normalised.append(line)
    return split_major_parts(normalised)


# ---------------------------------------------------------------------------
# Cloze word-bank parsing
# ---------------------------------------------------------------------------
# A bank pair: a single capital letter A-O, a closing bracket and a lowercase
# word.  The leading char may be start-of-string, whitespace, a dot (from a
# previous word's full stop, ``exploring.I)``) or another word character
# (``pressureM)``).  The value must be lowercase so the greedy match stops at the
# next glued capital letter instead of swallowing it.
_CLOZE_PAIR_RE = re.compile(
    r"(?:^|(?<=[\s\.\w]))([A-O0l1\|\]]|I)\s*[\)\）\.\,、]+\s*([A-Za-z](?:(?![A-O]\s*[\)\）])[A-Za-z'’\-])*)"
)
_CLOZE_BANK_LINE_RE = re.compile(r"^\s*(?:[A-O0l1\|\]]|I)\s*[\)\）\.\,、]+\s*[A-Za-z]")
_CLOZE_PAGE_NOISE_RE = re.compile(
    r"^(?:===PAGE \d+===|第\s*\d+\s*页(?:\s*共\s*\d+\s*页)?$)"
)


def _normalize_cloze_line(line: str) -> str:
    """Repair common OCR garble on a cloze word-bank line."""
    # ``QO) word`` -> ``O) word`` (2022_06_2, 2022_12_2).
    line = re.sub(r"QO(\s*[\)\）])", r"O\1", line)
    # ``^HD word`` -> ``H) word`` (2022_12_1, 2022_12_3).
    line = re.sub(r"^HD\s+([a-z][A-Za-z'’\-]*)", r"H) \1", line)
    # ``0)`` -> ``O)`` and ``l|1]`` -> ``I)`` (legacy OCR fixes).
    line = re.sub(r"(^|\s)0(\s*[\)\）\.])", r"\1O\2", line)
    line = re.sub(r"(^|\s)[l\|\]1](\s*[\)\）\.])", r"\1I\2", line)
    # ``DT interaction`` -> ``I) interaction`` (2020_12_3).
    line = re.sub(r"DT\s+([a-z][a-z'’\-]*)", r"I) \1", line)
    # ``T) mostly`` -> ``I) mostly`` (2023_06_2).
    line = re.sub(r"T\)\s*([a-z][a-z'’\-]*)", r"I) \1", line)
    # ``_M) promised`` -> ``M) promised``.
    line = re.sub(r"_([A-O]\))", r"\1", line)
    return line


def _join_wrapped(parts: list[str]) -> str:
    """Minimal local copy of build_corpus.join_wrapped."""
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


def parse_cloze_v2(lines: list[str]) -> tuple[str, list[tuple[str, str]]]:
    """Parse a cloze passage + word bank, tolerating glued/mis-OCR'd bank lines.

    Returns ``(passage, bank)`` where ``bank`` is an ordered list of
    ``(letter, word)`` pairs from ``A`` to ``O``.
    """
    from build_corpus import normalize_cloze_blanks_text, strip_directions

    cleaned = []
    wb_idx = -1
    for l in strip_directions(lines):
        if re.match(r"^===PAGE \d+===$", l):
            continue
        if re.search(r"Word\s*Bank\s*[:：]", l, re.I):
            l = re.sub(r"^.*?Word\s*Bank\s*[:：]\s*", "", l, flags=re.I)
            wb_idx = len(cleaned)
        cleaned.append(_normalize_cloze_line(l))
    cleaned = [
        l
        for l in cleaned
        if not re.match(
            r"^(?:Section\s*A|Part\s*(?:III|3)|Reading\s+Comprehension)\b", l, re.I
        )
    ]
    if wb_idx >= len(cleaned):
        wb_idx = -1

    bank_map: dict[str, str] = {}
    bank_start = -1
    if wb_idx >= 0:
        bank_lines = []
        for line in cleaned[wb_idx:]:
            if (re.search(r"[\u4e00-\u9fff]", line)
                    or re.match(r"^(?:Section|Passage)\b", line, re.I)):
                break
            bank_lines.append(line)
        bank_start = wb_idx
        bank_blob = " ".join(bank_lines)
        for m in _CLOZE_PAIR_RE.finditer(bank_blob):
            bank_map.setdefault(m.group(1), m.group(2))
    else:
        last_bank = next(
            (i for i in range(len(cleaned) - 1, -1, -1) if _CLOZE_BANK_LINE_RE.match(cleaned[i])),
            -1,
        )
        if last_bank >= 0:
            bank_start = last_bank
            while bank_start > 0 and (
                _CLOZE_BANK_LINE_RE.match(cleaned[bank_start - 1])
                or _CLOZE_PAGE_NOISE_RE.match(cleaned[bank_start - 1])
            ):
                bank_start -= 1
            bank_blob = " ".join(
                line for line in cleaned[bank_start : last_bank + 1]
                if not _CLOZE_PAGE_NOISE_RE.match(line)
            )
            for m in _CLOZE_PAIR_RE.finditer(bank_blob):
                bank_map.setdefault(m.group(1), m.group(2))

    passage_lines = cleaned[:bank_start] if bank_start >= 0 else cleaned
    passage = normalize_cloze_blanks_text(normalize_cloze_blanks_v2(_join_wrapped(passage_lines)))
    if passage.count("[30]") > 1 and "[35]" not in passage:
        idx = passage.rfind("[30]")
        passage = passage[:idx] + "[35]" + passage[idx + 4 :]
    bank = [
        (chr(c), bank_map[chr(c)])
        for c in range(ord("A"), ord("O") + 1)
        if chr(c) in bank_map
    ]
    return passage, bank


# ---------------------------------------------------------------------------
# Cloze blank-marker normalisation
# ---------------------------------------------------------------------------
def normalize_cloze_blanks_v2(text: str) -> str:
    """Normalise OCR'd cloze blank markers into ``[NN]`` form."""
    # ``(29_______`` (missing closing paren) -> ``[29] `` (2017_06_1).
    text = re.sub(r"\((\d+)_+", r"[\1] ", text)
    # ``e29`` -> ``[29]`` (2021_06_1).
    text = re.sub(r"e(2[6-9]|3[0-5])\b", r"[\1]", text)
    # ``ä27，`` -> ``[27] `` (2021_06_2).
    text = re.sub(r"ä(2[6-9]|3[0-5])[，,]?", r"[\1] ", text)
    # ``28_`` / ``31_`` / ``33_`` / ``27_`` / ``··30___`` / ``32_·__`` -> ``[NN] ``.
    text = re.sub(r"[·\.]*(2[6-9]|3[0-5])[·_]+", r"[\1] ", text)
    # Specific OCR blank garbles: ``unattractive ol '`` -> ``unattractive [31]``,
    # ``that 39 being`` -> ``that [35] being``.
    text = text.replace("unattractive ol '", "unattractive [31]")
    text = text.replace("that 39 being", "that [35] being")
    text = text.replace("conversations across Britain. and chat", "conversations across Britain. [32] and chat")
    # If [30] appears twice in 2020_09_1 ('complete [30] .'), second is [35].
    if text.count("[30]") > 1 and "[35]" not in text:
        idx = text.rfind("[30]")
        text = text[:idx] + "[35]" + text[idx + 4 :]
    # Collapse multiple spaces.
    text = re.sub(r"\s{2,}", " ", text)
    return text


# ---------------------------------------------------------------------------
# Match (Section B) paragraph-line normalisation
# ---------------------------------------------------------------------------
def normalize_match_stmt_line(line: str) -> str:
    """Repair a single Match-statement marker line.

    * ``AQ). ...``  -> ``40. ...``   (2020_09_2)
    """
    return re.sub(r"AQ\)?\.", "40.", line)


def normalize_match_para_line(line: str) -> str:
    """Repair a single Match-passage paragraph marker line.

    * ``^HD <Capital>``  -> ``H) <Capital>``   (2022_12_1)
    * ``^[l|1]) ...``    -> ``I) ...``          (lower-case L / pipe / digit 1 OCR)
    """
    s = re.sub(r"^HD\)?\s*", "H) ", line)
    s = re.sub(r"^IT\s+([A-Z])", r"I) \1", s)
    s = re.sub(r"^[l\|1]\)\s*", "I) ", s)
    return s
