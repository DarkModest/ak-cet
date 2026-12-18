import 'dart:io';
import 'dart:ui' as ui;

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/ui/results/results_screen.dart';
import 'package:ak_cet4/ui/settings/settings_dialog.dart';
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
    final String? outDirPath = Platform.environment['AK_CET4_SCREENSHOT_DIR'];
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
      await _loadFontIfExists(
        'Newsreader',
        p.join('assets', 'fonts', 'Newsreader.ttf'),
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
    expect(find.text('v1.0.0'), findsOneWidget);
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
    expect(find.text('版本 v1.0.0'), findsOneWidget);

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
    controller.dispatch(const JumpToSection(SectionKind.writing));
    controller.dispatch(
      const UpdateDraftText(
        section: SectionKind.writing,
        text: 'Yesterday he go to university and pay attention on this problem.',
      ),
    );
    await tester.pumpAndSettle();

    for (int i = 0; i < 4; i++) {
      if (controller.examState?.phase is GradedPhase) {
        break;
      }
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text('Writing 6-Category Grammar Check'), findsOneWidget);

    await _captureBoundaryPng(
      tester,
      boundaryKey,
      File(p.join(outDirPath, 'results.png')),
    );
  });
}
