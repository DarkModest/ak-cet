import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ak_cet/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet/app/ak_cet_app.dart';
import 'package:ak_cet/app/ak_cet_controller.dart';
import 'package:ak_cet/app/app_version.dart';
import 'package:ak_cet/l10n/app_strings.dart';
import 'package:ak_cet/ui/library/library_screen.dart';
import 'package:ak_cet/ui/results/results_screen.dart';
import 'package:ak_cet/ui/settings/settings_dialog.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

const String _indexJson = '''
[
  {
    "id": "bilingual_2025_06_1",
    "title": "2025年6月大学英语四级真题（第1套）",
    "session": "2025.06",
    "set": 1,
    "format": "modern",
    "source_mode": "synthetic",
    "listening_mode": "standard",
    "shared_reading_from": null,
    "bili_page": "7",
    "answer_source": "synthetic",
    "has_listening_keys": true,
    "has_reading_keys": true,
    "has_ref_writing": true,
    "has_ref_translation": true,
    "path": "bilingual_2025_06_1.txt",
    "warnings": []
  }
]
''';

const String _paperText = '''
=== META ===
id: bilingual_2025_06_1
title: 2025年6月大学英语四级真题（第1套）
session: 2025.06
set: 1
format: modern
source_mode: synthetic
listening_mode: standard
bili_page: 7
shared_reading_from: null
answer_source: synthetic
path: bilingual_2025_06_1.txt
warnings: []

=== WRITING ===
Directions: Write an essay on the importance of lifelong learning in the digital age. Write at least 120 words but no more than 180 words.

=== LISTENING:Section A ===
1. What is the speaker planning to attend?
A) A campus workshop
B) A book club
C) A concert
D) A marathon

=== READING:Cloze ===
Digital tools help learners [26] resources and [27] steady progress across semesters.

=== READING:ClozeBank ===
A) organize
B) maintain
C) ignore
D) delay

=== READING:Match:Passages ===
A) Quiet reading rooms support deep concentration during exam weeks.
B) Online courses allow students to review recorded lectures at their own pace.

=== READING:Match:Statements ===
36. Recorded lectures let learners study flexibly.

=== READING:Careful:Passage 0 ===
Lifelong Learning
Continuous learning keeps skills relevant as technology evolves. Students who practice regularly build lasting confidence.

46. Why is continuous learning valuable?
A) It keeps skills relevant.
B) It shortens semesters.
C) It replaces libraries.
D) It removes all exams.

=== TRANSLATION ===
中国高等教育近年来更加注重培养学生的创新能力与实践精神。

=== KEYS:Listening ===
1: A

=== KEYS:Reading ===
26: A
27: B
36: B
46: A

=== REFERENCE:Writing ===
Lifelong learning enables students to adapt to rapid technological change and grow professionally.

=== REFERENCE:Translation ===
In recent years, higher education in China has placed greater emphasis on cultivating students' innovative ability and practical spirit.
''';

