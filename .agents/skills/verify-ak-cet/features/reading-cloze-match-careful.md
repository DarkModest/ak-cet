# Reading: cloze, match, careful

The Reading workspace switches among Banked Cloze, paragraph matching, and careful-reading passages. Each subtype has its own active question/blank, visible passage and answer choices, and question navigation state.

## Sub-features

- `reading-cloze` selects a numbered blank and a word-bank answer.
- `reading-match` connects numbered statements with paragraph letters, including P when present.
- `reading-careful` reads a passage and answers its multiple-choice questions.
- `reading-subtype-switch` selects the available `Cloze`, `Match`, and `Careful` header chips.
- `reading-flag-and-step` navigates, flags, and clears within the current subtype via `ExamBottomBar`, while option/tile/paragraph gestures and `ExamShortcuts` toggle eliminations (note: keyboard `StepQuestion` and the sticky Match banner step across all scheduled reading subtypes).

## How to get to it (user POV)

- From a paper session, choose `Reading` in the exam header.
- Choose the `Cloze`, `Match`, or `Careful` chip when the selected paper/mode includes it.
- In Cloze, tap a numbered passage blank or use the word-bank pane (`Clear`, `Clear All`, right-click/long-press to eliminate); in Match, select a statement and paragraph letter (`Clear`, `Clear All`, highlight/note per paragraph); in Careful, select an answer for the visible passage question (`Clear All`, highlight/note per paragraph), or reveal practice answers via `_PracticeRevealBlock` when enabled.
- Navigate with bottom bar `Previous question` / `Next question`, the question jump sheet, or the supported keyboard shortcuts.

## Driving it with flutter test

Preconditions:

- Run from `apps/ak_cet` with resolved Flutter dependencies.
- The regression tests below use deliberately small fixture papers containing cloze, match (including paragraph P), and careful questions; the real source paper varies by date and format.

- **Cloze shortcut and flag distinction.** Run `flutter test --timeout 45s test/shortcuts_focus_test.dart --plain-name 'cloze F picks a word-bank option and Shift+F flags instead'`. It verifies plain `F` picks a word-bank option and shifted `F` toggles the flag for blank 26.
- **Cloze underline rendering.** Run `flutter test --timeout 45s test/cloze_rendering_test.dart` to confirm corpus-normalized `2017_06_3` blanks render as numbered pills without duplicate underscores.
- **Match and careful shortcuts.** Run `flutter test --timeout 45s test/shortcuts_focus_test.dart --plain-name 'careful reading shortcuts mirror the listening shortcuts'` to step and answer careful questions, and run `flutter test --timeout 45s test/viewport_responsive_test.dart --plain-name 'Match sticky banner shows the active statement and follows [Q] badge taps'` to verify the sticky Match banner and `[Q]` reverse-jump badges.
- **Real assets library launch.** From repo root after `launch` and `doctor`, run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet/scripts/verify.ps1 drive -RunId $RunId`; this proves real asset loading, but the current drive proof enters writing rather than asserting every reading subtype.

## Gotchas

- A paper or practice mode may omit a subtype; only visible, available subtype chips are reachable.
- The active blank and active question are subtype-specific. Verify the selected blank/statement rather than assuming the same question number across parts.
- Cloze letters come from the parsed word bank (bundled banks use `A`–`O` to match 15 words); `P` applies only to Match paragraphs. Keyboard elimination (`Shift+A`–`D` / `Shift+1`–`4`) covers `A`–`D` only; eliminating Cloze `E`–`O` or Match `E`–`P` requires right-click or long-press. Unmodified `F` can be a Cloze answer.
- Match and Careful paragraph highlights and notes persist only in session memory (`AkCetController`) and reset on `startExam`. Cloze-duplicate and Match-assignment practice-status text is no longer emitted as Chinese prose from `ExamReducer`; the core returns typed `PracticeStatus` codes localized in `AppStrings` (M6), so those banners follow the active EN/ZH locale.
- `Reading` and `Translation` share one 70-minute timer pool in `StrictMockMode`, and when both sections are scheduled; elapsed time carries across the two sections.
- Match `P` behavior depends on paragraph P existing; otherwise `P` toggles pause.
- Existing shortcut tests prove their synthetic fixtures, not the complete question content in every bundled `.txt`.
