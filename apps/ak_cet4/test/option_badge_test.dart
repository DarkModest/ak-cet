import 'dart:async';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/ui/exam/option_badge.dart';
import 'package:ak_cet4/ui/results/results_screen.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _desktopSize = Size(1440, 900);
const Size _mobileSize = Size(390, 844);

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

final FlutterPaperAssetSource _sharedAssetSource = FlutterPaperAssetSource();

Future<void> _withOpenedReadingSubTypes(
  WidgetTester tester,
  Size viewportSize,
  Set<ReadingSubType> subTypes,
  Future<void> Function(AkCetController controller) body,
) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;

  final AkCetController controller = AkCetController(
    _sharedAssetSource,
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
    enableTicker: false,
  );

  try {
    await tester.runAsync(() async {
      await _sharedAssetSource.resolveFullPaper(const PaperId('2024_12_1'));
      await controller.initialize();
    });
    await tester.pumpWidget(
      AkCetApp(
        key: ValueKey<AkCetController>(controller),
        controller: controller,
      ),
    );
    await tester.pumpAndSettle();

    final PaperSummary summary = controller.papers.firstWhere(
      (PaperSummary p) => p.id == const PaperId('2024_12_1'),
    );
    unawaited(
      controller.startExam(
        summary,
        PracticeMode(
          sections: const <SectionKind>{SectionKind.reading},
          readingSubTypes: subTypes,
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      controller.examState,
      isNotNull,
      reason:
          'subTypes=$subTypes size=$viewportSize err=${controller.errorMessage} loading=${controller.isLoading}',
    );
    expect(controller.isLoading, isFalse);

    await body(controller);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    controller.dispose();
  }
}

Finder _letterPrefixTextFinder(int letterCount) {
  final String maxLetter = String.fromCharCode(65 + letterCount - 1);
  final RegExp pattern = RegExp('^[A-$maxLetter]\\)');
  return find.byWidgetPredicate((Widget widget) {
    if (widget is! Text) {
      return false;
    }
    final String content = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    return pattern.hasMatch(content.trimLeft());
  });
}

void main() {
  testWidgets(
    'Careful Reading uses OptionLetterBadge and McqOptionRow with zero A)..D) prefixes',
    timeout: const Timeout(Duration(seconds: 30)),
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final List<FlutterErrorDetails> errors = _captureFlutterErrors();
        await _withOpenedReadingSubTypes(
          tester,
          size,
          const <ReadingSubType>{ReadingSubType.careful},
          (AkCetController _) async {
            expect(find.byType(McqOptionRow), findsWidgets);
            expect(find.byType(OptionLetterBadge), findsWidgets);
            for (final String letter in <String>['A', 'B', 'C', 'D']) {
              expect(
                find.descendant(
                  of: find.byType(OptionLetterBadge),
                  matching: find.text(letter),
                ),
                findsWidgets,
              );
              expect(find.text('$letter)'), findsNothing);
            }
            expect(_letterPrefixTextFinder(4), findsNothing);
            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
          },
        );
      }
    },
  );

  testWidgets(
    'Cloze word bank renders A..O OptionLetterBadge tiles with zero A)..O) prefixes',
    timeout: const Timeout(Duration(seconds: 30)),
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final List<String> letters = List<String>.generate(
        15,
        (int i) => String.fromCharCode(65 + i),
      );

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final List<FlutterErrorDetails> errors = _captureFlutterErrors();
        await _withOpenedReadingSubTypes(
          tester,
          size,
          const <ReadingSubType>{ReadingSubType.cloze},
          (AkCetController _) async {
            expect(find.byType(OptionLetterBadge), findsNWidgets(15));
            for (final String letter in letters) {
              expect(
                find.descendant(
                  of: find.byType(OptionLetterBadge),
                  matching: find.text(letter),
                ),
                findsOneWidget,
              );
              expect(find.text('$letter)'), findsNothing);
            }
            expect(_letterPrefixTextFinder(15), findsNothing);
            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
          },
        );
      }
    },
  );

  testWidgets(
    'ResultsScreen expanded MCQ preview renders OptionLetterBadge and zero A)..D) prefixes',
    timeout: const Timeout(Duration(seconds: 30)),
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final Size size in <Size>[_desktopSize, _mobileSize]) {
        final List<FlutterErrorDetails> errors = _captureFlutterErrors();
        await _withOpenedReadingSubTypes(
          tester,
          size,
          const <ReadingSubType>{
            ReadingSubType.cloze,
            ReadingSubType.careful,
          },
          (AkCetController controller) async {
            controller.dispatch(
              const PickOption(num: QuestionNum(26), option: 'A'),
            );
            controller.dispatch(
              const PickOption(num: QuestionNum(46), option: 'B'),
            );
            controller.dispatch(const SubmitAttempt());
            await tester.pumpAndSettle();

            expect(find.byType(ResultsScreen), findsOneWidget);

            final Finder resultsScrollable = find
                .descendant(
                  of: find.byType(ResultsScreen),
                  matching: find.byType(Scrollable),
                )
                .first;

            await tester.scrollUntilVisible(
              find.text('Q26'),
              250,
              scrollable: resultsScrollable,
            );
            await tester.ensureVisible(find.text('Q26'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Q26'));
            await tester.pumpAndSettle();

            await tester.scrollUntilVisible(
              find.text('Q46'),
              250,
              scrollable: resultsScrollable,
            );
            await tester.ensureVisible(find.text('Q46'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Q46'));
            await tester.pumpAndSettle();

            expect(find.byType(OptionLetterBadge), findsNWidgets(4));
            for (final String letter in <String>['A', 'B', 'C', 'D']) {
              expect(
                find.descendant(
                  of: find.byType(OptionLetterBadge),
                  matching: find.text(letter),
                ),
                findsOneWidget,
              );
              expect(find.text('$letter)'), findsNothing);
            }
            expect(_letterPrefixTextFinder(15), findsNothing);
            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
          },
        );
      }
    },
  );
}
