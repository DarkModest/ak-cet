import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:ak_cet4/theme/ak_cet4_theme.dart';
import 'package:ak_cet4/ui/exam/option_badge.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('AkCetMotion.of respects MediaQuery.disableAnimations', (
    WidgetTester tester,
  ) async {
    Duration? enabledDuration;
    Duration? disabledDuration;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: false),
        child: Builder(
          builder: (BuildContext context) {
            enabledDuration = AkCetMotion.of(context, AkCetMotion.normal);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (BuildContext context) {
            disabledDuration = AkCetMotion.of(context, AkCetMotion.normal);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(enabledDuration, AkCetMotion.normal);
    expect(disabledDuration, Duration.zero);
  });

  testWidgets('OptionLetterBadge animates selection scale cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AkCetTheme.light(),
        home: const Scaffold(
          body: OptionLetterBadge(
            letter: 'A',
            isSelected: false,
            isEliminated: false,
            tokens: AkCetTokens.light,
          ),
        ),
      ),
    );
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);

    await tester.pumpWidget(
      MaterialApp(
        theme: AkCetTheme.light(),
        home: const Scaffold(
          body: OptionLetterBadge(
            letter: 'A',
            isSelected: true,
            isEliminated: false,
            tokens: AkCetTokens.light,
          ),
        ),
      ),
    );
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      1.06,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('app screen, pause, and results transitions settle cleanly', (
    WidgetTester tester,
  ) async {
    final FlutterPaperAssetSource assetSource = FlutterPaperAssetSource();
    final AkCetController controller = AkCetController(
      assetSource,
      InMemoryAppStoragePort(),
      InMemoryBiliAudioFetcherPort(),
      InMemoryAudioEnginePort(),
      InMemoryExportPort(),
      enableTicker: false,
    );
    addTearDown(controller.dispose);

    await tester.runAsync(controller.initialize);
    await tester.pumpWidget(AkCetApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Mistakes'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AnimatedSwitcher), findsWidgets);
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Papers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Strict Mock'));
    await tester.pump(const Duration(milliseconds: 120));
    for (int i = 0; i < 40 && controller.examState == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(controller.examState, isNotNull);
    await tester.pumpAndSettle();

    controller.examController!.dispatch(
      const JumpToSection(SectionKind.listening),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    controller.examController!.dispatch(const TogglePauseVeil());
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Resume Exam'), findsOneWidget);

    controller.examController!.dispatch(const TogglePauseVeil());
    await tester.pumpAndSettle();

    controller.examController!.dispatch(
      const PickOption(num: QuestionNum(1), option: 'A'),
    );
    controller.examController!.dispatch(const SubmitAttempt());
    controller.examController!.dispatch(const SubmitAttempt());
    controller.examController!.dispatch(const SubmitAttempt());
    controller.examController!.dispatch(const SubmitAttempt());
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pumpAndSettle();
    expect(find.text('Score Breakdown'), findsOneWidget);
  });
}
