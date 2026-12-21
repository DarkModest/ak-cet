# -*- coding: utf-8 -*-
"""Best-effort CET-6 answer-key extractor for 答案解析 OCR text (Round 2).

Handles the multiple answer layouts found in the CET-6 真题答案与详解 books:
  - Listening : ``［答案精析」C)`` / ``［锁定答案」C)`` markers, 8/7/10 per Section A/B/C
  - Cloze 26-35: ``26.答案：D）`` (leading OCR ``0`` is normalised to letter ``O``)
  - Match 36-45: ``［答案」［D]`` blocks, with fallback to ``对应［D]段`` in 解析
  - Careful 46-55: ``［锁定答案」C)`` / ``［答案精析」C)`` markers

A section is accepted only when exactly the expected number of answers is
found; otherwise that section is left empty (no guessing).  The produced
letters still pass through ``cet6_answer_rebuild.allowed()`` domain checks.

Usage:
  python cet6_answerbook_ocr.py --ocr DIR            # coverage table for *.txt
  python cet6_answerbook_ocr.py --ocr FILE --pid cet6_2017_06_1   # candidates JSON
"""
import argparse
import json
import re
import sys

PAT = [
    re.compile(r'答案精析\s*[］」\]]?\s*([A-P])'),
    re.compile(r'锁定答案\s*[］」\]\[]?\s*([A-P])'),
    re.compile(r'［答案[］」\]]?\s*[\[［]?\s*([A-P])'),
    re.compile(r'【答案】\s*([A-P])'),
    re.compile(r'答案\s*[为是:：]\s*([A-P])'),
]
CLOZE = re.compile(r'(\d{1,2})\s*[.．]\s*答案\s*[:：]\s*([A-O0])')
CORR = re.compile(r'对应\s*[\[［]\s*([A-P])')


def _caps(lines, lo, hi):
    out = []
    for i in range(lo, hi):
        for p in PAT:
            m = p.search(lines[i])
            if m:
                out.append(m.group(1))
                break
    return out


def _secs(lines, lo, hi):
    return [i for i in range(lo, hi) if re.match(r'^Section\s*[ABC]', lines[i].strip())]


def extract(ocr_path):
    """Return {q: letter} for q in 1..55 (only confidently-extracted questions)."""
    lines = open(ocr_path, encoding='utf-8').read().splitlines()
    parts = [i for i, l in enumerate(lines) if re.match(r'^Part\s', l.strip())]
    if len(parts) < 3:
        return {}
    LP, RD = parts[1], parts[2]
    END = parts[3] if len(parts) > 3 else len(lines)
    keys = {}

    def assign(seq, qs):
        if len(seq) == len(qs):
            for q, x in zip(qs, seq):
                keys[q] = x

    b = _secs(lines, LP, RD)
    if len(b) == 3:
        assign(_caps(lines, b[0], b[1]), list(range(1, 9)))
        assign(_caps(lines, b[1], b[2]), list(range(9, 16)))
        assign(_caps(lines, b[2], RD), list(range(16, 26)))

    b = _secs(lines, RD, END)
    if len(b) == 3:
        for i in range(b[0], b[1]):
            m = CLOZE.search(lines[i])
            if m:
                q = int(m.group(1))
                x = 'O' if m.group(2) == '0' else m.group(2)
                if 26 <= q <= 35:
                    keys[q] = x
        seq = _caps(lines, b[1], b[2])
        if len(seq) == 10:
            assign(seq, list(range(36, 46)))
        else:
            rec = [m.group(1) for i in range(b[1], b[2])
                   for m in [CORR.search(lines[i])] if m]
            if len(rec) == 10:
                assign(rec, list(range(36, 46)))
        assign(_caps(lines, b[2], END), list(range(46, 56)))
    return keys


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('--ocr', required=True, help='OCR txt file or directory')
    ap.add_argument('--pid', help='paper id (for single-file candidates JSON)')
    args = ap.parse_args(argv)

    import os
    if os.path.isdir(args.ocr):
        import glob
        for f in sorted(glob.glob(os.path.join(args.ocr, '*.txt'))):
            k = extract(f)
            L = sum(1 for q in range(1, 26) if q in k)
            R = sum(1 for q in range(26, 56) if q in k)
            miss = [q for q in range(1, 56) if q not in k]
            print(f"{os.path.basename(f)[:-4]:12s} L={L:2d}/25 R={R:2d}/30 total={len(k):2d}/55 miss={miss}")
        return 0

    k = extract(args.ocr)
    pid = args.pid or os.path.splitext(os.path.basename(args.ocr))[0]
    out = {pid: {'source': 'repo_pdf', 'via': 'ocr_answer_analysis:' + os.path.basename(args.ocr),
                 'L': {str(q): k[q] for q in range(1, 26) if q in k},
                 'R': {str(q): k[q] for q in range(26, 56) if q in k}}}
    print(json.dumps(out, ensure_ascii=False, indent=1))
    return 0


if __name__ == '__main__':
    sys.exit(main())
