# -*- coding: utf-8 -*-
"""Round-3 source-gap scan + B5 answer audit for CET-6 corpus.

Run from repo root:
    python tools/paper-pipeline/cet6_round3_scan.py

Writes papers/cet6/_meta/round3_scan.md.  It:
  1. Runs validate_corpus --level cet6 --strict and parses per-paper ERROR bullets.
  2. For every failing paper, looks up the matching 真题Word/.docx and 真题PDF/.pdf
     in an optional local source clone (--src) and records whether the source
     actually contains the Listening / Reading text needed to rebuild structure.
  3. Produces a B5 answer audit over all cet6 papers (key counts, invalid letters,
     duplicate question lines, and repo_pdf single-source provenance coverage).
Nothing is written to paper fixtures.
"""
import argparse
import collections
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAPERS = ROOT / 'papers' / 'cet6'
META = PAPERS / '_meta'
INDEX = ROOT / 'papers' / 'papers_index.json'

_LISTEN = set(range(1, 26))
_CLOZE = set(range(26, 36))
_MATCH = set(range(36, 46))
_CAREFUL = set(range(46, 56))


def read_sections(path):
    text = path.read_text(encoding='utf-8')
    parts = re.split(r'(?m)^=== (.+?) ===\s*$', text)
    sec = {}
    for i in range(1, len(parts), 2):
        sec[parts[i].strip()] = parts[i + 1]
    return sec


def parse_keys(body):
    """Return (list of (q, letter)) preserving duplicates."""
    out = []
    for line in body.splitlines():
        m = re.match(r'\s*(\d{1,2})\s*[:：]\s*([A-Z])\s*$', line)
        if m:
            out.append((int(m.group(1)), m.group(2)))
    return out


def section_letters(body):
    """Option / paragraph letters defined in a body, from lines like 'A) ...'."""
    return set(re.findall(r'(?m)^\s*([A-P])\s*[\)．.]', body))


def cjk_count(s):
    return sum(1 for c in s if '\u4e00' <= c <= '\u9fff')


DIG = {'1': '一', '2': '二', '3': '三', '4': '四'}


def _name_is_set(name, set_num):
    """True only when *name* references this set by number next to 套.

    Accepts 第{set_num}套, 第{中文}套, or a bare {set_num}套 whose digits are not
    part of a larger run, so year/month digits (2016.12, 2018.12, ...) never match.
    """
    zh = DIG.get(str(set_num))
    if f'第{set_num}套' in name or (zh and f'第{zh}套' in name):
        return True
    return re.search(rf'(?<!\d)0*{set_num}套', name) is not None


def find_source(src, session, set_num):
    """Locate docx/pdf for a session+set inside a local clone rooted at src."""
    if not src or not Path(src).exists():
        return None, None
    base = Path(src)
    cands = []
    for d in base.rglob('*.docx'):
        if session not in str(d):
            continue
        cands.append(d)
    docx = None
    for d in cands:
        name = d.name
        if (f'第{set_num}套' in name or f'{set_num}套' in name
                or f'第{DIG.get(str(set_num), "")}套' in name):
            # exclude 四级 (CET4) directories
            if '四级' in str(d):
                continue
            docx = d
            break
    pdf = None
    pdfs = [p for p in base.rglob('*.pdf') if session in str(p) and '真题PDF' in str(p) and '四级' not in str(p)]
    for p in pdfs:
        if _name_is_set(p.name, set_num):
            pdf = p
            break
    return docx, pdf


def docx_text(path):
    try:
        import docx
        d = docx.Document(str(path))
        return '\n'.join(p.text for p in d.paragraphs)
    except Exception:
        return ''


def docx_has_listening(txt):
    if not txt:
        return False
    has_listening_hdr = bool(re.search(r'(?i)part\s*[I1\]]*\s*listening', txt))
    has_q1 = bool(re.search(r'(?m)^\s*1\s*[\.．、]', txt))
    # A-D option lines after the listening header
    return has_listening_hdr and has_q1


def docx_has_reading(txt):
    if not txt:
        return False
    return bool(re.search(r'(?m)^\s*4[6-9]\s*[\.．]', txt)) or 'Section C' in txt


def classify(errors):
    """Split a paper's errors into structure vs keys categories."""
    keys = [e for e in errors if e.startswith('KEYS')]
    structure = [e for e in errors if not e.startswith('KEYS')]
    return keys, structure


