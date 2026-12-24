"""Strict validator and proofread report generator for AK-CET canonical .txt corpus.

Supports CET-4 (default) and CET-6 via an :class:`ExamProfile` table. The two
levels share reading (26-35 cloze, 36-45 matching, 46-55 careful), writing and
translation rules byte-for-byte; only the listening section layout and the
required META level marker differ, so those live in the profile table.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
import hashlib
import io
import json
import os
from pathlib import Path
import re
import tempfile
import zipfile


from level_profiles import (  # noqa: E402  (same-directory module)
    CET4_PROFILE,
    CET6_PROFILE,
    profile_for,
)


DEFAULT_PAPERS_DIR = Path(__file__).resolve().parents[2] / "papers"
IGNORED_DIRS = frozenset({"raw", "_work"})
REQUIRED_META_FIELDS = (
    "id",
    "title",
    "session",
    "set",
    "format",
    "source_mode",
    "listening_mode",
    "bili_page",
    "answer_source",
)


# Per-level rules live in level_profiles.py so this validator, the CET-6
# builder, and the migration script read the same numbers.  Only the fields
# that differ between levels are there; the shared reading/score rules stay in
# this module.
EXAM_PROFILES = {
    "cet4": CET4_PROFILE,
    "cet6": CET6_PROFILE,
}


def detect_level(
    meta: dict[str, str], index_entry: dict[str, object] | None = None
) -> str:
    """Resolve a paper's level from META (then index), defaulting to cet4."""
    raw = str(
        meta.get("level") or (index_entry or {}).get("level") or ""
    ).strip().lower()
    return "cet6" if raw == "cet6" else "cet4"


@dataclass
class ValidationResult:
    paper_id: str
    session: str
    set_num: int
    listening_mode: str
    shared_reading_from: str | None
    listening_q_count: int = 0
    cloze_blanks_count: int = 0
    cloze_bank_count: int = 0
    match_passages_count: int = 0
    match_statements_count: int = 0
    careful_q_count: int = 0
    l_keys_count: int = 0
    r_keys_count: int = 0
    has_ref_writing: bool = False
    has_ref_translation: bool = False
    level: str = "cet4"
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)


def atomic_write_text(path: Path, text: str) -> None:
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


def parse_sections(text: str) -> dict[str, str]:
    """Parse === HEADER === delimited sections from a canonical .txt file."""
    sections: dict[str, str] = {}
    cur_header: str | None = None
    cur_lines: list[str] = []
    for raw in text.splitlines():
        m = re.match(r"^===\s*(.+?)\s*===$", raw.strip())
        if m:
            if cur_header is not None:
                sections[cur_header] = "\n".join(cur_lines).strip()
            cur_header = m.group(1)
            cur_lines = []
        elif cur_header is not None:
            cur_lines.append(raw)
    if cur_header is not None:
        sections[cur_header] = "\n".join(cur_lines).strip()
    return sections


def parse_meta(meta_body: str) -> dict[str, str]:
    meta: dict[str, str] = {}
    for ln in meta_body.splitlines():
        if ":" not in ln:
            continue
        k, v = ln.split(":", 1)
        meta[k.strip()] = v.strip()
    return meta


def parse_questions_section(body: str) -> dict[int, set[str]]:
    """Return {question_num: {option_letters}} from a question section."""
    found: dict[int, set[str]] = {}
    cur_q: int | None = None
    for ln in body.splitlines():
        s = ln.strip()
        if not s:
            continue
        mq = re.match(r"^(\d{1,2})\.(?:\s|$)", s)
        if mq:
            cur_q = int(mq.group(1))
            found.setdefault(cur_q, set())
            continue
        mo = re.match(r"^([A-D])\)\s*\S", s)
        if mo and cur_q is not None:
            found[cur_q].add(mo.group(1))
    return found


def parse_keys_section(body: str) -> dict[int, str]:
    keys: dict[int, str] = {}
    for ln in body.splitlines():
        m = re.match(r"^(\d{1,2})\s*:\s*([A-Z])$", ln.strip())
        if m:
            keys[int(m.group(1))] = m.group(2)
    return keys


def source_families(answer_source: str) -> list[str]:
    """Return the distinct source families named in an ``answer_source`` string.

    An answer source is a ``+``-joined list of source tags such as
    ``repo_pdf``, ``aron0525_repo``, or ``guojiya_web:<url>``. Several tags can
    belong to the same family (for example two ``guojiya_web:`` answer pages of
    the same site); those collapse to one family so that a same-site multi-URL
    source is not mistaken for a genuinely cross-checked multi-family consensus.
    """
    families: list[str] = []
    for part in answer_source.split("+"):
        part = part.strip()
        if not part:
            continue
        family = part.split(":", 1)[0].strip()
        if family and family not in families:
            families.append(family)
    return families


