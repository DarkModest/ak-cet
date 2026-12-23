---
name: verify-exam-engine
description: Formally verify the ExamReducer and ExamController state-machine invariants in packages/cet_core using TLA+/TLC via /statechart plus Dart engine regression tests. Reach for this before or after editing exam_reducer.dart, exam_controller.dart, session.dart, or ExamPaper.readingQuestionSubType.
---

# Verify Exam Engine

Formally verify the `ExamReducer` state machine (`packages/cet_core/lib/src/engine/exam_reducer.dart`) against its TLA+ specification and code-level test suite.

## Why TLA+ / TLC

Unit tests verify scripted transitions, while TLC exhaustively checks all reachable command sequences and timeout interleavings (280,788 distinct states across 1,925,128 generated states at depth 16 under bounded config; verbatim receipt in `receipts/tlc.out`) for pause-veil lock integrity, idempotent section submission, mistake-event deduplication, practice subtype isolation, out-of-order section wrapping, shared Reading+Translation timer-pool expiration, and elapsed-time consistency. Developers can run TLC locally with Java 11+ and `tla2tools.jar`.

## Sync-Commit SHA

- **Verified code baseline:** `2978d19` (checked 2026-12-23 on `feat/cet6-inferred-keys`, `v1.0.5` tree: `ExamReducer.tla`/`.cfg` and the mapping below still describe `exam_reducer.dart`, TLC reached the same 280,788 distinct states (1,925,128 generated, depth 16) with all eight rules holding, and `dart test test/engine_test.dart` passed 31 tests). Since the prior `90e8272` baseline, the branch changed only CET-6 answer-key data, model-inference/provenance evidence, completeness/index metadata, the strict validator single-source guard, pipeline tests, and the `v1.0.5` version bump; `exam_reducer.dart`, `exam_controller.dart`, `session.dart`, `paper.dart` and the model were untouched, so the model needed no update. See `receipts/report.md` for the drift review.
- Advance this SHA only after confirming the TLA+ model, code-to-model mapping, and Dart tests still match the code at the new commit (see `/maintain-formal-verification-skill`).

## Coverage Map

### Covered Files and Symbols

| Code Symbol | TLA+ Action / Variable | Guarantee |
|---|---|---|
| `ExamReducer.initialState` (`exam_reducer.dart`) | `Init` | Valid initial `RunningPhase`, `sectionOrder`, and `allowedSubtypes` across `StrictMockMode` and `PracticeMode`. |
| `ExamReducer.reduce` `PausedVeilPhase` guard (`exam_reducer.dart`) | `TogglePause`, `PausedNoOp` | While paused, only unlock restores `resumeTo`; all other commands leave answers, timers, submissions, and mistakes unchanged. |
| `ExamReducer._pickOption` (`exam_reducer.dart`) | `PickListening`, `PickReading` | Listening/reading updates respect `allowedSubtypes`, careful second-click deselect removes/clears, and `instantReveal` emits at most 1 mistake. |
| `ExamReducer._revealPracticeAnswer` (`exam_reducer.dart`) | `RevealPractice` | Only allowed in `PracticeMode` for allowed subtypes (permits `qL` checks when `listening` is scheduled or omitted, gating mistake emission on `hasAudio` and non-empty `answers["qL"]`). |
| `ExamReducer._jumpToSection` (`exam_reducer.dart`) | `JumpSection` | Cannot jump out of `sectionOrder` or into already-submitted sections in `StrictMockMode`. |
| `ExamReducer.timerPoolFor`, `ExamReducer.timerPoolElapsed`, `ExamReducer.timerPoolLimit` (`exam_reducer.dart`) | `PoolSections`, `PoolElapsed` | Single source of truth unifying `reading` and `translation` into one 70-minute (`4200000 ms`) timer pool while preserving standalone limits (`writing`, `listening`, and single-section practice). |
| `ExamReducer._tickElapsed` (`exam_reducer.dart`) | `Tick` | Advances section and running elapsed together; enforces `PoolElapsed` against `timerPoolLimit` in `StrictMockMode`, and on expiration submits the current section and then each other unsubmitted scheduled pool section inside the same `TickElapsed` command, grading only after the last submit. |
| `ExamReducer._submitSection` (`exam_reducer.dart`), `ExamController.restore` (`exam_controller.dart`), & `AkCetController.resumePendingSession` (`ak_cet_controller.dart`) | `DoSubmitPool`, `DoSubmit`, `SubmitCurrent`, `SubmitExplicit` | Idempotent per section (`completedCount[s] <= 1`); wraps to next unsubmitted section only when submitting `curSec`, otherwise leaves `curSec` and `runningElapsed` unchanged until all sections are submitted; deduplicates mistakes against `revealed`; gates listening mistakes on `hasAudio`; reconciles `runningElapsed` into `sectionElapsed` and `totalElapsed`. |
| `ExamPaper.readingQuestionSubType` (`paper.dart`) | `SubtypeOf` | Restricts reading questions to present `blankNums` / `statements` / `passages` memberships. |

