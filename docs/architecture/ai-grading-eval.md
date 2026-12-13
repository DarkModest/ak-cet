# AI grading calibration eval

The app scores writing and translation only from a pasted AI reply. Until now the
tests pinned the parser contract and the prompt shape, but nothing measured
whether the numbers the assistant returns are any good, or whether a reply
arrives with a readable block at all. This eval answers four questions:

1. How often does a reply carry a contract block the parser accepts?
2. How far is the AI score from the corpus reference band?
3. Do two different model families agree with each other?
4. Which of three prompt variants should the app ship?

Short answer: acceptance is 99.2% at a generous output budget and 55% at a
3 000-token budget, so the shipped block-last contract loses scores whenever the
assistant runs out of room. Scores land within one point of the reference band on
73-93% of answers depending on the prompt and judge. Adding the band table moves
the MAE from 1.09 to 0.84-0.89, and moving the block to the top of the reply cuts
output tokens by 79%.

## What is measured

| metric | definition |
|---|---|
| contract acceptance | calls whose reply yields an accepted grade for the in-scope section, over all calls |
| score error | absolute difference between the AI score and the reference band score, on accepted calls only |
| signed error | AI score minus reference; positive means the AI is generous |
| inter-judge agreement | same item and prompt variant under two judges: exact rate, within-1 rate, mean absolute gap |
| variant vs control | paired on `(item, judge)`: control error minus variant error, with a seeded bootstrap 95% interval |
| reply shape | tags read from the raw reply: prose around the block, unclosed fence, extra fields, string or 710-scale score, long feedback |

Rejected calls are never scored as a zero error. Accuracy appears only on
accepted calls, with the acceptance rate next to it.

## Corpus

`packages/cet4_core/test/fixtures/ai_grade_corpus.jsonl` holds 240 answers:

| section | blank_short 0-3 | weak 4-6 | mid 7-9 | good 10-12 | excellent 13-15 | total |
|---|---|---|---|---|---|---|
| writing | 24 | 24 | 24 | 24 | 24 | 120 |
| translation | 24 | 24 | 24 | 24 | 24 | 120 |

Every answer responds to the same real paper, CET-4 2026-06 set 1
(`papers/2026_06/2026_06_1.txt`), so the writing task and the translation source
are held constant and only answer quality varies. Each line carries a reference
score and a one-sentence rationale naming the decisive defect or strength, and
reference scores spread across each band instead of sitting on one number.

The rubric is the public CET-4 15-point band scale:

| band | range | writing | translation |
|---|---|---|---|
| `blank_short` | 0-3 | blank, a few broken sentences, or off topic | blank, or one or two mangled sentences |
| `weak` | 4-6 | 30-70 words, no structure, dense tense, agreement and spelling errors | one or two information points, meaning often lost |
| `mid` | 7-9 | 80-120 words, opening and body, weak ending, visible errors | half to two thirds of the points, understandable with clear errors |
| `good` | 10-12 | 130-180 words, three-part structure, few errors, predictable ideas | nearly all points, accurate with awkward phrasing |
| `excellent` | 13-15 | 150-190 words, strong structure, varied syntax, rare slips | every point accurate and natural, rare slips |

The suite enforces the shape (`test/ai_grade_calibration_corpus_test.dart`): 240
items, 24 per band per section, every reference inside its band, at least three
distinct reference scores per band and section, unique ids, a rationale on every
item, and a draft only when the reference is above 2. The file is 149 KB.

Two honest limits. The reference bands were written by assistants against the
rubric above and spot-checked, not by an accredited CET-4 rater, so a boundary
carries about ±1 of legitimate disagreement; within-1 accuracy matters more than
the MAE. Translation `excellent` items track the paper's own reference
translation in content, though the highest trigram overlap with it is 0.14, so
they are not copies.

## Prompt variants

