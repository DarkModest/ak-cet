"""Generate the CET-6 per-paper completeness report.

Reads the canonical ``papers/cet6/<session>/<id>.txt`` files (and the audio
index / provenance sidecars) and emits:

* ``papers/cet6/completeness.json``      – machine completeness data (or ``--out``)
* ``papers/cet6/completeness.md``        – human-readable completeness table

It intentionally does not overwrite the merged ``papers/papers_index.json``.

This is a *deterministic structural* check (section presence, question-number
continuity, option A-D completeness, key/transcript presence).  It does not
re-verify OCR against the scanned page; that is a separate proofreading step.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import tempfile
from dataclasses import asdict, dataclass
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CET6 = REPO / "papers" / "cet6"
MERGED_INDEX = REPO / "papers" / "papers_index.json"

META_LINE = re.compile(r"^([a-z_]+):\s*(.*)$")
SECT = re.compile(r"^=== (.+?) ===$")
QNUM = re.compile(r"^(\d{1,2})\.(?:\s+|$)")
OPT = re.compile(r"^([A-D])\)\s*(.+)$")
KEY_LINE = re.compile(r"^(\d{1,2})\s*:\s*([A-Z])$")
IGNORED_DIRS = frozenset({"raw", "_work"})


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


def _parse_keys_lines(lines: list[str]) -> dict[int, str]:
    keys: dict[int, str] = {}
    for ln in lines:
        m = KEY_LINE.match(ln.strip())
        if m:
            keys[int(m.group(1))] = m.group(2)
    return keys


def _derive_keys_state(listening_count: int, reading_count: int) -> str:
    """Return ``full``/``partial``/``none`` from key counts.

    A paper is ``full`` only when both the listening (25) and reading (30)
    keys are complete; ``none`` when neither section has a single key; any
    other combination is ``partial``.
    """
    if listening_count == 0 and reading_count == 0:
        return "none"
    if listening_count == 25 and reading_count == 30:
        return "full"
    return "partial"


@dataclass
class PaperReport:
    id: str
    title: str
    session: str
    set_num: int
    level: str
    txt_path: str
    writing: bool
    listening_count: int
    listening_nums_ok: bool
    listening_opts_complete: int
    cloze_bank: int
    cloze_blanks: int
    match_statements: int
    match_passages: int
    careful_questions: int
    translation: bool
    answers: bool
    answer_source: str
    transcript: bool
    source_mode: str
    audio_bvid: str
    audio_page: str
    audio_dur: int
    audio_missing: bool
    audio_file: str
    audio_actual_dur: float
    audio_size: int
    flags: list[str]
    listening_keys_count: int = 0
    reading_keys_count: int = 0
    has_listening_keys: bool = False
    has_reading_keys: bool = False
    keys_state: str = "none"
    has_ref_writing: bool = False
    has_ref_translation: bool = False
    path: str = ""


def parse_paper(txt: Path) -> tuple[dict, dict[str, list[str]]]:
    meta: dict[str, str] = {}
    sections: dict[str, list[str]] = {}
    cur = None
    for raw in txt.read_text(encoding="utf-8").splitlines():
        m = SECT.match(raw.strip())
        if m:
            cur = m.group(1)
            if cur != "META":
                sections.setdefault(cur, [])
            continue
        if cur is None or cur == "META":
            mm = META_LINE.match(raw.strip())
            if mm:
                meta[mm.group(1)] = mm.group(2)
            continue
        if raw.strip():
            sections[cur].append(raw.rstrip())
    return meta, sections


def _qnum_blocks(lines: list[str]) -> dict[int, list[str]]:
    blocks: dict[int, list[str]] = {}
    cur = None
    for ln in lines:
        s = ln.strip()
        m = QNUM.match(s)
        if m:
            cur = int(m.group(1))
            blocks[cur] = []
            continue
        if cur is not None:
            blocks[cur].append(s)
    return blocks


def _opts_complete(block: list[str]) -> bool:
    letters = {m.group(1) for ln in block for m in [OPT.match(ln.strip())] if m}
    return set("ABCD") <= letters


def build_report(
    txt: Path,
    audio_index: dict,
    audio_files: dict,
    *,
    cet6_root: Path | None = None,
) -> PaperReport:
    root = cet6_root if cet6_root is not None else CET6
    meta, sec = parse_paper(txt)
    pid = meta.get("id", txt.stem)
    flags: list[str] = []

    listening_lines: list[str] = []
    for key in ("LISTENING:Section A", "LISTENING:Section B", "LISTENING:Section C"):
        listening_lines += sec.get(key, [])
    lblocks = _qnum_blocks(listening_lines)
    l_count = len(lblocks)
    l_nums_ok = sorted(lblocks) == list(range(1, 26))
    if not l_nums_ok:
        flags.append(f"listening_nums={sorted(lblocks)}")
    opts_complete = sum(1 for q, blk in lblocks.items() if _opts_complete(blk))
    if opts_complete != 25:
        flags.append(f"listening_opts_complete={opts_complete}/25")

    cloze_bank = 0
    for key, val in sec.items():
        if key.startswith("READING:ClozeBank"):
            cloze_bank = len(re.findall(r"(?m)^[A-O]\)", "\n".join(val)))
    cloze_passage = "\n".join(sec.get("READING:Cloze", []))
    cloze_blanks = len(re.findall(r"\[(?:2[6-9]|3[0-5])\]", cloze_passage))
    if cloze_blanks != 10:
        flags.append(f"cloze_blanks={cloze_blanks}/10")
    if cloze_bank != 15:
        flags.append(f"cloze_bank={cloze_bank}/15")

    match_stmt = "\n".join(sec.get("READING:Match:Statements", []))
    m_stat = len(_qnum_blocks(sec.get("READING:Match:Statements", [])))
    if m_stat == 0:
        m_stat = len(re.findall(
            r"(?m)^\[?(3[6-9]|4[0-5])\]?[\.\)\]]", match_stmt
        ))
    m_para = sum(
        len(re.findall(r"(?m)^\[?[A-Z]\]?[\.\)]", "\n".join(v)))
        for k, v in sec.items() if k.startswith("READING:Match:Passages")
    )
    if m_stat != 10 and m_stat != 0:
        flags.append(f"match_statements={m_stat}/10")

    careful_total = 0
    for k, v in sec.items():
        if k.startswith("READING:Careful"):
            careful_total += len(_qnum_blocks(v))
    if careful_total != 10:
        flags.append(f"careful_questions={careful_total}/10")

    writing = bool(" ".join(sec.get("WRITING", [])).strip())
    translation_txt = " ".join(sec.get("TRANSLATION", []))
    translation = len(re.findall(r"[\u4e00-\u9fff]", translation_txt)) >= 30

    listening_keys = _parse_keys_lines(sec.get("KEYS:Listening", []))
    reading_keys = _parse_keys_lines(sec.get("KEYS:Reading", []))
    listening_keys_count = len(listening_keys)
    reading_keys_count = len(reading_keys)
    # ``has_*_keys`` means "at least one key is present" (any partial answer
    # counts); completeness is expressed separately via ``keys_state``.
    has_listening_keys = listening_keys_count > 0
    has_reading_keys = reading_keys_count > 0
    keys_state = _derive_keys_state(listening_keys_count, reading_keys_count)
    answers = bool(listening_keys or reading_keys)
    if listening_keys:
        flags.append(f"keys_listening={listening_keys_count}/25")
    if reading_keys:
        flags.append(f"keys_reading={reading_keys_count}/30")
    has_ref_writing = bool(" ".join(sec.get("REFERENCE:Writing", [])).strip())
    has_ref_translation = bool(" ".join(sec.get("REFERENCE:Translation", [])).strip())
    transcript = "TRANSCRIPT" in sec and bool(" ".join(sec.get("TRANSCRIPT", [])).strip())

    sh = meta.get("shared", "").strip()
    if sh:
        flags.extend(x.strip() for x in sh.split(",") if x.strip())
    rel_under_cet6 = txt.resolve().relative_to(root.resolve()).as_posix()
    cet6_path = f"cet6/{rel_under_cet6}"
    try:
        txt_path = txt.resolve().relative_to(REPO.resolve()).as_posix()
    except ValueError:
        txt_path = f"papers/{cet6_path}"
    a = audio_index.get(pid, {})
    af = audio_files.get(pid, {})
    return PaperReport(
        id=pid,
        title=meta.get("title", ""),
        session=meta.get("session", ""),
        set_num=int(meta.get("set", "1") or "1"),
        level=meta.get("level", "cet6"),
        txt_path=txt_path,
        writing=writing,
        listening_count=l_count,
        listening_nums_ok=l_nums_ok,
        listening_opts_complete=opts_complete,
        cloze_bank=cloze_bank,
        cloze_blanks=cloze_blanks,
        match_statements=m_stat,
        match_passages=m_para,
        careful_questions=careful_total,
        translation=translation,
        answers=answers,
        answer_source=meta.get("answer_source", "missing"),
        transcript=transcript,
        source_mode=meta.get("source_mode", ""),
        audio_bvid=a.get("bili_bvid", ""),
        audio_page=a.get("bili_page", meta.get("bili_page", "")),
        audio_dur=a.get("audio_dur", 0),
        audio_missing=not bool(a.get("bili_bvid")),
        audio_file=af.get("path", ""),
        audio_actual_dur=af.get("duration_s", 0.0),
        audio_size=af.get("size", 0),
        flags=flags,
        listening_keys_count=listening_keys_count,
        reading_keys_count=reading_keys_count,
        has_listening_keys=has_listening_keys,
        has_reading_keys=has_reading_keys,
        keys_state=keys_state,
        has_ref_writing=has_ref_writing,
        has_ref_translation=has_ref_translation,
        path=cet6_path,
    )


def build_index_entry(r: PaperReport, meta: dict[str, str]) -> dict[str, object]:
    """Build a merged-index-compatible entry with a cet6/-prefixed path."""
    return {
        "id": r.id,
        "title": r.title,
        "session": r.session,
        "set": r.set_num,
        "level": "cet6",
        "format": meta.get("format", "modern"),
        "source_mode": r.source_mode,
        "listening_mode": meta.get("listening_mode", "none"),
        "shared_reading_from": None,
        "bili_page": r.audio_page,
        "bili_bvid": r.audio_bvid or None,
        "audio_file": r.audio_file or None,
        "audio_duration_s": r.audio_actual_dur,
        "answer_source": r.answer_source,
        "has_listening_keys": r.has_listening_keys,
        "has_reading_keys": r.has_reading_keys,
        "listening_keys_count": r.listening_keys_count,
        "reading_keys_count": r.reading_keys_count,
        "keys_state": r.keys_state,
        "has_ref_writing": r.has_ref_writing,
        "has_ref_translation": r.has_ref_translation,
        "path": r.path,
        "warnings": r.flags,
    }


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Generate CET-6 completeness report.")
    ap.add_argument("--cet6-dir", default=str(CET6))
    ap.add_argument(
        "--out",
        default=None,
        help="Path for standalone completeness JSON (defaults to <cet6-dir>/completeness.json).",
    )
    args = ap.parse_args(argv)

    cet6_dir = Path(args.cet6_dir)
    out_json = Path(args.out) if args.out else cet6_dir / "completeness.json"
    if out_json.resolve() == MERGED_INDEX.resolve():
        print(
            f"ERROR: refusing to overwrite merged index {MERGED_INDEX}; specify a standalone --out path.",
            file=sys.stderr,
        )
        return 1
    out_md = out_json.with_suffix(".md")

    audio_index = {}
    ap_path = cet6_dir / "_audio_index.json"
    if ap_path.exists():
        audio_index = json.loads(ap_path.read_text(encoding="utf-8"))
    audio_files = {}
    mp = cet6_dir / "audio" / "manifest.json"
    if mp.exists():
        for primary, ent in json.loads(mp.read_text(encoding="utf-8")).items():
            info = {"path": ent.get("path", ""), "duration_s": ent.get("duration_s", 0.0),
                    "size": ent.get("size", 0), "status": ent.get("status", "")}
            for pid in ent.get("pids", [primary]):
                audio_files[pid] = info

    reports: list[PaperReport] = []
    for txt in sorted(cet6_dir.glob("*/*.txt")):
        parent = txt.parent.name
        if parent.startswith("_") or parent in IGNORED_DIRS:
            continue
        reports.append(build_report(txt, audio_index, audio_files, cet6_root=cet6_dir))

    reports.sort(key=lambda r: (r.session, r.set_num))
    _atomic_write_text(
        out_json,
        json.dumps([asdict(r) for r in reports], ensure_ascii=False, indent=1),
    )

    # Human-readable markdown table.
    lines = ["# CET-6 corpus completeness", ""]
    lines.append(
        "| Paper | Session | Writing | Listening(1-25) | OptsA-D | Cloze(bank/blank) | "
        "Match(36-45) | Careful(46-55) | Translation | Answers | Transcript | Audio |"
    )
    lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|")
    ok = lambda b: "✅" if b else "❌"
    for r in reports:
        lines.append(
            f"| {r.id} | {r.session} | {ok(r.writing)} | "
            f"{oks(r.listening_nums_ok, r.listening_count, 25)} | "
            f"{r.listening_opts_complete}/25 | "
            f"{osd(r.cloze_bank, 15)}/{osd(r.cloze_blanks, 10)} | "
            f"{osd(r.match_statements, 10)}/10 | {osd(r.careful_questions, 10)}/10 | "
            f"{ok(r.translation)} | {ok(r.answers)} | {ok(r.transcript)} | "
            f"{'—' if r.audio_missing else f'{r.audio_bvid} P{r.audio_page}'}"
            + (f' / {r.audio_file} ({r.audio_actual_dur:.0f}s)' if r.audio_file else '') + " |"
        )
    # Human-readable notes about deliberately-empty sections.
    missing_writing = [r.id for r in reports if not r.writing]
    if missing_writing:
        lines.append("")
        lines.append("## Notes")
        lines.append("")
        lines.append(
            "* **Writing prompt missing**: "
            + ", ".join(f"`{i}`" for i in missing_writing)
            + ". The `WRITING` section is empty and no usable source text was "
            "available, so the prompt is left blank rather than fabricated. "
            "Recover it by re-fetching the raw PDF and re-running the OCR build."
        )
    _atomic_write_text(out_md, "\n".join(lines) + "\n")

    # Console summary (ASCII-safe).
    n = len(reports)
    full_l = sum(1 for r in reports if r.listening_nums_ok)
    full_reading = sum(1 for r in reports if r.cloze_bank == 15 and r.cloze_blanks == 10
                       and r.match_statements == 10 and r.careful_questions == 10)
    with_audio = sum(1 for r in reports if not r.audio_missing)
    with_file = sum(1 for r in reports if r.audio_file)
    print(f"papers={n} listening_1_25_ok={full_l} reading_full={full_reading} audio_linked={with_audio} audio_file={with_file}")
    for r in reports:
        if r.flags:
            print(f"  {r.id}: {'; '.join(r.flags)}")
    print(f"wrote {out_json}, {out_md}")
    return 0


def oks(boolean: bool, have: int, want: int) -> str:
    return "✅" if boolean else f"❌ {have}/{want}"


def osd(v: int, want: int) -> str:
    return str(v) if v == want else f"{v}~"


if __name__ == "__main__":
    raise SystemExit(main())