### Bounds, Assumptions, and Exclusions

- **Model bounds (`ExamReducer.cfg`):** `Limit = 2` ticks per timer pool (`writing`, `listening`, and shared `reading`+`translation`); 4 sections (`writing`, `listening`, `reading`, `translation`); 3 representative questions (`qL`, `qC`, `qK`); 4 initial mode/audio profiles (`StrictWithAudio`, `StrictNoAudio`, `PracticeCarefulNoAudioInstant`, `PracticeMultiSectionWithAudioInstant`).
- **Exclusions:** `GrammarChecker` regex/Levenshtein rules, `ExamGrader` 710 rounding math, `MarkdownReportBuilder`, `PaperCorpusParser`, `ports/` adapters, `ToggleFlag`, `ToggleEliminate`, `ClearQuestionAnswer`, `ClearAllReadingSubSection`, `UpdateDraftText` prose content, `SelectClozeBlank`, `SelectCarefulPassage`, `ReadingSubType.match`, `Cloze` word-uniqueness rejection, `timerPoolLimit`'s practice-mode display branch consumed by `exam_top_bar.dart`, and app-layer async orchestration (`AkCetController` session/audio-fetch epochs and unawaited snapshot/attempt persistence, `DriftAppStoragePort`, `BiliAudioFetcher`, `MediaKitAudioEngine`).

## Properties Checked (Plain Sentences)

1. **`TypeOK`:** Every state variable remains within its valid domain across all reachable transitions.
2. **`IdempotentSectionSubmit`:** Submitting or timing out a section never completes the same section more than once (`completedCount[s] <= 1`).
3. **`AtMostOneMistakePerQuestion`:** A wrong question never emits more than one `MistakeRecordedEvent` within a single attempt, even when combining `instantReveal`, `RevealPracticeAnswer`, and final `SubmitAttempt`.
4. **`NoOutOfScopeListeningMistake`:** When `hasAudio` is false or `listening` is absent from `sectionOrder`, zero listening mistakes are recorded.
5. **`SubtypeGuardHolds`:** Reading questions outside `PracticeMode.readingSubTypes` can never be answered or revealed.
6. **`AllSectionsSubmittedWhenGraded`:** Transitioning to `GradedPhase` is impossible while any section in `sectionOrder` remains unsubmitted.
7. **`TotalElapsedMatchesSections`:** Upon grading, `totalElapsed` equals the sum of `sectionElapsed` across all scheduled sections.
8. **`NoDeadlock`:** Only `GradedDone` self-loops once `phase = "graded"`; no active running or paused state can deadlock.

## How to Rerun

1. Read every run with **`/statechart`** by name against `.agents/skills/verify-exam-engine/model/ExamReducer.tla` and `.agents/skills/verify-exam-engine/model/ExamReducer.cfg` (Mode 1 Verified TLC model). On Windows hosts without `mise`, set `JAVA` and `TLA2TOOLS` (for example under `%LOCALAPPDATA%\tlc_tools\`) and pass a fresh, non-existent output directory to `/statechart`. TLC 2.16 from `tla2tools` v1.7.1 works with the script; the newer `tla2tools` build emits `<pre-comments>` in built-in-module SANY XML that the script's parser rejects before TLC starts.
2. Run the executable Dart engine contract suite from `packages/cet_core`:
   ```powershell
   $Dart = if ($env:FLUTTER_BIN) { Join-Path (Split-Path $env:FLUTTER_BIN -Parent) 'dart.bat' } elseif ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT 'bin\dart.bat' } elseif ($cmd = Get-Command dart.bat -ErrorAction SilentlyContinue) { $cmd.Source } else { Join-Path $env:LOCALAPPDATA 'flutter_sdk\flutter\bin\dart.bat' }
   & $Dart test test/engine_test.dart
   ```
3. **Distinguishing code bugs from model drift:**
   - If `/statechart` reports a broken rule, replay its numbered counterexample path in `packages/cet_core/test/engine_test.dart`. If Dart fails the same way, fix `exam_reducer.dart`; if Dart rejects the bad step, update `ExamReducer.tla` to match the real guard.
   - If `dart test test/engine_test.dart` fails while `/statechart` passes, `exam_reducer.dart` drifted from the modeled guards or invariants.
   - When intentionally changing `ExamReducer` state transitions, update `ExamReducer.tla` and `ExamReducer.cfg` first, verify with `/statechart`, update `exam_reducer.dart` and `engine_test.dart`, and then advance the Sync-Commit SHA.