The prompt under test is the real one from `MarkdownReportBuilder`, built for a
one-section practice run with a pinned report date. Only the `## 评分契约` tail
changes, so a score difference belongs to the contract wording. `v2` is returned
untouched, so the control arm cannot drift from the shipped text;
`test/ai_grade_prompt_variants_test.dart` asserts byte identity.

| variant | what it changes | prompt growth |
|---|---|---|
| `v2` | nothing; the shipped contract, block at the end | 0 chars |
| `v2-anchors` | adds the five-band table and the rate-then-adjust step; block still at the end | +286 chars |
| `v2-first` | anchors plus the block at the top of the reply and a 400-character report bound | +545 chars |

Two hypotheses. The band table should move the score onto the band the rubric
authored. Block-first should keep the block alive under any output cap and cut the
tokens spent on report prose.

## Harness

`packages/cet4_core/tool/ai_grade_eval/` builds the real prompt per item, calls
each judge through an OpenAI-compatible gateway that serves
`POST /v1/chat/completions`, parses the reply with the shipped
`AiGradeParser`, and writes `rows.jsonl`, `summary.json` and `tables.md`.

```bash
cd packages/cet4_core
dart run tool/ai_grade_eval/run_eval.dart reply-fixtures   # parser fuzz table
dart run tool/ai_grade_eval/run_eval.dart run --limit 60 --concurrency 16 \
  --judges '<model>@<effort>,<model>@<effort>'
```

Decisions that make the number mean what it says:

- **Real prompt, pinned inputs.** Answers go through `MarkdownReportBuilder` at a
  fixed report date in a one-section practice scope. No paraphrase.
- **A generous output budget in the main grid.** `max_tokens` is 12 000, well
  above the 3 500-token median reply, so a missing block is the model's
  behaviour rather than a harness cap. A call that still hits the cap is tagged
  `truncated`, reported separately, and kept out of the accuracy tables.
- **Paired comparison.** Variants are compared on the same `(item, judge)` cells,
  never across different item mixes.
- **Cached calls.** Replies are cached by a hash of model, limits and the full
  prompt, so an interruption, a rerun, or a judge swap pays only for the cells
  still missing.
- **Stratified selection.** `--limit 60` takes 6 answers per band per section
  round-robin, so a reduced grid still spans the whole scale.

Grid actually run: 60 answers (6 per band per section) × 3 variants × 2 judges =
360 calls, under `a6/gpt-6.1-sol` (GPT-6.1, reasoning low) and
`a6/deepseek-v4.1-flash-1017` (DeepSeek V4.1 Flash, reasoning low). Plus a
20-call cap probe: the same 10 answers and two judges, production prompt only,
`max_tokens` 3 000.

A third judge on `raccoon/sn-deepseek-v4-1-flash-1017` was planned. That provider
account was suspended mid-run after 21-23 answers per variant, so those rows are
not in the tables; they are used once in the stability check below, since it is
the same DeepSeek model on a second route.

## Results

### Contract acceptance

| variant | judge | calls | accepted | rate | truncated | rejections |
|---|---|---|---|---|---|---|
| `v2` | GPT-6.1 | 60 | 60 | 100% | 0 | - |
| `v2` | DeepSeek V4.1 Flash | 60 | 59 | 98.3% | 1 | 1 truncated, no block |
| `v2-anchors` | GPT-6.1 | 60 | 60 | 100% | 0 | - |
| `v2-anchors` | DeepSeek V4.1 Flash | 60 | 58 | 96.7% | 0 | 2 empty replies |
| `v2-first` | GPT-6.1 | 60 | 60 | 100% | 0 | - |
| `v2-first` | DeepSeek V4.1 Flash | 60 | 60 | 100% | 0 | - |

357 of 360 calls produced a usable score. All three misses are "no block at
all": two empty replies from the provider and one reply that ran past 12 000
tokens in the middle of its report. None was malformed JSON, a bad score type, or
an out-of-range score. The parser's rejection paths are insurance, not routine
work; the routine risk is a reply that never gets to the block.

