# ExamReducer

Re-verified 2026-12-21 against the `v1.0.2` tree (`fix/glm54-top10`, code baseline `3c1a3e9`).
TLC reached 280,788 distinct states (1,925,128 generated, depth 16) — identical to the prior
run — so it is over the chart budget of 500 and the command wrote no `chart.mmd`. Verbatim
run output is in `receipts/tlc.out`.

## Rules that hold
TypeOK, IdempotentSectionSubmit, AtMostOneMistakePerQuestion, NoOutOfScopeListeningMistake, SubtypeGuardHolds, AllSectionsSubmittedWhenGraded, TotalElapsedMatchesSections, NoDeadlock

## Top-10 drift review (model unchanged)
The GLM-5.4 Top-10 work did not touch `ExamReducer.tla`/`.cfg`. Diffing the covered symbols
(`exam_reducer.dart`, `exam_controller.dart`, `session.dart`, `paper.dart`) against the prior
sync `6c5cd7f`, the only changes in modelled behaviour were behavior-preserving or already
captured by the model:
- **Profile wiring:** the static reading/translation timer-pool constants moved onto `ExamProfile`
  (read via `state.paper?.profile ?? ExamProfile.cet4`); the pool limits themselves are unchanged.
- **Typed practice status (M6):** `statusMessage`/`statusIsWarning` prose was replaced by typed
  `PracticeStatus` codes rendered by the UI; this is UI-status text only, no state transition moved.
- **Paused-phase restore reconcile:** `ExamController.restore` now reconciles elapsed for both
  `RunningPhase` and `PausedVeilPhase`; the model already models pause/resume (`TogglePause`,
  `resumeSec`/`resumeElapsed`) and elapsed reconcile inside `DoSubmitPool`, so it stays faithful.
- **Practice empty-subtype hardening:** a `PracticeMode` with an empty `readingSubTypes` set is now
  treated as "all allowed" (`mode is! PracticeMode || mode.readingSubTypes.isEmpty || ...`). This
  only broadens the constructed `allowedSubtypes`; the modelled `SubtypeGuardHolds` invariant is
  about membership in that set, so the guard abstraction still holds. (The model's `Init` uses
  concrete non-empty subtype sets, matching how StrictMockMode and configured practice sessions run.)
`dart test test/engine_test.dart` passed 31 tests. Conclusion: model and mapping remain in sync at
`3c1a3e9`; no model or property change required.
