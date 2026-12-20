# Architecture artifacts

- `adr/` — architecture decision records for the load-bearing choices, each
  confirmed against the code by the 2026-12-13 correctness review.
  - `0001-pure-dart-core-ports.md` — why the domain core has no Flutter import.
  - `0002-exam-reducer-state-machine.md` — one reducer, TLA+ model, TLC receipt.
  - `0003-ai-paste-back-grading.md` — subjective scores come only from a pasted reply.
  - `0004-scorecard-composes-710.md` — objective grading and 710 composition are separate.
  - `0005-drift-schema-v4-persistence.md` — historical record of schema v4 (current `app_database.dart` is schema v7; `audio_cache` was removed in v6 and custom AI provider columns were added in v7).
  - `0006-corpus-pipeline.md` — canonical `papers/`, strict validation, mirrored assets.
  - `0007-bilibili-audio-fetch.md` — tier fallback and ranged resume.
- `defect-backlog.md` — prioritised defects and regression tests from the
  2026-12-13 review, with the findings the reconciler rejected left out.
- `ai-grading-eval.md` — calibration corpus, judge grid, per-band score error, and the prompt comparison behind the AI grading contract.
- `ak-cet-feature-map.tree.json` — Archify tree specification for the repository feature map.
- `ak-cet-feature-map.html` — generated interactive feature map (Archify 3.3.4, showcase profile).
- `ak-cet-feature-map.finalize*.json` and `ak-cet-feature-map.browser-check.json` — generated verification receipts.

Regenerate from the repository root:

```bash
node <path-to-archify>/bin/archify.mjs finalize tree docs/architecture/ak-cet-feature-map.tree.json docs/architecture/ak-cet-feature-map.html --repo-root . --quality showcase --json
```