import 'dart:io';
import 'dart:ui' as ui;

import 'package:ak_cet/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet/app/ak_cet_app.dart';
import 'package:ak_cet/app/ak_cet_controller.dart';
import 'package:ak_cet/ui/results/results_screen.dart';
import 'package:ak_cet/ui/settings/settings_dialog.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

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

String _wrongOption(String correct, Iterable<String> choices) {
  for (final String option in choices) {
    if (option != correct) {
      return option;
    }
  }
  return correct == 'A' ? 'B' : 'A';
}

Future<void> _captureBoundaryPng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  File outputFile,
) async {
  final Uint8List? pngBytes = await tester.runAsync<Uint8List>(() async {
    final RenderRepaintBoundary boundary = boundaryKey.currentContext!
        .findRenderObject()! as RenderRepaintBoundary;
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
  testWidgets('capture README screenshots', (WidgetTester tester) async {
    final String? outDirPath = Platform.environment['AK_CET_SCREENSHOT_DIR'];
    if (outDirPath == null || outDirPath.trim().isEmpty) {
      return;
    }

    await tester.runAsync(() async {
      await Directory(outDirPath).create(recursive: true);
      final String systemRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
      await _loadFontIfExists(
        'Microsoft YaHei',
        p.join(systemRoot, 'Fonts', 'msyh.ttc'),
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

    tester.view.physicalSize = const Size(1440, 900);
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

    await _selectPaperFromDropdowns(
      tester,
      yearField: 'YEAR',
      year: '2026',
      monthField: 'MONTH',
      monthLabel: '06月',
      setField: 'NO.',
      setLabel: 'Set 1 (第1套)',
    );
    expect(find.text('2026年6月大学英语四级真题（第1套）'), findsOneWidget);
    expect(find.text('v1.0.1'), findsOneWidget);
    expect(find.text('Start Strict Mock'), findsOneWidget);
    expect(find.text('Pre-fetch Audio'), findsOneWidget);
    expect(find.text('Practice Builder'), findsOneWidget);

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'library.png')),
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsDialog), findsOneWidget);

    await tester.tap(find.text('中文'));
    await tester.pumpAndSettle();
    expect(find.text('版本 v1.0.1'), findsOneWidget);

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'settings-zh.png')),
    );

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsDialog), findsNothing);

    await tester.runAsync(() => controller.setLanguage(AppLanguage.en));
    await tester.runAsync(() => controller.setDarkMode(true));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Start Strict Mock'));
    await tester.tap(find.text('Start Strict Mock'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(controller.examState, isNotNull);

    controller.dispatch(const JumpToSection(SectionKind.reading));
    controller.dispatch(const SwitchReadingSubType(ReadingSubType.cloze));
    controller.dispatch(const SelectClozeBlank(QuestionNum(26)));
    controller.dispatch(
      const PickOption(num: QuestionNum(26), option: 'N'),
    );
    controller.dispatch(const SelectClozeBlank(QuestionNum(27)));
    controller.dispatch(
      const PickOption(num: QuestionNum(27), option: 'A'),
    );
    await tester.pumpAndSettle();

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'exam-reading-dark.png')),
    );

    await tester.runAsync(() => controller.setDarkMode(false));
    final ExamPaper? paper = controller.currentPaper;
    expect(paper, isNotNull);

    controller.dispatch(const JumpToSection(SectionKind.listening));
    int idx = 0;
    for (final MapEntry<QuestionNum, String> entry
        in paper!.listeningKeys.entries) {
      final String pick = idx % 5 == 4
          ? _wrongOption(entry.value, const <String>['A', 'B', 'C', 'D'])
          : entry.value;
      controller.dispatch(PickOption(num: entry.key, option: pick));
      idx++;
    }

    controller.dispatch(const JumpToSection(SectionKind.reading));
    final List<String> clozeChoices = paper.cloze?.wordBank
            .map((ClozeWordItem item) => item.letter.toUpperCase())
            .toList() ??
        const <String>['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O'];
    final List<String> matchChoices = paper.match?.paragraphs
            .map((MatchParagraph item) => item.letter.toUpperCase())
            .toList() ??
        const <String>['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K'];
    idx = 0;
    for (final MapEntry<QuestionNum, String> entry
        in paper.readingKeys.entries) {
      final List<String> choices = entry.key.value <= 35
          ? clozeChoices
          : entry.key.value <= 45
              ? matchChoices
              : const <String>['A', 'B', 'C', 'D'];
      final String pick = idx % 6 == 5
          ? _wrongOption(entry.value, choices)
          : entry.value;
      controller.dispatch(PickOption(num: entry.key, option: pick));
      idx++;
    }

    controller.dispatch(const JumpToSection(SectionKind.writing));
    controller.dispatch(
      const UpdateDraftText(
        section: SectionKind.writing,
        text:
            'In my view, regular practice and clear planning help college '
            'students stay focused and make steady progress throughout the '
            'semester. By breaking large goals into manageable daily tasks, '
            'learners can build confidence without feeling overwhelmed.',
      ),
    );
    controller.dispatch(const JumpToSection(SectionKind.translation));
    controller.dispatch(
      const UpdateDraftText(
        section: SectionKind.translation,
        text:
            'In recent years, digital tools have made quality learning '
            'resources far more accessible to students across the country.',
      ),
    );
    await tester.pumpAndSettle();

    final List<int> sectionElapsedMinutes = <int>[28, 22, 36, 24];
    for (int i = 0; i < 4; i++) {
      if (controller.examState?.phase is GradedPhase) {
        break;
      }
      controller.dispatch(
        TickElapsed(Millis(sectionElapsedMinutes[i] * 60 * 1000)),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();
    }

    const String sampleAiReply = '''
Overall strong performance with clear structure and accurate vocabulary.

```json
{
  "schema": "cet4-ai-grade",
  "version": 1,
  "writing_15": 12,
  "writing_feedback": "Clear thesis and natural flow. Consider adding one concrete example to strengthen the argument.",
  "translation_15": 11,
  "translation_feedback": "Accurate meaning and smooth phrasing; tighten the closing clause for greater precision.",
  "confidence": "high"
}
```
''';
    final AiGradeParseResult? gradeResult =
        await tester.runAsync<AiGradeParseResult>(
      () => controller.applyAiGrade(sampleAiReply),
    );
    expect(gradeResult, isA<AiGradeAccepted>());
    await tester.pumpAndSettle();

    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text('Score Breakdown'), findsOneWidget);
    expect(find.text('AI Grading'), findsOneWidget);
    expect(find.text('AI feedback'), findsWidgets);

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'results.png')),
    );
  });
}
