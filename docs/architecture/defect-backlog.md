# Defect and test backlog

Source: the 2026-12-13 full-repository correctness review (batch T1). Three
review fleets ran in parallel over `packages/cet_core`, `apps/ak_cet`, and
`tools/paper-pipeline` plus the corpus and local verification skills. One
independent reconciler re-read every citation against the code at `7083bbc` and
accepted, downgraded, or rejected each finding. The 32 fleet findings became 30
accepted or partial items and 2 rejected duplicates. One item the reviewer hit
first-hand (`F4-1`) was added separately.

Severity is the reconciler's confirmed severity. `P0` means a student can lose
data, see a wrong score, or crash; `P1` means wrong behaviour on a reachable
edge or a gate that cannot fail; `P2` means latent or diagnostic. Each row's
regression test is the definition of fixed.

The **Status** column records the 2026-12-21 re-verification: `fixed` items were
re-checked against the current code and are covered by the regression test named
in the same row; `open` items are still unresolved.

## P0 (6)

| ID | Defect | File:line | Regression test | Status |
|---|---|---|---|---|
| F3-2 | Numeric prose becomes extra interactive cloze blanks. Ten papers, both canonical and bundled copies, e.g. `by [29] percent ... by [29] percent` on `2022_12_1`. The UI binds every occurrence to the same `readingAnswers[29]`, and the strict validator's set of unique numbers hides it. | `tools/paper-pipeline/build_corpus.py:823-835`; `papers/2022_12/2022_12_1.txt:147`; `apps/ak_cet/lib/ui/exam/reading_workspace.dart:178-204` | `test_cloze_underlines.py`: `normalize_cloze_blanks_text("by 29 percent") == "by 29 percent"` and every real label 26-35 occurs exactly once corpus-wide. `cloze_rendering_test.dart`: `[26]` is a pill, tap it, assert `selectedClozeBlank == QuestionNum(26)`. | fixed |
| F1-1 | A pasted reply whose JSON score is non-finite (`1e309` decodes to infinity) escapes `AiGradeRejected` and throws `UnsupportedError` in the shipping app. The eval tagger has the same unguarded `toInt()`. | `packages/cet_core/lib/src/grading/ai_grade_parser.dart:241-245`; `packages/cet_core/tool/ai_grade_eval/reply_shape.dart:112` | `ai_grade_parser_test.dart`: `writing_15: 1e309` plus a valid translation returns `AiGradeRejected(scoreOutOfRange)`. `ReplyShape` fixture tags `score_out_of_range` without throwing. | fixed |
| F2-1 | `exitToLibrary` does cleanup after two awaits and checks the session epoch only at the end. Starting exam B in that window cancels B's state/event subscriptions and clears its key maps, so B grades on screen but its attempt and mistakes are never recorded. | `apps/ak_cet/lib/app/ak_cet_controller.dart:349-381` | `widget_test.dart`: fake audio engine with a delayed `pause()`, exit A, start B, release, submit B; assert B appears in `listAttempts()` and its mistakes were saved. | fixed |
| F3-3 | Strict validation accepts an incomplete or divergent index: missing entries, missing runtime-required fields (`title`, `set`, `listening_mode`), index/META mismatch, duplicate IDs, and `build_corpus --sessions` overwriting the full index with a subset. | `tools/paper-pipeline/validate_corpus.py:368-395`; `packages/cet_core/lib/src/parser/paper_corpus_parser.dart:27-50`; `tools/paper-pipeline/build_corpus.py:1568-1626` | `test_validate_corpus.py`: nonzero exit for empty index, unindexed txt, each missing field, duplicate IDs, index/META mismatch. `build_corpus` test: `--sessions` cannot shrink a full index. | fixed |
| F3-4 | Strict validation accepts shared-reading self-cycles and cycles, which the app refuses with `FormatException('Cyclic paper dependency ...')`. Shared papers skip all reading checks. | `tools/paper-pipeline/validate_corpus.py:157-159,199-285`; parser guard at `packages/cet_core/lib/src/parser/paper_corpus_parser.dart:177-180` | `test_validate_corpus.py`: strict failure for `A->A`, `A->B->A`, and a chain ending without reading content; a chain ending at a complete paper passes. | fixed |
| F1-9 | The eval rows cache keys only on item, variant and judge. A rerun at a different `max_tokens`, effort, or prompt reuses old rows and the new summary labels them with the current configuration. | `packages/cet_core/tool/ai_grade_eval/run_eval.dart:156,434` | New `ai_grade_eval_run_test.dart`: seed a 12000-token row, rerun at 3000, assert a new call happens and the summary does not reuse the row; same config still resumes. | fixed |

