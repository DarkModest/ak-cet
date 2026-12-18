import 'dart:convert';
import 'dart:io';

import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

const String _writingEssay =
    'Yesterday he go to university and pay attention on this problem. '
    'Protect enviroment because more and more people live in the modern society.';

const String _translationDraft =
    'Teachers are highly respected in Chinese culture because they pass on '
    'knowledge to young students today.';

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

ExamPaper _resolve(PaperId id, Map<PaperId, String> rawById) =>
    PaperCorpusParser.resolvePaper(id: id, rawById: rawById);

Map<String, dynamic> _loadBaselineResults() {
  final File fromPackage = File('test/baseline_results.json');
  if (fromPackage.existsSync()) {
    return jsonDecode(fromPackage.readAsStringSync()) as Map<String, dynamic>;
  }
  final File fromRoot = File('packages/cet4_core/test/baseline_results.json');
  if (fromRoot.existsSync()) {
    return jsonDecode(fromRoot.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError(
    'Unable to locate baseline_results.json from ${Directory.current.path}',
  );
}

const Map<String, PaperId> _modernSamplePaperIds = <String, PaperId>{
  '2019.06四级真题（第1套）.pdf': PaperId('2019_06_1'),
  '2023年6月第1套英语四级真题.pdf': PaperId('2023_06_1'),
  '2025.06四级真题第1套.pdf': PaperId('2025_06_1'),
  'cet4_2026_06_1.pdf': PaperId('2026_06_1'),
};

void main() {
  final Directory papersDir = _locatePapersDir();
  final String indexJson =
      File('${papersDir.path}/papers_index.json').readAsStringSync();
  final List<PaperSummary> indexEntries =
      PaperCorpusParser.parseIndex(indexJson);
  final List<PaperSummary> cet4Entries = indexEntries
      .where((PaperSummary e) => e.examLevel == ExamLevel.cet4)
      .toList(growable: false);
  final Map<PaperId, String> rawById = _loadRawById(papersDir);
  final Map<String, dynamic> baseline = _loadBaselineResults();

  group('real corpus golden e2e', () {
    test('every index entry has raw text available', () {
      expect(indexEntries, isNotEmpty);
      expect(
        rawById.keys,
        containsAll(
          indexEntries.map((PaperSummary entry) => entry.id),
        ),
      );
    });

    test('entries without own reading keys inherit complete keys and grade',
        () {
      final List<PaperSummary> noOwnReadingKeys = cet4Entries
          .where((PaperSummary entry) => !entry.hasReadingKeys)
          .toList(growable: false);
      expect(noOwnReadingKeys, hasLength(6));

      final PaperKeyIndex keyIndex = PaperKeyIndex(indexEntries);
      for (final PaperSummary entry in noOwnReadingKeys) {
        expect(entry.sharedReadingFrom, isNotNull, reason: entry.id.value);
        expect(
          keyIndex.hasObjectiveKeys(entry),
          isTrue,
          reason: entry.id.value,
        );

        final ExamPaper paper = _resolve(entry.id, rawById);
        expect(paper.listeningKeys, hasLength(25), reason: entry.id.value);
        expect(paper.readingKeys, hasLength(30), reason: entry.id.value);

        final QuestionNum listeningNum = paper.listeningKeys.keys.first;
        final QuestionNum readingNum = paper.readingKeys.keys.first;
        final GradingResult result = ExamGrader.grade(
          paper: paper,
          listeningAnswers: <QuestionNum, String>{
            listeningNum: paper.listeningKeys[listeningNum]!,
          },
          readingAnswers: <QuestionNum, String>{
            readingNum: paper.readingKeys[readingNum]!,
          },
          hasAudio: true,
        );
        expect(result.hasKey, isTrue, reason: entry.id.value);
        expect(result.hasListeningKey, isTrue, reason: entry.id.value);
        expect(result.hasReadingKey, isTrue, reason: entry.id.value);
        expect(
          result.lDetails
              .firstWhere((QuestionGradeDetail d) => d.num == listeningNum)
              .isCorrect,
          isTrue,
          reason: entry.id.value,
        );
        expect(
          result.rDetails
              .firstWhere((QuestionGradeDetail d) => d.num == readingNum)
              .isCorrect,
          isTrue,
          reason: entry.id.value,
        );
      }
    });

    test('2020_07_1 uses standard listening with custom bilibili track', () {
      final PaperSummary indexed = indexEntries.firstWhere(
        (PaperSummary entry) => entry.id == const PaperId('2020_07_1'),
      );
      expect(indexed.listeningSource, isA<StandardListening>());
      final StandardListening indexedListening =
          indexed.listeningSource as StandardListening;
      expect(indexedListening.biliPage, 27);
      expect(indexedListening.biliBvid, 'BV1kdz3YkEET');

      final ExamPaper paper = _resolve(const PaperId('2020_07_1'), rawById);
      expect(paper.summary.listeningSource, isA<StandardListening>());
      final StandardListening parsedListening =
          paper.summary.listeningSource as StandardListening;
      expect(parsedListening.biliPage, 27);
      expect(parsedListening.biliBvid, 'BV1kdz3YkEET');
      expect(paper.hasListening, isTrue);
      expect(paper.listeningQuestions, hasLength(25));
    });

    test('2026_06_1 strict mock end-to-end grading is golden', () {
      final ExamPaper paper = _resolve(const PaperId('2026_06_1'), rawById);
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(paper: paper),
      );

      controller.dispatch(
        const UpdateDraftText(
          section: SectionKind.writing,
          text: _writingEssay,
        ),
      );
      controller.dispatch(const SubmitAttempt());
      expect((controller.phase as RunningPhase).section, SectionKind.listening);

      final List<QuestionNum> listeningNums = <QuestionNum>[
        for (final McqQuestion question in paper.listeningQuestions)
          question.num,
      ];
      expect(listeningNums, hasLength(25));
      for (int i = 0; i < listeningNums.length; i++) {
        final QuestionNum num = listeningNums[i];
        final String key = paper.listeningKeys[num]!;
        final String answer = i < 15 ? key : (key == 'D' ? 'A' : 'D');
        controller.dispatch(PickOption(num: num, option: answer));
      }
      controller.dispatch(const SubmitAttempt());
      expect((controller.phase as RunningPhase).section, SectionKind.reading);

      const QuestionNum clozeQ26 = QuestionNum(26);
      final String clozeLetter = paper.readingKeys[clozeQ26]!;
      final String clozeWord = paper.cloze!.wordBank
          .firstWhere((ClozeWordItem item) => item.letter == clozeLetter)
          .word;
      controller.dispatch(PickOption(num: clozeQ26, option: clozeWord));
      for (int q = 27; q <= 32; q++) {
        final QuestionNum num = QuestionNum(q);
        controller.dispatch(
          PickOption(num: num, option: paper.readingKeys[num]!),
        );
      }
      for (int q = 33; q <= 55; q++) {
        final QuestionNum num = QuestionNum(q);
        final String key = paper.readingKeys[num]!;
        controller
            .dispatch(PickOption(num: num, option: key == 'D' ? 'A' : 'D'));
      }
      controller.dispatch(const SubmitAttempt());
      expect(
        (controller.phase as RunningPhase).section,
        SectionKind.translation,
      );

      controller.dispatch(
        const UpdateDraftText(
          section: SectionKind.translation,
          text: _translationDraft,
        ),
      );
      controller.dispatch(const SubmitAttempt());

      expect(controller.phase, isA<GradedPhase>());
      final GradingResult result = (controller.phase as GradedPhase).result;
      final Map<String, dynamic> fixture =
          baseline['gradingFixture'] as Map<String, dynamic>;
      final int lCorrect = fixture['lCorrect'] as int;
      final int lTotal = fixture['lTotal'] as int;
      final int rCorrect = fixture['rCorrect'] as int;
      final int rTotal = fixture['rTotal'] as int;

      // Only the objective grade is golden now. Writing and translation are
      // graded by the AI reply the student pastes back, so this submission has
      // no subjective score to compare and no 710 total yet.
      expect(result.l710, fixture['l710']);
      expect(result.r710, fixture['r710']);
      expect(result.lCorrect, lCorrect);
      expect(result.lTotal, lTotal);
      expect(result.rCorrect, rCorrect);
      expect(result.rTotal, rTotal);

      final GradingResult noAudio = ExamGrader.grade(
        paper: paper,
        listeningAnswers: controller.state.listeningAnswers,
        readingAnswers: controller.state.readingAnswers,
        hasAudio: false,
      );
      expect(noAudio.lCorrect, lCorrect);
      expect(noAudio.rCorrect, rCorrect);
      expect(noAudio.hasAudio, isFalse);
      expect(
        result.lDetails.where((QuestionGradeDetail d) => d.isCorrect == false),
        hasLength(lTotal - lCorrect),
      );
      expect(
        result.rDetails.where((QuestionGradeDetail d) => d.isCorrect == false),
        hasLength(rTotal - rCorrect),
      );
      expect(
          controller.state.sectionSubmitted.values
              .every((bool? v) => v == true),
          isTrue);

      final String markdown = MarkdownReportBuilder.build(
        paper: paper,
        state: controller.state,
        result: result,
      );
      expect(markdown, startsWith('# SYSTEM INSTRUCTION'));
      expect(markdown, contains('2026年6月大学英语四级真题（第1套）'));
      expect(markdown, contains('```${AiGradeContract.schema}'));
      controller.dispose();
    });

    test('modern baseline samples match resolved corpus papers', () {
      final List<Map<String, dynamic>> modernSamples =
          (baseline['samples'] as List<dynamic>)
              .cast<Map<String, dynamic>>()
              .where((Map<String, dynamic> s) => s['isLegacy'] == false)
              .toList();
      expect(modernSamples, hasLength(_modernSamplePaperIds.length));

      for (final Map<String, dynamic> sample in modernSamples) {
        final String fileName = sample['fileName'] as String;
        final PaperId? paperId = _modernSamplePaperIds[fileName];
        expect(paperId, isNotNull, reason: 'Unmapped sample $fileName');

        final ExamPaper paper = _resolve(paperId!, rawById);
        expect(
          paper.listeningQuestions.length,
          greaterThanOrEqualTo(sample['listeningTotalQ'] as int),
          reason: paperId.value,
        );

        final List<Map<String, dynamic>> readingSections =
            (sample['readingSections'] as List<dynamic>)
                .cast<Map<String, dynamic>>();
        for (final Map<String, dynamic> section in readingSections) {
          final int expectedQuestions = section['questionCount'] as int;
          switch (section['type'] as String) {
            case 'cloze':
              expect(paper.cloze, isNotNull, reason: paperId.value);
              expect(
                paper.cloze!.blankNums.length,
                greaterThanOrEqualTo(expectedQuestions),
                reason: paperId.value,
              );
              expect(
                paper.cloze!.wordBank.length,
                greaterThanOrEqualTo(section['wordBankCount'] as int),
                reason: paperId.value,
              );
            case 'match':
              expect(paper.match, isNotNull, reason: paperId.value);
              expect(
                paper.match!.statements.length,
                greaterThanOrEqualTo(expectedQuestions),
                reason: paperId.value,
              );
              expect(
                paper.match!.paragraphs.length,
                greaterThanOrEqualTo(section['paragraphCount'] as int),
                reason: paperId.value,
              );
            case 'careful':
              expect(paper.careful, isNotNull, reason: paperId.value);
              final int carefulCount = paper.careful!.passages.fold<int>(
                0,
                (int sum, CarefulPassage p) => sum + p.questions.length,
              );
              expect(
                carefulCount,
                greaterThanOrEqualTo(expectedQuestions),
                reason: paperId.value,
              );
            default:
              fail('Unexpected reading section type: ${section['type']}');
          }
        }

        expect(paper.listeningKeys, hasLength(25), reason: paperId.value);
        expect(paper.readingKeys, hasLength(30), reason: paperId.value);
        expect(
          paper.summary.listeningSource,
          isA<StandardListening>(),
          reason: paperId.value,
        );
        expect(
          (paper.summary.listeningSource as StandardListening).biliPage,
          int.parse(sample['matchedBiliPage'] as String),
          reason: paperId.value,
        );
      }
    });

    test('out-of-order translation submit wraps instead of grading', () {
      final ExamPaper paper = _resolve(const PaperId('2026_06_1'), rawById);
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(paper: paper),
      );

      controller.dispatch(const JumpToSection(SectionKind.translation));
      expect(
        (controller.phase as RunningPhase).section,
        SectionKind.translation,
      );

      controller.dispatch(const SubmitAttempt());
      expect(controller.phase, isA<RunningPhase>());
      final RunningPhase wrapped = controller.phase as RunningPhase;
      expect(wrapped.section, SectionKind.writing);
      expect(wrapped.activeQuestion, isNull);
      expect(
        controller.state.sectionSubmitted[SectionKind.translation],
        isTrue,
      );
      expect(controller.state.sectionSubmitted[SectionKind.writing], isNull);
      expect(controller.phase, isNot(isA<GradedPhase>()));
      controller.dispose();
    });
  });
}
