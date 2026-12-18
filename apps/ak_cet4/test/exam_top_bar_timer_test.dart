import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/ui/exam/exam_top_bar.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _fixtureIndexJson = '''
[
  {
    "id": "fixture_001",
    "title": "Timer TopBar Fixture Paper",
    "session": "2026.06",
    "set": 1,
    "format": "modern",
    "source_mode": "fixture",
    "listening_mode": "standard",
    "shared_reading_from": null,
    "bili_page": "none",
    "answer_source": "fixture",
    "has_listening_keys": true,
    "has_reading_keys": true,
    "has_ref_writing": true,
    "has_ref_translation": true,
    "path": "fixture_001.txt",
    "warnings": []
  }
]
''';

const String _fixturePaperText = '''
=== META ===
id: fixture_001
title: Timer TopBar Fixture Paper
session: 2026.06
set: 1
format: modern
source_mode: fixture
listening_mode: standard
bili_page: none
shared_reading_from: null
answer_source: fixture
path: fixture_001.txt
warnings: []

=== WRITING ===
Write an essay about study habits.

=== LISTENING:Short Conversation ===
1. What does the man want?
A) Coffee
B) Tea
C) Water
D) Juice

=== READING:Cloze ===
Students [26] their time well.

=== READING:ClozeBank ===
A) manage
B) waste

=== READING:Match:Passages ===
A) Quiet library rooms help students focus.

=== READING:Match:Statements ===
36. Which paragraph mentions quiet library rooms?

=== READING:Careful:Passage 0 ===
Reading Passage
Daily practice supports steady progress.
46. What supports steady progress?
A) Daily practice
B) Skipping classes
C) Staying up late
D) Ignoring notes

=== TRANSLATION ===
请将以下内容翻译成英文：大学生应该合理规划时间。

=== KEYS:Listening ===
1: A

=== KEYS:Reading ===
26: A
36: A
46: A

=== REFERENCE:Writing ===
Sample writing response.

=== REFERENCE:Translation ===
College students should plan their time reasonably.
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

Future<AkCetController> _buildController() async {
  final AkCetController controller = AkCetController(
    FlutterPaperAssetSource(
      bundle: _TestAssetBundle(const <String, String>{
        'assets/papers/papers_index.json': _fixtureIndexJson,
        'assets/papers/fixture_001.txt': _fixturePaperText,
      }),
    ),
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
    enableTicker: false,
  );
  await controller.initialize();
  return controller;
}

void _configureViewport(WidgetTester tester, Size size) {
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
}

Future<void> _dispatchAndPump(
  WidgetTester tester,
  AkCetController controller,
  ExamCommand command,
) async {
  controller.dispatch(command);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'ExamTopBar right-aligns action controls at 1440x900 and lays out cleanly '
    'across 1440x900, 920x900, and 390x844',
    (WidgetTester tester) async {
      for (final Size size in const <Size>[
        Size(1440, 900),
        Size(920, 900),
        Size(390, 844),
      ]) {
        _configureViewport(tester, size);
        final AkCetController controller = await _buildController();
        addTearDown(controller.dispose);
        await controller.startExam(
          controller.papers.single,
          const StrictMockMode(),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(AkCetApp(controller: controller));
        await tester.pumpAndSettle();

        await _dispatchAndPump(
          tester,
          controller,
          const JumpToSection(SectionKind.reading),
        );

        final Finder topBar = find.byType(ExamTopBar);
        final Finder submitFinder = find.descendant(
          of: topBar,
          matching: find.widgetWithText(FilledButton, 'Submit'),
        );
        final Finder timerFinder = find.descendant(
          of: topBar,
          matching: find.text('70:00'),
        );
        final Finder fontMinusFinder = find.descendant(
          of: topBar,
          matching: find.text('A-'),
        );

        expect(submitFinder, findsOneWidget);
        expect(timerFinder, findsOneWidget);
        expect(fontMinusFinder, findsOneWidget);

        final Rect submitRect = tester.getRect(submitFinder);
        final Rect timerRect = tester.getRect(timerFinder);
        final Rect fontMinusRect = tester.getRect(fontMinusFinder);

        expect(submitRect.right, lessThanOrEqualTo(size.width));
        expect(timerRect.left, greaterThanOrEqualTo(0));
        expect(fontMinusRect.right, lessThanOrEqualTo(size.width));

        if (size.width == 1440) {
          expect(
            tester.getTopRight(submitFinder).dx,
            greaterThanOrEqualTo(1416),
          );
        }
        if (size.width > 900) {
          expect(timerRect.right, lessThanOrEqualTo(fontMinusRect.left));
        }
      }
    },
  );

  testWidgets(
    'ExamTopBar displays unified 70:00 Reading+Translation countdown in StrictMockMode',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(1440, 900));
      final AkCetController controller = await _buildController();
      addTearDown(controller.dispose);
      await controller.startExam(
        controller.papers.single,
        const StrictMockMode(),
      );

      await tester.pumpWidget(AkCetApp(controller: controller));
      await tester.pumpAndSettle();

      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.reading),
      );
      expect(find.text('70:00'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(125000)),
      );
      expect(find.text('67:55'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.translation),
      );
      expect(find.text('67:55'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(45000)),
      );
      expect(find.text('67:10'), findsOneWidget);
    },
  );

  testWidgets(
    'ExamTopBar displays unified Reading+Translation count-up timer in PracticeMode',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(1440, 900));
      final AkCetController controller = await _buildController();
      addTearDown(controller.dispose);
      await controller.startExam(
        controller.papers.single,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.reading,
            SectionKind.translation,
          },
          countUpTimer: true,
        ),
      );

      await tester.pumpWidget(AkCetApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('00:00'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(90000)),
      );
      expect(find.text('01:30'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.translation),
      );
      expect(find.text('01:30'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(35000)),
      );
      expect(find.text('02:05'), findsOneWidget);
    },
  );

  testWidgets(
    'ExamTopBar displays unified Reading+Translation countdown in PracticeMode',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(1440, 900));
      final AkCetController controller = await _buildController();
      addTearDown(controller.dispose);
      await controller.startExam(
        controller.papers.single,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.reading,
            SectionKind.translation,
          },
          countUpTimer: false,
        ),
      );

      await tester.pumpWidget(AkCetApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('70:00'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(60000)),
      );
      expect(find.text('69:00'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.translation),
      );
      expect(find.text('69:00'), findsOneWidget);

      await _dispatchAndPump(
        tester,
        controller,
        const TickElapsed(Millis(30000)),
      );
      expect(find.text('68:30'), findsOneWidget);
    },
  );
}
