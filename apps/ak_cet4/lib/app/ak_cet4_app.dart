import 'package:cet_core/cet_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/ak_cet4_theme.dart';
import '../ui/exam/exam_screen.dart';
import '../ui/keyboard/exam_shortcuts.dart';
import '../ui/library/library_screen.dart';
import '../ui/results/results_screen.dart';
import 'ak_cet4_controller.dart';

class AkCetApp extends StatelessWidget {
  const AkCetApp({
    super.key,
    required this.controller,
  });

  final AkCetController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final AppStrings strings = controller.strings;
        return AppStringsScope(
          strings: strings,
          child: MaterialApp(
            title: strings.appTitle,
            debugShowCheckedModeBanner: false,
            locale: Locale(controller.language.code),
            supportedLocales: const <Locale>[Locale('en'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AkCetTheme.light(),
            darkTheme: AkCetTheme.dark(),
            themeMode: controller.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: _buildHome(),
          ),
        );
      },
    );
  }

  Widget _buildHome() {
    if (controller.isLoading && controller.papers.isEmpty) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final ExamState? state = controller.examState;
    if (state == null || state.phase is LibraryPhase) {
      return LibraryScreen(controller: controller);
    }

    if (state.phase is GradedPhase) {
      return ResultsScreen(controller: controller);
    }

    return ExamShortcuts(
      controller: controller,
      child: ExamScreen(controller: controller),
    );
  }
}
