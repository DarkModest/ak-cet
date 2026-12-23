---
name: verify-ak-cet
description: "Verify ak-cet's Flutter desktop-style UI, bundled CET-4 paper assets, exam/resume flows, and Drift SQLite persistence. Use before changing or reviewing user-facing behavior, storage, keyboard shortcuts, audio fallbacks, grading, or export; on Windows, use the documented headless Flutter widget-test stand-in rather than launching native binaries."
---

# ak-cet verification

This skill verifies the primary user surface: the Flutter `AkCetApp` paper library, exam workspaces, and results screens. The repository also contains the separate `cet_core` package and asset-sync tooling; this run does not replace their independent unit-test coverage. The runnable Windows surface here is a headless `flutter test` harness (`verify_ak_cet_test.dart` sets a 45s per-test `Timeout`, since `--timeout 45s` applies only to non-widget tests while `testWidgets` requires `timeout:` or `defaultTestTimeout`), not a native desktop executable.

## Isolation and prerequisites

- Run from the repository root in Windows PowerShell. Use a unique alphanumeric `-RunId` for every run. The helper refuses to reuse an active run ID.
- Each run gets an empty `%TEMP%\ak-cet-verify-<RunId>\data\` directory and its own `ak_cet.sqlite`; evidence is stored separately at `%TEMP%\ak-cet-verify-proof\<RunId>\` and must survive cleanup.
- Never drive an app instance or database not created by this run. The widget test constructs its own `AkCetApp`; it does not use or mutate the user's default application-support database.
- Keep `FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter` and `PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub` set for every Flutter/Dart invocation.
- One-time worktree setup, from `apps/ak_cet`: `flutter.bat pub get` with those environment variables. The dependency resolver can complete before Flutter reports Windows Developer Mode symlink support missing; `.dart_tool/package_config.json` must exist before the test harness can resolve packages. Do not run this if dependencies are already resolved.

## Launch

From the repository root, start a fresh isolated verification run (replace the sample ID with a unique token):

```powershell
$RunId = 'local-20260616-a'
$Verify = '.agents/skills/verify-ak-cet/scripts/verify.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify launch -RunId $RunId
```

`launch` refuses existing state/evidence for that ID; creates the empty temp data directory, isolated SQLite file path (the file is initially absent), proof directory, and stdout transcript; and runs `python tools/sync_assets.py --check`. A successful launch reports 138 indexed papers and `SYNC OK: 139 files`. The actual usable app launch occurs in `drive`: the Flutter widget harness loads the real `AkCetApp`, `FlutterPaperAssetSource`, bundled index and paper text, then renders the library. A rendered `AK CET` library with the `CET-4` / `CET-6` level switcher and `YEAR` / `MONTH` / `NO.` cascading dropdown selector is the ready state.

## Doctor

After `launch`, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify doctor -RunId $RunId
```

Doctor does not modify tracked app or production files. It verifies asset sync in check-only mode, confirms the bundled `PlusJakartaSans` font and the index plus all indexed paper `.txt` files exist, runs `flutter analyze`, then runs the standalone SQLite sanity test through the verification Dart test file. That test opens the isolated on-disk `AppDatabase(NativeDatabase(File(...)))`, reads defaults (`darkMode`, `fontScale`, `defaultPlaybackSpeed`, `showTimerInPractice`, `instantRevealInPractice`, `language`) through `DriftAppStoragePort`, and verifies schema v7 (`PRAGMA user_version == 7`) across all five tables (`active_sessions`, `attempts`, `mistakes`, `user_keys`, `preferences`; `audio_cache` was removed in v6 and optional custom AI provider columns were added in v7). Do not continue to drive if any check fails.

## Drive