## P1 (18)

| ID | Defect | File:line | Regression test | Status |
|---|---|---|---|---|
| F1-2 | A malformed latest contract block is skipped and an older valid block's score is applied, so the trailing `invalidJson` path is unreachable in that shape. | `ai_grade_parser.dart:80-87` | Two same-schema blocks, second malformed: assert `invalidJson`, not the older score. | fixed |
| F1-4 | The AI prompt says `听力/阅读可自动判分` when only one of the two has a key. Real on `2016_06_3`. | `markdown_report_builder.dart:405-406` | `grading_test.dart`: `2016_06_3` prompt contains `阅读可自动判分` and not `听力/阅读可自动判分`. | fixed |
| F1-7 | `acceptance_rate_untruncated` can exceed 1.0, and accuracy tables include accepted truncated rows while the doc says they are excluded. | `grading_metrics.dart:143-146`; `docs/architecture/ai-grading-eval.md:106-107` | `grading_metrics_test.dart`: mixed rows give `acceptedUntruncated / untruncatedCount`, always <= 1; pin the accuracy population. | fixed |
| F1-8 | Inter-judge agreement compares only the first two rows per item, so a third judge never changes any number. | `grading_metrics.dart:225-230` | Three judges 10/12/12: assert 3 pairs (or reject configurations above two judges). | fixed |
| F2-2 | An old audio prefetch or a local file loads over the next exam: `startExam` and `loadLocalAudioFile` never advance `_audioFetchEpoch` or reset the source. | `ak_cet_controller.dart:450,494-505,553-560` | `widget_test.dart`: begin A's fetch, start B, emit A completion; assert B's source and fetch event unchanged. Local file during a fetch stays. | fixed |
| F2-3 | Ranged resume accepts any `206` and does not check that `Content-Range` starts at the requested offset, so a mismatched range can promote a corrupt file. | `bili_audio_fetcher.dart:568,573-605,651-666` | `bili_audio_fetcher_test.dart`: `.part` of 5 bytes, `bytes 0-4/10` response: assert failure, no final file, no append. | fixed |
| F2-4 | A user-supplied missing answer key is used for grading but the missing-key header and editor never clear, and the all-target view stays hidden while a built-in key is absent. | `results_screen.dart:705-707,728-731,1710-1715` | `library_results_flow_test.dart`: enter the last missing override, assert the missing count clears and an existing key becomes editable. | fixed |
| F2-5 | An open practice builder copies `countUpTimer` and `instantReveal` once, so later settings changes do not reach the switches or the emitted `PracticeMode`. | `library_screen.dart:1595-1605,1787-1795` | `settings_localization_test.dart`: change both prefs, start practice, assert the mode carries the new values. | fixed |
| F2-6 | Starting paper B hides unfinished paper A's resume row permanently (no scan after a graded exit), so A is orphaned until restart. | `ak_cet_controller.dart:203,382-393` | `widget_test.dart`: seed A, start and submit B, return; assert A is pending without `initialize()`. | fixed |
| F2-8 | `saveAttempt` and `clearActiveSession` are not atomic. A failure of the second reports failure after the attempt committed, leaving a snapshot that can be resubmitted as a duplicate. | `ak_cet_controller.dart:918-929` | Fault-inject `clearActiveSession`: after reload, no committed attempt plus live snapshot can coexist. | fixed |
| F3-1 | `sync_assets --check` passes an empty source (`SYNC OK: 0 files`); write mode deletes the destination before renaming a staging dir that empty input never created. A source without `papers_index.json` also passes. | `tools/sync_assets.py:19-52` | New `tools/test_sync_assets.py`: empty and index-less sources fail `--check` and leave a sentinel destination intact. | fixed |
| F3-5 | The app verification gate accepts a one-paper corpus (`-gt 0` checks), while its skill claim says 70 papers. | `verify.ps1:138-139,155-158`; `verify_ak_cet_test.dart:173-174` | Assert `indexedPaperCount == 70`; a one-paper fixture fails launch and doctor. | fixed |
| F3-6 | Index paths are not contained: absolute paths and `..` escape `papers_dir` and evade the measured zip payload. | `validate_corpus.py:387-388,301-309` | Strict failure for absolute paths, `../outside.txt`, and symlink escapes. | fixed |
| F3-7 | Sync globs one level (`*/*.txt`) while validation recurses; sync never checks `pubspec.yaml`, so a mirrored session dir can be absent from the asset list and never packaged. | `tools/sync_assets.py:19-37`; `apps/ak_cet/pubspec.yaml:73-97` | Nested source txt mirrored or rejected; every session dir has an asset entry. | fixed |
| F3-8 | The OCR cache ignores requested DPI while the manifest records the new DPI. | `tools/paper-pipeline/ocr_answers.py:204-211,322-324,365-369` | Seed 180-DPI cache, request 300: either rerun or keep original metadata; DPI in the cache key. | fixed |
| F3-9 | Match answer keys may name paragraphs the paper does not have (`36: Z` with paragraphs A-N passes). | `validate_corpus.py:274` | Paper with A-I and key `36: J` fails; last real letter passes. | fixed |
| F3-10 | The proof step never reopens `database.snapshot.sqlite` and hardcodes `snapshotContainsPersistedSession: true`; cleanup does not require the evidence files. | `verify_ak_cet_test.dart:329-342,369`; `verify.ps1:186-202` | Reopen the snapshot with a fresh `AppDatabase` and assert paper/section/draft; deleting any proof file fails cleanup. | fixed |
| F4-1 | Every `pubspec.lock` is gitignored, so a fresh checkout resolves new versions. In this review a fresh worktree resolved `sqlite3 3.9.3` instead of the `.dart_tool` cache's `3.9.2`, and the native-asset hook stalled on a network build, blocking `flutter test` for 30 minutes. Reviewer-added, found while running the gate. | `.gitignore:3`; `apps/ak_cet/pubspec.yaml` | Track the lock (or an equivalent constraint pin) and assert CI resolves the pinned versions. | open |

