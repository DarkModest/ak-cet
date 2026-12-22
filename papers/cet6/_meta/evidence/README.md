# guojiya_web answer evidence bundle (CET-6)

This directory holds the live-source evidence for every `guojiya_web` entry in
`papers/cet6/_meta/answer_provenance.json`. It replaces the previous setup where the
`screenshot` field was hard-coded to `<this-paper-id>_answers.png` (a first-screen shot
that did not show any answer) even when the real source page (`via`) was a different paper.

## What was captured

For each of the 12 distinct guojiya answer pages referenced by the provenance, plus
`cet6_2017_06_3` captured separately as arbitration evidence for the Q14 cross-set conflict
(see the fix report), a headless
browser (Orca `orca tab/eval/screenshot`) opened
`https://www.guojiya.cn/exam/<page>/answers`, switched to the long-page ("长页面") view
(back-of-book / 背题 mode shows the correct option inline), and produced:

| file | contents |
|---|---|
| `guojiya_<page>_answers.log` | full `.exam-scroll` text, including `正确答案: X` for every question |
| `guojiya_<page>_questions.json` | structured `.question-frame` questions (stem, options, `correct` flag) |
| `guojiya_<page>_listening.png` | screenshot scrolled to the listening answer region |
| `guojiya_<page>_cloze.png` | screenshot scrolled to the cloze (选词填空) answer region |
| `guojiya_<page>_match.png` | screenshot scrolled to the matching (段落匹配) answer region |
| `guojiya_<page>_careful.png` | screenshot scrolled to the careful-reading (仔细阅读) answer region |
| `MANIFEST.json` | per-file url + sha256 + bytes + kind |

Only the sub-sections a page actually contributes to are captured (a listening-only page has
just `_listening.png`). Each `*.png` shows the site's green "✓ 正确答案" marker on the keyed
option, so it is real per-answer evidence, not an unrelated first screen.

## Provenance mapping

Each `guojiya_web` provenance entry now records:

- `screenshot` → `evidence/guojiya_<via-page>_<sub>.png`
- `evidence` → `evidence/guojiya_<via-page>_answers.log` (per-question answer text)
- `evidence_json` → `evidence/guojiya_<via-page>_questions.json`
- `evidence_url` → the exact `via` URL

where `<sub>` is chosen by question number: 1-25 listening, 26-35 cloze, 36-45 match,
46-55 careful.

## Verification

`verify_evidence.py` (kept with the working notes, not in the repo) re-read all 454
`guojiya_web` entries against the captured files:

- Frame questions (Listening 1-25, Careful 46-55): the site's correct-option **text** was
  compared with the repo option at the recorded key letter (normalised). Text comparison is
  required because same-set papers (`2016_12_2`/`2016_12_3`) use a different option order,
  so identical answers can carry different letters.
- Cloze (26-35) / Matching (36-45): the answer letter was compared directly.

Result: **454 / 454 verified** — 222 listening, 80 cloze, 74 match, 78 careful.