def answer_source_allowed_error(answer_source: str) -> str | None:
    """Reject a model-inference source that was not independently verified.

    Model inference (``model_inference:<model>``) is an accepted single-source
    family for the CET-6 answer keys, but only when a second model independently
    verified the answer. That verification must be recorded inline in the same
    source string as ``verified_by:gemini-helium`` so the provenance cannot be
    dropped without failing validation. The verifier tag must be its own
    ``+``-delimited token; a substring embedded inside another token (for
    example ``note:verified_by:gemini-helium``) does not count.
    """
    families = source_families(answer_source)
    tokens = {part.strip() for part in answer_source.split("+")}
    if "model_inference" in families and "verified_by:gemini-helium" not in tokens:
        return (
            "answer_source uses model_inference without "
            "verified_by:gemini-helium"
        )
    return None


def _option_pollution_hits(text: str) -> list[str]:
    """Return pollution labels found in an MC option body (A-D).

    These signatures mean the option text was overwritten by a rubric line,
    a question-group instruction, a section direction, or the next
    conversation/passage label. They indicate a data-extraction error: the
    real option text is missing, so the paper must not silently pass.
    """
    hits: list[str] = []
    for label, pat in _OPTION_POLLUTION_PATTERNS:
        if pat.search(text):
            hits.append(label)
    return hits


_OPTION_POLLUTION_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("Answer Sheet", re.compile(r"Answer Sheet")),
    ("mark the corresponding", re.compile(r"mark the corresponding", re.I)),
    ("through the cent", re.compile(r"through the cent", re.I)),
    ("Questions N to M", re.compile(r"Questions?\s+\d+\s+t[o0]\s*\d+")),
    ("Directions:", re.compile(r"Directions:")),
    # Trailing conversation/passage label glued onto the last option of a
    # section (e.g. "... Conversation Two" / "... Passage Two"). Kept because
    # it flags only the six known 2015_06/2015_12 papers with no false hits.
    ("Conversation Two/Passage Two", re.compile(r"(Conversation Two|Passage Two)\s*$")),
]


_OPTION_SECTION_PREFIXES = (
    "LISTENING:Section",
    "READING:Careful:Passage",
)


def _validate_option_pollution(
    res: ValidationResult, sections: dict[str, str]
) -> None:
    """Reject MC option bodies polluted by rubric/direction/group text."""
    for name, body in sections.items():
        if not name.startswith(_OPTION_SECTION_PREFIXES):
            continue
        cur_q: int | None = None
        for raw in body.splitlines():
            s = raw.strip()
            if not s:
                continue
            mq = re.match(r"^(\d{1,2})\.(?:\s|$)", s)
            if mq:
                cur_q = int(mq.group(1))
                continue
            mo = re.match(r"^([A-D])\)\s*(.*)$", s)
            if mo and cur_q is not None:
                hits = _option_pollution_hits(mo.group(2))
                if hits:
                    res.errors.append(
                        f"{name} Q{cur_q} option {mo.group(1)} polluted "
                        f"({', '.join(hits)}): {mo.group(2)[:80]!r}"
                    )


def _validate_listening(
    res: ValidationResult,
    sections: dict[str, str],
    l_mode: str,
    meta: dict[str, str],
    profile: ExamProfile,
) -> None:
    """Validate the listening block against the level's section layout."""
    l_headers = tuple(name for name, _lo, _hi in profile.listening_sections)
    if l_mode != "standard":
        for h in l_headers:
            if h in sections and sections[h].strip():
                res.errors.append(f"Unexpected {h} when listening_mode={l_mode}")
        return

    bili_page = meta.get("bili_page", "").strip()
    if not bili_page.isdigit() or int(bili_page) <= 0:
        res.errors.append(
            f"listening_mode=standard requires positive integer bili_page, got {bili_page!r}"
        )

    all_l_qs: dict[int, set[str]] = {}
    for name, lo, hi in profile.listening_sections:
        if name not in sections:
            res.errors.append(f"Missing section: {name}")
            continue
        parsed = parse_questions_section(sections[name])
        out_of_range = sorted(q for q in parsed if not (lo <= q <= hi))
        if out_of_range:
            res.errors.append(
                f"{name} expects Qs {lo}-{hi}; out-of-range: {out_of_range}"
            )
        all_l_qs.update(parsed)

    allowed = set(l_headers)
    for h in sections:
        if (
            h.startswith("LISTENING:Section")
            and h not in allowed
            and sections[h].strip()
        ):
            res.errors.append(f"Unexpected listening section: {h}")

    res.listening_q_count = len(all_l_qs)
    lo_q, hi_q = profile.listening_q_range
    missing_l = [q for q in range(lo_q, hi_q) if q not in all_l_qs]
    bad_opts_l = [
        q for q in range(lo_q, hi_q) if q in all_l_qs and all_l_qs[q] != {"A", "B", "C", "D"}
    ]
    if missing_l:
        res.errors.append(f"Listening missing Qs: {missing_l}")
    if bad_opts_l:
        res.errors.append(f"Listening incomplete A-D options for Qs: {bad_opts_l}")

    l_keys = parse_keys_section(sections.get("KEYS:Listening", ""))
    res.l_keys_count = len(l_keys)
    missing_lk = [q for q in range(lo_q, hi_q) if l_keys.get(q) not in {"A", "B", "C", "D"}]
    if missing_lk:
        res.errors.append(f"KEYS:Listening missing/invalid Qs: {missing_lk}")


