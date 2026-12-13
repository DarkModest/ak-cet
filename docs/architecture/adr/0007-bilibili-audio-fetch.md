# ADR 0007: Bilibili audio is fetched in tiers with ranged resume

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

Listening audio lives on Bilibili. Page URLs expire, the primary CDN can fail
TLS, and a mobile connection cannot download a 25-minute track in one request.
The app may not embed a private API key, and playback must start from a local
file.

## Decision

`BiliAudioFetcher` resolves a stream through three tiers in order:
`tier1_playinfo` with WBI signing, `tier2_desktop_html`, `tier3_mobile_html`.
Every candidate list is flattened with `backupUrl` entries after the primary
URL, so a CDN failure falls through without a new page load. Downloads go to a
`.part` file, resume with an HTTP `Range` request and append only on a partial
response, then rename to the final cache path. `media_kit` plays the local file
and handles seek and speed. A user-selected local file uses the same playback
path.

## Consequences

- A dead CDN costs a retry, not a failed exam.
- Cache identity is the page/BVID and quality, so a resumed file is never mixed
  with another stream.
- Range handling is the risky part: the review found that a mismatched
  `Content-Range` is accepted (backlog item P1-3), so the invariant "append only
  at the requested offset" is not yet enforced by code.

Evidence: `apps/ak_cet4/lib/adapters/audio/bili_audio_fetcher.dart`,
`media_kit_audio_engine.dart`, `bili_audio_fetcher_test.dart`,
`tool/verify_bili_playback.dart`, and the live playback receipt in
`.agents/skills/verify-ak-cet4/receipts/`.