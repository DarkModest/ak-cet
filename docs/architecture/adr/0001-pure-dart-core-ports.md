# ADR 0001: Pure Dart core, Flutter shell, narrow ports

Status: accepted (confirmed by the 2026-12-13 T1 review)

## Context

The v1.3.1 product was a single HTML file. The rewrite had to run on five
platforms and keep exam rules testable without a UI or a device.

## Decision

`packages/cet4_core` holds every domain rule and depends only on `package:test`
for development. It has no Flutter, filesystem, network or platform import.
The Flutter app talks to it through ports declared in
`packages/cet4_core/lib/src/ports/ports.dart` and implements them in
`apps/ak_cet4/lib/adapters/`.

## Consequences

- Exam rules run under plain `dart test`, so the core suite needs no widget
  harness and no display.
- Storage, audio and export can be faked in tests with in-memory adapters.
- A platform feature that the ports do not describe cannot leak into the core;
  it has to become a port first. That has kept `cet4_core` free of conditional
  platform code.

Evidence: `packages/cet4_core/pubspec.yaml`, the adapter tree under
`apps/ak_cet4/lib/adapters/`, and the in-memory fakes used by
`apps/ak_cet4/test/`.