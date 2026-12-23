# ExamReducer

Re-verified 2026-12-23 against the `v1.0.5` tree (`feat/cet6-inferred-keys`, code baseline `2978d19`).
TLC reached 280,788 distinct states (1,925,128 generated, depth 16) — identical to the prior
run — so it is over the chart budget of 500 and the command wrote no `chart.mmd`. Verbatim
run output is in `receipts/tlc.out`.

## Rules that hold
TypeOK, IdempotentSectionSubmit, AtMostOneMistakePerQuestion, NoOutOfScopeListeningMistake, SubtypeGuardHolds, AllSectionsSubmittedWhenGraded, TotalElapsedMatchesSections, NoDeadlock

## Drift review (model unchanged)
Between the prior verified baseline `90e8272` and `2978d19`, the branch changes were limited to
CET-6 answer-key data and model-inference provenance evidence under `papers/cet6` and
`papers/cet6/_meta/model_inference`, `papers/papers_index.json` and `papers/cet6/completeness.json`
metadata, `tools/paper-pipeline/` validator/tests and known-failure baseline, and the version-string
bump to `1.0.5+6`. The covered engine files (`exam_reducer.dart`, `exam_controller.dart`,
`session.dart`, `paper.dart`) and `ExamReducer.tla`/`.cfg` are byte-identical to `90e8272`
(`git diff --stat 90e8272 2978d19 -- <those paths>` is empty), so no modelled state transition,
guard, or invariant changed. The prior GLM-5.4 Top-10 reconciliation (profile wiring, typed
`PracticeStatus` UI codes, paused-phase restore reconcile, empty-subtype hardening) still holds.
`dart test test/engine_test.dart` passed 31 tests. Conclusion: model and mapping remain in sync at
`2978d19`; no model or property change required.
