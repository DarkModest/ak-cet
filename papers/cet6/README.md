> **Audio check.** All 68 papers' `bili_bvid` + `bili_page` were checked against
> the Bilibili page list on 2026-12-18: 68/68 resolve and match the recorded
> duration within +/-20 s. Details in `audio/verification.md`.

> **Merged layout.** Ids carry the `cet6_` prefix (for example
> `cet6_2015_06_1`), the corpus lives in `papers/cet6/<session>/`, and
> the entries are merged into the single `../papers_index.json`.

## Strict-validation status (as of 2026-12-21)

`python tools/paper-pipeline/validate_corpus.py --level cet6 --strict --check`
currently passes **33 / 68** papers. The **35** papers below fail strict
validation — mostly missing or incomplete objective answer keys, plus three
papers with an empty `WRITING` section (see the writing-missing note). CI runs
CET-6 in two layers: a non-strict warning gate written to the job summary, and
a strict *known-failure baseline* comparison
(`tools/paper-pipeline/cet6_known_failures.txt`) that fails only on **new**
regressions. Regenerate this table after fixing papers with
`validate_corpus.py --level cet6 --strict --check --print-errors`.

| Paper | Session | Set | Error(s) (first 3) |
|---|---|---|---|
| `cet6_2015_06_2` | 2015.06 | 2 | KEYS:Listening missing/invalid Qs: [4]<br>KEYS:Reading missing/invalid Qs: [27, 32] |
| `cet6_2015_12_1` | 2015.12 | 1 | Match:Statements missing: [44, 45]<br>KEYS:Reading missing/invalid Qs: [26] |
| `cet6_2016_06_3` | 2016.06 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2016_12_1` | 2016.12 | 1 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2016_12_2` | 2016.12 | 2 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2016_12_3` | 2016.12 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2017_06_3` | 2017.06 | 3 | Listening incomplete A-D options for Qs: [22]<br>KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2017_12_1` | 2017.12 | 1 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2017_12_2` | 2017.12 | 2 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2017_12_3` | 2017.12 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2018_06_1` | 2018.06 | 1 | Listening incomplete A-D options for Qs: [6]<br>KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>READING:Careful:Passage 1 incomplete A-D options for Qs: [46, 47, 48, 49, 50] |
| `cet6_2018_06_2` | 2018.06 | 2 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>READING:Careful:Passage 1 incomplete A-D options for Qs: [46, 47, 48, 49, 50]<br>READING:Careful:Passage 2 prose too short (0 chars) |
| `cet6_2018_06_3` | 2018.06 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2018_12_1` | 2018.12 | 1 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2018_12_2` | 2018.12 | 2 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2018_12_3` | 2018.12 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>READING:Careful:Passage 1 incomplete A-D options for Qs: [49]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2019_06_1` | 2019.06 | 1 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2019_06_2` | 2019.06 | 2 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2019_06_3` | 2019.06 | 3 | KEYS:Listening missing/invalid Qs: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]<br>KEYS:Reading missing/invalid Qs: [26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55] |
| `cet6_2020_09_1` | 2020.09 | 1 | KEYS:Reading missing/invalid Qs: [43, 44, 45] |
| `cet6_2020_09_2` | 2020.09 | 2 | KEYS:Reading missing/invalid Qs: [51, 52, 53, 54, 55] |
| `cet6_2020_09_3` | 2020.09 | 3 | KEYS:Reading missing/invalid Qs: [51, 52, 53, 54, 55] |
| `cet6_2020_12_1` | 2020.12 | 1 | READING:Careful:Passage 2 missing Qs: [51]<br>KEYS:Reading missing/invalid Qs: [41] |
| `cet6_2021_06_1` | 2021.06 | 1 | Listening incomplete A-D options for Qs: [16]<br>KEYS:Listening missing/invalid Qs: [16]<br>Cloze blanks must be 26-35 exactly once; missing=[32], duplicated=[] |
| `cet6_2021_06_2` | 2021.06 | 2 | Listening incomplete A-D options for Qs: [1, 2, 3, 4]<br>KEYS:Listening missing/invalid Qs: [23]<br>Cloze blanks must be 26-35 exactly once; missing=[35], duplicated=[] |
| `cet6_2021_06_3` | 2021.06 | 3 | Listening incomplete A-D options for Qs: [1, 2, 3, 4]<br>Match:Statements missing: [36] |
| `cet6_2022_12_1` | 2022.12 | 1 | Cloze blanks must be 26-35 exactly once; missing=[35], duplicated=[]<br>Match:Passages too few paragraphs (7)<br>READING:Careful:Passage 1 incomplete A-D options for Qs: [50] |
| `cet6_2022_12_2` | 2022.12 | 2 | KEYS:Listening missing/invalid Qs: [23]<br>Match:Passages non-contiguous letters: ['A', 'C', 'D', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P']<br>KEYS:Reading missing/invalid Qs: [42] |
| `cet6_2022_12_3` | 2022.12 | 3 | Match:Passages non-contiguous letters: ['C', 'D', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O']<br>Match:Statements missing: [36, 37, 38]<br>READING:Careful:Passage 2 incomplete A-D options for Qs: [52] |
| `cet6_2023_06_1` | 2023.06 | 1 | Listening incomplete A-D options for Qs: [17]<br>Match:Passages non-contiguous letters: ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'J', 'K', 'L', 'M']<br>Match:Statements missing: [43] |
| `cet6_2023_06_2` | 2023.06 | 2 | Match:Passages non-contiguous letters: ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'K']<br>KEYS:Reading missing/invalid Qs: [42] |
| `cet6_2025_06_1` | 2025.06 | 1 | WRITING invalid or too short (0 chars)<br>Listening incomplete A-D options for Qs: [14]<br>ClozeBank missing letters: ['A', 'B', 'C', 'D', 'I', 'J', 'K', 'L'] |
| `cet6_2025_06_2` | 2025.06 | 2 | WRITING invalid or too short (0 chars)<br>Listening incomplete A-D options for Qs: [14]<br>Match:Passages non-contiguous letters: ['A', 'B', 'C', 'D', 'E', 'F', 'H', 'I', 'J', 'M', 'P'] |
| `cet6_2025_06_3` | 2025.06 | 3 | WRITING invalid or too short (0 chars)<br>Listening incomplete A-D options for Qs: [14]<br>Match:Passages non-contiguous letters: ['C', 'D', 'I', 'J', 'K', 'L', 'M', 'N', 'O'] |
| `cet6_2025_12_3` | 2025.12 | 3 | KEYS:Reading missing/invalid Qs: [36, 40] |

