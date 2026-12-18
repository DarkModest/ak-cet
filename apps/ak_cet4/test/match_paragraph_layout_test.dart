import 'dart:async';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/l10n/app_strings.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _desktopSize = Size(1440, 900);
const Size _mobileSize = Size(390, 844);

Future<AkCetController> _openMatchSection(
  WidgetTester tester,
  Size viewportSize,
) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;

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
    (PaperSummary p) => p.id == const PaperId('2024_12_1'),
  );
  unawaited(
    controller.startExam(
      summary,
      const PracticeMode(
        sections: <SectionKind>{SectionKind.reading},
        readingSubTypes: <ReadingSubType>{ReadingSubType.match},
      ),
    ),
  );
  for (int i = 0;
      i < 40 && (controller.examState == null || controller.isLoading);
      i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets(
    'Match paragraph cards omit action buttons and render letter badge inline '
    'with prose at desktop and mobile viewports',
    timeout: const Timeout(Duration(seconds: 30)),
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final AkCetController controller = await _openMatchSection(tester, size);
        final MatchSection match = controller.currentPaper!.match!;
        final String paraAText = match.paragraphs.first.text;

        final BuildContext context = tester.element(find.byType(AkCetApp));
        final AppStrings strings = AppStrings.of(context);

        expect(find.byTooltip(strings.highlightParagraphTooltip), findsNothing);
        expect(find.byTooltip(strings.removeHighlightTooltip), findsNothing);
        expect(find.byTooltip(strings.paragraphOutlineNoteTooltip), findsNothing);
        expect(find.byIcon(Icons.highlight_outlined), findsNothing);
        expect(find.byIcon(Icons.sticky_note_2_outlined), findsNothing);

        final Finder paraRichTextFinder = find.byWidgetPredicate(
          (Widget widget) =>
              widget is Text &&
              widget.textSpan != null &&
              widget.textSpan!.toPlainText().contains(paraAText),
        );
        expect(paraRichTextFinder, findsOneWidget);

        final Finder badgeAFinder = find.byTooltip(
          strings.assignParagraphTooltip('A'),
        );
        expect(badgeAFinder, findsOneWidget);
        expect(
          find.descendant(of: paraRichTextFinder, matching: badgeAFinder),
          findsOneWidget,
        );

        final Rect textRectBefore = tester.getRect(paraRichTextFinder);
        final Rect badgeRect = tester.getRect(badgeAFinder);
        expect(badgeRect.left, greaterThanOrEqualTo(textRectBefore.left - 1));
        expect(badgeRect.top, greaterThanOrEqualTo(textRectBefore.top - 1));
        expect(badgeRect.bottom, lessThanOrEqualTo(textRectBefore.bottom + 1));
        expect(badgeRect.top, lessThan(textRectBefore.top + 36));
        expect(badgeRect.bottom, greaterThan(textRectBefore.top));

        await tester.tap(badgeAFinder);
        await tester.pumpAndSettle();

        final Finder q36BadgeFinder = find.text('[Q36]');
        expect(q36BadgeFinder, findsOneWidget);
        expect(
          find.descendant(of: paraRichTextFinder, matching: q36BadgeFinder),
          findsOneWidget,
        );

        final Rect textRectAfter = tester.getRect(paraRichTextFinder);
        final Rect q36Rect = tester.getRect(q36BadgeFinder);
        expect(q36Rect.top, greaterThanOrEqualTo(textRectAfter.top - 1));
        expect(q36Rect.bottom, lessThanOrEqualTo(textRectAfter.bottom + 1));
        expect(q36Rect.left, greaterThanOrEqualTo(badgeRect.right - 1));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
