import 'dart:io';

import 'package:cet_core/cet_core.dart';
import 'package:test/test.dart';

const String _writingEssay =
    'Yesterday he go to university and pay attention on this problem. '
    'Protect enviroment because more and more people live in the modern society.';

const String _translationDraft =
    'Teachers are highly respected in Chinese culture because they pass on '
    'knowledge to young students today.';

const String _updateEnvVar = 'AK_CET4_UPDATE_PROMPT_GOLDEN';
const String _goldenName = 'ai_prompt_2026_06_1.md';

Directory _locatePapersDir() {
  final Directory fromPackage = Directory('../../papers');
  if (fromPackage.existsSync()) {
    return fromPackage;
  }
  final Directory fromRoot = Directory('papers');
  if (fromRoot.existsSync()) {
    return fromRoot;
  }
  throw StateError(
    'Unable to locate papers directory from ${Directory.current.path}',
  );
}

Map<PaperId, String> _loadRawById(Directory papersDir) {
  final RegExp idRe = RegExp(r'^id:[ \t]*(\S+)[ \t]*$', multiLine: true);
  final Map<PaperId, String> rawById = <PaperId, String>{};
  for (final FileSystemEntity entity in papersDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.txt')) {
      continue;
    }
    final String raw = entity.readAsStringSync();
    final RegExpMatch? match = idRe.firstMatch(raw);
    if (match == null) {
      throw StateError('Missing META id in ${entity.path}');
    }
    rawById[PaperId(match.group(1)!)] = raw;
  }
  return rawById;
}

/// The golden lives beside this test, whether the suite runs from the package
/// or from the repository root.
File _goldenFile() {
  for (final String path in <String>[
    'test/goldens/$_goldenName',
    'packages/cet_core/test/goldens/$_goldenName',
  ]) {
    final File file = File(path);
    if (file.existsSync() || file.parent.parent.existsSync()) {
      return file;
    }
  }
  throw StateError(
    'Unable to locate test/goldens from ${Directory.current.path}',
  );
}

String _clip(String line) =>
    line.length <= 300 ? line : '${line.substring(0, 300)}…';

/// The first line index where the two texts disagree, counting a shorter file
/// as a difference at its end.
int _firstDiffLine(List<String> actual, List<String> golden) {
  final int shared =
      actual.length < golden.length ? actual.length : golden.length;
  for (int i = 0; i < shared; i++) {
    if (actual[i] != golden[i]) {
      return i;
    }
  }
  return shared;
}

String _mismatchMessage(String prompt, String golden, File file) {
  final List<String> promptLines = prompt.split('\n');
  final List<String> goldenLines = golden.split('\n');
  final int index = _firstDiffLine(promptLines, goldenLines);
  final String goldenLine =
      index < goldenLines.length ? goldenLines[index] : '<golden ends here>';
  final String promptLine =
      index < promptLines.length ? promptLines[index] : '<prompt ends here>';
  return 'Prompt differs from ${file.path} at line ${index + 1}.\n'
      '  golden: ${_clip(goldenLine)}\n'
      '  prompt: ${_clip(promptLine)}\n'
      'Rerun with $_updateEnvVar=1 to regenerate the golden.';
}

void main() {
  final Directory papersDir = _locatePapersDir();
  final Map<PaperId, String> rawById = _loadRawById(papersDir);

  group('prompt golden', () {
    test('2026_06_1 strict mock prompt matches the saved golden', () {
      final ExamPaper paper = PaperCorpusParser.resolvePaper(
        id: const PaperId('2026_06_1'),
        rawById: rawById,
      );
      final Map<QuestionNum, String> listeningAnswers = <QuestionNum, String>{
        for (final QuestionNum num in paper.listeningKeys.keys) num: 'A',
      };
      final Map<QuestionNum, String> readingAnswers = <QuestionNum, String>{
        for (final QuestionNum num in paper.readingKeys.keys) num: 'A',
      };
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: true,
      );
      final String prompt = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(
          paper: paper,
          mode: const StrictMockMode(),
          writingDraft: _writingEssay,
          translationDraft: _translationDraft,
          listeningAnswers: listeningAnswers,
          readingAnswers: readingAnswers,
          sectionElapsed: const <SectionKind, Millis>{
            SectionKind.writing: Millis(125000),
            SectionKind.listening: Millis(600000),
            SectionKind.reading: Millis(1805000),
            SectionKind.translation: Millis(900000),
          },
        ),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      final File goldenFile = _goldenFile();
      if (Platform.environment[_updateEnvVar] == '1') {
        goldenFile.parent.createSync(recursive: true);
        goldenFile.writeAsStringSync(prompt);
        return;
      }

      final String golden = goldenFile.readAsStringSync();
      expect(golden, startsWith('# SYSTEM INSTRUCTION'));
      expect(
        golden,
        contains('prompt v${MarkdownReportBuilder.promptVersion}'),
        reason:
            'the golden must be a full prompt with its version in the footer',
      );
      if (prompt != golden) {
        fail(_mismatchMessage(prompt, golden, goldenFile));
      }
    });
  });
}
