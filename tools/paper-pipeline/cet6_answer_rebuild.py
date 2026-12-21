#!/usr/bin/env python3
"""cet6_answer_rebuild.py — backfill CET-6 KEYS with provenance, safely.

Reads explicit *candidates* (e.g. answers extracted from repo 答案解析 OCR) and,
optionally, multi-source consensus votes. Only ADDS answers that are currently
missing; existing keys are never overwritten. Every written answer must pass a
section letter-domain check (cloze bank / match passages / A-D). Written answers
are recorded in papers/cet6/_meta/answer_provenance.json so single-source
`repo_pdf` entries are auditable.

Default is dry-run. Pass --apply to write.

Usage:
  python tools/paper-pipeline/cet6_answer_rebuild.py \
      --candidates /path/candidates.json \
      --votes /path/votes_result.json \
      [--papers-root papers/cet6] [--apply]

candidates.json shape:
  { "<pid>": {"L": {"1":"C", ...}, "R": {"26":"N", ...},
               "source": "repo_pdf", "via": "ocr_answer_analysis:..."} }
"""
import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_corpus import parse_keys_section  # noqa: E402

LISTEN = range(1, 26)
CLOZE = range(26, 36)
MATCH = range(36, 46)
CAREFUL = range(46, 56)

# votes short family code -> answer_source name
FAMILY_NAME = {
    'db': 'exam_db', 'qz': 'quiz_js', 'ko': 'koolearn', 'pdf': 'repo_pdf',
    'drhm': 'drhm_repo', 'eol': 'eol_web', 'oldko': 'koolearn_legacy',
    'hj': 'hujiang_web', 'qr': 'qqreader_web',
}

SEC_HEADER = re.compile(r'^=== (.+?) ===\s*$')


def split_sections(text):
    """Return (order, {name: [lines]}) preserving raw lines."""
    lines = text.splitlines()
    order, sections, cur = [], {}, None
    for ln in lines:
        m = SEC_HEADER.match(ln)
        if m:
            cur = m.group(1)
            order.append(cur)
            sections[cur] = []
        elif cur is None:
            sections.setdefault('__pre__', []).append(ln)
            if '__pre__' not in order:
                order.insert(0, '__pre__')
        else:
            sections[cur].append(ln)
    return order, sections


def join_sections(order, sections):
    out = []
    for name in order:
        if name != '__pre__':
            out.append(f'=== {name} ===')
        out.extend(sections[name])
    return '\n'.join(out) + ('\n' if out else '')


def section_letters(lines):
    s = set()
    for ln in lines:
        m = re.match(r'^([A-Z])\)', ln.strip())
        if m:
            s.add(m.group(1))
    return s


def allowed(q, domains):
    if q in LISTEN:
        return set('ABCD')
    if q in CLOZE:
        return domains['cloze'] or set('ABCDEFGHIJKLMNO')
    if q in MATCH:
        return domains['match'] or set('ABCDEFGHIJKLMNOPQRSTUVWXYZ')
    if q in CAREFUL:
        return set('ABCD')
    return set()


def answer_source_line(meta_lines):
    for i, ln in enumerate(meta_lines):
        if ln.startswith('answer_source:'):
            return i, ln.split(':', 1)[1].strip()
    return None, None


