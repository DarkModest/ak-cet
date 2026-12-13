# ADR 0002: One exam state machine, checked with TLA+ and TLC

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

An attempt moves through running, paused and graded phases, four ordered
sections, timeouts, practice reveals and restore. Hand-written widget tests
could only cover scripted paths, and the timer rules interact: reading and
translation share one 70-minute pool in strict mock while writing and listening
keep their own limits.

## Decision

`ExamReducer` in `packages/cet4_core/lib/src/engine/exam_reducer.dart` is the
only place that changes exam state. Commands in, immutable `ExamState` and
events out. Every section submission is idempotent, a timeout submits the
current pool section and then the other unsubmitted pool section in the same
tick, and elapsed time is reconciled per section. The machine is modelled in
`.agents/skills/verify-exam-engine/model/ExamReducer.tla` and exhaustively
checked with TLC against eight rules, including idempotent submit, one mistake
per question, subtype gating and elapsed consistency.

## Consequences

- Widgets and the controller dispatch commands; they never mutate state.
- A change to transitions must update the model first, then the reducer, then
  `engine_test.dart`. The skill pins the verified commit.
- The model is bounded (`Limit = 2` ticks, four sections, three questions), so
  it proves the rules over a reduced state space, not every timer value.

Evidence: `exam_reducer.dart`, `ExamReducer.cfg`,
`.agents/skills/verify-exam-engine/SKILL.md` and its `receipts/tlc.out`.