def _validate_reading(
    res: ValidationResult,
    sections: dict[str, str],
    keys_body: str,
) -> None:
    """Validate the reading sections that the paper will actually serve."""
    cloze = sections.get("READING:Cloze", "")
    if "_" in cloze or "＿" in cloze:
        res.errors.append("Cloze passage contains residual underline characters")
    blank_sequence = [int(m) for m in re.findall(r"\[(\d{2})\]", cloze)]
    blank_sequence = [n for n in blank_sequence if 26 <= n <= 35]
    blanks = set(blank_sequence)
    res.cloze_blanks_count = len(blanks)
    if len(blank_sequence) != 10 or len(blanks) != 10:
        missing_b = [n for n in range(26, 36) if n not in blanks]
        duplicated = sorted({n for n in blank_sequence if blank_sequence.count(n) > 1})
        res.errors.append(
            f"Cloze blanks must be 26-35 exactly once; missing={missing_b}, duplicated={duplicated}"
        )

    bank_body = sections.get("READING:ClozeBank", "")
    bank_items: dict[str, str] = {}
    for ln in bank_body.splitlines():
        bm = re.match(r"^([A-O])\)\s*([A-Za-z][A-Za-z'’\-]*)$", ln.strip())
        if bm:
            bank_items[bm.group(1)] = bm.group(2)
    res.cloze_bank_count = len(bank_items)
    expected_bank = [chr(c) for c in range(ord("A"), ord("O") + 1)]
    missing_bank = [c for c in expected_bank if c not in bank_items]
    if missing_bank:
        res.errors.append(f"ClozeBank missing letters: {missing_bank}")
    bad_bank: list[str] = []
    for ln in bank_body.splitlines():
        gm = re.match(r"^([A-O])\)\s*(.*)$", ln.strip())
        if gm is None or not gm.group(2):
            continue
        entry = gm.group(2)
        if not re.fullmatch(r"[A-Za-z][A-Za-z'’\-]*", entry) or len(entry) > 25:
            bad_bank.append(f"{gm.group(1)} (len={len(entry)})")
    if bad_bank:
        res.errors.append(f"ClozeBank corrupted entries: {bad_bank}")

    mp_body = sections.get("READING:Match:Passages", "")
    mp_letters: list[str] = []
    for ln in mp_body.splitlines():
        pm = re.match(r"^([A-Z])\)\s*\S", ln.strip())
        if pm:
            mp_letters.append(pm.group(1))
    res.match_passages_count = len(mp_letters)
    if len(mp_letters) < 9:
        res.errors.append(f"Match:Passages too few paragraphs ({len(mp_letters)})")
    elif mp_letters != [chr(ord("A") + i) for i in range(len(mp_letters))]:
        res.errors.append(f"Match:Passages non-contiguous letters: {mp_letters}")

    ms_body = sections.get("READING:Match:Statements", "")
    ms_nums = {
        int(m.group(1))
        for ln in ms_body.splitlines()
        if (m := re.match(r"^(3[6-9]|4[0-5])\.\s*\S", ln.strip()))
    }
    res.match_statements_count = len(ms_nums)
    if len(ms_nums) != 10:
        res.errors.append(
            f"Match:Statements missing: {[n for n in range(36, 46) if n not in ms_nums]}"
        )

    c_qs: dict[int, set[str]] = {}
    for idx, qrange in ((1, range(46, 51)), (2, range(51, 56))):
        sec_name = f"READING:Careful:Passage {idx}"
        c_body = sections.get(sec_name, "")
        if not c_body:
            res.errors.append(f"Missing {sec_name}")
            continue
        parsed_c = parse_questions_section(c_body)
        c_qs.update(parsed_c)
        first_q_line = next(
            (
                i
                for i, l in enumerate(c_body.splitlines())
                if re.match(r"^\d{2}\.\s", l.strip())
            ),
            0,
        )
        prose = "\n".join(c_body.splitlines()[:first_q_line]).strip()
        if len(prose) < 150:
            res.errors.append(f"{sec_name} prose too short ({len(prose)} chars)")
        missing_cq = [q for q in qrange if q not in parsed_c]
        bad_opts_cq = [
            q for q in qrange if q in parsed_c and parsed_c[q] != {"A", "B", "C", "D"}
        ]
        if missing_cq:
            res.errors.append(f"{sec_name} missing Qs: {missing_cq}")
        if bad_opts_cq:
            res.errors.append(f"{sec_name} incomplete A-D options for Qs: {bad_opts_cq}")
    res.careful_q_count = len(c_qs)

    r_keys = parse_keys_section(keys_body)
    res.r_keys_count = len(r_keys)
    bad_rk: list[int] = []
    for q in range(26, 36):
        if r_keys.get(q) not in set(expected_bank):
            bad_rk.append(q)
    for q in range(36, 46):
        if not r_keys.get(q) or r_keys[q] not in set(mp_letters):
            bad_rk.append(q)
    for q in range(46, 56):
        if r_keys.get(q) not in {"A", "B", "C", "D"}:
            bad_rk.append(q)
    if bad_rk:
        res.errors.append(f"KEYS:Reading missing/invalid Qs: {bad_rk}")

    if res.level == "cet6":
        # Check duplicates across whichever cloze answers are present, so a
        # partially-keyed paper still catches a repeated bank word.
        cloze_answers = [r_keys.get(q) for q in range(26, 36)]
        present_ans = [a for a in cloze_answers if a]
        dup_ans = sorted(
            {a for a in present_ans if present_ans.count(a) > 1}
        )
        if dup_ans:
            res.errors.append(
                "Cloze 26-35 duplicate answer letters: "
                f"{dup_ans} (each bank word is used once)"
            )


