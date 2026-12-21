# ADR 0005: Drift SQLite schema v4 is the only persistence

Status: accepted (confirmed by the 2026-12-13 T1 review)

> Note: This ADR records the schema v4 decision as of 2026-12-13. The current
> `apps/ak_cet/lib/adapters/storage/app_database.dart` has since bumped to
> schema v7 (with `defaultExamLevel` added in v5, the dead `audio_cache` table removed in v6, and optional custom AI provider columns added in v7).

## Context

An attempt has to survive a crash mid-section, a resume has to restore drafts
and answers exactly, mistakes have to stay deduplicated across resumes, and the
new AI reply has to be stored with the attempt that used it. Preferences and
custom answer keys also persist.

## Decision

`apps/ak_cet/lib/adapters/storage/app_database.dart` defines one Drift
database at schema version 4 with six tables: `active_sessions`, `attempts`,
`mistakes`, `user_keys`, `preferences` and `audio_cache`. The app reaches it
only through the storage port. Resume is a snapshot row keyed by paper; a
graded attempt stores its objective grade and the raw AI reply in nullable
columns so rows written before the AI flow still load. Migrations run v1 to v4
in place.

## Consequences

- Resume, history, mistakes and settings share one transactional store; no
  second cache can disagree with it.
- Adding a persisted field means a schema bump plus a migration assertion in
  `apps/ak_cet/test/storage_drift_test.dart`.
- The database is the app's private state. Export and report generation read
  the domain objects, not the database.

Evidence: `app_database.dart` (`schemaVersion => 4`), `drift_app_storage_port.dart`,
`storage_drift_test.dart`, and the schema v4 row in `docs/decisions.tsv`.