Run the mapped end-to-end user journey:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify drive -RunId $RunId
```

This invokes the exact test file shipped at `.agents/skills/verify-ak-cet/scripts/verify_ak_cet_test.dart` via `flutter.bat test --timeout 45s --plain-name "verify-ak-cet drive"` (each test in `verify_ak_cet_test.dart` sets an explicit 45s `Timeout`; `--timeout 45s` applies to non-widget tests while `testWidgets` requires `timeout:` or `defaultTestTimeout`). The driver starts from the library with the newest paper pre-selected, selects `2016`, `06`, and `Set 1` from the cascading `YEAR` / `MONTH` / `NO.` dropdowns to reveal `June 2016 · Paper 1` inline, chooses `Start Strict Mock`, enters a draft in the visible `Your Composition` editor, selects `Back to Library` by its tooltip, verifies the visible in-progress `Resume` banner, and chooses `Resume`. It checks the restored writing workspace and queries the actual `active_sessions` SQLite row on disk. The fetcher/audio engine/export interfaces are replaced only at their production port boundaries, so this journey performs no external audio, platform-channel, or export calls.

Stable handles and supported controls observed in this codebase (English defaults; localized Chinese equivalents appear when `AppLanguage.zh` is active):

- Library tabs and top bar: `AK CET` title with `v1.0.5` version badge, `CET-4` / `CET-6` level switcher, `Papers (N)` (total papers), `Mistakes (N)` (unmastered count only), and `History (N)` (total attempts); `A-`, `<N>%`, `A+` font-scale controls, light/dark toggle, and `Settings` icon button (`SettingsDialog`); cascading paper dropdowns `YEAR` (placeholder `Select year`), `MONTH` (placeholder `Month`, items `06` in EN / `6月` in ZH), and `NO.` (placeholder `Set NO.`, items `Set <N>` in EN / `第<N>套` in ZH), plus Clear button with tooltip `Clear selection`.
- Inline selected-paper panel: localized title (`<Month> <Year> · Paper <N>` in EN / `<级别> · <YYYY-MM> · 第<N>套` in ZH, no redundant subtitle), metadata badges (`Legacy`, `No Listening`/`Standard Audio`, an answer-key badge that renders `Answer Keys` (full), amber `Partial keys (L x/25 · R y/30)` / `部分答案（L x/25 · R y/30）` (partial), or `No Keys`/`No Listening Keys` — `No Keys` is suppressed when keys resolve from a shared source — `<N> warning(s)`), `Start Strict Mock`, `Pre-fetch Audio` (when listening exists), `Practice Builder` (`Writing`, `Listening`, `Reading`, `Translation`, `Cloze`, `Match`, `Careful`, `Count-up Timer`, `Instant Answer Reveal`), and `Start Practice`.
- Settings dialog (`Settings`): `English` / `中文` language toggle, `Dark Mode` switch, `Font Scale` (`A-`, `<N>%`, `A+`, `Reset 100%`), `Show Timer in Practice`, `Instant Answer Reveal`, `Default Playback Speed` (`0.8x`, `1.0x`, `1.2x`, `1.5x`), optional `Custom AI Grading Provider` (`API Base URL`, `API Key` with `Show`/`Hide`, `Model ID`, `Test Connection`, `Clear`, `Configured` badge), `Version v1.0.5` (`版本 v1.0.5`) footer, `Close` tooltip, and `Done` button. The title bar `CET-4` / `CET-6` switcher persists `defaultExamLevel` directly.
- Exam header sections: `Writing`, `Listening`, `Reading`, `Translation` (`Write`, `Listen`, `Read`, `Trans` at widths `<= 900` px; Chinese uses `写作`/`听力`/`阅读`/`翻译` at all widths); reading subtype chips `Cloze`, `Match`, `Careful`; timer badge `mm:ss` over the unified `Reading`+`Translation` 70:00 pool (countdown in `StrictMockMode`, count-up in `PracticeMode` unless `Count-up Timer` is off, hidden in practice when `!showTimerInPractice`); `A-`/`A+`, theme toggle, `Settings` button, `Pause Exam`/`Resume`, `Submit` button (disabled while paused); tooltip `Back to Library`.
- Exam bottom-bar tooltips: `Previous question`, `Next question`, `Flag question`/`Unflag question`, and `Clear answer`; viewport widths below 720 hide inline question pills and button text labels while keeping `_QuestionBadgeButton` (`Jump to Question` sheet).
- Keyboard shortcuts when an editable field is not focused: `A`–`D`/`1`–`4` pick listening and careful-reading options, with Cloze word-bank letters and Match paragraph letters picking in those subtypes (`M` picks `M` in Cloze/Match when valid, otherwise flags); `Shift+A`–`Shift+D` or `Shift+1`–`Shift+4` eliminate; `Backspace`/`Delete` clear; arrows, `Enter`, or `NumpadEnter` step; `Shift+F` flags; `P` toggles the pause veil (`Shift+P` force-pauses even in Match); `Ctrl+1`–`Ctrl+4` jump sections; `Ctrl+Enter` submits the current section (entering results after the final unsubmitted section). In match, `P` picks paragraph P when available. Single-key, shift, step, and pause shortcuts are guarded while a text editor is focused; `Ctrl+1`–`4` and `Ctrl+Enter` remain active.
- Results screen controls: `Back to Library`, `Export .md`, `Copy AI Prompt` (or `Grade with AI` in front of `Copy AI Prompt` when a custom AI provider is configured), the `AI Grading` card (`Paste the AI reply here...` field keyed `aiGradeReplyField`, `Apply AI Grade` / `Apply Reply`, per-section `AI score N / 15`, `Show AI reply` / `Hide AI reply` with `AnimatedSize`), animated 710 score count-up & pass-line progress bar (`TweenAnimationBuilder`), `Show [REFERENCE]`/`Hide [REFERENCE]` (animated expand/collapse), review filter chips `All`/`Wrong only`/`Flagged only`, and `Missing Answer Keys (N) — User Key Editor` or `User Answer Key Overrides (N)` (key fields keyed `userKeyField-<num>`, validated against valid option letters and synced back on rollback). Cross-level AI replies are rejected with a schema-mismatch message naming expected vs received schema. Writing and translation carry no score until an AI reply is applied: before that the tiles and the 710 headline read `Awaiting AI grading`. History cards also expose `Copy MD` and `View Markdown Report`.
- Motion and error chrome: shared zero-dependency `AkCetMotion` transitions (`apps/ak_cet/lib/theme/ak_cet_theme.dart`) respect `MediaQuery.disableAnimationsOf(context)` and cover screen, tab, selected-paper, resume-banner, section, pause-veil, `OptionLetterBadge`, AI-reply, and `[REFERENCE]` transitions (`apps/ak_cet/test/animations_test.dart`). Persistent error banners on Library, Exam, and Results include a close button calling `AkCetController.clearError()`.

## Evidence

Each run records evidence under `%TEMP%\ak-cet-verify-proof\<RunId>\`:

- `evidence.json`: feature ID and user actions, visible state transitions, real asset index/paper path, selected paper ID, isolated DB path, persisted SQLite row values, DB file size and SHA-256, and proof artifact paths.
- `evidence.md`: human-readable summary of the same user-path and persistence proof.
- `stdout.txt`: launch, doctor, analyze, Flutter test output, and exit statuses.
- `database.snapshot.sqlite`: a closed, checkpointed copy of the verification database containing the active session row; this snapshot survives deletion of the scratch data directory.

The proof captures the actions and resulting UI states, and independently confirms the on-disk database row and copied database file. It is not a screenshot claim: this host's headless widget test has no native window capture. No external HTTP/audio or platform export is called in the drive proof; those boundaries are fake/in-memory by design, and their real adapter behavior remains covered by their own tests.

## Cleanup

After a successful or failed run, remove only that run's scratch directory and state manifest:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify cleanup -RunId $RunId
```

