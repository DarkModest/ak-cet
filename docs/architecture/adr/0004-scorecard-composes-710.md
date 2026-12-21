# ADR 0004: Objective grading and 710 composition are separate

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

Listening and reading can be graded the moment an answer key is known. Writing
and translation cannot be graded until an AI reply is pasted back. A single
grade object that always carries a 710 total would show a final score while two
sections are still waiting, and a perfect section rounds a half point above its
own maximum (106.5 becomes 107 on an integer scale).

## Decision

`ExamGrader` scores only objective sections, at 248.5 points each, and never
carries a subjective score. `SectionScorecard` composes the whole report: it
marks a section `awaitingAi` while an in-scope subjective section has no
accepted grade, returns `noKey` when keys are missing, and only then produces
`total710`. With no listening it pro-rates the objective plus translation
subtotal against the 461.5 maximum to 710. A non-strict attempt keeps section
scores but suppresses the 710 total, tier and pass verdict. Display clamps to
each maximum through `displayScore`; the stored grade is not rewritten.

## Consequences

- The results screen can show a partial report without pretending it is final.
- Every score the UI prints goes through one clamp, so 107 / 106.5 cannot recur.
- Practice runs show points but never a mock total or a pass line.

Evidence: `packages/cet_core/lib/src/grading/exam_grader.dart`,
`section_scorecard.dart`, `packages/cet_core/lib/src/model/grading.dart`, and
`docs/decisions.tsv` rows for 2026-12-10.