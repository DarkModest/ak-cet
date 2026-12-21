import 'package:cet_core/src/engine/engine.dart';
import 'package:cet_core/src/grading/grading.dart';
import 'package:cet_core/src/model/models.dart';
import 'package:test/test.dart';

ExamPaper _buildTestPaper({
  bool withListening = true,
  Map<QuestionNum, String> listeningKeys = const <QuestionNum, String>{
    QuestionNum(1): 'A',
    QuestionNum(2): 'B',
  },
  Map<QuestionNum, String> readingKeys = const <QuestionNum, String>{
    QuestionNum(26): 'A',
    QuestionNum(27): 'B',
    QuestionNum(36): 'C',
    QuestionNum(37): 'D',
    QuestionNum(38): 'E',
    QuestionNum(46): 'A',
    QuestionNum(47): 'B',
  },
}) {
  return ExamPaper(
    summary: const PaperSummary(
      id: PaperId('test-2025-12-1'),
      title: 'Test Paper',
      session: '2025-12',
      setNumber: 1,
      format: PaperFormat.modern,
      sourceMode: 'asset',
      listeningSource: StandardListening(5),
      answerSource: 'official',
      hasListeningKeys: true,
      hasReadingKeys: true,
      hasRefWriting: false,
      hasRefTranslation: false,
      path: 'papers/test.json',
    ),
    writingPrompt: 'Write an essay about technology.',
    listeningSections: withListening
        ? const <ListeningSection>[
            ListeningSection(
              name: 'Section A',
              questions: <McqQuestion>[
                McqQuestion(
                  num: QuestionNum(1),
                  stem: 'Q1',
                  options: <String>['Opt A', 'Opt B', 'Opt C', 'Opt D'],
                ),
                McqQuestion(
                  num: QuestionNum(2),
                  stem: 'Q2',
                  options: <String>['Opt A', 'Opt B', 'Opt C', 'Opt D'],
                ),
              ],
              rawText: 'Q1\nQ2',
            ),
          ]
        : const <ListeningSection>[],
    cloze: const ClozeSection(
      passage: 'Passage with __26__ and __27__.',
      blankNums: <QuestionNum>[QuestionNum(26), QuestionNum(27)],
      wordBank: <ClozeWordItem>[
        ClozeWordItem(letter: 'A', word: 'abundant'),
        ClozeWordItem(letter: 'B', word: 'balanced'),
        ClozeWordItem(letter: 'C', word: 'capable'),
      ],
      minNum: 26,
      maxNum: 35,
    ),
    match: const MatchSection(
      paragraphs: <MatchParagraph>[
        MatchParagraph(letter: 'C', text: 'Paragraph C'),
        MatchParagraph(letter: 'D', text: 'Paragraph D'),
        MatchParagraph(letter: 'E', text: 'Paragraph E'),
      ],
      statements: <MatchStatement>[
        MatchStatement(num: QuestionNum(36), stem: 'Statement 36'),
        MatchStatement(num: QuestionNum(37), stem: 'Statement 37'),
        MatchStatement(num: QuestionNum(38), stem: 'Statement 38'),
      ],
      minNum: 36,
      maxNum: 45,
    ),
    careful: const CarefulSection(
      passages: <CarefulPassage>[
        CarefulPassage(
          index: 0,
          title: 'Passage One',
          prose: 'Careful reading passage one.',
          questions: <McqQuestion>[
            McqQuestion(
              num: QuestionNum(46),
              stem: 'Q46',
              options: <String>['A1', 'B1', 'C1', 'D1'],
            ),
          ],
        ),
        CarefulPassage(
          index: 1,
          title: 'Passage Two',
          prose: 'Careful reading passage two.',
          questions: <McqQuestion>[
            McqQuestion(
              num: QuestionNum(47),
              stem: 'Q47',
              options: <String>['A2', 'B2', 'C2', 'D2'],
            ),
          ],
        ),
      ],
      minNum: 46,
      maxNum: 55,
    ),
    translationZh: '中国茶文化历史悠久。',
    listeningKeys: listeningKeys,
    readingKeys: readingKeys,
    references: const PaperReferences(),
  );
}