_Total: 35 papers currently fail strict validation; CI allows these via `tools/paper-pipeline/cet6_known_failures.txt` and fails only on new regressions._

# CET-6 corpus (六级) — `papers/cet6/`

Machine-parseable text versions of the **CET-6 (大学英语六级) past papers**, laid out
with the **same canonical `=== SECTION ===` schema** as the CET-4 corpus in
`../`, so one parser can read both levels.  The only added META field is
`level: cet6`.

```
papers/cet6/
  <YYYY_MM>/cet6_<YYYY_MM>_<set>.txt   # one canonical paper per set (indexed in ../papers_index.json)
  completeness.md / .json              # per-paper completeness table (this dir)
  _meta/provenance.json                # upstream source URL / size per file
  _audio_index.json                    # per-paper bilibili audio mapping
  raw/                                 # (gitignored) downloaded sources, rebuilt via cet6_fetch.py
```

There is no standalone `papers/cet6/papers_index.json`; all CET-6 entries are merged into `../papers_index.json`.

## Coverage

Owner-scoped range: **2015.06 – 2026.06**.  Skipped on purpose: 2013.06, 2013.12,
2014.06 (before the range); 2014.12 and 2021.12 do not exist upstream.

| Source type | Sessions | Conversion path |
|---|---|---|
| `真题Word` (.docx/.doc) | 2015.06 … 2022.06, 2024.06 | DOCX text (legacy .doc via LibreOffice) |
| `真题PDF` born-digital | 2024.12, 2025.12, 2026.06 | pymupdf **+** `pdftotext -layout`, merged per field |
| `真题PDF` scanned (image) | 2022.09, 2022.12, 2023.06, 2023.12, 2025.06 | Tesseract OCR (`eng+chi_sim`, 300 dpi) |

Multi-set papers: sets 2/3 that only carry the *differing* parts upstream are
materialised by copying the shared Listening/Reading block from the sibling set
(the source note "与第X套相同/听力与第1套一致" is honoured).  Caveat: option
**order** in the listening section may differ between sets even when the audio is
the same.

## Audio mapping

Listening audio is delivered through the two Bilibili videos requested by the
owner; `bili_bvid` + `bili_page` in each paper's META point at the exact part.

* `BV1Ffz3Y6EMJ` — 2016.06 – 2026.06 (includes **2020.07**).
* `BV1Zu411x7k4` — 2015.06 – 2026.06 (missing 2020.07).

