import 'dart:io';

import 'package:cet4_core/cet4_core.dart';

import 'corpus.dart';

/// Builds the real prompt the app hands a student, for one calibration answer.
///
/// The system instruction, the section data and the grading contract all come
/// from [MarkdownReportBuilder], so the eval measures the shipped text rather
/// than a paraphrase of it. Only the answer, its section and the date are
/// inputs; everything else is pinned so two runs build byte-identical prompts.
final class ExamPromptSource {
  ExamPromptSource._(this.paper);

  final ExamPaper paper;

  static const PaperId paperId = PaperId('2026_06_1');

  /// A pinned report date keeps the built prompt reproducible.
  static final DateTime reportDate = DateTime(2026, 6, 15);

  static ExamPromptSource load(String papersDirectory) {
    final Directory dir = Directory(papersDirectory);
    if (!dir.existsSync()) {
      throw StateError('papers directory not found: $papersDirectory');
    }
    final RegExp idRe = RegExp(r'^id:[ \t]*(\S+)[ \t]*$', multiLine: true);
    final Map<PaperId, String> rawById = <PaperId, String>{};
    for (final FileSystemEntity entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.txt')) {
        continue;
      }
      final String raw = entity.readAsStringSync();
      final RegExpMatch? match = idRe.firstMatch(raw);
      if (match == null) {
        throw StateError('missing META id in ${entity.path}');
      }
      rawById[PaperId(match.group(1)!)] = raw;
    }
    return ExamPromptSource._(
      PaperCorpusParser.resolvePaper(id: paperId, rawById: rawById),
    );
  }

  /// The production prompt for [item]'s answer, at prompt version 2.
  String build(CalibrationItem item) {
    final ExamPaper resolved = paper;
    final GradingResult result = ExamGrader.grade(
      paper: resolved,
      listeningAnswers: const <QuestionNum, String>{},
      readingAnswers: const <QuestionNum, String>{},
      hasAudio: false,
    );
    final bool writing = item.isWriting;
    final String prompt = MarkdownReportBuilder.build(
      paper: resolved,
      state: ExamState(
        paper: resolved,
        mode: PracticeMode(
          sections: <SectionKind>{item.section},
        ),
        writingDraft: writing ? item.draft : '',
        translationDraft: writing ? '' : item.draft,
        sectionElapsed: writing
            ? const <SectionKind, Millis>{SectionKind.writing: Millis(1500000)}
            : const <SectionKind, Millis>{SectionKind.translation: Millis(1200000)},
      ),
      result: result,
      reportDate: reportDate,
    );
    return prompt;
  }
}