void main() {
  group('ExamReducer initialization', () {
    test('StrictMockMode initializes sectionOrder and RunningPhase', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState state = ExamReducer.initialState(paper: paper);

      expect(state.sectionOrder, const <SectionKind>[
        SectionKind.writing,
        SectionKind.listening,
        SectionKind.reading,
        SectionKind.translation,
      ]);
      expect(state.phase, isA<RunningPhase>());
      final RunningPhase running = state.phase as RunningPhase;
      expect(running.section, SectionKind.writing);
      expect(running.activeQuestion, isNull);
      expect(state.activeReadingSubType, ReadingSubType.cloze);
      expect(state.selectedMatchQuestion, isNull);
    });

    test('PracticeMode starting on match selects first match question', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState state = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.match},
        ),
      );

      expect(state.sectionOrder, const <SectionKind>[SectionKind.reading]);
      expect(state.activeReadingSubType, ReadingSubType.match);
      expect(state.selectedMatchQuestion, const QuestionNum(36));
      final RunningPhase running = state.phase as RunningPhase;
      expect(running.section, SectionKind.reading);
      expect(running.activeQuestion, const QuestionNum(36));
    });

    test('PracticeMode with empty readingSubTypes selects first present subtype',
        () {
      final ExamPaper base = _buildTestPaper();
      final ExamPaper noClozePaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: base.listeningKeys,
        readingKeys: base.readingKeys,
        references: base.references,
      );
      final ExamState state = ExamReducer.initialState(
        paper: noClozePaper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{},
        ),
      );
      expect(state.activeReadingSubType, ReadingSubType.match);
      expect(state.selectedMatchQuestion, const QuestionNum(36));
      expect(
        (state.phase as RunningPhase).activeQuestion,
        const QuestionNum(36),
      );
    });
  });

  group('PausedVeilPhase and terminal guards', () {
    test(
        'PausedVeilPhase blocks all non-unlock commands and preserves resumeTo',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState initial = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
        ),
      );

      final ReduceOutput paused =
          ExamReducer.reduce(initial, const TogglePauseVeil());
      expect(paused.state.phase, isA<PausedVeilPhase>());

      final List<ExamCommand> blockedCommands = <ExamCommand>[
        const PickOption(num: QuestionNum(1), option: 'A'),
        const TickElapsed(Millis(5000)),
        const ToggleFlag(QuestionNum(1)),
        const ToggleEliminate(num: QuestionNum(1), option: 'B'),
        const SelectQuestion(QuestionNum(2)),
        const StepQuestion(1),
        const SubmitAttempt(),
      ];

      for (final ExamCommand cmd in blockedCommands) {
        final ReduceOutput blocked = ExamReducer.reduce(paused.state, cmd);
        expect(identical(blocked.state, paused.state), isTrue);
        expect(blocked.events, isEmpty);
      }

      final ReduceOutput resumed =
          ExamReducer.reduce(paused.state, const TogglePauseVeil());
      expect(resumed.state.phase, isA<RunningPhase>());
      final RunningPhase running = resumed.state.phase as RunningPhase;
      expect(running.section, SectionKind.listening);
      expect(running.activeQuestion, const QuestionNum(1));
    });

    test('LibraryPhase ignores exam commands', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState libraryState = ExamState(paper: paper);
      final ReduceOutput out = ExamReducer.reduce(
        libraryState,
        const PickOption(num: QuestionNum(1), option: 'A'),
      );
      expect(identical(out.state, libraryState), isTrue);
      expect(out.events, isEmpty);
    });
  });

  group('Reading subtypes', () {
    test('Cloze enforces word uniqueness and releases word on clear', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );

      final ReduceOutput select26 = ExamReducer.reduce(
        start,
        const SelectClozeBlank(QuestionNum(26)),
      );
      expect(select26.state.selectedClozeBlank, const QuestionNum(26));

      final ReduceOutput fill26 = ExamReducer.reduce(
        select26.state,
        const PickOption(num: QuestionNum(26), option: 'abundant'),
      );
      expect(fill26.state.readingAnswers[const QuestionNum(26)], 'abundant');
      expect(fill26.state.selectedClozeBlank, isNull);
      expect(fill26.state.status, isNull);

      final ReduceOutput dup27 = ExamReducer.reduce(
        fill26.state,
        const PickOption(num: QuestionNum(27), option: 'abundant'),
      );
      expect(dup27.state.readingAnswers.containsKey(const QuestionNum(27)),
          isFalse);
      expect(dup27.state.status?.code, PracticeStatusCode.clozeWordAlreadyUsed);
      expect(dup27.state.status?.code, PracticeStatusCode.clozeWordAlreadyUsed);

      final ReduceOutput cleared26 = ExamReducer.reduce(
        dup27.state,
        const ClearQuestionAnswer(QuestionNum(26)),
      );
      expect(cleared26.state.readingAnswers.containsKey(const QuestionNum(26)),
          isFalse);
      expect(cleared26.state.selectedClozeBlank, const QuestionNum(26));
      expect(cleared26.state.status, isNull);

      final ReduceOutput reuse27 = ExamReducer.reduce(
        cleared26.state,
        const PickOption(num: QuestionNum(27), option: 'abundant'),
      );
      expect(reuse27.state.readingAnswers[const QuestionNum(27)], 'abundant');
      expect(reuse27.state.status, isNull);
    });

    test('Match auto-advances and wraps around to next unanswered statement',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.match},
        ),
      );

      final ReduceOutput pick37 = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(37), option: 'd'),
      );
      expect(pick37.state.readingAnswers[const QuestionNum(37)], 'D');
      expect(pick37.state.selectedMatchQuestion, const QuestionNum(38));
      expect(pick37.state.status?.code, PracticeStatusCode.matchSelectedNext);

      final ReduceOutput pick38 = ExamReducer.reduce(
        pick37.state,
        const PickOption(num: QuestionNum(38), option: 'e'),
      );
      expect(pick38.state.readingAnswers[const QuestionNum(38)], 'E');
      expect(pick38.state.selectedMatchQuestion, const QuestionNum(36));

      final ReduceOutput pick36 = ExamReducer.reduce(
        pick38.state,
        const PickOption(num: QuestionNum(36), option: 'c'),
      );
      expect(pick36.state.selectedMatchQuestion, isNull);
    });

    test('Careful second-click deselect removes answer key from readingAnswers',
        () {
      final ExamPaper paper = _buildTestPaper(
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
      );
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.careful},
        ),
      );

      final ReduceOutput firstPick = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(46), option: 'A'),
      );
      expect(firstPick.state.readingAnswers[const QuestionNum(46)], 'A');

      final ReduceOutput secondPick = ExamReducer.reduce(
        firstPick.state,
        const PickOption(num: QuestionNum(46), option: 'A'),
      );
      expect(
        secondPick.state.readingAnswers.containsKey(const QuestionNum(46)),
        isFalse,
      );
      final GradingResult keylessAfterDeselect = ExamGrader.grade(
        paper: paper,
        listeningAnswers: secondPick.state.listeningAnswers,
        readingAnswers: secondPick.state.readingAnswers,
        hasAudio: false,
      );
      expect(keylessAfterDeselect.rTotal, 0);

      final ReduceOutput repick = ExamReducer.reduce(
        secondPick.state,
        const PickOption(num: QuestionNum(46), option: 'B'),
      );
      expect(repick.state.readingAnswers[const QuestionNum(46)], 'B');
    });

    test(
        'Navigation, passage selection, eliminations, flags, and clear-all work',
        () {
      final ExamPaper paper = _buildTestPaper();
      ExamState state = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{
            SectionKind.listening,
            SectionKind.reading,
          },
        ),
      );

      state = ExamReducer.reduce(
        state,
        const JumpToSection(SectionKind.reading),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.reading);

      state = ExamReducer.reduce(
        state,
        const SwitchReadingSubType(ReadingSubType.careful),
      ).state;
      expect(state.activeReadingSubType, ReadingSubType.careful);
      expect(
          (state.phase as RunningPhase).activeQuestion, const QuestionNum(46));

      state = ExamReducer.reduce(
        state,
        const SelectCarefulPassage(1),
      ).state;
      expect(state.activeCarefulPassage, 1);
      expect(
          (state.phase as RunningPhase).activeQuestion, const QuestionNum(47));

      state = ExamReducer.reduce(state, const StepQuestion(-1)).state;
      expect(
          (state.phase as RunningPhase).activeQuestion, const QuestionNum(46));
      expect(state.activeCarefulPassage, 0);

      state = ExamReducer.reduce(
        state,
        const ToggleEliminate(num: QuestionNum(46), option: 'c'),
      ).state;
      expect(state.eliminations[const QuestionNum(46)], const <String>{'C'});
      state = ExamReducer.reduce(
        state,
        const ToggleEliminate(num: QuestionNum(46), option: 'C'),
      ).state;
      expect(state.eliminations.containsKey(const QuestionNum(46)), isFalse);

      state =
          ExamReducer.reduce(state, const ToggleFlag(QuestionNum(46))).state;
      expect(state.flaggedQuestions, contains(const QuestionNum(46)));
      state =
          ExamReducer.reduce(state, const ToggleFlag(QuestionNum(46))).state;
      expect(state.flaggedQuestions, isEmpty);

      state = ExamReducer.reduce(
        state,
        const SelectQuestion(QuestionNum(26)),
      ).state;
      expect(state.activeReadingSubType, ReadingSubType.cloze);
      expect(state.selectedClozeBlank, const QuestionNum(26));
      state = ExamReducer.reduce(
        state,
        const PickOption(num: QuestionNum(26), option: 'abundant'),
      ).state;
      state = ExamReducer.reduce(
        state,
        const ClearAllReadingSubSection(ReadingSubType.cloze),
      ).state;
      expect(state.readingAnswers.containsKey(const QuestionNum(26)), isFalse);
    });
  });

  group('Timers, submission, and practice reveal', () {
    test('StrictMockMode timer auto-advances and auto-submits final section',
        () {
      final ExamPaper paper = _buildTestPaper(withListening: false);
      ExamState state = ExamReducer.initialState(paper: paper);
      expect(state.sectionOrder, const <SectionKind>[
        SectionKind.writing,
        SectionKind.reading,
        SectionKind.translation,
      ]);

      state = ExamReducer.reduce(
        state,
        const UpdateDraftText(
          section: SectionKind.writing,
          text: 'Technology shapes modern society in profound ways.',
        ),
      ).state;

      final ReduceOutput writingTimeout = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(1800000)),
      );
      expect(writingTimeout.events, hasLength(1));
      expect(writingTimeout.events.first, isA<SectionCompletedEvent>());
      final SectionCompletedEvent wCompleted =
          writingTimeout.events.first as SectionCompletedEvent;
      expect(wCompleted.section, SectionKind.writing);
      expect(wCompleted.elapsed, const Millis(1800000));
      expect(
          writingTimeout.state.sectionSubmitted[SectionKind.writing], isTrue);
      expect((writingTimeout.state.phase as RunningPhase).section,
          SectionKind.reading);

      final ReduceOutput pick46Wrong = ExamReducer.reduce(
        writingTimeout.state,
        const PickOption(num: QuestionNum(46), option: 'C'),
      );

      final ReduceOutput readingTick = ExamReducer.reduce(
        pick46Wrong.state,
        const TickElapsed(Millis(2400000)),
      );
      expect(
        readingTick.state.sectionElapsed[SectionKind.reading],
        const Millis(2400000),
      );
      expect((readingTick.state.phase as RunningPhase).section,
          SectionKind.reading);
      expect(
        readingTick.state.sectionSubmitted[SectionKind.reading] ?? false,
        isFalse,
      );
      expect(
        ExamReducer.timerPoolElapsed(readingTick.state, SectionKind.reading),
        const Millis(2400000),
      );
      expect(
        ExamReducer.timerPoolLimit(readingTick.state, SectionKind.reading),
        const Millis(4200000),
      );

      final ReduceOutput readingManualSubmit = ExamReducer.reduce(
        readingTick.state,
        const SubmitAttempt(),
      );
      expect(readingManualSubmit.state.sectionSubmitted[SectionKind.reading],
          isTrue);
      expect((readingManualSubmit.state.phase as RunningPhase).section,
          SectionKind.translation);
      expect(
        ExamReducer.timerPoolElapsed(
          readingManualSubmit.state,
          SectionKind.translation,
        ),
        const Millis(2400000),
      );

      final ReduceOutput finalTimeout = ExamReducer.reduce(
        readingManualSubmit.state,
        const TickElapsed(Millis(1800000)),
      );
      expect(finalTimeout.state.phase, isA<GradedPhase>());
      expect(
        finalTimeout.events.whereType<SectionCompletedEvent>().single.section,
        SectionKind.translation,
      );
      expect(
        finalTimeout.events.whereType<MistakeRecordedEvent>(),
        isNotEmpty,
      );
      final AttemptSubmittedEvent submitted =
          finalTimeout.events.whereType<AttemptSubmittedEvent>().single;
      expect(submitted.totalElapsed, const Millis(1800000 + 2400000 + 1800000));
    });

    test(
        'StrictMockMode spending full 70m pool in Reading auto-submits Reading and Translation',
        () {
      final ExamPaper paper = _buildTestPaper(withListening: false);
      ExamState state = ExamReducer.initialState(paper: paper);

      state = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(1800000)),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.reading);

      final ReduceOutput poolTimeout = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(4200000)),
      );
      expect(poolTimeout.state.phase, isA<GradedPhase>());
      expect(
        poolTimeout.state.sectionSubmitted[SectionKind.reading],
        isTrue,
      );
      expect(
        poolTimeout.state.sectionSubmitted[SectionKind.translation],
        isTrue,
      );
      expect(
        poolTimeout.state.sectionElapsed[SectionKind.reading],
        const Millis(4200000),
      );
      expect(
        poolTimeout.state.sectionElapsed[SectionKind.translation],
        const Millis(0),
      );
      final List<SectionCompletedEvent> completedEvents =
          poolTimeout.events.whereType<SectionCompletedEvent>().toList();
      expect(
        completedEvents.map((SectionCompletedEvent e) => e.section).toList(),
        const <SectionKind>[SectionKind.reading, SectionKind.translation],
      );
      final AttemptSubmittedEvent attempt =
          poolTimeout.events.whereType<AttemptSubmittedEvent>().single;
      expect(attempt.totalElapsed, const Millis(1800000 + 4200000));
    });

    test(
        'StrictMockMode jumping between Reading and Translation shares remaining 70m pool',
        () {
      final ExamPaper paper = _buildTestPaper(withListening: false);
      ExamState state = ExamReducer.initialState(paper: paper);

      state = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(1800000)),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.reading);

      state = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(2500000)),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.reading);

      state = ExamReducer.reduce(
        state,
        const JumpToSection(SectionKind.translation),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.translation);

      state = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(1000000)),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.translation);

      state = ExamReducer.reduce(
        state,
        const JumpToSection(SectionKind.reading),
      ).state;
      expect((state.phase as RunningPhase).section, SectionKind.reading);
      expect(
        ExamReducer.timerPoolElapsed(state, SectionKind.reading),
        const Millis(3500000),
      );

      final ReduceOutput poolExpired = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(700000)),
      );
      expect(poolExpired.state.phase, isA<GradedPhase>());
      expect(
        poolExpired.state.sectionSubmitted[SectionKind.reading],
        isTrue,
      );
      expect(
        poolExpired.state.sectionSubmitted[SectionKind.translation],
        isTrue,
      );
      expect(
        poolExpired.state.sectionElapsed[SectionKind.reading],
        const Millis(3200000),
      );
      expect(
        poolExpired.state.sectionElapsed[SectionKind.translation],
        const Millis(1000000),
      );
      final AttemptSubmittedEvent attempt =
          poolExpired.events.whereType<AttemptSubmittedEvent>().single;
      expect(
        attempt.totalElapsed,
        const Millis(1800000 + 3200000 + 1000000),
      );
    });

    test(
        'PracticeMode unifies Reading+Translation pool elapsed without auto-submitting at 70m',
        () {
      final ExamPaper paper = _buildTestPaper(withListening: false);
      ExamState state = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{
            SectionKind.reading,
            SectionKind.translation,
          },
        ),
      );
      expect(
        ExamReducer.timerPoolLimit(state, SectionKind.reading),
        const Millis(4200000),
      );

      state = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(3000000)),
      ).state;
      state = ExamReducer.reduce(
        state,
        const JumpToSection(SectionKind.translation),
      ).state;
      final ReduceOutput overPool = ExamReducer.reduce(
        state,
        const TickElapsed(Millis(1500000)),
      );

      expect(overPool.state.phase, isA<RunningPhase>());
      expect(
        (overPool.state.phase as RunningPhase).section,
        SectionKind.translation,
      );
      expect(
        ExamReducer.timerPoolElapsed(overPool.state, SectionKind.translation),
        const Millis(4500000),
      );
      expect(
        overPool.state.sectionSubmitted[SectionKind.reading] ?? false,
        isFalse,
      );
      expect(
        overPool.state.sectionSubmitted[SectionKind.translation] ?? false,
        isFalse,
      );
      expect(overPool.events, isEmpty);

      final ExamState readingOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
        ),
      );
      expect(
        ExamReducer.timerPoolLimit(readingOnly, SectionKind.reading),
        const Millis(2400000),
      );
    });

    test(
        'PracticeMode instantReveal marks revealed and emits MistakeRecordedEvent',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
          instantReveal: true,
        ),
      );

      final ReduceOutput wrongPick = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(1), option: 'C'),
      );
      expect(wrongPick.state.revealedQuestions, contains(const QuestionNum(1)));
      expect(wrongPick.events, hasLength(1));
      final MistakeRecordedEvent mistake =
          wrongPick.events.single as MistakeRecordedEvent;
      expect(mistake.section, SectionKind.listening);
      expect(mistake.questionNum, const QuestionNum(1));
      expect(mistake.userAnswer, 'C');
      expect(mistake.correctAnswer, 'A');

      final ReduceOutput rightPick = ExamReducer.reduce(
        wrongPick.state,
        const PickOption(num: QuestionNum(2), option: 'B'),
      );
      expect(rightPick.state.revealedQuestions, contains(const QuestionNum(2)));
      expect(rightPick.events, isEmpty);
    });

    test('PracticeMode RevealPracticeAnswer reveals and records mistake once',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
          instantReveal: false,
        ),
      );

      final ReduceOutput picked = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(26), option: 'balanced'),
      );
      expect(picked.state.revealedQuestions, isEmpty);

      final ReduceOutput revealed = ExamReducer.reduce(
        picked.state,
        const RevealPracticeAnswer(QuestionNum(26)),
      );
      expect(revealed.state.revealedQuestions, contains(const QuestionNum(26)));
      expect(revealed.events, hasLength(1));
      final MistakeRecordedEvent mistake =
          revealed.events.single as MistakeRecordedEvent;
      expect(mistake.section, SectionKind.reading);
      expect(mistake.questionNum, const QuestionNum(26));
      expect(mistake.userAnswer, 'B');
      expect(mistake.correctAnswer, 'A');

      final ReduceOutput revealedAgain = ExamReducer.reduce(
        revealed.state,
        const RevealPracticeAnswer(QuestionNum(26)),
      );
      expect(revealedAgain.events, isEmpty);
    });
  });

  group('ExamController', () {
    test(
        'emits stateStream and events on dispatch, supports restore and dispose',
        () async {
      final ExamPaper paper = _buildTestPaper();
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(
          paper: paper,
          mode: const PracticeMode(
            sections: <SectionKind>{SectionKind.listening},
            instantReveal: true,
          ),
        ),
      );

      final List<ExamState> states = <ExamState>[];
      final List<ExamEvent> events = <ExamEvent>[];
      final stateSub = controller.stateStream.listen(states.add);
      final eventSub = controller.events.listen(events.add);

      controller.dispatch(const PickOption(num: QuestionNum(1), option: 'D'));
      controller.dispatch(const SubmitAttempt());
      await Future<void>.delayed(Duration.zero);

      expect(states, hasLength(2));
      expect(controller.phase, isA<GradedPhase>());
      expect(events.whereType<MistakeRecordedEvent>(), isNotEmpty);
      expect(events.whereType<SectionCompletedEvent>(), hasLength(1));
      expect(events.whereType<AttemptSubmittedEvent>(), hasLength(1));

      final ExamState restored = ExamReducer.initialState(paper: paper);
      controller.restore(restored);
      await Future<void>.delayed(Duration.zero);

      expect(controller.state, restored);
      expect(controller.phase, isA<RunningPhase>());

      await stateSub.cancel();
      await eventSub.cancel();
      controller.dispose();
    });

    test(
        'ExamController.restore reconciles RunningPhase.elapsed into sectionElapsed',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(paper: paper),
      );

      final ExamState restored = ExamState(
        paper: paper,
        phase: const RunningPhase(
          section: SectionKind.reading,
          activeQuestion: QuestionNum(26),
          elapsed: Millis(9000),
        ),
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.reading: Millis(2000),
        },
      );
      controller.restore(restored);

      expect(
        controller.state.sectionElapsed[SectionKind.reading],
        const Millis(9000),
      );
      controller.dispose();
    });
  });

  group('Regression fixes R1-R6', () {
    test('R1: no out-of-scope or no-audio MistakeRecordedEvents on submit', () {
      final ExamPaper paper = _buildTestPaper();

      final ExamState listeningNoAudio = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
        ),
      );
      final ReduceOutput noAudioSubmit = ExamReducer.reduce(
        listeningNoAudio,
        const SubmitAttempt(),
        hasAudio: false,
      );
      expect(noAudioSubmit.state.phase, isA<GradedPhase>());
      expect(noAudioSubmit.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ExamState clozeOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      final ReduceOutput clozePick = ExamReducer.reduce(
        clozeOnly,
        const PickOption(num: QuestionNum(26), option: 'balanced'),
      );
      final ReduceOutput clozeSubmit = ExamReducer.reduce(
        clozePick.state,
        const SubmitAttempt(),
        hasAudio: true,
      );
      final List<MistakeRecordedEvent> mistakes =
          clozeSubmit.events.whereType<MistakeRecordedEvent>().toList();
      expect(
        mistakes.map((MistakeRecordedEvent e) => e.questionNum).toList(),
        const <QuestionNum>[QuestionNum(26), QuestionNum(27)],
      );
      expect(
        mistakes.every(
            (MistakeRecordedEvent e) => e.section == SectionKind.reading),
        isTrue,
      );
    });

    test(
        'R2: SubmitAttempt is idempotent for submitted and out-of-order sections',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(paper: paper);

      final ReduceOutput firstSubmit = ExamReducer.reduce(
        start,
        const SubmitAttempt(section: SectionKind.writing),
      );
      expect(firstSubmit.state.sectionSubmitted[SectionKind.writing], isTrue);
      expect(
          firstSubmit.events.whereType<SectionCompletedEvent>(), hasLength(1));

      final ReduceOutput duplicateSubmit = ExamReducer.reduce(
        firstSubmit.state,
        const SubmitAttempt(section: SectionKind.writing),
      );
      expect(identical(duplicateSubmit.state, firstSubmit.state), isTrue);
      expect(duplicateSubmit.events, isEmpty);

      final ExamState readingOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
        ),
      );
      final ReduceOutput outOfOrder = ExamReducer.reduce(
        readingOnly,
        const SubmitAttempt(section: SectionKind.writing),
      );
      expect(identical(outOfOrder.state, readingOnly), isTrue);
      expect(outOfOrder.events, isEmpty);
    });

    test(
        'R3: no duplicate MistakeRecordedEvents across instantReveal and SubmitAttempt',
        () {
      final ExamPaper paper = _buildTestPaper();

      final ExamState listenStart = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
          instantReveal: true,
        ),
      );
      final ReduceOutput listenFirstWrong = ExamReducer.reduce(
        listenStart,
        const PickOption(num: QuestionNum(1), option: 'C'),
      );
      expect(listenFirstWrong.events.whereType<MistakeRecordedEvent>(),
          hasLength(1));

      final ReduceOutput listenSecondWrong = ExamReducer.reduce(
        listenFirstWrong.state,
        const PickOption(num: QuestionNum(1), option: 'D'),
      );
      expect(
          listenSecondWrong.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ReduceOutput listenSubmit = ExamReducer.reduce(
        listenSecondWrong.state,
        const SubmitAttempt(),
      );
      final List<MistakeRecordedEvent> listenSubmitMistakes =
          listenSubmit.events.whereType<MistakeRecordedEvent>().toList();
      expect(
        listenSubmitMistakes.map((MistakeRecordedEvent e) => e.questionNum),
        const <QuestionNum>[QuestionNum(2)],
      );

      final ExamState readingStart = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          instantReveal: true,
        ),
      );
      final ReduceOutput cloze1 = ExamReducer.reduce(
        readingStart,
        const PickOption(num: QuestionNum(26), option: 'balanced'),
      );
      expect(cloze1.events.whereType<MistakeRecordedEvent>(), hasLength(1));
      final ReduceOutput cloze2 = ExamReducer.reduce(
        cloze1.state,
        const PickOption(num: QuestionNum(26), option: 'capable'),
      );
      expect(cloze2.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ReduceOutput match1 = ExamReducer.reduce(
        cloze2.state,
        const PickOption(num: QuestionNum(36), option: 'D'),
      );
      expect(match1.events.whereType<MistakeRecordedEvent>(), hasLength(1));
      final ReduceOutput match2 = ExamReducer.reduce(
        match1.state,
        const PickOption(num: QuestionNum(36), option: 'E'),
      );
      expect(match2.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ReduceOutput careful1 = ExamReducer.reduce(
        match2.state,
        const PickOption(num: QuestionNum(46), option: 'C'),
      );
      expect(careful1.events.whereType<MistakeRecordedEvent>(), hasLength(1));
      final ReduceOutput careful2 = ExamReducer.reduce(
        careful1.state,
        const PickOption(num: QuestionNum(46), option: 'D'),
      );
      expect(careful2.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ReduceOutput readingSubmit = ExamReducer.reduce(
        careful2.state,
        const SubmitAttempt(),
      );
      final List<QuestionNum> remainingMistakeNums = readingSubmit.events
          .whereType<MistakeRecordedEvent>()
          .map((MistakeRecordedEvent e) => e.questionNum)
          .toList();
      expect(remainingMistakeNums, isNot(contains(const QuestionNum(26))));
      expect(remainingMistakeNums, isNot(contains(const QuestionNum(36))));
      expect(remainingMistakeNums, isNot(contains(const QuestionNum(46))));
      expect(
        remainingMistakeNums,
        containsAll(const <QuestionNum>[
          QuestionNum(27),
          QuestionNum(37),
          QuestionNum(38),
          QuestionNum(47),
        ]),
      );
    });

    test('R4: PracticeMode.readingSubTypes blocks disallowed subtype commands',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState clozeOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      ).copyWith(
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(36): 'C',
        },
      );

      expect(
        identical(
          ExamReducer.reduce(
            clozeOnly,
            const SelectQuestion(QuestionNum(36)),
          ).state,
          clozeOnly,
        ),
        isTrue,
      );
      expect(
        identical(
          ExamReducer.reduce(
            clozeOnly,
            const PickOption(num: QuestionNum(46), option: 'A'),
          ).state,
          clozeOnly,
        ),
        isTrue,
      );
      expect(
        identical(
          ExamReducer.reduce(
            clozeOnly,
            const ClearQuestionAnswer(QuestionNum(36)),
          ).state,
          clozeOnly,
        ),
        isTrue,
      );
      expect(
        identical(
          ExamReducer.reduce(
            clozeOnly,
            const ClearAllReadingSubSection(ReadingSubType.match),
          ).state,
          clozeOnly,
        ),
        isTrue,
      );
      expect(
        identical(
          ExamReducer.reduce(
            clozeOnly,
            const SelectCarefulPassage(0),
          ).state,
          clozeOnly,
        ),
        isTrue,
      );
      final ReduceOutput revealDisallowed = ExamReducer.reduce(
        clozeOnly,
        const RevealPracticeAnswer(QuestionNum(36)),
      );
      expect(identical(revealDisallowed.state, clozeOnly), isTrue);
      expect(revealDisallowed.events, isEmpty);

      final ExamState matchOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.match},
        ),
      );
      expect(
        identical(
          ExamReducer.reduce(
            matchOnly,
            const SelectClozeBlank(QuestionNum(26)),
          ).state,
          matchOnly,
        ),
        isTrue,
      );
    });

    test('R4b: an empty readingSubTypes set allows every reading subtype', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState allReading = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{},
        ),
      ).copyWith(
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'B',
        },
      );

      final ReduceOutput revealed = ExamReducer.reduce(
        allReading,
        const RevealPracticeAnswer(QuestionNum(26)),
      );

      expect(revealed.state.revealedQuestions, contains(const QuestionNum(26)));
      expect(revealed.events, hasLength(1));
    });

    test('R4c: reveal is limited to the running practice section', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState listeningOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
        ),
      );
      final ReduceOutput crossSection = ExamReducer.reduce(
        listeningOnly,
        const RevealPracticeAnswer(QuestionNum(26)),
      );
      expect(identical(crossSection.state, listeningOnly), isTrue);
      expect(crossSection.events, isEmpty);

      final ExamState readingOnly = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
        ),
      );
      final ReduceOutput wrongQuestion = ExamReducer.reduce(
        readingOnly,
        const RevealPracticeAnswer(QuestionNum(1)),
      );
      expect(identical(wrongQuestion.state, readingOnly), isTrue);
      expect(wrongQuestion.events, isEmpty);
    });

    test('R5: partial reading ranges and word-vs-letter cloze uniqueness', () {
      final ExamPaper paper = _buildTestPaper();
      expect(paper.readingQuestionSubType(const QuestionNum(26)),
          ReadingSubType.cloze);
      expect(paper.readingQuestionSubType(const QuestionNum(28)), isNull);
      expect(paper.readingQuestionSubType(const QuestionNum(39)), isNull);
      expect(paper.readingQuestionSubType(const QuestionNum(48)), isNull);

      final ExamPaper emptyListsPaper = ExamPaper(
        summary: paper.summary,
        writingPrompt: paper.writingPrompt,
        listeningSections: paper.listeningSections,
        cloze: const ClozeSection(
          passage: '',
          blankNums: <QuestionNum>[],
          wordBank: <ClozeWordItem>[],
          minNum: 26,
          maxNum: 35,
        ),
        match: const MatchSection(
          paragraphs: <MatchParagraph>[],
          statements: <MatchStatement>[],
          minNum: 36,
          maxNum: 45,
        ),
        careful: const CarefulSection(
          passages: <CarefulPassage>[],
          minNum: 46,
          maxNum: 55,
        ),
        translationZh: paper.translationZh,
        listeningKeys: paper.listeningKeys,
        readingKeys: paper.readingKeys,
        references: paper.references,
      );
      expect(
        emptyListsPaper.readingQuestionSubType(const QuestionNum(28)),
        ReadingSubType.cloze,
      );
      expect(
        emptyListsPaper.readingQuestionSubType(const QuestionNum(39)),
        ReadingSubType.match,
      );
      expect(
        emptyListsPaper.readingQuestionSubType(const QuestionNum(48)),
        ReadingSubType.careful,
      );

      final ExamState clozeStart = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      expect(
        identical(
          ExamReducer.reduce(
            clozeStart,
            const PickOption(num: QuestionNum(28), option: 'abundant'),
          ).state,
          clozeStart,
        ),
        isTrue,
      );

      final ReduceOutput wordPick = ExamReducer.reduce(
        clozeStart,
        const PickOption(num: QuestionNum(26), option: 'abundant'),
      );
      final ReduceOutput letterDup = ExamReducer.reduce(
        wordPick.state,
        const PickOption(num: QuestionNum(27), option: 'a'),
      );
      expect(
        letterDup.state.readingAnswers.containsKey(const QuestionNum(27)),
        isFalse,
      );
      expect(letterDup.state.status?.code, PracticeStatusCode.clozeWordAlreadyUsed);

      final ReduceOutput letterPick = ExamReducer.reduce(
        clozeStart,
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      final ReduceOutput wordDup = ExamReducer.reduce(
        letterPick.state,
        const PickOption(num: QuestionNum(27), option: 'ABUNDANT'),
      );
      expect(
        wordDup.state.readingAnswers.containsKey(const QuestionNum(27)),
        isFalse,
      );
      expect(wordDup.state.status?.code, PracticeStatusCode.clozeWordAlreadyUsed);
    });

    test(
        'R6: _submitSection reconciles RunningPhase.elapsed into sectionElapsed and totalElapsed',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState state = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening, SectionKind.reading},
        ),
      ).copyWith(
        phase: const RunningPhase(
          section: SectionKind.listening,
          activeQuestion: QuestionNum(1),
          elapsed: Millis(12000),
        ),
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.listening: Millis(3000),
          SectionKind.reading: Millis(5000),
        },
      );

      final ReduceOutput midSubmit = ExamReducer.reduce(
        state,
        const SubmitAttempt(section: SectionKind.reading),
      );
      expect(
        midSubmit.state.sectionElapsed[SectionKind.listening],
        const Millis(12000),
      );
      expect(
        midSubmit.state.sectionElapsed[SectionKind.reading],
        const Millis(5000),
      );

      final ReduceOutput finalSubmit = ExamReducer.reduce(
        midSubmit.state,
        const SubmitAttempt(),
      );
      expect(finalSubmit.state.phase, isA<GradedPhase>());
      expect(
        finalSubmit.state.sectionElapsed[SectionKind.listening],
        const Millis(12000),
      );
      final SectionCompletedEvent completed =
          finalSubmit.events.whereType<SectionCompletedEvent>().single;
      expect(completed.elapsed, const Millis(12000));
      final AttemptSubmittedEvent submitted =
          finalSubmit.events.whereType<AttemptSubmittedEvent>().single;
      expect(submitted.totalElapsed, const Millis(17000));
    });

    test(
        'Listening PickOption and RevealPracticeAnswer reject unknown question numbers',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
          instantReveal: true,
        ),
      );

      final ReduceOutput invalidPick = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(99), option: 'A'),
      );
      expect(identical(invalidPick.state, start), isTrue);
      expect(invalidPick.state.listeningAnswers, isEmpty);
      expect(invalidPick.events, isEmpty);

      final ReduceOutput invalidReveal = ExamReducer.reduce(
        start,
        const RevealPracticeAnswer(QuestionNum(99)),
      );
      expect(identical(invalidReveal.state, start), isTrue);
      expect(invalidReveal.state.revealedQuestions, isEmpty);
      expect(invalidReveal.events, isEmpty);
    });

    test(
        'Submitting non-current section keeps RunningPhase.section and elapsed until current submits',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{
            SectionKind.writing,
            SectionKind.listening,
            SectionKind.reading,
          },
        ),
      );
      expect((start.phase as RunningPhase).section, SectionKind.writing);

      final ReduceOutput ticked = ExamReducer.reduce(
        start,
        const TickElapsed(Millis(4000)),
      );
      expect((ticked.state.phase as RunningPhase).elapsed, const Millis(4000));

      final ReduceOutput listeningSubmit = ExamReducer.reduce(
        ticked.state,
        const SubmitAttempt(section: SectionKind.listening),
      );
      final RunningPhase afterListeningSubmit =
          listeningSubmit.state.phase as RunningPhase;
      expect(afterListeningSubmit.section, SectionKind.writing);
      expect(afterListeningSubmit.elapsed, const Millis(4000));
      expect(listeningSubmit.state.sectionSubmitted[SectionKind.listening],
          isTrue);
      expect(
        listeningSubmit.state.sectionSubmitted[SectionKind.writing] ?? false,
        isFalse,
      );

      final ReduceOutput writingSubmit = ExamReducer.reduce(
        listeningSubmit.state,
        const SubmitAttempt(),
      );
      final RunningPhase afterWritingSubmit =
          writingSubmit.state.phase as RunningPhase;
      expect(afterWritingSubmit.section, SectionKind.reading);
      expect(writingSubmit.state.sectionSubmitted[SectionKind.writing], isTrue);

      final ReduceOutput readingSubmit = ExamReducer.reduce(
        writingSubmit.state,
        const SubmitAttempt(),
      );
      expect(readingSubmit.state.phase, isA<GradedPhase>());
      expect(
        readingSubmit.state.sectionSubmitted[SectionKind.reading],
        isTrue,
      );
    });

    test('StepQuestion spans all reading subtypes when readingSubTypes is empty',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{},
        ),
      );
      expect((start.phase as RunningPhase).activeQuestion, const QuestionNum(26));

      ExamState cursor = start;
      for (final int expectedNum in <int>[27, 36, 37, 38, 46, 47]) {
        cursor = ExamReducer.reduce(cursor, const StepQuestion(1)).state;
        expect(
          (cursor.phase as RunningPhase).activeQuestion,
          QuestionNum(expectedNum),
        );
      }
    });

    test('Cloze uniqueness uses first-wins lookup on duplicate words', () {
      final ExamPaper base = _buildTestPaper();
      final ExamPaper dupPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: const ClozeSection(
          passage: 'One [26] two [27].',
          blankNums: <QuestionNum>[QuestionNum(26), QuestionNum(27)],
          wordBank: <ClozeWordItem>[
            ClozeWordItem(letter: 'A', word: 'dup'),
            ClozeWordItem(letter: 'B', word: 'dup'),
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
        },
        references: base.references,
      );
      final ExamState start = ExamReducer.initialState(
        paper: dupPaper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
          instantReveal: true,
        ),
      );
      final ReduceOutput pickWord = ExamReducer.reduce(
        start,
        const PickOption(num: QuestionNum(26), option: 'dup'),
      );
      expect(pickWord.events.whereType<MistakeRecordedEvent>(), isEmpty);

      final ReduceOutput dupLetterA = ExamReducer.reduce(
        pickWord.state,
        const PickOption(num: QuestionNum(27), option: 'A'),
      );
      expect(dupLetterA.state.status?.code, PracticeStatusCode.clozeWordAlreadyUsed);
      expect(
        dupLetterA.state.readingAnswers.containsKey(const QuestionNum(27)),
        isFalse,
      );
    });

    test('AttemptSubmittedEvent totalElapsed sums only state.sectionOrder', () {
      final ExamPaper paper = _buildTestPaper();
      final ExamState start = ExamReducer.initialState(
        paper: paper,
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.writing},
        ),
      ).copyWith(
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(2500),
          SectionKind.reading: Millis(99000),
        },
      );

      final ReduceOutput submitted = ExamReducer.reduce(
        start,
        const SubmitAttempt(),
      );
      final AttemptSubmittedEvent event =
          submitted.events.whereType<AttemptSubmittedEvent>().single;
      expect(event.totalElapsed, const Millis(2500));
    });

    test('ExamController.restore reconciles PausedVeilPhase.resumeTo.elapsed',
        () {
      final ExamPaper paper = _buildTestPaper();
      final ExamController controller = ExamController();
      addTearDown(controller.dispose);

      final ExamState paused = ExamReducer.initialState(paper: paper).copyWith(
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(1000),
        },
        phase: const PausedVeilPhase(
          resumeTo: RunningPhase(
            section: SectionKind.writing,
            elapsed: Millis(5000),
          ),
        ),
      );

      controller.restore(paused);
      expect(controller.state.sectionElapsed[SectionKind.writing],
          const Millis(5000));
    });
  });
}
