import 'dart:convert';
import 'dart:io';

import 'package:cet_core/src/grading/grading.dart';
import 'package:cet_core/src/model/models.dart';
import 'package:test/test.dart';

Map<String, dynamic> _loadBaselineResults() {
  final File fromPackage = File('test/baseline_results.json');
  if (fromPackage.existsSync()) {
    return jsonDecode(fromPackage.readAsStringSync()) as Map<String, dynamic>;
  }
  final File fromRoot = File('packages/cet_core/test/baseline_results.json');
  if (fromRoot.existsSync()) {
    return jsonDecode(fromRoot.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError(
    'Unable to locate baseline_results.json from ${Directory.current.path}',
  );
}

ExamPaper _buildFixturePaper({KeysState keysState = KeysState.unknown}) {
  final List<McqQuestion> listeningQuestions = <McqQuestion>[
    for (int i = 1; i <= 25; i++)
      McqQuestion(
        num: QuestionNum(i),
        stem: 'Listening question $i?',
        options: const <String>['Opt A', 'Opt B', 'Opt C', 'Opt D'],
      ),
  ];

  final Map<QuestionNum, String> listeningKeys = <QuestionNum, String>{
    for (int i = 1; i <= 25; i++) QuestionNum(i): 'A',
  };

  final Map<QuestionNum, String> readingKeys = <QuestionNum, String>{
    for (int i = 26; i <= 55; i++) QuestionNum(i): i == 26 ? 'B' : 'A',
  };

  return ExamPaper(
    summary: PaperSummary(
      id: const PaperId('cet4_2026_06_1'),
      title: '2026年6月四级真题第1套',
      session: '2026.06',
      setNumber: 1,
      format: PaperFormat.modern,
      sourceMode: 'parsed',
      listeningSource: StandardListening(2),
      answerSource: 'synthetic',
      hasListeningKeys: true,
      hasReadingKeys: true,
      hasRefWriting: false,
      hasRefTranslation: false,
      path: 'papers/cet4_2026_06_1.txt',
      keysState: keysState,
    ),
    writingPrompt:
        'Suppose the university newspaper is inviting submissions from the students for its coming edition on future applications of artificial intelligence.',
    listeningSections: <ListeningSection>[
      ListeningSection(
        name: 'Section A',
        questions: listeningQuestions.sublist(0, 7),
        rawText: 'News Report 1-7 raw text',
      ),
      ListeningSection(
        name: 'Section B',
        questions: listeningQuestions.sublist(7, 15),
        rawText: 'Long Conversation 8-15 raw text',
      ),
      ListeningSection(
        name: 'Section C',
        questions: listeningQuestions.sublist(15, 25),
        rawText: 'Passages 16-25 raw text',
      ),
    ],
    cloze: const ClozeSection(
      passage:
          'First sentence here. Students should 26 their goals with effort and 27 every challenge.',
      blankNums: <QuestionNum>[
        QuestionNum(26),
        QuestionNum(27),
        QuestionNum(28),
        QuestionNum(29),
        QuestionNum(30),
        QuestionNum(31),
        QuestionNum(32),
        QuestionNum(33),
        QuestionNum(34),
        QuestionNum(35),
      ],
      wordBank: <ClozeWordItem>[
        ClozeWordItem(letter: 'A', word: 'abandon'),
        ClozeWordItem(letter: 'B', word: 'achieve'),
        ClozeWordItem(letter: 'C', word: 'embrace'),
      ],
      minNum: 26,
      maxNum: 35,
    ),
    match: MatchSection(
      paragraphs: const <MatchParagraph>[
        MatchParagraph(letter: 'A', text: 'Paragraph A text.'),
        MatchParagraph(letter: 'B', text: 'Paragraph B text.'),
      ],
      statements: <MatchStatement>[
        for (int i = 36; i <= 45; i++)
          MatchStatement(num: QuestionNum(i), stem: 'Statement $i text.'),
      ],
      minNum: 36,
      maxNum: 45,
    ),
    careful: CarefulSection(
      passages: <CarefulPassage>[
        CarefulPassage(
          index: 0,
          title: 'Passage One',
          prose: 'Careful reading passage one prose.',
          questions: <McqQuestion>[
            for (int i = 46; i <= 50; i++)
              McqQuestion(
                num: QuestionNum(i),
                stem: 'Careful question $i?',
                options: const <String>['One', 'Two', 'Three', 'Four'],
              ),
          ],
        ),
        CarefulPassage(
          index: 1,
          title: 'Passage Two',
          prose: 'Careful reading passage two prose.',
          questions: <McqQuestion>[
            for (int i = 51; i <= 55; i++)
              McqQuestion(
                num: QuestionNum(i),
                stem: 'Careful question $i?',
                options: const <String>['One', 'Two', 'Three', 'Four'],
              ),
          ],
        ),
      ],
      minNum: 46,
      maxNum: 55,
    ),
    translationZh:
        '中国有句老话：“一日为师，终身为父”。在中国人的观念里，老师不仅传授知识，更教给学生做人的道理。在古代，学生初次见老师时要举行隆重的仪式，足见老师地位之高。如今社会重视尊师重教，教师在培养人才方面发挥着重要作用，深受全社会尊重。',
    listeningKeys: listeningKeys,
    readingKeys: readingKeys,
    references: const PaperReferences(),
  );
}

const String _fixtureWritingDraft =
    'Yesterday he go to university and pay attention on this problem. '
    'Protect enviroment because more and more people live in the modern society.';
const String _fixtureTranslationDraft =
    'Teachers are highly respected in Chinese culture because they pass on knowledge '
    'to young students today.';

const Map<QuestionNum, String> _fixtureListeningAnswers = <QuestionNum, String>{
  QuestionNum(1): 'A',
};
const Map<QuestionNum, String> _fixtureReadingAnswers = <QuestionNum, String>{};

GradingResult _gradeFixturePaper(
  ExamPaper paper, {
  Map<QuestionNum, String> readingAnswers = _fixtureReadingAnswers,
  bool hasAudio = true,
}) =>
    ExamGrader.grade(
      paper: paper,
      listeningAnswers: _fixtureListeningAnswers,
      readingAnswers: readingAnswers,
      hasAudio: hasAudio,
    );

/// Every objective answer right, so the section maxima can be checked.
GradingResult _gradePerfectObjective(ExamPaper paper) => ExamGrader.grade(
      paper: paper,
      listeningAnswers: <QuestionNum, String>{
        for (final MapEntry<QuestionNum, String> entry
            in paper.listeningKeys.entries)
          entry.key: entry.value,
      },
      readingAnswers: <QuestionNum, String>{
        for (final MapEntry<QuestionNum, String> entry
            in paper.readingKeys.entries)
          entry.key: entry.value,
      },
      hasAudio: true,
    );

String _fixturePrompt(
  ExamPaper paper,
  SessionMode mode, {
  Map<QuestionNum, String> readingAnswers = _fixtureReadingAnswers,
}) =>
    MarkdownReportBuilder.build(
      paper: paper,
      state: ExamState(
        paper: paper,
        mode: mode,
        writingDraft: _fixtureWritingDraft,
        translationDraft: _fixtureTranslationDraft,
        listeningAnswers: _fixtureListeningAnswers,
        readingAnswers: readingAnswers,
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(125000),
          SectionKind.listening: Millis(600000),
          SectionKind.reading: Millis(1805000),
          SectionKind.translation: Millis(900000),
        },
      ),
      result: _gradeFixturePaper(paper, readingAnswers: readingAnswers),
      reportDate: DateTime(2026, 11, 28),
    );

SectionScorecard _fixtureScorecard(
  ExamPaper paper, {
  required GradingResult result,
  SessionMode mode = const StrictMockMode(),
  AiGrade? aiGrade,
}) =>
    SectionScorecard.of(
      paper: paper,
      state: ExamState(paper: paper, mode: mode),
      result: result,
      scope: ReportScope.of(mode),
      aiGrade: aiGrade,
    );

AiGrade _aiGrade({int? writing15, int? translation15}) => AiGrade(
      writing: writing15 == null
          ? null
          : SubjectiveGrade(score15: writing15, feedback: '写作扣分说明。'),
      translation: translation15 == null
          ? null
          : SubjectiveGrade(
              score15: translation15,
              feedback: '翻译扣分说明。',
            ),
    );

/// One `- <label>: correct / graded (percent)` reading stat line, derived from
/// the graded details so the fixture can change without score literals here.
String _readingStatLine(
  ExamPaper paper,
  GradingResult result,
  ReadingSubType subType,
  String label,
) {
  final List<QuestionGradeDetail> details = result.rDetails
      .where((QuestionGradeDetail d) =>
          d.isCorrect != null && paper.readingQuestionSubType(d.num) == subType)
      .toList();
  final int correct =
      details.where((QuestionGradeDetail d) => d.isCorrect!).length;
  final int percent = (correct / details.length * 100).round();
  return '- $label: $correct / ${details.length} ($percent%)';
}

void main() {
  final Map<String, dynamic> baseline = _loadBaselineResults();
  final Map<String, dynamic> fixture =
      baseline['gradingFixture'] as Map<String, dynamic>;

  group('TextStats', () {
    test('counts words without scoring anything', () {
      expect(TextStats.countWords(''), 0);
      expect(TextStats.countWords('   \n\t  '), 0);
      expect(TextStats.countWords('hello   world\nfrom  dart'), 4);
    });
  });

  group('ExamGrader', () {
    test(
        'matches baseline_results.json objective scores with and without audio',
        () {
      final ExamPaper paper = _buildFixturePaper();
      final Map<QuestionNum, String> listeningAnswers = <QuestionNum, String>{
        for (int i = 1; i <= 15; i++) QuestionNum(i): 'a',
        for (int i = 16; i <= 25; i++) QuestionNum(i): 'C',
      };
      final Map<QuestionNum, String> readingAnswers = <QuestionNum, String>{
        const QuestionNum(26): 'achieve',
        for (int i = 27; i <= 32; i++) QuestionNum(i): 'A',
        for (int i = 33; i <= 55; i++) QuestionNum(i): 'D',
      };

      final GradingResult withAudio = ExamGrader.grade(
        paper: paper,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: fixture['hasAudio'] as bool,
      );

      expect(withAudio.l710, fixture['l710']);
      expect(withAudio.r710, fixture['r710']);
      expect(withAudio.lCorrect, fixture['lCorrect']);
      expect(withAudio.lTotal, fixture['lTotal']);
      expect(withAudio.rCorrect, fixture['rCorrect']);
      expect(withAudio.rTotal, fixture['rTotal']);
      expect(withAudio.hasKey, isTrue);

      final GradingResult noAudio = ExamGrader.grade(
        paper: paper,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: false,
      );

      // The objective grade itself does not move with the audio setting; only
      // its use in the composite total does.
      expect(noAudio.l710, withAudio.l710);
      expect(noAudio.r710, withAudio.r710);
      expect(noAudio.hasAudio, isFalse);
    });

    test('normalizes cloze words and letters and applies user key overrides',
        () {
      final ExamPaper paper = _buildFixturePaper();

      final GradingResult result = ExamGrader.grade(
        paper: paper,
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): 'D',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
          QuestionNum(27): 'c',
        },
        hasAudio: true,
        userListeningKeys: const <QuestionNum, String>{
          QuestionNum(1): 'D',
        },
        userReadingKeys: const <QuestionNum, String>{
          QuestionNum(27): 'C',
        },
      );

      final QuestionGradeDetail l1 = result.lDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(1));
      expect(l1.isCorrect, isTrue);
      expect(l1.correctAnswer, 'D');

      final QuestionGradeDetail q26 = result.rDetails.firstWhere(
          (QuestionGradeDetail d) => d.num == const QuestionNum(26));
      expect(q26.userAnswer, 'B');
      expect(q26.isCorrect, isTrue);

      final QuestionGradeDetail q27 = result.rDetails.firstWhere(
          (QuestionGradeDetail d) => d.num == const QuestionNum(27));
      expect(q27.userAnswer, 'C');
      expect(q27.isCorrect, isTrue);
    });

    test('handles papers with no keys by recording answers without grading',
        () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );

      final GradingResult result = ExamGrader.grade(
        paper: keylessPaper,
        listeningAnswers: const <QuestionNum, String>{QuestionNum(1): 'B'},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
        },
        hasAudio: true,
      );

      expect(result.hasKey, isFalse);
      expect(result.hasListeningKey, isFalse);
      expect(result.hasReadingKey, isFalse);
      expect(result.lDetails.single.isCorrect, isNull);
      expect(result.rDetails.single.isCorrect, isNull);
      expect(result.rDetails.single.userAnswer, 'B');
    });

    test(
        'trims and uppercases listening and reading answers in keyed and keyless modes',
        () {
      final ExamPaper base = _buildFixturePaper();
      final GradingResult keyed = ExamGrader.grade(
        paper: base,
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): ' a ',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): '  achieve  ',
          QuestionNum(27): ' a ',
        },
        hasAudio: true,
      );
      expect(keyed.lDetails.first.userAnswer, 'A');
      expect(keyed.lDetails.first.isCorrect, isTrue);
      expect(
        keyed.rDetails
            .firstWhere(
                (QuestionGradeDetail d) => d.num == const QuestionNum(26))
            .isCorrect,
        isTrue,
      );
      expect(
        keyed.rDetails
            .firstWhere(
                (QuestionGradeDetail d) => d.num == const QuestionNum(27))
            .isCorrect,
        isTrue,
      );

      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );
      final GradingResult keyless = ExamGrader.grade(
        paper: keylessPaper,
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): '  c ',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): '  achieve ',
          QuestionNum(36): ' b ',
        },
        hasAudio: true,
      );
      expect(keyless.lDetails.single.userAnswer, 'C');
      expect(keyless.rDetails[0].userAnswer, 'B');
      expect(keyless.rDetails[1].userAnswer, 'B');
    });
  });

  group('SectionScorecard', () {
    test('an attempt without an AI grade awaits one and carries no total', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
      );

      final SectionScore writing = scorecard.forSection(SectionKind.writing)!;
      final SectionScore translation =
          scorecard.forSection(SectionKind.translation)!;

      expect(writing.state, SectionScoreState.awaitingAi);
      expect(writing.points710, isNull);
      expect(translation.state, SectionScoreState.awaitingAi);
      expect(scorecard.isAwaitingAi, isTrue);
      // The objective numbers do not wait for the AI.
      expect(
          scorecard.forSection(SectionKind.listening)!.points710, result.l710);
      expect(scorecard.forSection(SectionKind.reading)!.points710, result.r710);
      expect(scorecard.objectiveCorrect, result.lCorrect + result.rCorrect);
      expect(scorecard.objectiveGraded, result.lTotal + result.rTotal);
      expect(scorecard.total710, isNull);
      expect(scorecard.total710Text, isNull);
    });

    test('the AI grade fills both sections and completes the 710 total', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
        aiGrade: _aiGrade(writing15: 11, translation15: 9),
      );

      final SectionScore writing = scorecard.forSection(SectionKind.writing)!;
      final SectionScore translation =
          scorecard.forSection(SectionKind.translation)!;

      expect(writing.state, SectionScoreState.scored);
      expect(writing.points710, AiGrade.points710(11));
      expect(writing.points710Ratio, '${AiGrade.points710(11)} / 106.5');
      expect(translation.points710, AiGrade.points710(9));

      final int expectedTotal = AiGrade.points710(11) +
          AiGrade.points710(9) +
          result.l710 +
          result.r710;
      expect(scorecard.total710, expectedTotal);
      expect(scorecard.total710Text, '$expectedTotal');
      expect(scorecard.isAwaitingAi, isFalse);
    });

    test('a perfect AI grade displays each section and the total at its max',
        () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradePerfectObjective(paper);
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
        aiGrade: _aiGrade(writing15: 15, translation15: 15),
      );

      // The integer points round the half point up, and the display clamps.
      expect(scorecard.forSection(SectionKind.writing)!.points710, 107);
      expect(
        scorecard.forSection(SectionKind.writing)!.points710Ratio,
        '106.5 / 106.5',
      );
      expect(
        scorecard.forSection(SectionKind.translation)!.points710Ratio,
        '106.5 / 106.5',
      );
      expect(scorecard.total710, greaterThan(710));
      expect(scorecard.total710Text, '710');
    });

    test('a partial-answer paper marks its score as an estimate', () {
      final ExamPaper paper =
          _buildFixturePaper(keysState: KeysState.partial);
      final GradingResult result = _gradeFixturePaper(paper);
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
      );

      expect(scorecard.usesPartialAnswerKeys, isTrue);
      final String markdown = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper),
        result: result,
        reportDate: DateTime(2026, 12, 21),
      );
      expect(markdown, contains('估算：本卷仅提供部分答案'));
      expect(markdown, contains('听力已判 ${result.lTotal}/25'));
      expect(markdown, contains('阅读已判 ${result.rTotal}/30'));
    });

    test('listening without answer keys is noKey, not a zero score', () {
      final ExamPaper paper = _buildFixturePaper();
      const GradingResult keylessListening = GradingResult(
        l710: 0,
        r710: 0,
        lDetails: <QuestionGradeDetail>[],
        rDetails: <QuestionGradeDetail>[],
        lCorrect: 0,
        lTotal: 0,
        rCorrect: 0,
        rTotal: 0,
        hasKey: true,
        hasListeningKey: false,
        hasReadingKey: true,
        hasAudio: true,
      );
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: keylessListening,
      );

      final SectionScore listening =
          scorecard.forSection(SectionKind.listening)!;
      expect(listening.state, SectionScoreState.noKey);
      expect(listening.points710, isNull);
    });

    test('a run without listening scales the composed total to 710', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper, hasAudio: false);
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
        aiGrade: _aiGrade(writing15: 10, translation15: 8),
      );

      expect(
        scorecard.forSection(SectionKind.listening)!.state,
        SectionScoreState.skipped,
      );
      final int subtotal =
          AiGrade.points710(10) + AiGrade.points710(8) + result.r710;
      expect(scorecard.rawSubtotalText, '${(subtotal)}');
      expect(
        scorecard.total710,
        (subtotal / ExamProfile.cet4.noListeningMax710 * ExamProfile.cet4.max710)
            .round(),
      );
    });

    test('a practice run reports only the sections it practised', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      const PracticeMode mode = PracticeMode(
        sections: <SectionKind>{SectionKind.writing},
      );
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
        mode: mode,
      );

      expect(scorecard.scores, hasLength(1));
      expect(scorecard.forSection(SectionKind.writing)!.state,
          SectionScoreState.awaitingAi);
      expect(scorecard.forSection(SectionKind.listening), isNull);
      expect(scorecard.total710, isNull);
    });

    test('an AI grade for a section outside the scope does not fill it', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      const PracticeMode mode = PracticeMode(
        sections: <SectionKind>{SectionKind.writing},
      );
      final SectionScorecard scorecard = _fixtureScorecard(
        paper,
        result: result,
        mode: mode,
        aiGrade: _aiGrade(translation15: 9),
      );

      expect(
        scorecard.forSection(SectionKind.writing)!.state,
        SectionScoreState.awaitingAi,
      );
      expect(scorecard.total710, isNull);
    });

    test('a score is displayed against its maximum, never above it', () {
      const SectionScore perfectReading = SectionScore(
        section: SectionKind.reading,
        state: SectionScoreState.scored,
        max710: 248.5,
        points710: 249,
        correct: 30,
        graded: 30,
      );
      const SectionScore normalTranslation = SectionScore(
        section: SectionKind.translation,
        state: SectionScoreState.scored,
        max710: 106.5,
        points710: 89,
      );

      expect(perfectReading.points710Ratio, '248.5 / 248.5');
      expect(normalTranslation.points710Ratio, '89 / 106.5');
      expect(normalTranslation.max710Text, '106.5');
    });
  });

  group('MarkdownReportBuilder', () {
    test(
        'builds the full prompt with the grading contract and no detector tables',
        () {
      final ExamPaper paper = _buildFixturePaper();
      const String writingDraft =
          'Yesterday he go to university and pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern society.\n```nested```';

      final Map<QuestionNum, String> listeningAnswers = <QuestionNum, String>{
        for (int i = 1; i <= 15; i++) QuestionNum(i): 'A',
      };
      final Map<QuestionNum, String> readingAnswers = <QuestionNum, String>{
        const QuestionNum(26): 'achieve',
      };

      final GradingResult result = ExamGrader.grade(
        paper: paper,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: true,
      );

      final ExamState state = ExamState(
        paper: paper,
        writingDraft: writingDraft,
        translationDraft: _fixtureTranslationDraft,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(125000),
          SectionKind.listening: Millis(600000),
          SectionKind.reading: Millis(1805000),
          SectionKind.translation: Millis(900000),
        },
      );

      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: state,
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, startsWith('# SYSTEM INSTRUCTION — 请先阅读'));
      expect(md, contains('### 1. 总览分析'));
      expect(md, contains('### 4. 提分预测'));
      expect(md, contains('- 考试日期: 2026/11/28'));
      expect(md, contains('- 试卷来源: 2026年6月四级真题第1套'));
      expect(
        md,
        contains(
          '- 各 Section 实际用时: 写作 2 分 5 秒 / 听力 10 分 0 秒 / 阅读 30 分 5 秒 / 翻译 15 分 0 秒',
        ),
      );
      expect(
        md,
        contains(
            'Q26. Students should ___ their goals with effort and 27 every challenge.'),
      );
      expect(md, contains('````\n$writingDraft\n````'));
      expect(
        md,
        contains(
          '字数: ${TextStats.countWords(writingDraft)} 词（要求 120-180 词）',
        ),
      );
      expect(
        md,
        contains(
          'CET-4 全真模拟考试平台 (v1.0.3 · prompt v${MarkdownReportBuilder.promptVersion})',
        ),
      );

      // The contract block the app parses.
      expect(md, contains('## 评分契约'));
      expect(md, contains('```${AiGradeContract.schema}'));
      expect(md, contains('"schema": "${AiGradeContract.schema}"'));
      expect(md, contains('"version": ${AiGradeContract.version}'));
      expect(
        md,
        contains('"${AiGradeContract.writingScoreField}": 0'),
      );
      expect(
        md,
        contains('"${AiGradeContract.translationScoreField}": 0'),
      );
      expect(md.trimRight(), endsWith('- 代码块之后不要再写任何内容'));

      // Nothing in the prompt prints detector output.
      for (final String absent in <String>[
        '语法检测',
        '语法错误分类讲解',
        '错误类型分布',
        '| article |',
        '| sv |',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('the contract sample lists only the in-scope sections', () {
      final ExamPaper paper = _buildFixturePaper();
      final String writingOnly = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{SectionKind.writing}),
      );
      final String translationOnly = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{SectionKind.translation}),
      );

      expect(writingOnly, contains('"${AiGradeContract.writingScoreField}"'));
      expect(
        writingOnly,
        isNot(contains('"${AiGradeContract.translationScoreField}"')),
      );
      expect(
        translationOnly,
        contains('"${AiGradeContract.translationScoreField}"'),
      );
      expect(
        translationOnly,
        isNot(contains('"${AiGradeContract.writingScoreField}"')),
      );
    });

    test('keeps four report parts and lists Translation last everywhere', () {
      final ExamPaper paper = _buildFixturePaper();
      final String md = _fixturePrompt(paper, const StrictMockMode());

      void expectInOrder(String surface, List<String> markers) {
        int previous = -1;
        for (final String marker in markers) {
          final int at = md.indexOf(marker);
          expect(
            at,
            greaterThan(previous),
            reason: '$surface: "$marker" is missing or out of order',
          );
          previous = at;
        }
      }

      expectInOrder('per-type requirements', <String>[
        '**写作（Writing）：**',
        '**听力（Listening）（如有）：**',
        '**阅读（Reading）：**',
        '**翻译（Translation）：**',
      ]);
      expectInOrder('report sections', <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
      ]);
      expectInOrder('report parts', <String>[
        '### 1. 总览分析',
        '### 2. 逐题型深度分析',
        '### 3. 备考建议',
        '### 4. 提分预测',
      ]);
      expectInOrder('contract last', <String>[
        '## 禁止事项',
        '## 评分契约',
      ]);
    });

    test('StrictMockMode keeps every section and waits for the AI scores', () {
      final String md =
          _fixturePrompt(_buildFixturePaper(), const StrictMockMode());

      expect(md, contains('报告需包含以下四个部分：'));
      expect(md, isNot(contains('练习范围')));
      expect(
        md,
        contains('- 总分: 待 AI 评分后由 App 计算（写作与翻译按文末评分契约给分）'),
      );
      expect(md, contains('- 写作: 等待 AI 评分'));
      expect(md, contains('- 翻译: 等待 AI 评分'));
      for (final String absent in <String>['未通过', '通过 (425+)', '良好']) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
      for (final String expected in <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
        '**写作（Writing）：**',
        '**翻译（Translation）：**',
        '**阅读（Reading）：**',
        '**听力（Listening）（如有）：**',
        '- 选词填空：',
        '- 段落匹配：',
        '- 仔细阅读：',
        '- 是否提供标准答案: 是（听力/阅读可自动判分，写作/翻译由 AI 评分）',
        '- 各 Section 实际用时: 写作 2 分 5 秒 / 听力 10 分 0 秒 / 阅读 30 分 5 秒 / 翻译 15 分 0 秒',
      ]) {
        expect(md, contains(expected), reason: expected);
      }
    });

    test('mentions only sections that actually have answer keys', () {
      final ExamPaper paper = _buildFixturePaper();
      const GradingResult readingOnly = GradingResult(
        l710: 0,
        r710: 0,
        lDetails: <QuestionGradeDetail>[],
        rDetails: <QuestionGradeDetail>[],
        lCorrect: 0,
        lTotal: 0,
        rCorrect: 0,
        rTotal: 0,
        hasKey: true,
        hasListeningKey: false,
        hasReadingKey: true,
        hasAudio: true,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(
          paper: paper,
          mode: const StrictMockMode(),
          writingDraft: _fixtureWritingDraft,
          translationDraft: _fixtureTranslationDraft,
        ),
        result: readingOnly,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(
        md,
        contains('- 是否提供标准答案: 是（阅读可自动判分，听力无标准答案，写作/翻译由 AI 评分）'),
      );
      expect(md, isNot(contains('听力/阅读可自动判分')));
    });

    test('reports missing section timing instead of listing zeros', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);

      String promptFor(SessionMode mode, Map<SectionKind, Millis> elapsed) =>
          MarkdownReportBuilder.build(
            paper: paper,
            state: ExamState(
              paper: paper,
              mode: mode,
              writingDraft: _fixtureWritingDraft,
              translationDraft: _fixtureTranslationDraft,
              sectionElapsed: elapsed,
            ),
            result: result,
            reportDate: DateTime(2026, 11, 28),
          );

      final String unrecorded =
          promptFor(const StrictMockMode(), const <SectionKind, Millis>{});
      expect(unrecorded, contains('- 各 Section 实际用时: 未记录各 Section 用时'));
      expect(unrecorded, isNot(contains('0 分 0 秒')));

      // An entry for a section outside the practice scope is still no record.
      final String outOfScope = promptFor(
        const PracticeMode(sections: <SectionKind>{SectionKind.reading}),
        const <SectionKind, Millis>{SectionKind.writing: Millis(125000)},
      );
      expect(
        outOfScope,
        contains('- 各 Section 实际用时: 未记录各 Section 用时'),
      );
    });

    test('PracticeMode covering everything still never shows a 710 total', () {
      final ExamPaper paper = _buildFixturePaper();
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{
          SectionKind.writing,
          SectionKind.listening,
          SectionKind.reading,
          SectionKind.translation,
        }),
      );

      // Picking every section makes it a full-coverage practice run, not a
      // mock: it reports each section and earns no 710 total or pass verdict.
      expect(md, isNot(contains('## 得分总览')));
      expect(md, contains('## 分项得分'));
      for (final String absent in <String>[
        '- 总分:',
        '/ 710',
        '及格线 425',
        '未通过',
        '通过四级的概率',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
      for (final String present in <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
      ]) {
        expect(md, contains(present), reason: present);
      }
    });

    test('a practice draft without an AI grade reads as awaiting, never as 0',
        () {
      final ExamPaper paper = _buildFixturePaper();
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{
          SectionKind.writing,
          SectionKind.translation,
        }),
      );

      expect(md, contains('- 写作: 等待 AI 评分'));
      expect(md, contains('- 翻译: 等待 AI 评分'));
      expect(md, isNot(contains('- 写作: 未作答')));
      expect(md, isNot(contains('- 翻译: 未作答')));
      expect(md, isNot(contains('0 / 106.5')));
    });

    test(
        'renders delimited cloze blanks as ___ and prioritizes delimited context over bare numbers',
        () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper paper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: const ClozeSection(
          passage:
              'About 26 percent of adults read daily. Researchers [26] the trend closely. Next (27) follows 28.',
          blankNums: <QuestionNum>[
            QuestionNum(26),
            QuestionNum(27),
            QuestionNum(28),
          ],
          wordBank: <ClozeWordItem>[
            ClozeWordItem(letter: 'A', word: 'abandon'),
            ClozeWordItem(letter: 'B', word: 'achieve'),
          ],
          minNum: 26,
          maxNum: 35,
        ),
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: base.listeningKeys,
        readingKeys: const <QuestionNum, String>{
          QuestionNum(26): 'B',
          QuestionNum(27): 'A',
          QuestionNum(28): 'A',
        },
        references: base.references,
      );
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'B',
          QuestionNum(27): 'A',
          QuestionNum(28): 'A',
        },
        hasAudio: false,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('Q26. Researchers ___ the trend closely.'));
      expect(md, isNot(contains('[___]')));
      expect(md, contains('Q27. Next ___ follows 28.'));
      expect(md, contains('Q28. Next (27) follows ___.'));
    });

    test('renders no-audio and no-key branches accurately', () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: '',
        listeningSections: base.listeningSections,
        translationZh: '',
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );

      final GradingResult result = ExamGrader.grade(
        paper: keylessPaper,
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        hasAudio: false,
      );

      final String md = MarkdownReportBuilder.build(
        paper: keylessPaper,
        state: ExamState(
          paper: keylessPaper,
          writingDraft: _fixtureWritingDraft,
          translationDraft: _fixtureTranslationDraft,
        ),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('## 得分说明'));
      expect(
        md,
        contains(
          '未提供标准答案，听力/阅读无法自动判分；写作/翻译由你按文末评分契约评分。',
        ),
      );
      expect(md, contains('听力部分已跳过（未上传音频文件）。'));
      expect(md, contains('(未识别到写作题目)'));
      expect(md, contains('(未识别到翻译原文)'));
      expect(md, isNot(contains('语法检测参考分')));
    });

    test('practice prompt reports only the sections it practised', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{
          SectionKind.listening,
          SectionKind.reading,
        }),
      );

      expect(md, contains('## 分项得分'));
      expect(md, contains('- 听力: ${result.l710} / 248.5'));
      expect(md, contains('- 阅读: '));
      expect(md, isNot(contains('- 写作: ')));
      expect(md, isNot(contains('- 翻译: ')));
      // The instruction still names the 710 scale only to forbid it.
      expect(md, isNot(contains('- 总分:')));
      expect(md, isNot(contains('## 得分总览')));
    });

    test('writing-only practice drops the other sections and requirements', () {
      final String md = _fixturePrompt(
        _buildFixturePaper(),
        const PracticeMode(sections: <SectionKind>{SectionKind.writing}),
      );

      expect(md, contains('## 写作 (Writing)'));
      expect(md, contains('- 练习范围: 写作'));
      expect(md, contains('**写作（Writing）：**'));
      expect(
        md,
        contains('- 是否提供标准答案: 无（本次练习只有写作，由 AI 评分）'),
      );
      expect(md, contains('- 各 Section 实际用时: 写作 2 分 5 秒'));
      expect(
        md,
        contains(
          'CET-4 全真模拟考试平台 (v1.0.3 · prompt v${MarkdownReportBuilder.promptVersion})',
        ),
      );
      expect(md, isNot(contains('- 总分:')));
      for (final String absent in <String>[
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
        '**听力（Listening）',
        '**阅读（Reading）',
        '**翻译（Translation）',
        '- 选词填空：',
        '- 段落匹配：',
        '- 仔细阅读：',
        '选词填空 (Section A)',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('cloze-only practice keeps only the cloze part of reading', () {
      final ExamPaper paper = _buildFixturePaper();
      final int clozeTotal = paper.cloze!.blankNums.length;
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );

      expect(md, contains('- 练习范围: 阅读（选词填空）'));
      expect(md, contains('### 选词填空 (Section A)'));
      expect(md, contains('**选词填空答题卡:**'));
      expect(md, contains('- 选词填空：'));
      expect(md, contains('(正确 0 / $clozeTotal)'));
      expect(md, contains('- 正确: 0 / $clozeTotal'));
      for (final String absent in <String>[
        '### 段落匹配',
        '### 仔细阅读',
        '段落匹配答题卡',
        '仔细阅读答题卡',
        '- 段落匹配：',
        '- 仔细阅读：',
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 翻译 (Translation)',
        '- 总分:',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('reading stats add one line per graded reading subtype', () {
      final ExamPaper paper = _buildFixturePaper();
      final Map<QuestionNum, String> answers = <QuestionNum, String>{
        const QuestionNum(26): 'B',
        for (int i = 27; i <= 29; i++) QuestionNum(i): 'A',
        for (int i = 30; i <= 35; i++) QuestionNum(i): 'B',
        for (int i = 36; i <= 37; i++) QuestionNum(i): 'A',
        for (int i = 38; i <= 45; i++) QuestionNum(i): 'B',
        for (int i = 46; i <= 50; i++) QuestionNum(i): 'A',
        for (int i = 51; i <= 55; i++) QuestionNum(i): 'B',
      };
      final GradingResult result =
          _gradeFixturePaper(paper, readingAnswers: answers);
      final String md = _fixturePrompt(
        paper,
        const StrictMockMode(),
        readingAnswers: answers,
      );

      final String block = <String>[
        '\n### 阅读统计',
        '- 正确: ${result.rCorrect} / ${result.rTotal}',
        '- 正确率: ${(result.rCorrect / result.rTotal * 100).round()}%',
        _readingStatLine(paper, result, ReadingSubType.cloze, '选词填空'),
        _readingStatLine(paper, result, ReadingSubType.match, '段落匹配'),
        _readingStatLine(paper, result, ReadingSubType.careful, '仔细阅读'),
      ].join('\n');

      expect(md, contains(block));
    });

    test('reading stats drop a subtype with nothing graded', () {
      final ExamPaper paper = _buildFixturePaper();
      final Map<QuestionNum, String> answers = <QuestionNum, String>{
        const QuestionNum(36): 'A',
        const QuestionNum(38): 'B',
      };
      final GradingResult result =
          _gradeFixturePaper(paper, readingAnswers: answers);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.match},
        ),
        readingAnswers: answers,
      );

      expect(
        md,
        contains(_readingStatLine(
          paper,
          result,
          ReadingSubType.match,
          '段落匹配',
        )),
      );
      for (final String absent in <String>['- 选词填空: ', '- 仔细阅读: ']) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('match and careful practice keeps exactly those two parts', () {
      final ExamPaper paper = _buildFixturePaper();
      final int scopedTotal = paper.match!.statements.length +
          paper.careful!.passages.fold<int>(
            0,
            (int sum, CarefulPassage p) => sum + p.questions.length,
          );
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{
            ReadingSubType.match,
            ReadingSubType.careful,
          },
        ),
      );

      expect(md, contains('- 练习范围: 阅读（段落匹配、仔细阅读）'));
      expect(md, contains('### 段落匹配 (Section B)'));
      expect(md, contains('### 仔细阅读 (Section C)'));
      expect(md, contains('**段落匹配答题卡:**'));
      expect(md, contains('**仔细阅读答题卡:**'));
      expect(md, contains('- 段落匹配：'));
      expect(md, contains('- 仔细阅读：'));
      expect(md, contains('- 正确: 0 / $scopedTotal'));
      expect(md, contains('报告需包含以下四个部分：'));
      for (final String absent in <String>[
        '### 选词填空 (Section A)',
        '选词填空答题卡',
        '- 选词填空：',
        '**写作（Writing）：**',
        '**翻译（Translation）：**',
        '**听力（Listening）',
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 翻译 (Translation)',
        '- 评分契约',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('listening plus translation practice drops writing and reading', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.listening,
            SectionKind.translation,
          },
        ),
      );

      expect(md, contains('- 练习范围: 听力、翻译'));
      expect(md, contains('## 听力 (Listening)'));
      expect(md, contains('## 翻译 (Translation)'));
      expect(md, contains('- 是否包含听力: 是'));
      expect(md, contains('**听力（Listening）：**'));
      expect(md, contains('- 听力: ${result.l710} / 248.5'));
      expect(md, contains('- 翻译: 等待 AI 评分'));
      expect(md, isNot(contains('**听力（Listening）（如有）：**')));
      expect(md, isNot(contains('- 写作: ')));
      expect(md, isNot(contains('- 阅读: ')));
      expect(md, isNot(contains('## 写作 (Writing)')));
      expect(md, isNot(contains('## 阅读 (Reading)')));
    });

    test('practice prompt without an answer key scopes the score note', () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );
      final String md = _fixturePrompt(
        keylessPaper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
        },
      );

      expect(md, contains('## 得分说明'));
      expect(md, contains('未提供标准答案，阅读无法自动判分。'));
      expect(md, contains('### 答题详情（无标准答案，仅记录你的作答）'));
      expect(md, isNot(contains('## 得分总览')));
      expect(md, isNot(contains('- 写作参考分')));
      expect(md, isNot(contains('- 翻译参考分')));
    });

    test('word-to-letter mapping is cloze-only and first-wins on duplicates',
        () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper paper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: const ClozeSection(
          passage: 'One [26] two [27].',
          blankNums: <QuestionNum>[QuestionNum(26), QuestionNum(27)],
          wordBank: <ClozeWordItem>[
            ClozeWordItem(letter: 'A', word: 'dup'),
            ClozeWordItem(letter: 'B', word: 'dup'),
            ClozeWordItem(letter: 'C', word: 'achieve'),
          ],
          minNum: 26,
          maxNum: 35,
        ),
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{
          QuestionNum(26): 'A',
          QuestionNum(36): 'C',
          QuestionNum(46): 'C',
        },
        references: base.references,
      );

      expect(ExamGrader.clozeWordToLetter(paper.cloze)['DUP'], 'A');
      expect(ExamGrader.normalizeClozeAnswer(paper.cloze, 'dup'), 'A');

      final GradingResult graded = ExamGrader.grade(
        paper: paper,
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'dup',
          QuestionNum(36): 'achieve',
          QuestionNum(46): 'achieve',
        },
        hasAudio: false,
      );
      final QuestionGradeDetail q26 = graded.rDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(26));
      final QuestionGradeDetail q36 = graded.rDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(36));
      final QuestionGradeDetail q46 = graded.rDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(46));

      expect(q26.userAnswer, 'A');
      expect(q26.isCorrect, isTrue);
      expect(q36.userAnswer, 'ACHIEVE');
      expect(q36.isCorrect, isFalse);
      expect(q46.userAnswer, 'ACHIEVE');
      expect(q46.isCorrect, isFalse);

      final GradingResult unkeyed = ExamGrader.grade(
        paper: ExamPaper(
          summary: paper.summary,
          writingPrompt: paper.writingPrompt,
          listeningSections: paper.listeningSections,
          cloze: paper.cloze,
          match: paper.match,
          careful: paper.careful,
          translationZh: paper.translationZh,
          listeningKeys: const <QuestionNum, String>{},
          readingKeys: const <QuestionNum, String>{},
          references: paper.references,
        ),
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'dup',
          QuestionNum(36): 'achieve',
          QuestionNum(46): 'achieve',
        },
        hasAudio: false,
      );
      expect(
        unkeyed.rDetails
            .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(26))
            .userAnswer,
        'A',
      );
      expect(
        unkeyed.rDetails
            .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(36))
            .userAnswer,
        'ACHIEVE',
      );
      expect(
        unkeyed.rDetails
            .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(46))
            .userAnswer,
        'ACHIEVE',
      );
    });

    test('clozeWordToLetter skips empty words and empty letters', () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper paper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: const ClozeSection(
          passage: 'One [26] two [27].',
          blankNums: <QuestionNum>[QuestionNum(26), QuestionNum(27)],
          wordBank: <ClozeWordItem>[
            ClozeWordItem(letter: 'A', word: '   '),
            ClozeWordItem(letter: '', word: 'orphan'),
            ClozeWordItem(letter: 'B', word: 'valid'),
          ],
          minNum: 26,
          maxNum: 35,
        ),
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{
          QuestionNum(26): 'A',
          QuestionNum(27): 'B',
        },
        references: base.references,
      );

      final Map<String, String> map = ExamGrader.clozeWordToLetter(paper.cloze);
      expect(map.containsKey(''), isFalse);
      expect(map.containsKey('ORPHAN'), isFalse);
      expect(map['VALID'], 'B');

      final GradingResult graded = ExamGrader.grade(
        paper: paper,
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(27): 'valid',
        },
        hasAudio: false,
      );
      final QuestionGradeDetail q26 = graded.rDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(26));
      final QuestionGradeDetail q27 = graded.rDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(27));
      expect(q26.userAnswer, '');
      expect(q26.isCorrect, isFalse);
      expect(q27.userAnswer, 'B');
      expect(q27.isCorrect, isTrue);
    });
  });
}
