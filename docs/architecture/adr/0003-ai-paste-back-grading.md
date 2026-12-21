# ADR 0003: Subjective scores come only from a pasted AI reply

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

The app used to estimate writing and translation with a grammar detector. A
perfect 106.5/106.5 translation could come back from "no grammar errors
detected" while the translation itself was weak, so the program was scoring
text it could not judge. The alternative was to send the answer to a model from
the app, which would put an API key and a bill inside the product.

## Decision

The app never estimates a subjective score. The results screen copies a prompt,
the student pastes the assistant's reply back, and the app reads only the last
`cet4-ai-grade` fenced JSON block that carries the expected schema and version.
The block holds `writing_15`, `translation_15`, their feedback, and optional
`confidence` and `notes`. Anything the parser cannot fully trust becomes a
rejection with a reason, never a default score. Without an accepted reply the
section shows `awaitingAi` and no total is shown.

## Consequences

- No credential, no network call and no cost in the app.
- A malformed or missing block produces "waiting for AI grading", not a made-up
  number; the student sees the rejection reason.
- The prompt and parser are one contract: changing field names or the schema
  version breaks stored replies unless the parser keeps reading v1.
- The eval in `docs/architecture/ai-grading-eval.md` measures how often a real
  assistant produces an acceptable block, which is the failure mode this design
  accepts.

Evidence: `packages/cet_core/lib/src/grading/ai_grade_parser.dart`,
`lib/src/model/ai_grade.dart`, `lib/src/grading/markdown_report_builder.dart`,
and the grammar-checker removal recorded in `docs/decisions.tsv` (2026-12-10).