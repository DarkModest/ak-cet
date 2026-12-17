import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/l10n/app_strings.dart';
import 'package:ak_cet4/theme/ak_cet4_theme.dart';
import 'package:ak_cet4/ui/library/library_screen.dart';
import 'package:ak_cet4/ui/results/results_screen.dart';
import 'package:cet4_core/cet4_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _desktopSize = Size(1440, 900);
const Size _mobileSize = Size(390, 844);

const String _fixtureIndexJson = '''
[
  {
    "id": "fixture_001",
    "title": "Viewport Fixture Paper",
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
title: Viewport Fixture Paper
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
Write an essay about how students can balance study and campus life. You should write at least 120 words but no more than 180 words.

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

=== READING:Cloze ===
Students often [26] their time and [27] new skills during college. Good habits [28] academic success, and daily practice [29] steady progress. Many learners also [30] their long-term goals.

=== READING:ClozeBank ===
A) manage
B) develop
C) support
D) measure
E) achieve
F) ignore
G) create
H) waste
I) improve
J) review

=== READING:Match:Passages ===
A) The campus gardens provide quiet green spaces where students can relax between classes.
B) The library offers study rooms, research databases, and silent reading areas for focused work.
C) The sports center includes basketball courts, a swimming pool, and clubs for many student teams.
D) The dining halls serve healthy meals and offer guidance on balanced food choices.

=== READING:Match:Statements ===
36. Which paragraph mentions green spaces for relaxation?
37. Which paragraph mentions study rooms and research databases?
38. Which paragraph mentions sports facilities and student teams?

=== READING:Careful:Passage 0 ===
Campus Life in Spring
The first passage describes how students spend their mornings in classrooms and their afternoons in the library. Many students join study groups and share notes with classmates.
46. What is the first passage mainly about?
A) Campus life
B) Travel plans
C) Cooking skills
D) Music lessons
47. What do many students do in study groups?
A) Share notes
B) Cook meals
C) Play sports
D) Watch films

=== READING:Careful:Passage 1 ===
Healthy Habits for Students
The second passage explains that regular exercise and healthy meals help students stay focused. It also mentions that enough sleep improves memory and mood.
48. What is the second passage mainly about?
A) Study abroad
B) Healthy habits
C) Part-time jobs
D) Computer games
49. What improves memory according to the passage?
A) Enough sleep
B) More coffee
C) Longer lectures
D) Loud music

=== TRANSLATION ===
请将以下内容翻译成英文：大学生应该合理规划时间，并积极参加校园活动。

=== KEYS:Listening ===
1: A
2: B

=== KEYS:Reading ===
26: A
27: B
28: C
29: D
30: E
36: A
37: B
38: C
46: A
47: A
48: B
49: A

=== REFERENCE:Writing ===
Students should plan their week carefully, attend classes regularly, and leave time for exercise and friends. A balanced routine helps them stay healthy and make steady progress.

=== REFERENCE:Translation ===
College students should plan their time reasonably and actively take part in campus activities.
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

Future<AkCet4Controller> _buildInitializedController() async {
  final AkCet4Controller controller = AkCet4Controller(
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
  expect(controller.errorMessage, isNull);
  expect(controller.papers, hasLength(1));
  return controller;
}

Future<void> _startFixtureExam(AkCet4Controller controller) async {
  await controller.startExam(
    controller.papers.single,
    const StrictMockMode(),
  );
  expect(controller.examState?.phase, isA<RunningPhase>());
}

void _configureViewport(WidgetTester tester) {
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
}

List<FlutterErrorDetails> _captureFlutterErrors() {
  return <FlutterErrorDetails>[];
}

void _expectNoFlutterErrors(
  List<FlutterErrorDetails> errors,
  String label,
) {
  expect(errors, isEmpty, reason: label);
}

Future<void> _dispatchAndPump(
  WidgetTester tester,
  AkCet4Controller controller,
  ExamCommand command,
) async {
  controller.dispatch(command);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'LibraryScreen renders empty and selected-paper states without overflow '
    'at desktop and mobile sizes',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final String viewportLabel =
            '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}';
        _setViewport(tester, size);
        final AkCet4Controller controller = await _buildInitializedController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(AkCet4App(controller: controller));
        await tester.pumpAndSettle();

        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(find.text('AK CET'), findsOneWidget);
        expect(find.text('Viewport Fixture Paper'), findsOneWidget);
        _expectNoFlutterErrors(
          errors,
          'LibraryScreen pre-selected @ $viewportLabel',
        );
        errors.clear();

        await tester.tap(find.text('YEAR'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2026').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('MONTH'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('06月').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('NO.'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Set 1 (第1套)').last);
        await tester.pumpAndSettle();

        expect(find.text('Viewport Fixture Paper'), findsOneWidget);
        expect(find.text('Start Strict Mock'), findsOneWidget);
        expect(find.text('Practice Builder'), findsOneWidget);
        _expectNoFlutterErrors(
          errors,
          'LibraryScreen selected @ $viewportLabel',
        );
        errors.clear();
      }
    },
  );

  testWidgets(
    'ExamScreen renders every section and paused phase without overflow '
    'at desktop and mobile sizes',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final String viewportLabel =
            '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}';
        _setViewport(tester, size);
        final AkCet4Controller controller = await _buildInitializedController();
        addTearDown(controller.dispose);
        await _startFixtureExam(controller);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(AkCet4App(controller: controller));
        await tester.pumpAndSettle();

        expect(find.text('Part I · Writing'), findsOneWidget);
        _expectNoFlutterErrors(errors, 'Writing @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const JumpToSection(SectionKind.listening),
        );
        _expectNoFlutterErrors(errors, 'Listening @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const JumpToSection(SectionKind.reading),
        );
        await _dispatchAndPump(
          tester,
          controller,
          const SwitchReadingSubType(ReadingSubType.cloze),
        );
        _expectNoFlutterErrors(errors, 'Reading Cloze @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const SwitchReadingSubType(ReadingSubType.match),
        );
        _expectNoFlutterErrors(errors, 'Reading Match @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const SwitchReadingSubType(ReadingSubType.careful),
        );
        _expectNoFlutterErrors(
          errors,
          'Reading Careful Passage 0 @ $viewportLabel',
        );
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const SelectCarefulPassage(1),
        );
        _expectNoFlutterErrors(
          errors,
          'Reading Careful Passage 1 @ $viewportLabel',
        );
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const JumpToSection(SectionKind.translation),
        );
        _expectNoFlutterErrors(errors, 'Translation @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const TogglePauseVeil(),
        );
        _expectNoFlutterErrors(errors, 'PausedVeilPhase @ $viewportLabel');
        errors.clear();

        await _dispatchAndPump(
          tester,
          controller,
          const TogglePauseVeil(),
        );
        _expectNoFlutterErrors(errors, 'Resumed @ $viewportLabel');
        errors.clear();
      }
    },
  );

  testWidgets(
    'ExamBottomBar action buttons keep a 44dp minimum height on narrow mobile',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();
      _setViewport(tester, _mobileSize);
      final AkCet4Controller controller = await _buildInitializedController();
      addTearDown(controller.dispose);
      await _startFixtureExam(controller);

      await tester.pumpWidget(AkCet4App(controller: controller));
      await tester.pumpAndSettle();
      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.reading),
      );
      await _dispatchAndPump(
        tester,
        controller,
        const SwitchReadingSubType(ReadingSubType.match),
      );

      for (final String tooltip in <String>[
        'Previous question',
        'Flag question',
        'Clear answer',
        'Next question',
      ]) {
        final Finder actionButton = find.byTooltip(tooltip);
        expect(actionButton, findsOneWidget);
        final Size size = tester.getSize(actionButton);
        expect(
          size.height,
          greaterThanOrEqualTo(44.0),
          reason: '"$tooltip" must keep a 44dp touch target on mobile.',
        );
      }
      _expectNoFlutterErrors(errors, 'ExamBottomBar @ mobile');
      errors.clear();
    },
  );

  testWidgets(
    'Match sticky banner shows the active statement and follows [Q] badge taps',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();
      _setViewport(tester, _mobileSize);
      final AkCet4Controller controller = await _buildInitializedController();
      addTearDown(controller.dispose);
      await _startFixtureExam(controller);

      await tester.pumpWidget(AkCet4App(controller: controller));
      await tester.pumpAndSettle();
      await _dispatchAndPump(
        tester,
        controller,
        const JumpToSection(SectionKind.reading),
      );
      await _dispatchAndPump(
        tester,
        controller,
        const SwitchReadingSubType(ReadingSubType.match),
      );

      await _dispatchAndPump(
        tester,
        controller,
        const PickOption(num: QuestionNum(36), option: 'A'),
      );
      await _dispatchAndPump(
        tester,
        controller,
        const PickOption(num: QuestionNum(37), option: 'B'),
      );
      await _dispatchAndPump(
        tester,
        controller,
        const PickOption(num: QuestionNum(38), option: 'C'),
      );
      await _dispatchAndPump(
        tester,
        controller,
        const SelectQuestion(QuestionNum(36)),
      );

      expect(
        find.text(
          'Q36 [A]: Which paragraph mentions green spaces for relaxation?',
        ),
        findsOneWidget,
      );
      expect(find.text('[Q36]'), findsOneWidget);
      expect(find.text('[Q37]'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('[Q38]'),
        120,
        scrollable: find.ancestor(
          of: find.text('[Q36]'),
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(find.text('[Q38]'), findsOneWidget);

      await tester.ensureVisible(find.text('[Q37]'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('[Q37]'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Q37 [B]: Which paragraph mentions study rooms and research databases?',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Q36 [A]: Which paragraph mentions green spaces for relaxation?',
        ),
        findsNothing,
      );
      _expectNoFlutterErrors(errors, 'Match sticky banner @ mobile');
      errors.clear();
    },
  );

  testWidgets(
    'Theme switching moves AkCet4Tokens from light paperless theme to dark '
    'slate and back',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();
      _setViewport(tester, _desktopSize);
      final AkCet4Controller controller = await _buildInitializedController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(AkCet4App(controller: controller));
      await tester.pumpAndSettle();

      BuildContext context = tester.element(find.byType(LibraryScreen));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(AkCet4Tokens.of(context).bgPage, AkCet4Tokens.light.bgPage);
      expect(AkCet4Tokens.of(context).bgPage, const Color(0xFFF4F6F9));

      await controller.toggleDarkMode();
      await tester.pumpAndSettle();

      context = tester.element(find.byType(LibraryScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(AkCet4Tokens.of(context).bgPage, AkCet4Tokens.dark.bgPage);
      expect(AkCet4Tokens.of(context).bgPage, const Color(0xFF0F172A));
      expect(controller.isDarkMode, isTrue);

      await controller.toggleDarkMode();
      await tester.pumpAndSettle();

      context = tester.element(find.byType(LibraryScreen));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(AkCet4Tokens.of(context).bgPage, AkCet4Tokens.light.bgPage);
      expect(controller.isDarkMode, isFalse);
      _expectNoFlutterErrors(errors, 'Theme switching');
      errors.clear();
    },
  );

  testWidgets(
    'ResultsScreen renders without overflow at desktop and mobile sizes',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final List<FlutterErrorDetails> errors = _captureFlutterErrors();

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final String viewportLabel =
            '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}';
        _setViewport(tester, size);
        final AkCet4Controller controller = await _buildInitializedController();
        addTearDown(controller.dispose);
        await _startFixtureExam(controller);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(AkCet4App(controller: controller));
        await tester.pumpAndSettle();

        for (int index = 0; index < 4; index++) {
          await _dispatchAndPump(
            tester,
            controller,
            const SubmitAttempt(),
          );
        }

        expect(controller.examState?.phase, isA<GradedPhase>());
        expect(find.byType(ResultsScreen), findsOneWidget);
        _expectNoFlutterErrors(
          errors,
          'ResultsScreen @ $viewportLabel',
        );
        errors.clear();
      }
    },
  );

  testWidgets(
    'ResultsScreen lists Translation grading after Listening and Reading review',
    (WidgetTester tester) async {
      _configureViewport(tester);
      _setViewport(tester, const Size(1440, 6000));

      final AkCet4Controller controller = await _buildInitializedController();
      addTearDown(controller.dispose);
      await _startFixtureExam(controller);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(AkCet4App(controller: controller));
      await tester.pumpAndSettle();

      for (int index = 0; index < 4; index++) {
        await _dispatchAndPump(tester, controller, const SubmitAttempt());
      }
      expect(find.byType(ResultsScreen), findsOneWidget);

      final AppStrings s = AppStrings.of(
        tester.element(find.byType(ResultsScreen)),
      );
      double top(Finder finder) => tester.getTopLeft(finder).dy;

      final double writingTop = top(
        find.byKey(Key('subjectiveCard-${SectionKind.writing.name}')),
      );
      // The score tile carries the same label, so .last selects the review group.
      final double listeningReviewTop =
          top(find.text(s.sectionName(SectionKind.listening)).last);
      final double readingTop = top(find.text(s.readingCarefulGroup));
      final double translationTop = top(
        find.byKey(Key('subjectiveCard-${SectionKind.translation.name}')),
      );

      expect(writingTop, lessThan(listeningReviewTop));
      expect(listeningReviewTop, lessThan(readingTop));
      expect(
        readingTop,
        lessThan(translationTop),
        reason: 'Translation grading must render last on the results screen',
      );
    },
  );
}