Cleanup removes `%TEMP%\ak-cet-verify-<RunId>\` (including the temp SQLite file and any `-wal`/`-shm` sidecars) and its state manifest. It never deletes `%TEMP%\ak-cet-verify-proof\<RunId>\`; require `evidence.json`, `evidence.md`, `stdout.txt`, and `database.snapshot.sqlite` to remain after cleanup. Never clean up the named proof directory as part of ordinary teardown.

## Helpers

All shipped helper invocations, run from the repo root in PowerShell:

```powershell
$Verify = '.agents/skills/verify-ak-cet/scripts/verify.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify launch -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify doctor -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify drive -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify cleanup -RunId $RunId
```

The direct driver command (useful for an isolated rerun after `launch` and `doctor`) is:

```powershell
$Flutter = if ($env:FLUTTER_BIN) { $env:FLUTTER_BIN } elseif ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat' } elseif ($cmd = Get-Command flutter.bat -ErrorAction SilentlyContinue) { $cmd.Source } else { Join-Path $env:LOCALAPPDATA 'flutter_sdk\flutter\bin\flutter.bat' }
$env:FLUTTER_STORAGE_BASE_URL = 'https://mirrors.cloud.tencent.com/flutter'
$env:PUB_HOSTED_URL = 'https://mirrors.tuna.tsinghua.edu.cn/dart-pub'
$env:AK_CET_VERIFY_DB = "$env:TEMP\ak-cet-verify-$RunId\data\ak_cet.sqlite"
$env:AK_CET_VERIFY_PROOF_DIR = "$env:TEMP\ak-cet-verify-proof\$RunId"
Push-Location apps/ak_cet
& $Flutter test --timeout 45s '../../.agents/skills/verify-ak-cet/scripts/verify_ak_cet_test.dart' --plain-name 'verify-ak-cet drive'
Pop-Location
```

## Native Windows run

The headless `drive` harness above stays the regression gate, but a real Windows build can also be launched on this host. Two artifacts are downloaded during a native build and both stall behind the corporate TLS interception; seed them first:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet/scripts/seed_native_windows_assets.ps1
```

