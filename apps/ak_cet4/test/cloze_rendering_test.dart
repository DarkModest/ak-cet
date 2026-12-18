import 'dart:async';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    '2017_06_3 cloze article renders no duplicate underlines',
    timeout: const Timeout(Duration(seconds: 30)),
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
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
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
      });

      await tester.runAsync(controller.initialize);
      await tester.pumpWidget(AkCetApp(controller: controller));
      await tester.pumpAndSettle();

      final PaperSummary summary = controller.papers.firstWhere(
        (PaperSummary p) => p.id == const PaperId('2017_06_3'),
      );
      unawaited(controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      ));
      for (int i = 0; i < 40 && (controller.examState == null || controller.isLoading); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      final String articleText = tester
          .widgetList<Text>(find.byType(Text))
          .where((Text t) => t.textSpan != null)
          .map((Text t) => t.textSpan!.toPlainText())
          .firstWhere((String s) => s.contains("America's Internet"));
      expect(articleText, isNot(contains('_')));
    },
  );
}
