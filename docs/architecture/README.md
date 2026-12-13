# Architecture artifacts

- `ai-grading-eval.md` — calibration corpus, judge grid, per-band score error, and the prompt comparison behind the AI grading contract.
- `ak-cet4-feature-map.tree.json` — Archify tree specification for the repository feature map.
- `ak-cet4-feature-map.html` — generated interactive feature map (Archify 3.3.4, showcase profile).
- `ak-cet4-feature-map.finalize*.json` and `ak-cet4-feature-map.browser-check.json` — generated verification receipts.

Regenerate from the repository root:

```bash
node <path-to-archify>/bin/archify.mjs finalize tree docs/architecture/ak-cet4-feature-map.tree.json docs/architecture/ak-cet4-feature-map.html --repo-root . --quality showcase --json
```