The script fetches with `curl.exe --ssl-no-revoke`, verifies the media_kit libmpv archive by MD5 (`cd738e16e2a19626d7cfa48801524f8c`) and the prebuilt SQLite DLL by SHA-256 (`3f59880b…424c`), then writes them to the exact paths the build reads:

| Artifact | Consumer | Destination |
|---|---|---|
| `mpv-dev-x86_64-20230924-git-652a1dd.7z` | `media_kit_libs_windows_audio` CMake | `apps/ak_cet/build/windows/x64/` |
| `sqlite3.dll` | `package:sqlite3` build hook | `apps/ak_cet/.dart_tool/hooks_runner/shared/sqlite3/build/download-3f59880b/` |

`build/` and `.dart_tool/` are both ignored, so re-running `flutter clean` re-seeds through the same script. Then, from `apps/ak_cet`:

```powershell
flutter run -d windows
```

Prerequisites this host already has: Flutter stable with its `bin` on the user `PATH` and `FLUTTER_ROOT` set, `PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub` and `FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter`; Visual Studio 2022 Community with the Desktop C++ workload (`MSVC 14.44`, Windows SDK `10.0.26100.0`); Windows Developer Mode enabled for plugin symlinks.

Do not export `HTTP_PROXY`/`HTTPS_PROXY` for `flutter run`: the build hook inherits them and then cannot reach GitHub, and the tool also fails to attach to the VM Service through them.

Observed on a working run: the library renders 138 papers (70 CET-4 + 68 CET-6), `Start Strict Mock` opens the writing workspace with a 30:00 countdown, the section chips and bottom question pills navigate, option clicks and `A`–`D` shortcuts both answer, and the row lands in `%APPDATA%\io.github.darkmodest\ak_cet\ak_cet.sqlite` (`active_sessions.listening_answers_json` = `{"1":"B"}`) with the resume banner offered on relaunch.

Still unverified by this path: native file-save/share dialogs, actual media_kit playback and device output (the Bilibili fetch and local-file pick paths open, but no audio was played), OS audio-session and wakelock behavior. Those stay covered only by their own unit tests.