def validate_paper_file(
    txt_path: Path,
    all_index_by_id: dict[str, dict[str, object]],
    *,
    index_entry: dict[str, object] | None = None,
    shared_source_sections: dict[str, str] | None = None,
    level: str = "cet4",
) -> ValidationResult:
    text = txt_path.read_text(encoding="utf-8")
    sections = parse_sections(text)
    meta = parse_meta(sections.get("META", ""))
    header_names = [
        m.group(1)
        for raw in text.splitlines()
        if (m := re.match(r"^===\s*(.+?)\s*==$", raw.strip()))
    ]
    duplicate_headers = sorted(
        {h for h in header_names if header_names.count(h) > 1}
    )

    resolved_level = detect_level(meta, index_entry) if level == "auto" else level
    profile = EXAM_PROFILES.get(resolved_level, CET4_PROFILE)

    paper_id = meta.get("id", txt_path.stem)
    session = meta.get("session", "")
    set_num = int(meta["set"]) if meta.get("set", "").isdigit() else 0
    l_mode = meta.get("listening_mode", "")
    shared_reading = meta.get("shared_reading_from")

    res = ValidationResult(
        paper_id=paper_id,
        session=session,
        set_num=set_num,
        listening_mode=l_mode,
        shared_reading_from=shared_reading,
        has_ref_writing=bool(sections.get("REFERENCE:Writing", "").strip()),
        has_ref_translation=bool(sections.get("REFERENCE:Translation", "").strip()),
        level=profile.level,
    )

    if duplicate_headers:
        res.errors.append(f"Duplicate section headers: {duplicate_headers}")

    if index_entry is not None:
        for field in ("id", "title", "session", "set", "listening_mode"):
            indexed = str(index_entry.get(field, "")).strip()
            meta_value = str(meta.get(field, "")).strip()
            if indexed != meta_value:
                res.errors.append(
                    f"Index/META mismatch for {field}: index={indexed!r}, meta={meta_value!r}"
                )

    # 1. META & legacy check
    for req in REQUIRED_META_FIELDS + profile.required_meta:
        if not meta.get(req):
            res.errors.append(f"META missing field: {req}")
    if profile.level_meta_key:
        declared_level = meta.get(profile.level_meta_key, "").strip().lower()
        if declared_level and declared_level != profile.level:
            res.errors.append(
                f"META {profile.level_meta_key} must be {profile.level!r}, got {declared_level!r}"
            )
    if meta.get("format") != "modern":
        res.errors.append(f"Invalid format={meta.get('format')!r} (legacy excluded)")
    if session < profile.session_min or session > profile.session_max:
        res.errors.append(
            f"Session out of range ({profile.session_min}-{profile.session_max}): {session!r}"
        )

    if l_mode not in ("standard", "none"):
        res.errors.append(f"Invalid listening_mode: {l_mode!r}")

    if res.level == "cet6":
        asrc = meta.get("answer_source", "")
        fam_error = answer_source_allowed_error(asrc)
        if fam_error:
            res.errors.append(fam_error)

    if shared_reading:
        if shared_reading not in all_index_by_id:
            res.errors.append(f"shared_reading_from target missing: {shared_reading}")

    # 2. WRITING
    writing = sections.get("WRITING", "")
    if len(writing) < 60 or not re.search(r"[A-Za-z]{4,}", writing):
        res.errors.append(f"WRITING invalid or too short ({len(writing)} chars)")

    # 3. LISTENING
    _validate_listening(res, sections, l_mode, meta, profile)

    # 4. READING (shared papers use the source paper's sections)
    reading_sections = shared_source_sections if shared_source_sections else sections
    reading_keys = sections.get("KEYS:Reading", "")
    if shared_source_sections is not None and not reading_keys.strip():
        reading_keys = shared_source_sections.get("KEYS:Reading", "")
    _validate_reading(res, reading_sections, reading_keys)

    # 4b. Option-text pollution (CET-6 only this round; the same rubric-line
    # defect exists in some CET-4 papers but touching CET-4 data is out of
    # scope and would move its frozen 70/70 gate).
    if res.level == "cet6":
        merged_sections = dict(sections)
        for k, v in reading_sections.items():
            merged_sections.setdefault(k, v)
        _validate_option_pollution(res, merged_sections)

    # 5. TRANSLATION
    trans = sections.get("TRANSLATION", "")
    cjk_count = len(re.findall(r"[\u4e00-\u9fff]", trans))
    if cjk_count < 30:
        res.errors.append(f"TRANSLATION too few CJK chars ({cjk_count})")

    return res


def read_normalized_bytes(path: Path) -> bytes:
    """Read a corpus payload with CRLF collapsed to LF.

    ``core.autocrlf`` rewrites line endings on checkout, so the same corpus
    occupies different byte counts on Windows and Linux. Normalizing here keeps
    the size gate measuring the corpus instead of the local git configuration.
    """
    return path.read_bytes().replace(b"\r\n", b"\n")


