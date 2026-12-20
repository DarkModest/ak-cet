import 'dart:convert';
import 'dart:io';

import 'package:cet_core/cet_core.dart';
import 'package:test/test.dart';

/// This golden test deliberately overrides keys and answers with synthetic
/// "A" values via `userListeningKeys`/`userReadingKeys` so it pins the scoring
/// and report paths across all clean CET-6 papers (independently of which
/// papers carry official answer keys in the corpus). The baseline file records
/// the numbers this fixture produced so a scoring change is loud.
const List<String> _cleanPaperIds = <String>[
  'cet6_2016_06_1',
  'cet6_2016_06_3',
  'cet6_2016_12_1',
  'cet6_2016_12_2',
  'cet6_2016_12_3',
  'cet6_2017_06_1',
  'cet6_2017_12_1',
  'cet6_2017_12_2',
  'cet6_2017_12_3',
  'cet6_2018_06_3',
  'cet6_2018_12_1',
  'cet6_2018_12_2',
  'cet6_2019_06_1',
  'cet6_2019_06_2',
  'cet6_2019_06_3',
  'cet6_2019_12_3',
  'cet6_2020_09_1',
  'cet6_2020_09_2',
  'cet6_2020_09_3',
  'cet6_2020_12_2',
  'cet6_2020_12_3',
  'cet6_2022_06_1',
  'cet6_2022_06_2',
  'cet6_2022_06_3',
  'cet6_2023_12_1',
  'cet6_2023_12_2',
  'cet6_2023_12_3',
  'cet6_2024_12_3',
  'cet6_2025_12_1',
  'cet6_2025_12_2',
  'cet6_2025_12_3',
  'cet6_2026_06_1',
  'cet6_2026_06_2',
  'cet6_2026_06_3',
];

const String _goldenName = 'ai_prompt_cet6_2023_12_1.md';
const String _updateEnv = 'AK_CET6_UPDATE_GOLDENS';

const String _writingDraft =
    'Nowadays, an increasing number of college students are considering '
    'whether to pursue a second degree or to focus on professional skills. In '
    'my view, the two choices are not mutually exclusive. A second degree '
    'broadens a student horizon and keeps more doors open, while practical '
    'skills make a graduate immediately useful. What matters most is that the '
    'student knows why he or she is studying. With a clear goal, either path '
    'can lead to a rewarding career, and the effort invested will pay off in '
    'the long run.';

const String _translationDraft =
    'In recent years, China has made remarkable progress in scientific and '
    'technological innovation and in higher education. More and more young '
    'people are taking an active part in social construction and development, '
    'which gives the country a strong momentum for the future.';

Directory _locatePapersDir() {
  for (final String path in <String>['../../papers', 'papers', '../papers']) {
    final Directory dir = Directory(path);
    if (dir.existsSync()) {
      return dir;
    }
  }
  throw StateError('papers directory not found from ${Directory.current.path}');
}

File _locateTestFile(String relative) {
  for (final String prefix in <String>['test/', 'packages/cet_core/test/']) {
    final File file = File('$prefix$relative');
    if (file.existsSync() || file.parent.existsSync()) {
      return file;
    }
  }
  throw StateError('cannot locate test/$relative');
}

Map<PaperId, String> _loadRawById(Directory papersDir) {
  final RegExp idRe = RegExp(r'^id:[ \t]*(\S+)[ \t]*$', multiLine: true);
  final Map<PaperId, String> rawById = <PaperId, String>{};
  for (final FileSystemEntity entity
      in papersDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.txt')) {
      continue;
    }
    final String raw = entity.readAsStringSync();
    final RegExpMatch? match = idRe.firstMatch(raw);
    if (match == null) {
      continue;
    }
    rawById[PaperId(match.group(1)!)] = raw;
  }
  return rawById;
}

Map<QuestionNum, String> _keyAnswers(int first, int last, String letter) =>
    <QuestionNum, String>{
      for (int n = first; n <= last; n++) QuestionNum(n): letter,
    };