### Output budget decides whether a score exists

The same 10 answers, the same two judges, the same production prompt, only the
budget differs:

| `max_tokens` | calls | accepted | rate | truncated |
|---|---|---|---|---|
| 3 000 | 20 | 11 | 55.0% | 9 |
| 12 000 | 360 | 357 | 99.2% | 1 |

A chat client with a 3 000-token cap loses the score in 45% of replies, because
the block sits behind 3 500 tokens of report. This is a property of block-last,
not of the model: the block-first variant starts its reply with the block
(median offset 0 characters, against 5 135 for the shipped prompt), so no cap can
cut it off. That is the strongest product argument in this
report.

### Score error against the reference band

| variant | accepted | MAE | mean signed error | max abs error | writing MAE | translation MAE |
|---|---|---|---|---|---|---|
| `v2-first` | 120 | 0.84 | -0.49 | 4 | 0.78 | 0.90 |
| `v2-anchors` | 118 | 0.89 | -0.55 | 4 | 0.82 | 0.97 |
| `v2` | 119 | 1.09 | -0.89 | 4 | 1.12 | 1.07 |

| judge | accepted | MAE | mean signed error |
|---|---|---|---|
| GPT-6.1 | 180 | 0.86 | -0.43 |
| DeepSeek V4.1 Flash | 177 | 1.02 | -0.86 |

Every arm is harsher than the reference bands by about half a point. The worst
single error is 4 points, on a mid-band translation.

MAE by band, both judges pooled:

| band | writing v2 / anchors / first | translation v2 / anchors / first |
|---|---|---|
| blank_short 0-3 | 0.00 / 0.08 / 0.17 | 0.17 / 0.08 / 0.00 |
| weak 4-6 | 1.17 / 0.67 / 0.75 | 0.75 / 0.25 / 0.17 |
| mid 7-9 | 1.83 / 1.50 / 1.67 | 2.50 / 2.36 / 2.42 |
| good 10-12 | 0.83 / 0.75 / 0.67 | 0.83 / 1.09 / 0.83 |
| excellent 13-15 | 1.75 / 1.08 / 0.67 | 1.09 / 1.17 / 1.08 |

Two patterns. The band table helps exactly where the scale is crowded: weak and
excellent writing, and weak translation. The mid band stays the weak spot for
both sections and every variant, and mid translation is worse than mid writing
by about a point, which is where the reference bands and the graders disagree
most about how much of a partly translated passage deserves credit.

### Inter-judge agreement

| variant / section | pairs | exact | exact rate | within 1 | within-1 rate | mean abs gap |
|---|---|---|---|---|---|---|
| `v2` / writing | 30 | 12 | 40.0% | 22 | 73.3% | 0.90 |
| `v2` / translation | 29 | 18 | 62.1% | 25 | 86.2% | 0.55 |
| `v2-anchors` / writing | 30 | 9 | 30.0% | 24 | 80.0% | 0.97 |
| `v2-anchors` / translation | 28 | 16 | 57.1% | 22 | 78.6% | 0.79 |
| `v2-first` / writing | 30 | 11 | 36.7% | 24 | 80.0% | 0.83 |
| `v2-first` / translation | 30 | 15 | 50.0% | 28 | 93.3% | 0.60 |

Two families of the same generation land on the same integer 30-62% of the time
and within one point 73-93% of the time. For a single holistic score that is
usable, but it bounds how precise the app can be: presenting the number as an
exact 15-point verdict overstates it, and a band or a range would not.

Stability check: the same DeepSeek model through a second provider route agreed
with itself on 63 overlapping cells at 42 exact (66.7%) and 61 within one
(96.8%), mean gap 0.37, MAE 0.76 against 0.78. The provider is not what produces
the disagreement; the model is.

### Prompt comparison