def _is_ignored_path(path: Path, root: Path) -> bool:
    """Return True if path resides inside a gitignored scratch directory."""
    return any(part in IGNORED_DIRS for part in path.relative_to(root).parts[:-1])


def compute_zip_bytes(
    papers_dir: Path,
    *,
    entries: list[dict[str, object]] | None = None,
    level: str | None = None,
) -> int:
    """Size of the deployable bundle.

    When ``entries`` is given, only those index entries (and, when ``level`` is
    set, only that level's text) are packed, and the level directory prefix is
    dropped from entry names so the number reflects content, not layout.
    """
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        if entries is not None:
            payload = json.dumps(entries, ensure_ascii=False, indent=2) + "\n"
            zf.writestr("papers_index.json", payload.encode("utf-8"))
        else:
            idx_file = papers_dir / "papers_index.json"
            if idx_file.exists():
                zf.writestr("papers_index.json", read_normalized_bytes(idx_file))
        for p in sorted(papers_dir.rglob("*.txt")):
            if _is_ignored_path(p, papers_dir):
                continue
            rel = p.relative_to(papers_dir).as_posix()
            if level and not rel.startswith(f"{level}/"):
                continue
            if level:
                rel = rel[len(level) + 1 :]
            zf.writestr(rel, read_normalized_bytes(p))
    return len(buf.getvalue())


def render_report(
    results: list[ValidationResult],
    zip_bytes: int,
    index_errors: list[str],
    zip_limit: int,
    duplicate_ids: set[str] | None = None,
) -> str:
    duplicates = duplicate_ids or set()
    countable = [r for r in results if r.paper_id not in duplicates]
    total = len(countable)
    passed = sum(1 for r in countable if not r.errors)
    failed = total - passed
    levels = {r.level for r in results}
    title = (
        "# AK-CET6 Phase 1 Corpus Proofread Report"
        if levels == {"cet6"}
        else "# AK-CET Phase 1 Corpus Proofread Report"
    )
    lines = [
        title,
        "",
        f"- **Total papers validated**: {total}",
        f"- **Passed strict schema**: {passed}",
        f"- **With errors**: {failed}",
        f"- **Duplicates excluded**: {len(duplicates)}",
        f"- **Zip-compressed bundle size**: {zip_bytes:,} bytes ({zip_bytes / (1024 * 1024):.3f} MB / limit {zip_limit / (1024 * 1024):.3f} MB)",
        "",
    ]
    if index_errors:
        lines.append("## Index Errors")
        for err in index_errors:
            lines.append(f"- {err}")
        lines.append("")

    lines.extend(
        [
            "## Per-Paper Summary",
            "",
            "| ID | Listen Mode | Shared Read | L Qs | Cloze | Bank | Match P/S | Careful | Keys L/R | Ref W/T | Status |",
            "|---|---|---|---:|---:|---:|---|---:|---|---|---|",
        ]
    )
    for r in results:
        if r.paper_id in duplicates:
            status = "DUPLICATE"
        else:
            status = "PASS" if not r.errors else f"FAIL ({len(r.errors)})"
        shared = r.shared_reading_from or "-"
        ref_str = f"{'Y' if r.has_ref_writing else '-'}/{'Y' if r.has_ref_translation else '-'}"
        lines.append(
            f"| {r.paper_id} | {r.listening_mode} | {shared} | {r.listening_q_count} | "
            f"{r.cloze_blanks_count}/10 | {r.cloze_bank_count}/15 | "
            f"{r.match_passages_count}/{r.match_statements_count} | {r.careful_q_count}/10 | "
            f"{r.l_keys_count}/{r.r_keys_count} | {ref_str} | {status} |"
        )
    lines.append("")

    with_issues = [r for r in results if r.errors or r.warnings]
    if with_issues:
        lines.append("## Detailed Errors & Warnings")
        lines.append("")
        for r in with_issues:
            lines.append(f"### {r.paper_id}")
            for e in r.errors:
                lines.append(f"- **ERROR**: {e}")
            for w in r.warnings:
                lines.append(f"- **WARN**: {w}")
            lines.append("")

    return "\n".join(lines)


def _contained_paper_path(papers_dir: Path, rel_path: str) -> Path | None:
    """Resolve an index path under papers_dir, rejecting escapes, absolutes, and dirs."""
    raw = rel_path.strip()
    if not raw:
        return None
    path = Path(raw)
    if path.is_absolute():
        return None
    root = papers_dir.resolve()
    try:
        resolved = (root / path).resolve()
    except OSError:
        return None
    if not resolved.is_relative_to(root) or resolved == root:
        return None
    if resolved.exists() and not resolved.is_file():
        return None
    return resolved


def _shared_source_id(
    paper_id: str,
    by_id: dict[str, dict[str, object]],
) -> tuple[str | None, str | None]:
    """Return the terminal paper of a shared-reading chain, or an error."""
    seen: set[str] = set()
    current = paper_id
    while True:
        if current in seen:
            return None, f"Cyclic shared_reading_from chain involving {current}"
        seen.add(current)
        entry = by_id.get(current)
        if entry is None:
            return None, f"shared_reading_from target missing: {current}"
        target = str(entry.get("shared_reading_from") or "").strip()
        if not target:
            return current, None
        current = target


