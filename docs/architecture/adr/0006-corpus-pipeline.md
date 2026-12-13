# ADR 0006: Canonical corpus in `papers/`, strict validation, mirrored assets

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

The exams were scanned PDFs and Word files. The parser, the golden tests and
the Flutter bundle all need the same text, and a malformed record must fail
before it ships rather than at exam time.

## Decision

`papers/` holds the canonical `.txt` records plus `papers_index.json`;
scanned sources are not kept in the tree. `tools/paper-pipeline/validate_corpus.py
--strict` is the schema gate: structure, blank and statement numbering, answer
key shapes, META/section agreement, warnings. `tools/sync_assets.py` mirrors
`papers/` byte-for-byte into `apps/ak_cet4/assets/papers/` and its `--check`
mode asserts parity. Both run in CI, together with a LF-normalized zip size that
is recorded in `papers/proofread_report.md` so the report cannot go stale
silently.

## Consequences

- One edit point for content; the app never carries a hand-edited copy.
- A corpus change that skips `sync_assets.py` fails the parity check.
- The strict validator is the gate, so any rule it does not model is not
  enforced. The 2026-12-13 review found several such gaps and recorded them in
  the defect backlog.
- Scores and grammar expectations in tests come from
  `packages/cet4_core/test/baseline_results.json`, not from literals.

Evidence: `papers/papers_index.json`, `tools/paper-pipeline/validate_corpus.py`,
`tools/sync_assets.py`, `.github/workflows/ci.yml`, and `AGENTS.md`.