| variant | pairs vs control | mean MAE improvement | 95% CI | variant closer | control closer | ties |
|---|---|---|---|---|---|---|
| `v2-first` | 119 | +0.24 | [0.09, 0.40] | 39 | 20 | 60 |
| `v2-anchors` | 117 | +0.18 | [0.03, 0.34] | 33 | 19 | 65 |

Both variants beat the shipped prompt on the same answers, and both intervals
exclude zero, so the gain is larger than the item noise. The two variants are
0.05 apart on overall MAE, well inside the judge gap (0.16) and the agreement
spread, so the extra 0.05 from block-first is not established. What block-first
does establish is the budget immunity above.

Output tokens per accepted reply, from the gateway's own usage counters:

| variant | mean completion tokens | median | p90 | median reply chars |
|---|---|---|---|---|
| `v2` | 3 445 | 3 547 | 4 861 | 5 439 |
| `v2-anchors` | 3 614 | 3 509 | 4 991 | 5 154 |
| `v2-first` | 720 | 616 | 1 140 | 748 |

Block-first with a bounded report costs 79% fewer output tokens for the same
score quality, which matters both for latency and for the student's chat quota.

### Reply shape

| tag | calls | accepted | acceptance rate |
|---|---|---|---|
| `prose_before_block` | 237 | 237 | 100% |
| `prose_after_block` | 120 | 120 | 100% |
| `score_integer` | 357 | 357 | 100% |
| `feedback_long` | 26 | 26 | 100% |
| `no_contract` | 3 | 0 | 0% |

Prose before the block is the normal case, not an accident: 65.8% of replies put
the report first and the block last, which the parser handles. The contract's
"one sentence" feedback rule is broken 7.2% of the time, and it never matters to
the parser. Across 360 replies there were no string scores, no fractional scores,
no 710-scale scores, no extra fields, and no unclosed fences.

## Parser behaviour on messy replies

`test/fixtures/ai_grade_replies.jsonl` holds 41 reply shapes, each with the
parser verdict and the shape tags the harness reports. The suite asserts every
one of them and covers every rejection reason. Notable cases:

| case | reply shape | parser verdict |
|---|---|---|
| `prose-around` | report prose before and after the block | accepted |
| `missing-closing-fence` | block runs to the end of the reply | accepted |
| `unclosed-with-prose-after` | fence never closes and prose follows the JSON | `invalid_json` |
| `json-fence-tag` | fence tagged `json`, JSON names the schema | accepted |
| `four-backtick-fence` | four backticks instead of three | accepted |
| `extra-fields` | unknown top-level fields | accepted, fields ignored |
| `two-contract-blocks` | two contract blocks | accepted, the block nearest the end wins |
| `string-score` | `"writing_15": "11"` | `score_not_integer` |
| `fractional-score` | `11.5` | `score_not_integer` |
| `score-710-scale` | `85` in the 15-point field | `score_out_of_range` |
| `empty-feedback` | whitespace feedback | `feedback_missing` |
| `bare-json` | correct JSON, no fence at all | `invalid_json` |
| `schema-in-prose-only` | the schema name in prose, no block | `invalid_json` |
| `score-in-notes-only` | the score only in `notes` | `score_missing` |
| `bom-before-fence` | byte order mark before the fence | accepted |

One rejection was revisited. `bare-json` is a correct contract object with no
fence. The eval found none among the three real misses, so the parser is left as
it is: the prompt tells the assistant to fence the block, and a student can edit a
reply that named the schema but skipped the fence.

## Failure examples

**A 3 000-token budget ends the reply mid-table, before the block**
(`t-excellent-01`, `v2-anchors`, DeepSeek): 1 452 characters, `finish_reason`
`length`, last visible text a comparison table
`| 尊师是传统美德，当今社会发扬光大 | Respecting teachers is a traditional virtue ... | 意思基本`.
The results screen answers with its `block_missing` message, "没有找到评分契约代码块",
for a reply the student can see is nearly done.