_OBJECTIVE_SECTION_PREFIXES = ("LISTENING:", "READING:")
_PROVENANCE_FILE_PREFIXES = (
    "ocr_answer_analysis",
    "ocr_answer_book",
    "aron0525_repo",
)


def _objective_fingerprint(sections: dict[str, str]) -> str:
    """MD5 of a paper's objective (listening + reading) body, keys excluded."""
    parts = [
        f"{name}\n{body}"
        for name, body in sorted(sections.items())
        if name.startswith(_OBJECTIVE_SECTION_PREFIXES)
    ]
    return hashlib.md5("\n".join(parts).encode("utf-8")).hexdigest()


def _provenance_source_roots() -> list[Path]:
    """Existing source roots used to resolve provenance ``via`` filenames.

    Roots are supplied through the ``CET_SOURCE_ROOTS`` environment variable
    (``os.pathsep``-separated). Machine-specific absolute paths must not be
    hardcoded; a checkout without the raw source corpus leaves this empty and
    the existence check is skipped (see ``_validate_provenance``).
    """
    candidates: list[Path] = []
    env = os.environ.get("CET_SOURCE_ROOTS", "")
    for part in env.split(os.pathsep):
        if part.strip():
            candidates.append(Path(part))
    roots: list[Path] = []
    seen: set[str] = set()
    for cand in candidates:
        if cand.is_dir():
            key = str(cand.resolve())
            if key not in seen:
                seen.add(key)
                roots.append(cand)
    return roots


def _validate_provenance(
    papers_dir: Path, level: str, scope_ids: set[str]
) -> list[str]:
    """Every provenance ``via`` that names a source file must resolve to it.

    Returns index-level errors. When no source root is mounted (e.g. CI without
    the raw corpus) the existence check is skipped rather than failing.
    """
    prov_path = papers_dir / level / "_meta" / "answer_provenance.json"
    if not prov_path.is_file():
        return []
    try:
        prov = json.loads(prov_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"provenance unreadable: {exc}"]
    if not isinstance(prov, dict):
        return ["provenance must be a JSON object"]
    roots = _provenance_source_roots()
    if not roots:
        return []
    errors: list[str] = []
    for pid in sorted(scope_ids):
        entries = prov.get(pid)
        if not isinstance(entries, dict):
            continue
        for q, info in entries.items():
            via = str((info or {}).get("via", "")).strip()
            if not via:
                errors.append(f"{pid} Q{q}: provenance via is empty")
                continue
            prefix, _, tail = via.partition(":")
            name: str | None = None
            if prefix == "aron0525_repo" and tail.endswith(".json"):
                name = Path(tail).name
            elif prefix in ("ocr_answer_book", "ocr_answer_analysis") and tail.strip():
                # These OCR provenance tails are often recorded without a
                # suffix (e.g. ``ocr_answer_book:2016.06_2``), and analysis
                # sources occasionally use a spaced ``YYYY.MM setN`` form.
                # Normalise both shapes to the on-disk ``YYYY.MM_N.txt``.
                base = re.sub(r"\s+set(\d+)$", r"_\1", Path(tail).name)
                if not base.lower().endswith((".txt", ".json")):
                    base += ".txt"
                name = base
            if name is None:
                continue
            if not any((root / name).is_file() for root in roots):
                errors.append(f"{pid} Q{q}: provenance via source missing: {via}")
    return errors