GradingResult _grade(ExamPaper paper, {required String letter}) =>
    ExamGrader.grade(
    paper: paper,
    listeningAnswers: _keyAnswers(1, 25, letter),
    readingAnswers: _keyAnswers(26, 55, letter),
    hasAudio: true,
    userListeningKeys: _keyAnswers(1, 25, 'A'),
    userReadingKeys: _keyAnswers(26, 55, 'A'),
  );

Map<String, Object?> _scoreSet(ExamPaper paper, {required String letter}) {
  final GradingResult result = _grade(paper, letter: letter);
  return <String, Object?>{
    'lCorrect': result.lCorrect,
    'rCorrect': result.rCorrect,
    'l710': result.l710,
    'r710': result.r710,
  };
}

int _fullMockTotal(ExamPaper paper) {
  final Map<QuestionNum, String> l = _keyAnswers(1, 25, 'A');
  final Map<QuestionNum, String> r = _keyAnswers(26, 55, 'A');
  final GradingResult result = ExamGrader.grade(
    paper: paper,
    listeningAnswers: l,
    readingAnswers: r,
    hasAudio: true,
    userListeningKeys: _keyAnswers(1, 25, 'A'),
    userReadingKeys: _keyAnswers(26, 55, 'A'),
  );
  final SectionScorecard scorecard = SectionScorecard.of(
    paper: paper,
    state: ExamState(
      paper: paper,
      mode: const StrictMockMode(),
      writingDraft: _writingDraft,
      translationDraft: _translationDraft,
      listeningAnswers: l,
      readingAnswers: r,
    ),
    result: result,
    scope: const ReportScope(
      isStrictMock: true,
      sections: ReportScope.allSections,
      readingSubTypes: ReportScope.allReadingSubTypes,
    ),
    aiGrade: const AiGrade(
      writing: SubjectiveGrade(score15: 10, feedback: '结构完整，论据清楚。'),
      translation: SubjectiveGrade(score15: 8, feedback: '有两处漏译。'),
    ),
  );
  return scorecard.total710!;
}

Map<String, Object?> _paperBaseline(ExamPaper paper) {
  final GradingResult totals = _grade(paper, letter: 'A');
  return <String, Object?>{
  'id': paper.summary.id.value,
  'listeningQuestions': totals.lTotal,
  'readingQuestions': totals.rTotal,
  'allCorrect': _scoreSet(paper, letter: 'A'),
  'allWrong': _scoreSet(paper, letter: 'B'),
  'fullMockWithAi': <String, Object?>{
    'writing15': 10,
    'translation15': 8,
    'total710': _fullMockTotal(paper),
  },
  };
}

String _buildPrompt(ExamPaper paper) {
  final Map<QuestionNum, String> l = _keyAnswers(1, 25, 'A');
  final Map<QuestionNum, String> r = _keyAnswers(26, 55, 'A');
  final GradingResult result = ExamGrader.grade(
    paper: paper,
    listeningAnswers: l,
    readingAnswers: r,
    hasAudio: true,
    userListeningKeys: _keyAnswers(1, 25, 'A'),
    userReadingKeys: _keyAnswers(26, 55, 'A'),
  );
  return MarkdownReportBuilder.build(
    paper: paper,
    state: ExamState(
      paper: paper,
      mode: const StrictMockMode(),
      writingDraft: _writingDraft,
      translationDraft: _translationDraft,
      listeningAnswers: l,
      readingAnswers: r,
      sectionElapsed: const <SectionKind, Millis>{
        SectionKind.writing: Millis(1400000),
        SectionKind.listening: Millis(1750000),
        SectionKind.reading: Millis(2100000),
        SectionKind.translation: Millis(1100000),
      },
    ),
    result: result,
    reportDate: DateTime(2026, 12, 18),
  );
}