Per-paper link is derived in `_audio_index.json`; a delta set with no dedicated
part reuses the shared sibling's page.  The two videos also contain pages the
corpus does not use (2023.03, 2021.12) — they are ignored.

## Historical defects (before the 2026-12-18 repair; superseded below)

The deterministic structural check confirms **question numbers 1-25 are present on
all 68 papers**.  Remaining defects (see `completeness.md` per row):

* **2015.06 / 2015.12, 2019.12 set 2** — the cloze word bank collapses to a
  letterless concatenated string in the source (bank parsed 1/15), so the A-O
  letter mapping cannot be recovered without guessing; left flagged.
* **2019.12 set 3** — bank option H is fused in the source
  (`consciousnessexclusivelyinnovated`); the other 14 options are clean.
* **2018.06 set 2** — the source docx omits question numbers on careful
  Q46-55; the build misnumbers them (Q48 stem missing).  Needs manual repair.
* **2025.06 set 1** — OCR parses only 7/15 of the word bank; sets 1/2 have
  24/25 option blocks (OCR).  Set 3's listening is deliberately omitted in the
  source ("第三套听力试题同第一套或第二套试题一致") and inherited from set 2;
  its reading is parsed correctly from set 3.
* **2025.12** — translation/writing wrapper artifacts: a leading `【` lost on
  set 3, a publisher boilerplate footer appended, and a heading leak in set 1's
  writing field (content itself is faithful).
* Minor: a handful of papers have 24/25 listening option blocks (e.g. 2017.06,
  2018.06 set 1, 2021.06, 2023.06 set 1, 2025.06) or 8-9/10 matching
  statements / 9/10 cloze blanks.

Independent read-only verification (two reviewer agents) checked 2019_12_3,
2025_12_3, 2018_06_2, 2025_12_1 and 2025_06_3 against the raw sources; the
findings above are folded in.

## Structural repair pass (2026-12-18)

Structural defects were repaired from the downloadable Word/PDF sources where
the source itself was unambiguous; no content was invented.  The strict
validator now reports **23 passing papers** (up from 14), and structural errors
fell from 82 to 45: READING 26 -> 15, Match 22 -> 13, ClozeBank 13 -> 1,
Listening option blocks 10 -> 10, Cloze blanks 6 -> 3 and WRITING 4 -> 3.  Repairs cover all 2015.06 sets, 2015.12
sets, 2018.06 reading structure, 2019.12 set 1/2, 2020.07 set 1, 2021.06 set 2/3,
2022.09 set 1, 2024.06 sets 1-3 and several matching-section gaps.  Remaining
unfixable defects are concentrated in scanned OCR sources (2022.12, 2023.06,
2024.12, 2025.06) and a few source pages where a question or paragraph is
physically absent.  The 10 previously skipped matching-key letters remain
skipped unless the corresponding missing paragraph letter is recoverable.

A second pass repaired the lost paragraph-B marker in 2024.12 set 1 and set 2
matching passages, restored 2023.06 set 3 matching paragraphs A-N from a
300-dpi OCR pass, and wrote the now-valid matching keys for 2023.06 set 3 and
2024.12 set 2.  This raised strict passing papers from 20 to 23 without
altering the answer-key set for any other paper.

## Answers & transcripts — status (2026-12-18)

**No content is fabricated.**  Answer keys were sourced from the upstream
`答案解析` PDFs plus at least one independent public source and checked with
question-content alignment; only consensus answers were written.

* **38/68 papers have complete dual-source keys** (listening 1–25 + reading
  26–55), **14/68 have partial keys**, and **16/68 remain missing**.  Per-paper
  counts and `keys_*` / `keys_skipped` flags are in `completeness.md/.json`.
* Source families recorded in `answer_source`: `exam_db` (practice-question
  database), `repo_pdf` (0609x/CET46-Resources official answer PDFs, including
  OCR/summary extraction), `koolearn` / `koolearn_legacy` (新东方在线 pages),
  `qqreader_web` (qqreader answer images OCR), `quiz_js`, `drhm_repo`,
  `eol_web`, and `hujiang_web`.  Every written key is backed by at least two
  independent families; `answer_source: missing` remains for papers without a
  consensus key.
* Where the corpus body is structurally damaged (for example missing matching
  passage letters or shifted questions), answers are left empty instead of
  guessing.  Skipped consensus keys are recorded in `completeness.json` flags
  (e.g. `2025_12_3` q36/q40 matching letters absent from its passage labels).