def run_validation(args: argparse.Namespace) -> int:
    papers_dir = Path(args.papers_dir)
    level = getattr(args, "level", "auto")
    index_path = papers_dir / "papers_index.json"
    index_errors: list[str] = []

    if not index_path.exists():
        print(f"ERROR: missing {index_path}")
        return 1

    loaded = json.loads(index_path.read_text(encoding="utf-8"))
    if not isinstance(loaded, list):
        index_errors.append("papers_index.json must contain a list")
        index_data: list[dict[str, object]] = []
    else:
        index_data = [entry for entry in loaded if isinstance(entry, dict)]
        if len(index_data) != len(loaded):
            index_errors.append("papers_index.json contains a non-object entry")
    if not index_data:
        index_errors.append("papers_index.json has no entries")

    # An explicit level lets a mixed-directory index be validated one level at a
    # time; a flat fixture with no level directories is validated whole.
    multi_level = any(
        str(e.get("path", "")).startswith(("cet4/", "cet6/")) for e in index_data
    )

    by_id: dict[str, dict[str, object]] = {}
    indexed_paths: set[str] = set()
    for entry in index_data:
        pid = str(entry.get("id", "")).strip()
        if not pid:
            index_errors.append("Index entry missing id")
            continue
        if pid in by_id:
            index_errors.append(f"Duplicate index id: {pid}")
            continue
        by_id[pid] = entry
        if entry.get("format") != "modern":
            index_errors.append(f"Index contains non-modern entry: {pid}")
        rel_path = str(entry.get("path", "")).strip()
        in_scope = not (
            level in EXAM_PROFILES
            and multi_level
            and not rel_path.startswith(f"{level}/")
        )
        if in_scope:
            entry_level = (
                level
                if level in EXAM_PROFILES
                else str(entry.get("level") or "cet4").strip().lower()
            )
            entry_profile = profile_for(entry_level)
            if str(entry.get("session", "")) < entry_profile.session_min:
                index_errors.append(
                    f"Index contains pre-{entry_profile.session_min} session: {pid}"
                )
        for field in ("title", "session", "set", "listening_mode"):
            if entry.get(field) in (None, ""):
                index_errors.append(f"Index entry {pid} missing required field: {field}")
        if not rel_path:
            index_errors.append(f"Index entry {pid} missing required field: path")
            continue
        if _contained_paper_path(papers_dir, rel_path) is None:
            index_errors.append(f"Index path escapes papers directory: {rel_path}")
            continue
        indexed_paths.add(Path(rel_path).as_posix())

    sections_by_id: dict[str, dict[str, str]] = {}
    for pid, entry in by_id.items():
        rel_path = str(entry.get("path", "")).strip()
        txt_path = _contained_paper_path(papers_dir, rel_path)
        if txt_path is not None and txt_path.exists():
            sections_by_id[pid] = parse_sections(
                txt_path.read_text(encoding="utf-8")
            )

    results: list[ValidationResult] = []
    for entry in index_data:
        if level in EXAM_PROFILES and multi_level and not str(
            entry.get("path", "")
        ).startswith(f"{level}/"):
            continue
        pid = str(entry.get("id", "")).strip()
        rel_path = str(entry.get("path", "")).strip()
        txt_path = _contained_paper_path(papers_dir, rel_path)
        if txt_path is None or not txt_path.exists():
            index_errors.append(f"Index points to missing file: {rel_path}")
            continue
        shared = str(entry.get("shared_reading_from") or "").strip()
        shared_sections: dict[str, str] | None = None
        if shared:
            source_id, chain_error = _shared_source_id(pid, by_id)
            if chain_error is not None:
                index_errors.append(chain_error)
            elif source_id is not None:
                shared_sections = sections_by_id.get(source_id)
                if shared_sections is None:
                    index_errors.append(
                        f"shared_reading_from source file unavailable: {source_id}"
                    )
        res = validate_paper_file(
            txt_path,
            by_id,
            index_entry=entry,
            shared_source_sections=shared_sections,
            level=level,
        )
        for w in entry.get("warnings", []) or []:
            res.warnings.append(str(w))
        results.append(res)

    for txt_path in sorted(papers_dir.rglob("*.txt")):
        if _is_ignored_path(txt_path, papers_dir):
            continue
        rel = txt_path.relative_to(papers_dir).as_posix()
        if level in EXAM_PROFILES and multi_level and not rel.startswith(f"{level}/"):
            continue
        if rel not in indexed_paths:
            index_errors.append(f"Unindexed paper text: {rel}")

    result_ids = {r.paper_id for r in results}
    duplicate_ids = {
        pid
        for pid, entry in by_id.items()
        if pid in result_ids and str(entry.get("duplicate_of") or "").strip()
    }
    for pid in sorted(duplicate_ids):
        target = str(by_id[pid].get("duplicate_of") or "").strip()
        if target == pid:
            index_errors.append(f"{pid}: duplicate_of references itself")
        elif target not in by_id:
            index_errors.append(f"{pid}: duplicate_of target missing: {target}")
        elif target in duplicate_ids:
            index_errors.append(
                f"{pid}: duplicate_of target is also a duplicate: {target}"
            )
        if target in by_id and target != pid:
            src_secs = sections_by_id.get(pid)
            tgt_secs = sections_by_id.get(target)
            if src_secs is not None and tgt_secs is not None:
                if _objective_fingerprint(src_secs) != _objective_fingerprint(tgt_secs):
                    index_errors.append(
                        f"{pid}: duplicate_of objective sections differ from "
                        f"target {target}"
                    )

    fp_groups: dict[str, list[str]] = {}
    for res in results:
        secs = sections_by_id.get(res.paper_id)
        if secs is not None:
            fp_groups.setdefault(_objective_fingerprint(secs), []).append(res.paper_id)
    res_by_id = {r.paper_id: r for r in results}
    for ids in fp_groups.values():
        if len(ids) < 2:
            continue
        for pid in ids:
            if pid in duplicate_ids:
                continue
            peers = sorted(p for p in ids if p != pid)
            res_by_id[pid].warnings.append(
                f"Objective sections identical to {peers} "
                "(possible duplicate; mark duplicate_of)"
            )

    if level == "cet6":
        prov_scope = {r.paper_id for r in results if r.paper_id not in duplicate_ids}
        index_errors.extend(_validate_provenance(papers_dir, "cet6", prov_scope))

    run_profile = EXAM_PROFILES.get(level)
    if run_profile is None:
        zip_limit = max(p.max_zip_bytes for p in EXAM_PROFILES.values())
        zip_bytes = compute_zip_bytes(papers_dir)
    else:
        if multi_level:
            scope_entries = [
                e
                for e in index_data
                if str(e.get("path", "")).strip().startswith(f"{level}/")
            ]
        else:
            scope_entries = [
                e
                for e in index_data
                if str(e.get("level") or "cet4").strip().lower() == level
                or str(e.get("path", "")).strip().startswith(f"{level}/")
            ]
        zip_limit = run_profile.max_zip_bytes
        zip_bytes = compute_zip_bytes(
            papers_dir, entries=scope_entries, level=level
        )
    if zip_bytes >= zip_limit:
        index_errors.append(f"Compressed size {zip_bytes} >= {zip_limit} bytes")

    report = render_report(results, zip_bytes, index_errors, zip_limit, duplicate_ids)
    check_only = bool(getattr(args, "check", False))
    # Level-specific runs must never overwrite another level's report: a CET-6
    # run used to clobber the tracked CET-4 papers/proofread_report.md.
    if level == "cet6":
        report_path = papers_dir / "proofread_report_cet6.md"
    else:
        report_path = papers_dir / "proofread_report.md"
    if not check_only:
        atomic_write_text(report_path, report)

    countable = [r for r in results if r.paper_id not in duplicate_ids]
    total_errors = len(index_errors) + sum(len(r.errors) for r in countable)
    passed = sum(1 for r in countable if not r.errors)
    report_note = (
        f"Report: {report_path}"
        if not check_only
        else "Report write skipped (--check)"
    )
    dup_note = (
        f" ({len(duplicate_ids)} duplicate paper(s) excluded)"
        if duplicate_ids
        else ""
    )
    print(
        f"Validated {len(results)} papers{dup_note}: {passed} passed, "
        f"{len(countable) - passed} with errors, zip={zip_bytes:,} bytes. {report_note}"
    )
    if (getattr(args, "print_errors", False) or args.strict) and total_errors > 0:
        _print_failure_digest(countable, index_errors)
    known_failures = getattr(args, "known_failures", None)
    if args.strict and total_errors > 0:
        if known_failures:
            return _compare_known_failures(known_failures, countable, index_errors)
        return 1
    if known_failures and total_errors == 0:
        print("No strict failures; known-failure baseline is fully satisfied.")
    return 0