final class _TestAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final String? content = switch (key) {
      'assets/papers/papers_index.json' => _indexJson,
      'assets/papers/bilingual_2025_06_1.txt' => _paperText,
      _ => null,
    };
    if (content == null) {
      throw FlutterError('Missing test asset: $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

final class _Harness {
  const _Harness({
    required this.controller,
    required this.storage,
    required this.audioEngine,
    required this.assetSource,
  });

  final AkCetController controller;
  final InMemoryAppStoragePort storage;
  final InMemoryAudioEnginePort audioEngine;
  final FlutterPaperAssetSource assetSource;
}

Future<_Harness> _createHarness({
  InMemoryAppStoragePort? storage,
  Size viewport = const Size(1280, 860),
  WidgetTester? tester,
}) async {
  if (tester != null) {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  final InMemoryAppStoragePort effectiveStorage =
      storage ?? InMemoryAppStoragePort();
  final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
  final FlutterPaperAssetSource assetSource = FlutterPaperAssetSource(
    bundle: _TestAssetBundle(),
  );
  final AkCetController controller = AkCetController(
    assetSource,
    effectiveStorage,
    InMemoryBiliAudioFetcherPort(),
    audioEngine,
    InMemoryExportPort(),
    enableTicker: false,
  );
  await controller.initialize();
  return _Harness(
    controller: controller,
    storage: effectiveStorage,
    audioEngine: audioEngine,
    assetSource: assetSource,
  );
}

Future<void> _loadFontIfExists(String family, String filePath) async {
  final File fontFile = File(filePath);
  if (!await fontFile.exists()) {
    return;
  }
  final Uint8List bytes = await fontFile.readAsBytes();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _captureBoundaryPng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  File outputFile,
) async {
  final Uint8List? pngBytes = await tester.runAsync<Uint8List>(() async {
    final RenderRepaintBoundary boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return byteData!.buffer.asUint8List();
  });
  expect(pngBytes, isNotNull);
  expect(pngBytes!, isNotEmpty);
  await tester.runAsync(() => outputFile.writeAsBytes(pngBytes, flush: true));
}

Future<void> _selectPaperFromDropdowns(
  WidgetTester tester, {
  required String yearField,
  required String year,
  required String monthField,
  required String monthLabel,
  required String setField,
  required String setLabel,
}) async {
  await tester.tap(find.text(yearField).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(year).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text(monthField).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(monthLabel).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text(setField).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(setLabel).last);
  await tester.pumpAndSettle();
}

void main() {
  test('AppVersion matches pubspec.yaml version', () {
    final File pubspec = File('pubspec.yaml').existsSync()
        ? File('pubspec.yaml')
        : File(p.join('apps', 'ak_cet', 'pubspec.yaml'));
    expect(pubspec.existsSync(), isTrue);
    final String? versionLine = pubspec
        .readAsLinesSync()
        .map((String line) => line.trim())
        .where((String line) => line.startsWith('version:'))
        .firstOrNull;
    expect(versionLine, isNotNull);
    final String rawVersion = versionLine!.substring('version:'.length).trim();
    expect(
      rawVersion,
      startsWith('${AppVersion.semver}+${AppVersion.buildNumber}'),
    );
    expect(AppVersion.label, 'v1.0.5');
  });

  test('AppStrings keeps English and Chinese labels pure without mixed text', () {
    const AppStrings en = AppStrings.en();
    const AppStrings zh = AppStrings.zh();

    expect(en.monthOptionLabel('06'), '06');
    expect(en.monthOptionLabel('12'), '12');
    expect(zh.monthOptionLabel('06'), '6月');
    expect(zh.monthOptionLabel('12'), '12月');

    expect(en.setOptionLabel(1), 'Set 1');
    expect(zh.setOptionLabel(1), '第1套');

    const PaperSummary cet4Summary = PaperSummary(
      id: PaperId('2026_06_1'),
      title: '2026年6月大学英语四级真题（第1套）',
      session: '2026.06',
      setNumber: 1,
      format: PaperFormat.modern,
      sourceMode: 'pdf',
      listeningSource: NoListening(),
      sharedReadingFrom: null,
      answerSource: 'test',
      hasListeningKeys: true,
      hasReadingKeys: true,
      hasRefWriting: true,
      hasRefTranslation: true,
      path: 'cet4/2026_06/2026_06_1.txt',
      warnings: <String>[],
    );
    const PaperSummary cet6Summary = PaperSummary(
      id: PaperId('cet6_2025_12_2'),
      examLevel: ExamLevel.cet6,
      title: '2025年12月大学英语六级真题（第2套）',
      session: '2025.12',
      setNumber: 2,
      format: PaperFormat.modern,
      sourceMode: 'pdf',
      listeningSource: NoListening(),
      sharedReadingFrom: null,
      answerSource: 'test',
      hasListeningKeys: true,
      hasReadingKeys: true,
      hasRefWriting: true,
      hasRefTranslation: true,
      path: 'cet6/2025_12/cet6_2025_12_2.txt',
      warnings: <String>[],
    );
    expect(en.paperTitle(cet4Summary), 'June 2026 · Paper 1');
    expect(en.paperTitle(cet6Summary), 'December 2025 · Paper 2');
    expect(zh.paperTitle(cet4Summary), '四级 · 2026-06 · 第1套');
    expect(zh.paperTitle(cet6Summary), '六级 · 2025-12 · 第2套');

    expect(en.warningCountBadge(1), '1 warning');
    expect(en.warningCountBadge(3), '3 warnings');
    expect(zh.warningCountBadge(2), '2 条提示');

    expect(en.legacyBadge, 'Legacy');
    expect(zh.noTotal710Note, isNot(contains('Section')));
    expect(zh.aiBaseUrlLabel, 'API 地址');
    expect(zh.aiConfidence('high'), 'AI 自评置信度：高');
    expect(zh.aiConfidence('medium'), 'AI 自评置信度：中');
    expect(zh.aiConfidence('low'), 'AI 自评置信度：低');
    expect(en.aiConfidence('high'), 'AI confidence: high');
    expect(zh.aiRequestError('invalidBaseUrl', 'fallback'), contains('API 地址无效'));
    expect(zh.aiRequestError('invalidBaseUrl', 'fallback'), contains('https://'));
    expect(zh.estimatedScoreLabel, '估算');
    expect(en.estimatedScoreLabel, 'Estimated');
    expect(zh.partialKeysEstimateNote(18, 24), contains('听力已判 18/25'));
    expect(zh.partialKeysEstimateNote(18, 24), contains('阅读已判 24/30'));
    expect(en.partialKeysEstimateNote(18, 24), contains('listening graded 18/25'));
    expect(zh.aiRequestError('timeout', 'fallback'), contains('超时'));
  });

  test('AppLanguage.fromCode parses zh variants case-insensitively', () {
    expect(AppLanguage.fromCode('zh'), AppLanguage.zh);
    expect(AppLanguage.fromCode('ZH'), AppLanguage.zh);
    expect(AppLanguage.fromCode('zh-cn'), AppLanguage.zh);
    expect(AppLanguage.fromCode('zh_CN'), AppLanguage.zh);
    expect(AppLanguage.fromCode('en'), AppLanguage.en);
    expect(AppLanguage.fromCode(null), AppLanguage.en);
    expect(AppLanguage.fromCode('fr'), AppLanguage.en);
  });

  testWidgets(
    'SettingsDialog opens from Library and ExamTopBar, switches EN/ZH live, '
    'and persists preferences across controller re-initialization',
    (WidgetTester tester) async {
      final _Harness harness = await _createHarness(tester: tester);
      addTearDown(harness.controller.dispose);

      await tester.pumpWidget(AkCetApp(controller: harness.controller));
      await tester.pumpAndSettle();

      expect(find.text('Papers (1)'), findsOneWidget);
      expect(find.text('v1.0.5'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDialog), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Version v1.0.5'), findsOneWidget);

      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();

      expect(harness.controller.language, AppLanguage.zh);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('版本 v1.0.5'), findsOneWidget);
      expect(find.text('界面语言'), findsOneWidget);
      expect(find.text('试卷 (1)'), findsOneWidget);

      await tester.ensureVisible(find.text('完成'));
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDialog), findsNothing);
      expect(find.byTooltip('设置'), findsOneWidget);

      await _selectPaperFromDropdowns(
        tester,
        yearField: '年份',
        year: '2025',
        monthField: '月份',
        monthLabel: '6月',
        setField: '套卷',
        setLabel: '第1套',
      );
      expect(find.text('四级 · 2025-06 · 第1套'), findsOneWidget);
      expect(find.text('开始严格模考'), findsOneWidget);
      expect(find.text('自定义练习'), findsOneWidget);
      expect(find.text('开始练习'), findsOneWidget);

      await tester.tap(find.text('开始严格模考'));
      await tester.pumpAndSettle();
      expect(find.text('第一部分 · 写作'), findsOneWidget);
      expect(find.text('你的作文'), findsOneWidget);
      expect(find.text('交卷'), findsOneWidget);
      expect(find.byTooltip('设置'), findsOneWidget);

      await tester.tap(find.byTooltip('设置'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDialog), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(harness.controller.language, AppLanguage.en);
      expect(find.text('Part I · Writing'), findsOneWidget);

      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('完成'));
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();

      for (int i = 0; i < 4; i++) {
        harness.controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();
      }
      expect(find.byType(ResultsScreen), findsOneWidget);
      expect(find.text('成绩总览'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(Key('subjectiveCard-${SectionKind.writing.name}')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('写作'), findsWidgets);
      // No auto score: the Chinese UI waits for the pasted AI reply.
      expect(find.text('等待 AI 评分'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('客观题逐题解析'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('客观题逐题解析'), findsOneWidget);

      final AkCetController reloadedController = AkCetController(
        harness.assetSource,
        harness.storage,
        InMemoryBiliAudioFetcherPort(),
        InMemoryAudioEnginePort(),
        InMemoryExportPort(),
        enableTicker: false,
      );
      addTearDown(reloadedController.dispose);
      await reloadedController.initialize();
      expect(reloadedController.language, AppLanguage.zh);
    },
  );

  testWidgets(
    'SettingsDialog updates Dark Mode, Font Scale, Show Timer, Instant Reveal, '
    'and Default Playback Speed with real behavior impact',
    (WidgetTester tester) async {
      final _Harness harness = await _createHarness(tester: tester);
      addTearDown(harness.controller.dispose);

      await tester.pumpWidget(AkCetApp(controller: harness.controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dark Mode'));
      await tester.pumpAndSettle();
      expect(harness.controller.isDarkMode, isTrue);

      await tester.tap(find.text('A+').last);
      await tester.pumpAndSettle();
      expect(harness.controller.fontScale, closeTo(1.1, 0.001));

      await tester.tap(find.text('Show Timer in Practice'));
      await tester.pumpAndSettle();
      expect(harness.controller.prefs.showTimerInPractice, isFalse);

      await tester.tap(find.text('Instant Answer Reveal').last);
      await tester.pumpAndSettle();
      expect(harness.controller.prefs.instantRevealInPractice, isTrue);

      await tester.ensureVisible(find.text('1.5x'));
      await tester.tap(find.text('1.5x'));
      await tester.pumpAndSettle();
      expect(harness.controller.prefs.defaultPlaybackSpeed, 1.5);

      await tester.ensureVisible(find.text('Done'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await harness.controller.loadLocalAudioFile('memory://local.m4a');
      await tester.pumpAndSettle();
      expect(harness.audioEngine.currentState.speed, 1.5);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1.2x'));
      await tester.pumpAndSettle();
      expect(harness.audioEngine.currentState.speed, 1.2);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await _selectPaperFromDropdowns(
        tester,
        yearField: 'YEAR',
        year: '2025',
        monthField: 'MONTH',
        monthLabel: '06',
        setField: 'NO.',
        setLabel: 'Set 1',
      );
      await tester.ensureVisible(find.text('Start Practice'));
      await tester.tap(find.text('Start Practice'));
      await tester.pumpAndSettle();

      expect(find.text('00:00'), findsNothing);

      harness.controller.dispatch(const JumpToSection(SectionKind.listening));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A book club'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Answer Key: A'), findsOneWidget);

      final UserPreferences persisted = await harness.storage.loadPreferences();
      expect(persisted.darkMode, isTrue);
      expect(persisted.fontScale, closeTo(1.1, 0.001));
      expect(persisted.showTimerInPractice, isFalse);
      expect(persisted.instantRevealInPractice, isTrue);
      expect(persisted.defaultPlaybackSpeed, 1.2);
    },
  );

  testWidgets(
    'an open practice builder follows later timer and reveal setting changes',
    (WidgetTester tester) async {
      final _Harness harness = await _createHarness(tester: tester);
      addTearDown(harness.controller.dispose);

      await tester.pumpWidget(AkCetApp(controller: harness.controller));
      await tester.pumpAndSettle();
      await _selectPaperFromDropdowns(
        tester,
        yearField: 'YEAR',
        year: '2025',
        monthField: 'MONTH',
        monthLabel: '06',
        setField: 'NO.',
        setLabel: 'Set 1',
      );
      expect(find.text('Start Practice'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Timer in Practice').last);
      await tester.tap(find.text('Instant Answer Reveal').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Start Practice'));
      await tester.tap(find.text('Start Practice'));
      await tester.pumpAndSettle();

      final PracticeMode mode =
          harness.controller.examState!.mode as PracticeMode;
      expect(mode.countUpTimer, isFalse);
      expect(mode.instantReveal, isTrue);
    },
  );

  testWidgets(
    'Mobile 390x844 layout renders Chinese UI without RenderFlex overflow',
    (WidgetTester tester) async {
      final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
      final void Function(FlutterErrorDetails)? prevOnError =
          FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = prevOnError);

      final InMemoryAppStoragePort storage = InMemoryAppStoragePort(
        initialPreferences: const UserPreferences(language: AppLanguage.zh),
      );
      final _Harness harness = await _createHarness(
        storage: storage,
        viewport: const Size(390, 844),
        tester: tester,
      );
      addTearDown(harness.controller.dispose);

      await tester.pumpWidget(AkCetApp(controller: harness.controller));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(errors, isEmpty, reason: 'LibraryScreen zh @ 390x844');

      await tester.tap(find.byTooltip('设置'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDialog), findsOneWidget);
      expect(errors, isEmpty, reason: 'SettingsDialog zh @ 390x844');

      await tester.ensureVisible(find.text('完成'));
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();

      await _selectPaperFromDropdowns(
        tester,
        yearField: '年份',
        year: '2025',
        monthField: '月份',
        monthLabel: '6月',
        setField: '套卷',
        setLabel: '第1套',
      );
      expect(find.text('四级 · 2025-06 · 第1套'), findsOneWidget);
      expect(errors, isEmpty, reason: 'SelectedPaperPanel zh @ 390x844');

      await tester.ensureVisible(find.text('开始严格模考'));
      await tester.tap(find.text('开始严格模考'));
      await tester.pumpAndSettle();
      expect(errors, isEmpty, reason: 'Writing zh @ 390x844');

      for (final ExamCommand cmd in const <ExamCommand>[
        JumpToSection(SectionKind.listening),
        JumpToSection(SectionKind.reading),
        SwitchReadingSubType(ReadingSubType.cloze),
        SwitchReadingSubType(ReadingSubType.match),
        SwitchReadingSubType(ReadingSubType.careful),
        JumpToSection(SectionKind.translation),
        TogglePauseVeil(),
        TogglePauseVeil(),
      ]) {
        harness.controller.dispatch(cmd);
        await tester.pumpAndSettle();
        expect(errors, isEmpty, reason: '$cmd zh @ 390x844');
      }

      for (int i = 0; i < 4; i++) {
        harness.controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();
      }
      expect(find.byType(ResultsScreen), findsOneWidget);
      expect(errors, isEmpty, reason: 'ResultsScreen zh @ 390x844');
    },
  );

  testWidgets(
    'App version badge and SettingsDialog version render without overflow at 390x844 and 1440x900',
    (WidgetTester tester) async {
      final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
      final void Function(FlutterErrorDetails)? prevOnError =
          FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = prevOnError);

      try {
        for (final Size viewport in const <Size>[
          Size(390, 844),
          Size(1440, 900),
        ]) {
          final String viewportLabel =
              '${viewport.width.toStringAsFixed(0)}x${viewport.height.toStringAsFixed(0)}';
          final _Harness harness = await _createHarness(
            viewport: viewport,
            tester: tester,
          );
          addTearDown(harness.controller.dispose);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(AkCetApp(controller: harness.controller));
          await tester.pumpAndSettle();

          expect(find.text('AK CET'), findsOneWidget);
          expect(find.text('v1.0.5'), findsOneWidget);
          expect(errors, isEmpty, reason: 'LibraryScreen en @ $viewportLabel');

          await tester.tap(find.byTooltip('Settings'));
          await tester.pumpAndSettle();
          expect(find.text('Version v1.0.5'), findsOneWidget);
          expect(errors, isEmpty, reason: 'SettingsDialog en @ $viewportLabel');

          await tester.tap(find.text('中文'));
          await tester.pumpAndSettle();
          expect(find.text('版本 v1.0.5'), findsOneWidget);
          expect(errors, isEmpty, reason: 'SettingsDialog zh @ $viewportLabel');

          await tester.ensureVisible(find.text('完成'));
      await tester.tap(find.text('完成'));
          await tester.pumpAndSettle();
          expect(find.text('AK CET'), findsOneWidget);
          expect(find.text('v1.0.5'), findsOneWidget);
          expect(errors, isEmpty, reason: 'LibraryScreen zh @ $viewportLabel');
        }
      } finally {
        FlutterError.onError = prevOnError;
      }
    },
  );

  testWidgets('capture bilingual settings screenshots', (
    WidgetTester tester,
  ) async {
    final String? outDirPath = Platform.environment['AK_CET_SCREENSHOT_DIR'];
    if (outDirPath == null || outDirPath.trim().isEmpty) {
      return;
    }

    await tester.runAsync(() async {
      await Directory(outDirPath).create(recursive: true);
      final String systemRoot =
          Platform.environment['SystemRoot'] ?? r'C:\Windows';
      await _loadFontIfExists(
        'Microsoft YaHei',
        p.join(systemRoot, 'Fonts', 'msyh.ttc'),
      );
      await _loadFontIfExists(
        'Noto Sans SC',
        p.join(systemRoot, 'Fonts', 'Noto Sans SC (TrueType).otf'),
      );
      final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final String? localAppData = Platform.environment['LOCALAPPDATA'];
      final String? sdkDir = (flutterRoot != null && flutterRoot.isNotEmpty)
          ? flutterRoot
          : (localAppData != null && localAppData.isNotEmpty)
          ? p.join(localAppData, 'flutter_sdk', 'flutter')
          : null;
      if (sdkDir != null) {
        await _loadFontIfExists(
          'MaterialIcons',
          p.join(
            sdkDir,
            'bin',
            'cache',
            'artifacts',
            'material_fonts',
            'materialicons-regular.otf',
          ),
        );
      }
      await _loadFontIfExists(
        'PlusJakartaSans',
        p.join('assets', 'fonts', 'PlusJakartaSans.ttf'),
      );
    });

    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AkCetController controller = AkCetController(
      FlutterPaperAssetSource(),
      InMemoryAppStoragePort(),
      InMemoryBiliAudioFetcherPort(),
      InMemoryAudioEnginePort(),
      InMemoryExportPort(),
      enableTicker: false,
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.initialize);

    final GlobalKey boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: AkCetApp(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'library_en.png')),
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'settings_en.png')),
    );

    await tester.tap(find.text('中文'));
    await tester.pumpAndSettle();
    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'settings_zh.png')),
    );

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'library_zh.png')),
    );

    await _selectPaperFromDropdowns(
      tester,
      yearField: '年份',
      year: '2016',
      monthField: '月份',
      monthLabel: '06月',
      setField: '套卷',
      setLabel: '第1套',
    );
    await tester.ensureVisible(find.text('开始严格模考'));
    await tester.tap(find.text('开始严格模考'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'exam_zh.png')),
    );
  });
}
