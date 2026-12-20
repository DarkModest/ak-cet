# Listening and audio fallback

The listening workspace combines exam questions with playback controls, speed/seek controls, optional online Bilibili prefetch, and local-file loading. External audio fetching and media playback are separate production ports with adapter-level tests.

## Sub-features

- `listening-answer` selects answers, eliminates choices, flags questions, and steps among listening items.
- `audio-playback` toggles `Play`/`Pause`, seeks with the slider, and chooses `0.8x`, `1.0x`, `1.2x`, or `1.5x` speed (seeded from `UserPreferences.defaultPlaybackSpeed`).
- `bilibili-fetch` fetches audio for papers with a resolvable Bilibili page via `Pre-fetch Audio` in the session launcher or `Fetch Bilibili Audio` in Listening, showing progress, `Audio ready locally` / `Audio ready: ...`, or `Audio fetch failed: ...`.
- `local-audio` opens `Load Local Audio File` flow (dialog text lists `.mp3, .m4a, .aac, .wav` while `file_selector` accepts `mp3, m4a, aac, wav, ogg, flac`) and loads a selected local file.
- `audio-fallback` tries the configured stream-resolution tiers and resumes/promotes partial HTTP downloads where supported.

## How to get to it (user POV)

- Start a paper that has listening questions and either tap `Pre-fetch Audio` inside the session launcher or enter the exam and choose `Listening` in the exam header.
- Use visible `Play` / `Pause`, speed chips (`0.8x`, `1.0x`, `1.2x`, `1.5x`), and the seek slider.
- Choose `Fetch Bilibili Audio` when shown, or `Load Local Audio File` for a local track.
- Answer using question choices, bottom-bar controls, or objective keyboard shortcuts.

## Driving it with flutter test

Preconditions:

- UI shortcut checks run from `apps/ak_cet` and use the test's synthetic paper and in-memory audio ports.
- HTTP fallback tests also run under Flutter tests; their Dio adapter fakes the HTTP boundary. They do not contact Bilibili.
- Note: `_ListeningAudioBar` playback/seek/speed buttons and the `Load Local Audio File` UI dialog do not yet have dedicated widget tests; playback seek/speed at the `MediaKitAudioEngine` boundary is verified via `tool/verify_bili_playback.dart`.

- **Listening questions and playback-safe keyboard behavior.** Run `flutter test --timeout 45s test/shortcuts_focus_test.dart --plain-name 'listening shortcuts pick, eliminate, clear, step, and pause'`. It drives actual `WidgetTester` key events and asserts the question, selected answer, flag, and exam pause veil; audio play/pause itself has no widget test.
- **Tier-1 HTTP stream and cookie forwarding.** Run `flutter test --timeout 45s test/bili_audio_fetcher_test.dart --plain-name 'tier 1 picks lowest-bandwidth dash audio and forwards SESSDATA'`; the fake adapter asserts chosen stream and cookie behavior.
- **Fallback tiers.** Run the same test file with `--plain-name 'falls back to desktop HTML playinfo when tier 1 yields no audio'` and `--plain-name 'falls back to mobile HTML when tier 1 and tier 2 fail'`. Each test asserts its configured fake response path.
- **Partial-file recovery.** Run with `--plain-name 'resumes a seeded .part file with HTTP 206 Range and promotes it'`; the adapter test checks Range resume and final-file promotion. Also run `--plain-name 'HTTP 416 clears a stale .part and retries from byte zero'`.
- **Backup stream failover.** Run with `--plain-name 'falls back to backupUrl on same tier when primary baseUrl fails'` and `--plain-name 'falls back to durl backup_url when durl primary url fails'`; each asserts the next candidate in the failover order.

## Gotchas

- `Fetch Bilibili Audio` is shown only when a `StandardListening` paper defines `biliPage` (and optional custom `biliBvid`); `NoListening` papers have no listening workspace audio.
- A standard listening paper with no Bilibili page instead presents `Load Local Audio File` as the primary audio-source action.
- Fetch and playback are distinct boundaries. A successful download does not prove a physical speaker or native media_kit output.
- Adapter HTTP tests use stubs. Never treat their passing result as a claim that an external service is reachable.
- If the selected paper has no listening section/questions, choose another paper before testing this feature; do not weaken assertions to fit that fixture.