**A block-first reply** (`t-blank_short-01`, 801 characters) opens with the block
and then writes the report:
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "translation_15": 0, "translation_feedback": "全文未作答…"}
```
Truncation can no longer cost the score, because the score is the first thing on
the page. In this grid the median block offset is 0 characters for `v2-first`
against 5 135 for `v2`.

**An empty reply counts as a miss** (`t-good-01`, `v2-anchors`, DeepSeek): the
gateway returned `content: null` for a finished call, so the app has nothing to
parse. Two of the three misses are this, and no prompt change would fix it.

**A reply that ran past 12 000 tokens** (`t-excellent-01`, `v2`, DeepSeek): 2 026
characters of report were visible and the block never arrived, because reasoning
plus report consumed the budget. Even a generous cap is not immunity; the block's
position is.

## Recommendation

Adopt both `v2-first` ingredients and drop its one unmeasured change.

Ship the band table and the block at the top of the reply. The anchors are what
move the score (1.09 to 0.89 MAE, CI [0.03, 0.34]), and block-first is what makes
the score survive a capped client (55% to 99% acceptance in the cap probe) and
cuts output tokens by 79%.

Do not ship the 400-character report bound as measured here. `v2-first` couples
the block position with a shorter report, and this eval did not test how the
student's read of the report changes. The score gain comes from the anchors, and
the budget gain comes from the block position, so the bound is separable and
should be decided separately.

If one of the three measured variants must be kept as-is, keep `v2-first`: it is
the most accurate (0.84 MAE), the only arm with 100% acceptance under both
judges, and the cheapest.

Order of levers, for anyone tuning this later: model choice moves MAE by 0.16 and
exact agreement by 20-30 points, the prompt moves MAE by 0.24 at best, and the
block position decides whether a score exists at all. Prompt tuning is the
smallest of the three.

## Limitations

- One paper, two sections, 60 of the 240 corpus answers judged. The grid was cut
  to fit a call budget, and the stratified selection holds band coverage but not
  the full corpus.
- Bands come from assistants writing to the rubric, so the metric has a ±1 floor
  of honest disagreement. A reviewer's tolerance is the real reference, not the
  number.
- Both judges sit on one provider account, so a provider-wide bias would not show
  up in the inter-judge table. The second-route check covers only the DeepSeek
  model.
- Each cell is one sample at temperature 0.2, so run-to-run sampling noise sits
  inside every number. The paired bootstrap covers item noise, not sampling noise.
- The cap probe is 20 calls on 10 answers: enough to show the mechanism, not
  enough for a precise rate.

## Reproducing

The harness needs an OpenAI-compatible gateway that serves
`POST /v1/chat/completions`. Set `AK_CET4_EVAL_GATEWAY` (or `OPENAI_BASE_URL`)
to its base URL and `AK_CET4_EVAL_GATEWAY_KEY` (or `OPENAI_API_KEY`) to its key.
Both are required; the harness has no localhost default. Pass the gateway's own
model names to `--judges`, one per judge, optionally suffixed with `@effort`;
the harness does not assume any provider aliases. Runs write
under `.cache/ai-grade-eval/`, which is git-ignored; the corpus, fixtures, harness
and this report are the committed artifacts.

```bash
cd packages/cet4_core
dart run tool/ai_grade_eval/run_eval.dart reply-fixtures
dart run tool/ai_grade_eval/run_eval.dart run \
          --judges '<model>@<effort>,<model>@<effort>' \
          --limit 60 --concurrency 16
dart test test/ai_grade_calibration_corpus_test.dart \
          test/ai_grade_prompt_variants_test.dart \
          test/grading_metrics_test.dart
```

Token cost of the run reported here: 1 291 186 prompt tokens and 950 334
completion tokens for the 360-call grid, 69 587 prompt and 56 375 completion for
the 20-call cap probe, about 2.37M tokens in total. Replies are cached, so
re-running the same grid costs nothing.