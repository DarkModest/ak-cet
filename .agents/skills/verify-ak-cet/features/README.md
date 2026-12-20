# ak-cet feature verification map

Read this index before driving the Flutter app. Feature recipes use the real user-visible labels, accessible tooltips, widget-test harness, and observable state. The shipped `verify.ps1 drive` proof uses real bundled papers and a real on-disk Drift database; several focused regression tests below use synthetic paper fixtures and are explicitly limited to their test behavior.

## Baseline preconditions

- Run PowerShell from the repository root; use a unique `RunId`.
- Resolve dependencies once in `apps/ak_cet` using the configured Flutter/pub mirrors if `.dart_tool/package_config.json` is missing.
- Use `verify.ps1 launch`, then `verify.ps1 doctor`; do not drive if either fails.
- Use only the run's app test harness, temp data directory and SQLite file. Never connect to the default application-support database.
- Keep audio fetch, playback, HTTP, and export effects mocked at their port/platform boundaries unless specifically exercising the existing adapter tests.
- Do not run native Windows build/run/doctor here; the supported Windows stand-in is `flutter test --timeout 45s`.

## Driving conventions

- Run app tests from `apps/ak_cet`; resolve the Flutter executable portably via `FLUTTER_BIN`, `FLUTTER_ROOT` (`bin/flutter.bat`), `Get-Command flutter.bat` (`PATH`), or `%LOCALAPPDATA%\flutter_sdk\flutter\bin\flutter.bat` along with the required environment variables.
- Prefer paper card text, visible button names, tooltips, semantics, and keyboard events over coordinates.
- Each described test uses its declared fixture. A synthetic fixture proves that test journey, not that a particular real bundled paper has identical content.
- A storage mutation is proven by a second read of the SQLite row or port value. Keep proof files; cleanup removes only run scratch state.

## Features

- [Library and resume](./library-and-resume.md) — find papers, launch a session, save progress, resume or discard it.
- [Settings and localization](./settings-and-localization.md) — switch English/Chinese UI, dark mode, font scale, practice defaults, and playback speed.
- [Exam workspace and shortcuts](./exam-workspace-and-shortcuts.md) — answer, navigate, flag, pause, and edit writing/translation.
- [Reading: cloze, match, careful](./reading-cloze-match-careful.md) — switch reading subtype and use their distinct answer and navigation behavior.
- [Listening and audio fallback](./listening-audio-fallback.md) — operate listening questions, playback controls, Bilibili prefetch, and local audio loading.
- [Grading, mistakes, and export](./grading-mistakes-and-export.md) — inspect score/review, persist mistakes and attempts, export or copy a report.