def validator_report_text():
    """Render the CET-6 strict proofread report into a string.

    Calls validate_corpus in-process with its report writer redirected to a
    capture buffer so papers/proofread_report.md is never modified.
    """
    import validate_corpus as vc
    captured = {}
    original = vc.atomic_write_text
    vc.atomic_write_text = lambda path, text: captured.setdefault('text', text)
    try:
        vc.run_validation(vc.parse_args(['--level', 'cet6', '--strict']))
    finally:
        vc.atomic_write_text = original
    return captured.get('text', '')


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', default=str(Path.home() / 'repo_src'),
                    help='local clone root of 0609x/CET46-Resources (optional)')
    ap.add_argument('--report', default=str(META / 'round3_scan.md'))
    args = ap.parse_args(argv)

    idx = json.loads(INDEX.read_text(encoding='utf-8'))
    cet6 = {e['id']: e for e in idx if str(e.get('level')) == 'cet6'}
    prov = json.loads((META / 'answer_provenance.json').read_text(encoding='utf-8')) \
        if (META / 'answer_provenance.json').exists() else {}

    # 1. run validator in-memory (never overwrites papers/proofread_report.md)
    txt = validator_report_text()
    errors_by_id = {}
    for block in re.split(r'\n### ', txt)[1:]:
        pid = block.split('\n', 1)[0].strip()
        errs = re.findall(r'- \*\*ERROR\*\*: (.*)', block)
        if errs:
            errors_by_id[pid] = errs

    # 2. B5 audit over all papers
    b5 = []
    for pid, entry in sorted(cet6.items()):
        p = PAPERS / entry['session'].replace('.', '_') / f'{pid}.txt'
        if not p.exists():
            b5.append((pid, ['MISSING FILE']))
            continue
        sec = read_sections(p)
        issues = []
        kl = parse_keys(sec.get('KEYS:Listening', ''))
        kr = parse_keys(sec.get('KEYS:Reading', ''))
        # duplicate question lines
        dups = [q for q, c in collections.Counter(q for q, _ in kl + kr).items() if c > 1]
        if dups:
            issues.append(f'duplicate key Qs {sorted(set(dups))}')
        # domain checks
        dom_careful = set('ABCD')
        for q, x in kl:
            if q in _LISTEN and x not in dom_careful:
                issues.append(f'listening Q{q} letter {x} not A-D')
        # out-of-range / invalid
        bad = [q for q, _ in kl + kr if q not in (_LISTEN | _CLOZE | _MATCH | _CAREFUL)]
        if bad:
            issues.append(f'out-of-range key Qs {sorted(set(bad))}')
        # provenance for single-source repo_pdf papers
        src_line = ''
        for line in sec.get('META', '').splitlines():
            if line.startswith('answer_source:'):
                src_line = line.split(':', 1)[1].strip()
        src_parts = {s.strip() for s in src_line.split('+') if s.strip() and s.strip() != 'missing'}
        if src_parts == {'repo_pdf'}:
            written = {q for q, _ in kl + kr}
            pv = set(int(q) for q in prov.get(pid, {}))
            miss_prov = sorted(written - pv)
            extra_prov = sorted(pv - written)
            if miss_prov:
                issues.append(f'repo_pdf keys without provenance: {miss_prov}')
            if extra_prov:
                issues.append(f'provenance extra Qs: {extra_prov}')
        if issues:
            b5.append((pid, issues))

    # 3. failing papers: source availability + classification
    rows = []
    for pid in sorted(errors_by_id):
        e = cet6.get(pid)
        if not e:
            continue
        errs = errors_by_id[pid]
        kcats, scats = classify(errs)
        docx, pdf = find_source(args.src, e['session'], int(e.get('set', 0)))
        dtext = docx_text(docx) if docx else ''
        has_l = docx_has_listening(dtext)
        has_r = docx_has_reading(dtext)
        src_desc = []
        src_desc.append(f'docx:{docx.name if docx else "NONE"}')
        src_desc.append(f'PDF:{pdf.name if pdf else "NONE"}')
        src_desc.append(f'docx_listening={has_l} docx_reading={has_r}')
        if not scats:
            cls = 'NEEDS-KEYS (not a structure gap)'
            missing_elems = []
        else:
            # Which specific Q/element numbers do the structure errors name?
            missing_elems = []
            for s in scats:
                for grp in re.findall(r'\[([0-9,\s]+)\]', s):
                    for n in re.findall(r'\d+', grp):
                        if not re.search(r'(?m)^\s*%s\s*[\.．、\t) ]' % n, dtext):
                            missing_elems.append(int(n))
            missing_elems = sorted(set(missing_elems))
            need_listening = any('Listening' in s for s in scats)
            need_reading = any(('Careful' in s or 'Match' in s or 'Cloze' in s or 'READING' in s) for s in scats)
            if missing_elems:
                cls = 'UNFIXABLE (element(s) absent in source: %s)' % missing_elems[:8]
            elif (need_listening and not has_l) or (need_reading and not has_r):
                cls = 'UNFIXABLE (source missing needed section)'
            elif docx or pdf:
                cls = 'STRUCTURE-FIXABLE from source'
            else:
                cls = 'NO SOURCE (unfixable)'
        rows.append((pid, cls, scats, kcats, src_desc))

    # 4. write markdown
    lines = ['# CET-6 Round-3 source-gap scan + B5 answer audit', '']
    lines.append('## Failing papers: structure vs keys, and source availability')
    lines.append('')
    lines.append('| paper | classification | structure errors | key errors | source |')
    lines.append('|---|---|---|---|---|')
    counts = collections.Counter()
    for pid, cls, scats, kcats, sd in rows:
        counts[cls] += 1
        se = '; '.join(scats)[:160]
        ke = 'YES' if kcats else '-'
        lines.append(f'| {pid} | {cls} | {se} | {ke} | {"; ".join(sd)} |')
    lines.append('')
    lines.append('**Classification counts:** ' + ', '.join(f'{k}={v}' for k, v in sorted(counts.items())))
    lines.append('')
    lines.append('## B5 answer audit (all cet6 papers)')
    lines.append('')
    if not b5:
        lines.append('No issues found.')
    else:
        lines.append(f'{len(b5)} paper(s) with audit findings:')
        lines.append('')
        for pid, issues in b5:
            lines.append(f'- **{pid}**: ' + '; '.join(issues))
    out = Path(args.report)
    out.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print('wrote', out)
    print('classification:', dict(counts))
    print('b5 findings:', len(b5))
    return 0


if __name__ == '__main__':
    sys.exit(main())
