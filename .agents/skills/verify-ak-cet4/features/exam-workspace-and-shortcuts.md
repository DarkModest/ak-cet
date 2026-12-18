# Exam workspace and shortcuts

The exam workspace presents the active paper section, text editors or objective questions, section controls, question navigation, pause/resume, and submission. Single-key, shift-modified, step, and pause shortcuts operate only when focus is not in an editable field (`Ctrl+1`–`Ctrl+4` and `Ctrl+Enter` remain active).

## Sub-features

- `section-navigation` jumps among available `Writing`, `Listening`, `Reading`, and `Translation` sections.
- `objective-answer` picks answers and can eliminate options, clear them, flag questions, and step between questions.
- `focus-guard` prevents global exam shortcuts from stealing input while writing or translation is focused.
- `pause-veil` pauses and resumes the visible exam session.
- `draft-editor` saves writing and translation text into the active exam state.

## How to get to it (user POV)

- Choose a paper from the library, then select `Start Strict Mock` or `Start Practice`.
- Use the header section chips (`Writing`, `Listening`, `Reading`, `Translation`, shortened to `Write`, `Listen`, `Read`, `Trans` at `<= 900` px; Chinese uses `写作`/`听力`/`阅读`/`翻译` at all widths; submitted sections in `StrictMockMode` disable their chip and ignore `JumpToSection`) or `Ctrl+1` through `Ctrl+4`.
- When in `Reading`, use the header subtype chips (`Cloze`, `Match`, `Careful`); the header also exposes the timer badge (hidden in `PracticeMode` when `!showTimerInPractice`), `A-`/`A+` font-scale controls, light/dark toggle, `Settings` button (`SettingsDialog`), `Pause Exam`/`Resume`, `Submit` (disabled while paused), and `Back to Library`, while the pause overlay exposes `Resume Exam`. The timer badge renders `mm:ss` from `ExamReducer.timerPoolElapsed`/`timerPoolLimit`: `Reading` and `Translation` share one 70:00 pool, shown as a countdown in `StrictMockMode`, as a countdown in `PracticeMode` when `Count-up Timer` is off, and as a count-up otherwise. The badge also changes to the flag color while paused.
- For objective questions, use `A`–`D` or `1`–`4` to pick listening and careful-reading options; in Cloze the word-bank letters pick (bundled banks use `A`–`O`), and in Match the paragraph letters pick (including `P` when present). `M` picks `M` in Cloze/Match when valid, otherwise flags; `Shift+A`–`Shift+D` or `Shift+1`–`Shift+4` to eliminate; `Backspace`/`Delete` to clear; arrows, `Enter`, or `NumpadEnter` to step; `Shift+F` to flag; and `P` (or `Shift+P` to force-pause in Match) to pause/resume.
- Use the bottom-bar tooltips `Previous question`, `Next question`, `Flag question`/`Unflag question`, and `Clear answer`.

## Driving it with flutter test

Preconditions:

- Run the focused widget tests from `apps/ak_cet4` with package dependencies resolved.
- The existing tests start `AkCetApp` with paper fixtures and in-memory ports; these are behavior tests for their described fixtures rather than a native Windows run.

- **Listen answer/step/flag/clear/pause.** Run `flutter test --timeout 45s test/shortcuts_focus_test.dart --plain-name 'listening shortcuts pick, eliminate, clear, step, and pause'`. It sends digit and letter keys, arrows, Shift modifiers, Backspace/Delete, and `P`, then checks answer, elimination, flag, question, and pause state.
- **Editor focus guard.** Run the same file with `--plain-name 'focused writing editor isolates exam shortcuts'`. It focuses the visible `TextField`, sends exam keys and verifies the draft and running section are not stolen.
- **Strict text entry configuration.** Run with `--plain-name 'strict mock disables spellcheck in writing and translation'`; it checks both editors disable autocorrect, suggestions, and spellcheck.
- **Unified Reading+Translation timer.** Run `flutter test --timeout 45s test/exam_top_bar_timer_test.dart --plain-name 'ExamTopBar displays unified 70:00 Reading+Translation countdown in StrictMockMode'`, then the same file with `--plain-name 'ExamTopBar displays unified Reading+Translation count-up timer in PracticeMode'`, `--plain-name 'ExamTopBar displays unified Reading+Translation countdown in PracticeMode'`, and `--plain-name 'ExamTopBar right-aligns action controls'`. They assert the `mm:ss` badge and the pooled countdown/count-up.
- **Responsive layouts.** Run `flutter test --timeout 45s test/viewport_responsive_test.dart`; the tests exercise narrow/wide widget sizes and verify their asserted content and layout transitions.

## Gotchas

- Single-key, shift, step, and pause shortcuts are disabled while a `TextField` or `EditableText` has focus; remove focus before testing keyboard navigation. `Ctrl+1`–`Ctrl+4` and `Ctrl+Enter` remain enabled while focused.
- `P` can select paragraph P in match reading when that choice exists; `Shift+P` always toggles the pause veil.
- The timer is a pool: time spent in `Translation` reduces the `Reading` countdown and vice versa, so a fresh Reading section can open below the standalone 40:00 limit shown for a Reading-only practice session.
- `M` picks option `M` in Cloze/Match when valid and flags otherwise; `Shift+F` always toggles the flag.
- `Ctrl+Enter` submits the current section and advances to the next unsubmitted section, entering `GradedPhase` only on the final unsubmitted section; use a disposable session when testing the last section.
- Responsive breakpoints: `_QuestionBadgeButton` (`Jump to Question` sheet) stays visible at all widths, while `< 720` px hides bottom-bar inline pills and `Prev`/`Flag`/`Clear`/`Next` text labels; top bar switches to compact two-row layout at `<= 900` px; draft editors split side-by-side at `>= 900` px; `ReadingWorkspace` uses `1024` px / `768` px column splits, uses a `460` px pane threshold for 3-vs-2 Cloze word-bank columns, and shows the sticky Match banner at `<= 900` px.
- `ExamBottomBar` bounds `Previous question`/`Next question` to the active reading subtype, whereas keyboard `StepQuestion` and `_StickyMatchBanner` step across all scheduled reading subtypes.
