# Settings and localization

`SettingsDialog` edits user preferences (`AppLanguage`, dark mode, font scale, practice timer/instant-reveal defaults, default audio playback speed, and optional custom AI grading provider config) and persists them via `AppStoragePort` (`DriftAppStoragePort` schema v7 `preferences` table, on-disk file `ak_cet.sqlite`; a pre-rename `ak_cet4.sqlite` plus its `-wal`/`-shm` sidecars is auto-renamed on startup — M4). The title bar `CET-4` / `CET-6` switcher persists `defaultExamLevel` directly. Switching language updates the UI live across Library, Exam, and Results via `AppStringsScope`.

## Sub-features

- `language-switch` toggles between `English` (`AppLanguage.en`) and `中文` (`AppLanguage.zh`), updating `MaterialApp.locale` and `AppStrings`.
- `appearance-settings` toggles `Dark Mode` and scales exam question, passage, editor, and option-badge typography between `75%` and `200%` (`A-`, `<N>%`, `A+`, `Reset 100%`); Library and Results keep fixed text sizes, the Library top bar shows the live percentage, and both top bars expose `A-`/`A+`.
- `practice-defaults` configures `Show Timer in Practice` and `Instant Answer Reveal`, seeding `Practice Builder` and hiding the `ExamTopBar` timer in `PracticeMode` when disabled.
- `default-playback-speed` selects `0.8x`, `1.0x`, `1.2x`, or `1.5x` and applies it on audio load and immediately when a track is loaded.
- `custom-ai-provider` configures an optional OpenAI-compatible base URL. `resolveChatCompletionsUri` accepts `https://` endpoints (with or without `/chat/completions`) and only permits plain `http://` for `localhost`, `127.0.0.1`, and `::1`; a remote plain-`http://` URL is rejected with an error telling the user to use `https://` (M5). API-key storage is unchanged.

## How to get to it (user POV)

- Tap the `Settings` icon button (`设置`) in the `LibraryScreen` top bar or `ExamTopBar`.
- Choose `English` or `中文` under **Language**, toggle **Dark Mode** or adjust **Font Scale**, or configure **Practice & Audio** defaults, then tap `Done` (`完成`) or the close icon (`Close`).

## Driving it with flutter test

Preconditions:

- Run from `apps/ak_cet` with resolved Flutter dependencies and mirror environment variables.

- **Bilingual switch, persistence, and preference effects.** Run `flutter test --timeout 45s test/settings_localization_test.dart --plain-name 'SettingsDialog opens from Library and ExamTopBar'`. It opens Settings from both Library and Exam, switches EN/ZH live, and verifies preferences survive controller re-initialization.
- **Language, appearance, and version checks.** Run `flutter test --timeout 45s test/settings_localization_test.dart` to verify `AppLanguage.fromCode`, `AppVersion` / `pubspec.yaml` parity (`v1.0.5` in Library and `Version v1.0.5` / `版本 v1.0.5` in Settings), dark mode, a single `A+` font-scale step to `110%`, `showTimerInPractice`, `instantRevealInPractice`, `defaultPlaybackSpeed`, and `390x844` / `1440x900` layout overflow safety.

## Gotchas

- `MarkdownReportBuilder` output stays Chinese regardless of the active UI `AppLanguage`.
- Core practice-status text (Cloze-duplicate, Match-assignment) is now emitted as typed `PracticeStatus` codes and localized in `AppStrings`, so those banners follow the active EN/ZH locale (M6).
- Default `UserPreferences` on a fresh database use `AppLanguage.en`, `darkMode: false`, `fontScale: 1.0`, `defaultPlaybackSpeed: 1.0`, `showTimerInPractice: true`, and `instantRevealInPractice: false`.