def _print_failure_digest(
    results: list[ValidationResult], index_errors: list[str]
) -> None:
    """Print at most the first three errors for each failing paper."""
    failing = [r for r in results if r.errors]
    print(
        f"Validation failures: {len(failing)} paper(s), "
        f"{sum(len(r.errors) for r in failing)} paper error(s), "
        f"{len(index_errors)} index error(s)."
    )
    for err in index_errors:
        print(f"  INDEX: {err}")
    for res in failing:
        print(
            f"  {res.level.upper()} {res.paper_id} (session {res.session}, "
            f"set {res.set_num}): {len(res.errors)} error(s)"
        )
        for message in res.errors[:3]:
            print(f"    - {message}")
        if len(res.errors) > 3:
            print(f"    ... {len(res.errors) - 3} more")


def _load_known_failure_ids(path: str) -> set[str]:
    known: set[str] = set()
    for raw in Path(path).read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].strip()
        if line:
            known.add(line)
    return known


def _compare_known_failures(
    known_failures_path: str,
    results: list[ValidationResult],
    index_errors: list[str],
) -> int:
    """Fail only when strict failures appear outside the known baseline."""
    known = _load_known_failure_ids(known_failures_path)
    failing_ids = {r.paper_id for r in results if r.errors}
    new_failures = sorted(failing_ids - known)
    recovered = sorted(known & (set(r.paper_id for r in results if not r.errors)))
    if index_errors:
        print(
            f"FAIL: {len(index_errors)} index-level error(s) are not covered by "
            f"the known-failure baseline {known_failures_path}."
        )
        return 1
    if recovered:
        print(
            "Note: these known-failure papers now pass; prune them from "
            f"{known_failures_path}: {', '.join(recovered)}"
        )
    if new_failures:
        print(
            f"FAIL: {len(new_failures)} new CET-6 strict failure(s) beyond the "
            f"known baseline {known_failures_path}: {', '.join(new_failures)}"
        )
        return 1
    print(
        f"OK: {len(failing_ids)} known CET-6 strict failure(s) within the "
        f"baseline {known_failures_path}; no new failures."
    )
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Validate canonical AK-CET .txt corpus.")
    p.add_argument("--papers-dir", default=str(DEFAULT_PAPERS_DIR))
    p.add_argument(
        "--level",
        choices=("auto", "cet4", "cet6"),
        default="auto",
        help=(
            "Exam level to validate. 'auto' (default) honours each paper's META "
            "'level' field and treats papers without one as CET-4; 'cet4'/'cet6' "
            "force that level for the whole run."
        ),
    )
    p.add_argument("--strict", action="store_true")
    p.add_argument(
        "--check",
        action="store_true",
        help="Validate in read-only mode without writing proofread_report.md.",
    )
    p.add_argument(
        "--print-errors",
        action="store_true",
        help="Print up to three errors per failing paper even without --strict.",
    )
    p.add_argument(
        "--known-failures",
        default=None,
        help=(
            "Path to a baseline file listing paper ids allowed to fail strict "
            "validation. With --strict, only failures outside this baseline "
            "return a non-zero exit code (new-regression gate)."
        ),
    )
    return p.parse_args(argv)


if __name__ == "__main__":
    raise SystemExit(run_validation(parse_args()))