def rebuild(pid, path, cand, votes_q, apply, prov, report):
    text = path.read_text(encoding='utf-8')
    order, sections = split_sections(text)
    kl = sections.get('KEYS:Listening', [])
    kr = sections.get('KEYS:Reading', [])
    existing = {}
    existing.update(parse_keys_section('\n'.join(kl)))
    existing.update(parse_keys_section('\n'.join(kr)))

    domains = {
        'cloze': section_letters(sections.get('READING:ClozeBank', [])),
        'match': section_letters(sections.get('READING:Match:Passages', [])),
    }

    # Build candidate lookup: repo_pdf candidates first, then votes consensus.
    cand_L = {int(k): v for k, v in (cand or {}).get('L', {}).items()}
    cand_R = {int(k): v for k, v in (cand or {}).get('R', {}).items()}
    cand_src = (cand or {}).get('source', 'repo_pdf')
    cand_via = (cand or {}).get('via', '')

    target = dict(existing)
    prov_add = {}
    added = {'L': 0, 'R': 0}
    conflicts = []
    used_families = set()

    for q in list(LISTEN) + list(CLOZE) + list(MATCH) + list(CAREFUL):
        if q in existing:
            continue
        pick = None
        if q in cand_L or q in cand_R:
            x = cand_L.get(q) or cand_R.get(q)
            if x in allowed(q, domains):
                pick = (x, cand_src, [], cand_via)
        if pick is None and votes_q is not None:
            e = votes_q.get(str(q), {})
            c = e.get('consensus')
            fams = e.get('letters', {}).get(c, []) if c else []
            if c and len(fams) >= 2 and c in allowed(q, domains):
                names = [FAMILY_NAME.get(f, f) for f in fams]
                pick = (c, 'votes_consensus', names, 'votes_result.json')
        if pick is None:
            continue
        x, src, fams, via = pick
        target[q] = x
        added['L' if q in LISTEN else 'R'] += 1
        prov_add[str(q)] = {'source': src, 'families': fams, 'via': via,
                            'section': 'Listening' if q in LISTEN else 'Reading'}
        if src == 'repo_pdf':
            used_families.add('repo_pdf')
        elif fams:
            for n in fams:
                used_families.add(n)
        else:
            # Explicit candidate source (e.g. aron0525_repo): record the
            # family name so answer_source reflects the actual contributor.
            used_families.add(src)

    if not prov_add:
        return False

    # conflict scan (candidate vs existing) for transparency
    for q, x in {**cand_L, **cand_R}.items():
        if q in existing and existing[q] != x:
            conflicts.append((q, existing[q], x))

    if not apply:
        report.append(f"{pid}: would add L+{added['L']} R+{added['R']} "
                      f"(remain L{25-len([q for q in LISTEN if q in target])} "
                      f"R{30-len([q for q in range(26,56) if q in target])}) "
                      f"src={sorted(used_families)}"
                      + (f" CONFLICTS={conflicts}" if conflicts else ""))
        return True

    # write KEYS sections (sorted numeric)
    def render(d):
        return [f'{q}: {d[q]}' for q in sorted(d)]
    allk = target
    new_kl = render({q: allk[q] for q in allk if q in LISTEN})
    new_kr = render({q: allk[q] for q in allk if q >= 26})
    if 'KEYS:Listening' not in sections:
        order.append('KEYS:Listening')
    if 'KEYS:Reading' not in sections:
        order.append('KEYS:Reading')
    sections['KEYS:Listening'] = new_kl
    sections['KEYS:Reading'] = new_kr

    # update META answer_source
    meta = sections.get('META', [])
    idx, cur = answer_source_line(meta)
    if idx is not None:
        have = [s.strip() for s in cur.split('+') if s.strip() and s.strip() != 'missing']
        for f in sorted(used_families):
            if f and f not in have:
                have.append(f)
        meta[idx] = 'answer_source: ' + ('+'.join(have) if have else 'missing')
        sections['META'] = meta

    out = join_sections(order, sections)
    path.write_text(out, encoding='utf-8')

    # provenance
    prov.setdefault(pid, {}).update(prov_add)
    report.append(f"{pid}: added L+{added['L']} R+{added['R']} src={sorted(used_families)}"
                  + (f" CONFLICTS={conflicts}" if conflicts else ""))
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--candidates', required=False)
    ap.add_argument('--votes', required=False)
    ap.add_argument('--papers-root', default='papers/cet6')
    ap.add_argument('--provenance', default='papers/cet6/_meta/answer_provenance.json')
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--only', nargs='*', help='restrict to these pids')
    args = ap.parse_args()

    root = Path(args.papers_root)
    cands = json.loads(Path(args.candidates).read_text(encoding='utf-8')) if args.candidates else {}
    votes = json.loads(Path(args.votes).read_text(encoding='utf-8')) if args.votes else {}

    # union of pids that could gain answers
    pids = set(cands)
    for pid, qs in votes.items():
        if any(e.get('consensus') and len(e.get('letters', {}).get(e['consensus'], [])) >= 2
               for e in qs.values()):
            pids.add(pid)
    if args.only:
        pids = {p for p in pids if p in set(args.only)}

    provpath = Path(args.provenance)
    prov = json.loads(provpath.read_text(encoding='utf-8')) if provpath.exists() else {}

    report = []
    changed = 0
    for pid in sorted(pids):
        m = re.match(r'cet6_(\d{4})_(\d{2})_(\d)', pid)
        if not m:
            continue
        path = root / f'{m.group(1)}_{m.group(2)}' / f'{pid}.txt'
        if not path.exists():
            report.append(f'{pid}: MISSING FILE {path}')
            continue
        if rebuild(pid, path, cands.get(pid), votes.get(pid), args.apply, prov, report):
            changed += 1

    print(('APPLIED ' if args.apply else 'DRY-RUN ') + f'{changed} paper(s) affected')
    for line in report:
        print('  ' + line)

    if args.apply and prov:
        provpath.parent.mkdir(parents=True, exist_ok=True)
        provpath.write_text(json.dumps(prov, ensure_ascii=False, indent=1, sort_keys=True), encoding='utf-8')
        print(f'provenance written: {provpath} ({len(prov)} papers)')


if __name__ == '__main__':
    main()