* **Transcripts** remain absent: no reliable dual-source transcript extraction
  was completed, so `=== TRANSCRIPT ===` is not written.

## Rebuild

```bash
python tools/paper-pipeline/cet6_fetch.py                                    # download Word/PDF sources
python tools/paper-pipeline/cet6_build.py --answers-json <answers-index.json> # preserve KEYS:* and bili_bvid metadata
python tools/paper-pipeline/cet6_report.py                                   # regenerate completeness.md/.json (does not touch ../papers_index.json)
```

> **Note:** Always supply an `--answers-json` file containing `answer_pdfs` entries
> when rebuilding existing papers.  `cet6_build.py` rejects both omitted
> `--answers-json` (when output `.txt` files already carry `KEYS:` or `bili_bvid`
> metadata) and indexes lacking `answer_pdfs` (such as `papers/cet6/_audio_index.json`)
> unless `--allow-missing-answers` is passed, to avoid wiping existing `KEYS:*` sections
> and metadata.

`cet6_fetch.py` reads `cet6_tree_snapshot.json` (an upstream tree snapshot) to
build URLs, so no machine-specific paths are embedded.  Tesseract is resolved
from `TESSERACT_CMD`, `PATH`, then `%PROGRAMFILES%\Tesseract-OCR`.
## Status after resume (audio + proofreading)

* **Text corpus**: 24 sessions / 68 papers.  `listening` 1-25 present on all 68;
  reading fully structured on 47/68 (was 38 before the fixes below); 42/68 are
  fully structured **and** have audio.
* **Audio**: **downloaded** for all 52 unique BVID+page segments (68 papers map
  onto them; delta sets reference the shared file).  Files live under
  `papers/cet6/audio/<session>/<primary_id>.mp3` (gitignored, ~795 MB, 23.3 h);
  `papers/cet6/audio/manifest.json` + `_audio_index.json` + `../papers_index.json`
  (`audio_file`, `audio_duration_s`) record the exact path/duration.  Every file
  was ffprobe-verified against `audio_dur` (all 52 within 20 s).
  *How*: Bilibili `playurl` DASH audio; the primary CDN host (`cn-jsnj-fx-*`)
  is unreachable here, the backup `upos-sz-*` hosts work.  Re-download with
  `python tools/paper-pipeline/cet6_audio.py --workers 7`.
* **Proofreading (structural fixes applied in the pipeline)**:
  - word-bank delimiter `A). word` / `Word Bank:` label + wrapped bank lines
    (`reading_fixes.py`) -> fixed 2018.06 sets 2/3, 2025.12 sets 1/2/3, etc.
  - cloze section anchored on `Questions 26 to 35` when Section A / cloze
    Directions are missing (`build_corpus.py`) -> fixed 2019.12 set 3.
  - Chinese part-heading regexes tightened so a stray `写作 30分钟 …` line no
    longer hijacks the part split (`build_corpus.py`) -> fixed 2025.12 set 3.
  - sets whose PDF omits the shared listening part (2025.12 set 3) are detected
    instead of mis-parsing reading text as listening.
  - 2026.06 matching statements (`1. 36. ...` prefix) -> 2026.06 sets 1-3.
  - two independent read-only reviewer agents spot-checked 2019_12_3, 2025_12_3,
    2018_06_2, 2025_12_1, 2025_06_3 against the raw sources.
* **Still open / known defects** (see `completeness.md`):
  - 2015.06 / 2015.12 + 2019.12 set 2: word bank collapsed to one letterless
    concatenated string in the Word source — cannot be letter-mapped without
    guessing, left flagged.
  - 2025.06 (esp. set 3): scanned PDF OCR is weak — set 3 listening options are
    empty.  Needs higher-quality re-OCR / manual repair.
  - **Writing prompts missing (2025.06 sets 1–3)**: `papers/cet6/2025_06/cet6_2025_06_{1,2,3}.txt`
    have an empty `WRITING` section.  The source PDFs are not materialised
    locally (`raw/` is gitignored and absent), so the prompts cannot be
    recovered without re-fetching; they are left blank rather than fabricated.
    `completeness.md` shows `Writing ❌` for these three.
  - a few 24/25 option blocks, 8-9/10 matching statements, 9/10 cloze blanks.
* **Answers / transcripts**: 38 full + 14 partial dual-source key sets written
  (52/68 papers; see `completeness.md`); 16 papers still `answer_source: missing`;
  transcripts remain absent (never fabricated).
* Source binaries (`papers/cet6/raw/`, ~185 MB) and audio are gitignored and not
  committed.
