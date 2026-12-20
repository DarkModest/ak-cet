# Grading, mistakes, and export

Submitting an exam moves the user to a score breakdown and objective-question review. Incorrect answers may be recorded in the library's Mistakes tab, attempts appear in History, and the result report can be exported or copied.

## Sub-features

- `grading-score` shows the total and score breakdown after a graded attempt.
- `objective-review` filters review with `All`, `Wrong only`, and `Flagged only` and exposes answer details.
- `mistake-notebook` shows unmastered mistakes by default (`Mistakes (N)` counts unmastered entries only), supports `Unmastered only` filtering and `Mastered`/`Active` toggling, and renders a flat newest-first list ordered by `recordedAt` descending.
- `attempt-history` lists saved attempts under `History (N)` with `Copy MD` and a `View Markdown Report` tooltip.
- `report-export` uses `Export .md` and displays exported/cancelled/error status.
- `report-copy` uses `Copy AI Prompt` and reports `AI grading prompt copied to clipboard.`

## How to get to it (user POV)

- From an active exam, choose `Submit` in the top bar or use `Ctrl+Enter` on the final unsubmitted section.
- Inspect the result screen, `Show [REFERENCE]`/`Hide [REFERENCE]`, `All`/`Wrong only`/`Flagged only` question review, and `Missing Answer Keys (N) — User Key Editor` / `User Answer Key Overrides (N)`.
- Choose `Export .md` or `Copy AI Prompt` in the results header.
- Return with `Back to Library`; inspect `Mistakes (N)` and `History (N)` when records exist.

## Driving it with flutter test

Preconditions:

- Run focused tests from `apps/ak_cet` with Flutter dependencies resolved.
- The widget flow test uses synthetic papers and in-memory storage/export ports; the export adapter tests instantiate `const PlatformExportPort()` and mock `plugins.flutter.io/file_selector` and `SystemChannels.platform` via `TestDefaultBinaryMessenger`. Neither opens a native save dialog in this headless recipe.

- **Grading and result/library flow.** Run `flutter test --timeout 45s test/library_results_flow_test.dart --plain-name 'instant reveal, grammar errors, key editing, export and tabs'`. It exercises a real widget journey within its fixture and checks the result, editable user keys, export action, and library tabs.
- **No-listening grading note.** Run the same file with `--plain-name 'no-listening grading shows the 461.5 to 710 scale note'`; this guards the documented scale behavior for that fixture.
- **Markdown file and cancellation adapter behavior.** From `apps/ak_cet`, run `flutter test --timeout 45s test/export_adapter_test.dart --plain-name 'exportMarkdown writes exact UTF-8 content and returns ExportSaved'` and with `--plain-name 'exportMarkdown returns ExportCancelled without writing when the dialog is cancelled'`. The same two titles also exist under `exportJson`, so keep the `exportMarkdown` group qualifier to isolate the Markdown path.
- **Clipboard adapter behavior.** Run the export test file with `--plain-name 'sends the exact markdown text through Clipboard.setData'` or `--plain-name 'sends the exact prompt text through Clipboard.setData'`.

## Gotchas

- A submitted attempt changes the UI into graded results; use a disposable session and start a new one for additional exam paths.
- Objective question grading can require answer keys; inspect result metadata rather than assuming a visible answer means the answer key existed.
- `Export .md` may be cancelled or may fail at the external file-save boundary. Only `ExportSaved` plus an independently checked file proves an export.
- `Copy AI Prompt` uses clipboard boundary behavior; a success snackbar alone does not prove the OS clipboard outside the injected adapter test.
- The real-assets end-to-end proof is focused on library/resume persistence, not a complete graded attempt or native file dialog. Use the mapped grading and adapter tests for their own behaviors.
- No widget test currently exercises the review filter chips (`All`/`Wrong only`/`Flagged only`), `Copy MD`, or `View Markdown Report`; the recipes above stop at the closest covered behavior.