void main() {
  final Directory papersDir = _locatePapersDir();
  final String indexJson =
      File('${papersDir.path}/papers_index.json').readAsStringSync();
  final Map<PaperId, String> rawById = _loadRawById(papersDir);
  final bool update = Platform.environment[_updateEnv] == '1';

  final List<ExamPaper> papers = <ExamPaper>[
    for (final String id in _cleanPaperIds)
      PaperCorpusParser.resolvePaper(
        id: PaperId(id),
        rawById: rawById,
      ),
  ];

  test('the index carries 68 CET-6 entries with prefixed ids and paths', () {
    final List<PaperSummary> entries = PaperCorpusParser.parseIndex(indexJson);
    final List<PaperSummary> cet6 = entries
        .where((PaperSummary e) => e.examLevel == ExamLevel.cet6)
        .toList(growable: false);
    expect(cet6, hasLength(68));
    for (final PaperSummary entry in cet6) {
      expect(entry.id.value, startsWith('cet6_'));
      expect(entry.path, startsWith('cet6/'));
      expect(entry.listeningSource, isA<StandardListening>());
    }
  });

  test('CET-6 papers carry the CET-6 structure', () {
    for (final ExamPaper paper in papers) {
      expect(paper.summary.examLevel, ExamLevel.cet6, reason: paper.summary.id.value);
      expect(paper.profile.listeningLimit.value, 1800000);
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        listeningAnswers: _keyAnswers(1, 25, 'A'),
        readingAnswers: _keyAnswers(26, 55, 'A'),
        hasAudio: true,
        userListeningKeys: _keyAnswers(1, 25, 'A'),
        userReadingKeys: _keyAnswers(26, 55, 'A'),
      );
      expect(result.lTotal, 25, reason: paper.summary.id.value);
      expect(result.rTotal, 30, reason: paper.summary.id.value);
    }
  });

  test('synthetic-key scoring matches baseline_results_cet6.json', () {
    final File baselineFile = _locateTestFile('baseline_results_cet6.json');
    final Map<String, Object?> actual = <String, Object?>{
      'note': 'Synthetic answer fixture for CET-6: the key is "A" for every '
          'question. These are NOT official answer keys.',
      'papers': <Object?>[for (final ExamPaper paper in papers) _paperBaseline(paper)],
    };
    if (update) {
      baselineFile.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
      );
      return;
    }
    final Map<String, Object?> expected =
        jsonDecode(baselineFile.readAsStringSync()) as Map<String, Object?>;
    final List<Object?> expectedPapers = expected['papers']! as List<Object?>;
    expect(expectedPapers, hasLength((actual['papers']! as List<Object?>).length));
    final Map<String, Map<String, Object?>> byId = <String, Map<String, Object?>>{
      for (final Object? entry in expectedPapers)
        (entry! as Map<String, Object?>)['id']! as String:
            entry as Map<String, Object?>,
    };
    for (final ExamPaper paper in papers) {
      expect(
        _paperBaseline(paper),
        byId[paper.summary.id.value],
        reason: 'CET-6 scoring drifted for ${paper.summary.id.value}',
      );
    }
  });

  test('the 425 reference line reads differently per level', () {
    expect(ExamProfile.cet4.passLineNote, '425 及格线');
    expect(ExamProfile.cet4.passLineLabel, '及格线 425');
    expect(ExamProfile.cet6.passLineNote, '425+（参考通过线）');
    expect(ExamProfile.cet6.passLineLabel, '425+（参考通过线）');
  });

  test('CET-6 report prompt matches the saved golden', () {
    final ExamPaper paper = PaperCorpusParser.resolvePaper(
      id: const PaperId('cet6_2023_12_1'),
      rawById: rawById,
    );
    final String prompt = _buildPrompt(paper);
    final File goldenFile = _locateTestFile('goldens/$_goldenName');
    if (update) {
      goldenFile.parent.createSync(recursive: true);
      goldenFile.writeAsStringSync(prompt);
      return;
    }
    final String golden = goldenFile.readAsStringSync();
    expect(golden, startsWith('# SYSTEM INSTRUCTION'));
    expect(golden, contains('prompt v${MarkdownReportBuilder.promptVersion}'));
    expect(golden, contains('150–200 词'));
    expect(golden, contains('180–200 个汉字'));
    expect(golden, isNot(contains('CET-4')));
    expect(prompt, golden, reason: 'CET-6 prompt differs from $goldenFile');
  });
}
