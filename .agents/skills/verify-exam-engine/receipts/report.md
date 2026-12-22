# ExamReducer

Re-verified 2026-12-22 against the `v1.0.3` tree (`feat/cet6-aron-keys`, code baseline `31fc87e`).
TLC reached 280,788 distinct states (1,925,128 generated, depth 16) — identical to the prior
run — so it is over the chart budget of 500 and the command wrote no `chart.mmd`. Verbatim
run output is in `receipts/tlc.out`.

## Rules that hold
TypeOK, IdempotentSectionSubmit, AtMostOneMistakePerQuestion, NoOutOfScopeListeningMistake, SubtypeGuardHolds, AllSectionsSubmittedWhenGraded, TotalElapsedMatchesSections, NoDeadlock

## Drift review (model unchanged)
Between the prior verified baseline `3c1a3e9` and `31fc87e`, the branch changes were limited to
CET-6 corpus data under `papers/cet6` and assets, `tools/paper-pipeline/` validator/tests and
provenance tooling, `README.md`, `packages/cet_core/test/cet6_keys_test.dart`, and the version
string bump to `1.0.3+4`. The covered engine files (`exam_reducer.dart`, `exam_controller.dart`,
`session.dart`, `paper.dart`) and `ExamReducer.tla`/`.cfg` are byte-identical to `3c1a3e9`, so
no modelled state transition, guard, or invariant changed. The prior GLM-5.4 Top-10 reconciliation
(profile wiring, typed `PracticeStatus` UI codes, paused-phase restore reconcile, empty-subtype
hardening) still holds. `dart test test/engine_test.dart` passed 31 tests. Conclusion: model and
mapping remain in sync at `31fc87e`; no model or property change required.
