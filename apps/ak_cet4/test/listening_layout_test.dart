import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/ui/exam/option_badge.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _wideDesktopSize = Size(1440, 900);
const Size _narrowMobileSize = Size(390, 844);

const String _fixtureIndexJson = '''
[
  {
    "id": "listening_fixture_001",
    "title": "Listening Layout Fixture Paper",
    "session": "2026.06",
    "set": 1,
    "format": "modern",
    "source_mode": "fixture",
    "listening_mode": "standard",
    "shared_reading_from": null,
    "bili_page": "none",
    "answer_source": "fixture",
    "has_listening_keys": true,
    "has_reading_keys": false,
    "has_ref_writing": false,
    "has_ref_translation": false,
    "path": "listening_fixture_001.txt",
    "warnings": []
  }
]
''';

const String _fixturePaperText = '''
=== META ===
id: listening_fixture_001
title: Listening Layout Fixture Paper
session: 2026.06
set: 1
format: modern
source_mode: fixture
listening_mode: standard
bili_page: none
shared_reading_from: null
answer_source: fixture
path: listening_fixture_001.txt
warnings: []

=== WRITING ===
Write a short paragraph about campus life.

=== LISTENING:Short Conversation ===
1. What does the man want to drink?
A) Coffee
B) Tea
C) Water
D) Juice
2. Where does the conversation take place?
A) In a library
B) In a cafe
C) In a gym
D) In a laboratory
3. When does the seminar begin?
A) At 8:30
B) At 9:00
C) At 9:30
D) At 10:00
4. Who will lead the discussion?
A) Professor Lee
B) Doctor Wang
C) Miss Chen
D) Mister Zhang

=== KEYS:Listening ===
1: A
2: B
3: C
4: D
''';

final class _TestAssetBundle extends CachingAssetBundle {
  _TestAssetBundle(this._assets);

  final Map<String, String> _assets;

  @override
  Future<ByteData> load(String key) async {
    final String? content = _assets[key];
    if (content == null) {
      throw FlutterError('Missing test asset: $key');
    }
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));
    return ByteData.sublistView(bytes);
  }
}

Future<AkCetController> _startListeningExam(
  WidgetTester tester,
  Size viewportSize,
) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;

  final AkCetController controller = AkCetController(
    FlutterPaperAssetSource(
      bundle: _TestAssetBundle(const <String, String>{
        'assets/papers/papers_index.json': _fixtureIndexJson,
        'assets/papers/listening_fixture_001.txt': _fixturePaperText,
      }),
    ),
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
    enableTicker: false,
  );
  addTearDown(controller.dispose);
  await controller.initialize();
  await controller.startExam(
    controller.papers.single,
    const StrictMockMode(),
  );
  controller.dispatch(const JumpToSection(SectionKind.listening));

  await tester.pumpWidget(AkCetApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

List<FlutterErrorDetails> _captureFlutterErrors() {
  final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
  final FlutterExceptionHandler? previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    errors.add(details);
    previousOnError?.call(details);
  };
  addTearDown(() => FlutterError.onError = previousOnError);
  return errors;
}

Finder _listeningBadge(String label) {
  return find.descendant(
    of: find.byType(ListView),
    matching: find.text(label),
  );
}

void main() {
  testWidgets(
    'Listening renders 2-column left-to-right grid at 1440x900 with boxed option badges',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();

      await _startListeningExam(tester, _wideDesktopSize);

      final Offset q1Pos = tester.getTopLeft(_listeningBadge('Q1'));
      final Offset q2Pos = tester.getTopLeft(_listeningBadge('Q2'));
      final Offset q3Pos = tester.getTopLeft(_listeningBadge('Q3'));
      final Offset q4Pos = tester.getTopLeft(_listeningBadge('Q4'));

      expect((q2Pos.dy - q1Pos.dy).abs(), lessThan(1.0));
      expect(q2Pos.dx, greaterThan(q1Pos.dx));
      expect(q3Pos.dy, greaterThan(q1Pos.dy));
      expect((q4Pos.dy - q3Pos.dy).abs(), lessThan(1.0));
      expect(q4Pos.dx, greaterThan(q3Pos.dx));

      expect(find.byType(OptionLetterBadge), findsNWidgets(16));
      for (final String letter in <String>['A', 'B', 'C', 'D']) {
        expect(
          find.descendant(
            of: find.byType(OptionLetterBadge),
            matching: find.text(letter),
          ),
          findsNWidgets(4),
        );
        expect(find.text('$letter)'), findsNothing);
      }

      expect(errors, isEmpty);
    },
  );

  testWidgets(
    'Listening stacks vertically at 390x844 with boxed option badges and no overflow',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();

      await _startListeningExam(tester, _narrowMobileSize);

      final Offset q1Pos = tester.getTopLeft(_listeningBadge('Q1'));
      final Offset q2Pos = tester.getTopLeft(_listeningBadge('Q2'));
      final Offset q3Pos = tester.getTopLeft(_listeningBadge('Q3'));
      final Offset q4Pos = tester.getTopLeft(_listeningBadge('Q4'));

      expect(q2Pos.dy, greaterThan(q1Pos.dy));
      expect(q3Pos.dy, greaterThan(q2Pos.dy));
      expect(q4Pos.dy, greaterThan(q3Pos.dy));

      expect(find.byType(OptionLetterBadge), findsNWidgets(16));
      for (final String letter in <String>['A', 'B', 'C', 'D']) {
        expect(
          find.descendant(
            of: find.byType(OptionLetterBadge),
            matching: find.text(letter),
          ),
          findsNWidgets(4),
        );
        expect(find.text('$letter)'), findsNothing);
      }

      expect(errors, isEmpty);
    },
  );
}
