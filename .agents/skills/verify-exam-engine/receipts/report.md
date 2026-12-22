# ExamReducer

Re-verified 2026-12-22 against the `v1.0.4` tree (`feat/cet6-guojiya-keys`, code baseline `90e8272`).
TLC reached 280,788 distinct states (1,925,128 generated, depth 16) — identical to the prior
run — so it is over the chart budget of 500 and the command wrote no `chart.mmd`. Verbatim
run output is in `receipts/tlc.out`.

## Rules that hold
TypeOK, IdempotentSectionSubmit, AtMostOneMistakePerQuestion, NoOutOfScopeListeningMistake, SubtypeGuardHolds, AllSectionsSubmittedWhenGraded, TotalElapsedMatchesSections, NoDeadlock

## Drift review (model unchanged)
Between the prior verified baseline `31fc87e` and `90e8272`, the branch changes were limited to
CET-6 answer-key data and provenance evidence under `papers/cet6`, `papers/papers_index.json`
and completeness metadata, `tools/paper-pipeline/` validator/tests and known-failure baseline,
and the version string bump to `1.0.4+5`. The covered engine files (`exam_reducer.dart`,
`exam_controller.dart`, `session.dart`, `paper.dart`) and `ExamReducer.tla`/`.cfg` are
byte-identical to `31fc87e`, so no modelled state transition, guard, or invariant changed. The
prior GLM-5.4 Top-10 reconciliation (profile wiring, typed `PracticeStatus` UI codes,
paused-phase restore reconcile, empty-subtype hardening) still holds. `dart test test/engine_test.dart`
passed 31 tests. Conclusion: model and mapping remain in sync at `90e8272`; no model or
property change required.