## P2 (6)

| ID | Defect | File:line | Regression test | Status |
|---|---|---|---|---|
| F1-3 | Keyless listening with audio present is labelled `scored` and `0 / 248.5` instead of `noKey`. No current corpus paper can produce the combination; latent. | `section_scorecard.dart:137-143`; `exam_grader.dart:57` | Synthetic paper: audio, reading keys, no listening keys; assert `noKey`, `points710 == null`, prompt without `听力: 0 / 248.5`. | fixed |
| F1-5 | Empty `readingSubTypes` in reading practice blocks every answer in the reducer, while `ReportScope.of` expands it to all subtypes. App UI cannot build that mode; core clients can. | `exam_reducer.dart:304-309`; `report_scope.dart:30` | Build the mode through the public API, pick a cloze answer, assert engine and report scope agree. | fixed |
| F1-6 | `RevealPracticeAnswer` does not check `mode.sections` or the running section, so a manually seeded out-of-scope answer can reveal and emit a mistake. No app caller reaches it. | `exam_reducer.dart:1286-1319` | Writing-only practice, seed a reading answer, reveal it; assert unchanged state and no events. | fixed |
| F1-10 | An all-rejected eval arm renders `max_abs_error: null` as `0`, next to `-` for MAE and bias. | `report.dart:64,77,229` | One rejected row: assert the max-error cell is `-`. | fixed |
| F1-11 | Reply-shape diagnostics tag the first contract block while the parser scores the last. | `reply_shape.dart:28-36,66`; `ai_grade_parser.dart:80` | Two blocks, numeric first, textual last: parser rejects `scoreNotInteger`, shape tags `score_as_string`. | fixed |
| F3-12 | `verify.ps1` resolves `flutter` in a different order than AGENTS.md and only sets the mirror variables when unset. | `verify.ps1:20-25,27,95-100`; `AGENTS.md:14-25` | Fake roots and sentinel mirrors: PATH `.bat` beats root extensionless, mirrors always overwritten. | fixed |

## Fixed in the review commit

- `F3-11` README drift: `README.md:117` said Drift schema v2 (now v4),
  `README.md:130` said `304,568` generated / `52,452` distinct / depth `14`
  while the linked receipt says `1,925,128` / `280,788` / `16`. Test counts on
  `README.md:104` said 50 core / 64 Flutter; measured 126 and 88, Python 18
  unchanged. All four corrected.
- The ADRs under `docs/architecture/adr/` record the decisions this review
  confirmed, including the two risks the backlog still tracks (range resume in
  ADR 0007, validator blind spots in ADR 0006).

## Rejected findings

- `F2-7` duplicate of `F1-3`: same keyless-listening branch in
  `section_scorecard.dart:134-143`. Counted once.
- `F2-9` duplicate of `F3-11`: same README schema-v2 drift. Counted once, with
  the TLC numbers included.

## Provenance

Fleet reports and the reconciliation table were written under the review
machine's `%TEMP%/ak-cet-t1/` and are not committed. Reviewed HEAD:
`7083bbc75cb9e5c9f2f164c66fa28557ad63f4be`. This document is the durable record;
line numbers refer to that HEAD plus the doc fixes in this commit.
