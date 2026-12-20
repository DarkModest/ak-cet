# Library and resume

The library selects a paper through a centered cascading Year / Month / NO. dropdown bar (pre-selected to the newest paper by default), displays inline paper metadata and launch options, and offers resume or discard when a persisted active session is available.

## Sub-features

- `library-cascade-selector` filters papers sequentially by `YEAR` (descending), `MONTH` (`<MM>月`, descending), and `NO.` (`Set <N> (第<N>套)`, ascending), with tooltip `Clear selection` resetting all three to empty.
- `library-tabs` switches between `Papers (N)` (total papers), `Mistakes (N)` (unmastered mistakes only), and `History (N)` (saved attempts).
- `session-launch` reveals the inline selected-paper panel with metadata badges (`legacy`, `No Listening` / `Standard Audio`, `No Keys` / `No Listening Keys` / `Answer Keys`, `<N> warning`) and starts `Start Strict Mock`, `Pre-fetch Audio` (when listening exists), or `Start Practice` (whose `Count-up Timer` and `Instant Answer Reveal` toggles seed from `UserPreferences`).
- `session-resume` returns to the active paper in `RunningPhase` and restores saved section, active question, careful passage, elapsed/submitted maps, drafts, answers, eliminations, flags, reveals, and reading subtype.
- `session-discard` removes a pending session from storage.

## How to get to it (user POV)

- Open the `Papers (N)` tab (newest paper pre-selected by default); choose a year from `YEAR`, then a month from `MONTH`, then a set from `NO.`, or tap tooltip `Clear selection` to reset.
- Choose the `Papers (N)`, `Mistakes (N)`, or `History (N)` tab, verify the `v1.0.1` badge beside `AK CET`, switch `CET-4` / `CET-6` (persisted as `defaultExamLevel`), or adjust `A-`, `<N>%`, `A+`, light/dark theme, and the `Settings` icon button in the top bar (which opens `SettingsDialog` for `English`/`中文`, optional `Custom AI Grading Provider`, `Version v1.0.1`, and preferences).
- Once a paper is selected, inspect its inline metadata badges and warnings, choose `Start Strict Mock`, optionally tap `Pre-fetch Audio`, or configure `Practice Builder` and choose `Start Practice`.
- Leave an active exam using the header tooltip `Back to Library`; choose `Resume` or `Discard` in the in-progress banner.

## Driving it with flutter test

Preconditions:

- From the repo root, use a new `$RunId` and run `.agents/skills/verify-ak-cet/scripts/verify.ps1 launch`, then `doctor`.
- The real-assets run uses a 1440×1000 widget viewport, temp data directory, and isolated disk SQLite file.

- **Real paper launch, edit, exit, and resume.** Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet/scripts/verify.ps1 drive -RunId $RunId`. The driver verifies the default pre-selected newest paper state, selects `2016`, `06月`, and `Set 1 (第1套)` from the cascading dropdowns to reveal `2016年6月大学英语四级真题（第1套）`, taps `Start Strict Mock`, enters text in `Your Composition`, taps tooltip `Back to Library`, and taps `Resume`. Passing assertions require the `Part I · Writing` workspace and typed draft after restore. `evidence.json` also includes the read-back `active_sessions` database row.
- **Cascading dropdown and inline launch regression.** From `apps/ak_cet`, run `flutter test --timeout 45s test/library_results_flow_test.dart --plain-name 'Library cascading dropdown selector'`. It checks the empty default state, disabled `MONTH`/`NO.` states, cascading Year/Month/NO. selection, inline metadata badges, `Clear selection`, and launching `Start Strict Mock` and `Start Practice` against synthetic papers.
- **Resume/discard regression.** Run the same file with `--plain-name 'Resume restores the active session cleanly'` or `--plain-name 'Discard clears the pending session from storage'`. The first expects the visible banner's `Resume` action to restore the writing draft; the second expects the banner gone and the stored snapshot null. These focused tests use in-memory test storage, not the end-to-end disk DB proof.
- **Shared-key badge suppression.** Run `flutter test --timeout 45s test/library_shared_keys_badge_test.dart`; it covers a child paper that inherits reading keys, its key source, and a truly keyless paper.

## Gotchas

- `MONTH` stays disabled until a `YEAR` is selected, and `NO.` stays disabled until a `MONTH` is selected; changing `YEAR` clears `MONTH` and `NO.`, and changing `MONTH` clears `NO.`.
- `No Keys` is shown only when no objective keys resolve: `PaperKeyIndex.hasObjectiveKeys` accepts the paper's own listening keys or reading keys inherited through `sharedReadingFrom`. A child paper with inherited reading keys shows `No Listening Keys` instead of `No Keys`; `Answer Keys` needs the paper's own listening keys.
- `No Listening` and `Pre-fetch Audio` follow the paper's `listeningSource` metadata, not its parsed questions: `Pre-fetch Audio` appears for any non-`NoListening` paper, including one without a Bilibili page where the tap performs no fetch.
- In widget tests, selecting a paper from the dropdowns reveals the inline panel directly below the selector; scroll a button like `Start Practice` into view on shorter viewports before tapping it.
- Returning from `ExamScreen` recreates `LibraryScreen` with the dropdown selection reset to empty.
- The headless proof database is isolated from the normal app data. Do not infer native application's default database behavior from the temporary test database.
- Test fixtures in `library_results_flow_test.dart` are synthetic; the shipped verification drive separately loads the real `papers_index.json` and paper `.txt` asset.
