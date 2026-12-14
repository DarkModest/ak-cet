import '../grading/grading.dart';
import '../model/models.dart';

final class ReduceOutput {
  const ReduceOutput({
    required this.state,
    this.events = const <ExamEvent>[],
  });

  final ExamState state;
  final List<ExamEvent> events;
}

abstract final class ExamReducer {
  static const Millis unifiedReadingTranslationLimit = Millis(4200000);

  static const Map<SectionKind, Millis> strictSectionLimits =
      <SectionKind, Millis>{
    SectionKind.writing: Millis(1800000),
    SectionKind.listening: Millis(1500000),
    SectionKind.reading: Millis(2400000),
    SectionKind.translation: Millis(1800000),
  };

  static List<SectionKind> timerPoolFor(SectionKind section) {
    if (section == SectionKind.reading || section == SectionKind.translation) {
      return const <SectionKind>[
        SectionKind.reading,
        SectionKind.translation,
      ];
    }
    return <SectionKind>[section];
  }

  static Millis timerPoolElapsed(ExamState state, SectionKind section) {
    final RunningPhase? running = switch (state.phase) {
      final RunningPhase r => r,
      PausedVeilPhase(:final RunningPhase resumeTo) => resumeTo,
      _ => null,
    };
    int total = 0;
    for (final SectionKind s in timerPoolFor(section)) {
      final int recorded = state.sectionElapsed[s]?.value ?? 0;
      final int current = running != null &&
              running.section == s &&
              running.elapsed.value > recorded
          ? running.elapsed.value
          : recorded;
      total += current;
    }
    return Millis(total);
  }

  static Millis? timerPoolLimit(ExamState state, SectionKind section) {
    if (section == SectionKind.reading || section == SectionKind.translation) {
      if (state.mode is StrictMockMode ||
          (state.sectionOrder.contains(SectionKind.reading) &&
              state.sectionOrder.contains(SectionKind.translation))) {
        return unifiedReadingTranslationLimit;
      }
      return strictSectionLimits[section];
    }
    return strictSectionLimits[section];
  }

  static const List<SectionKind> _canonicalSections = <SectionKind>[
    SectionKind.writing,
    SectionKind.listening,
    SectionKind.reading,
    SectionKind.translation,
  ];

  static const List<ReadingSubType> _canonicalReadingSubTypes =
      <ReadingSubType>[
    ReadingSubType.cloze,
    ReadingSubType.match,
    ReadingSubType.careful,
  ];

  static ExamState initialState({
    required ExamPaper paper,
    SessionMode mode = const StrictMockMode(),
  }) {
    final List<SectionKind> sectionOrder = _computeSectionOrder(paper, mode);
    final ReadingSubType activeSubType = _initialReadingSubType(paper, mode);
    final SectionKind firstSection = sectionOrder.first;
    final QuestionNum? selectedMatch = activeSubType == ReadingSubType.match
        ? _firstMatchQuestion(paper)
        : null;
    final QuestionNum? activeQuestion = _defaultQuestionForSection(
      paper: paper,
      section: firstSection,
      readingSubType: activeSubType,
      carefulPassage: 0,
      readingAnswers: const <QuestionNum, String>{},
    );

    return ExamState(
      paper: paper,
      mode: mode,
      phase: RunningPhase(
        section: firstSection,
        activeQuestion: activeQuestion,
      ),
      sectionOrder: sectionOrder,
      activeReadingSubType: activeSubType,
      selectedMatchQuestion: selectedMatch,
    );
  }

  static ReduceOutput reduce(
    ExamState state,
    ExamCommand command, {
    bool hasAudio = true,
    Map<QuestionNum, String> userListeningKeys = const <QuestionNum, String>{},
    Map<QuestionNum, String> userReadingKeys = const <QuestionNum, String>{},
  }) {
    final ExamPaper? paper = state.paper;
    if (paper == null) {
      return ReduceOutput(state: state);
    }

    switch (state.phase) {
      case PausedVeilPhase(:final RunningPhase resumeTo):
        if (command is TogglePauseVeil) {
          return ReduceOutput(state: state.copyWith(phase: resumeTo));
        }
        return ReduceOutput(state: state);
      case LibraryPhase() || GradedPhase():
        return ReduceOutput(state: state);
      case final RunningPhase running:
        return _reduceRunning(
          state: state,
          paper: paper,
          running: running,
          command: command,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
    }
  }

  static ReduceOutput _reduceRunning({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required ExamCommand command,
    required bool hasAudio,
    required Map<QuestionNum, String> userListeningKeys,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    switch (command) {
      case TogglePauseVeil():
        return ReduceOutput(
          state: state.copyWith(phase: PausedVeilPhase(resumeTo: running)),
        );
      case AudioControl():
        return ReduceOutput(state: state);
      case SelectQuestion(:final QuestionNum num):
        return ReduceOutput(
          state: _selectQuestion(state, paper, running, num),
        );
      case StepQuestion(:final int delta):
        return ReduceOutput(
          state: _stepQuestion(state, paper, running, delta),
        );
      case PickOption(:final QuestionNum num, :final String option):
        return _pickOption(
          state: state,
          paper: paper,
          running: running,
          num: num,
          option: option,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
      case ToggleEliminate(:final QuestionNum num, :final String option):
        return ReduceOutput(
          state: _toggleEliminate(state, num, option),
        );
      case ClearQuestionAnswer(:final QuestionNum num):
        return ReduceOutput(
          state: _clearQuestionAnswer(state, paper, running, num),
        );
      case ClearAllReadingSubSection(:final ReadingSubType subType):
        return ReduceOutput(
          state: _clearAllReadingSubSection(state, paper, running, subType),
        );
      case ToggleFlag(:final QuestionNum num):
        return ReduceOutput(state: _toggleFlag(state, num));
      case JumpToSection(:final SectionKind section):
        return ReduceOutput(
          state: _jumpToSection(state, paper, section),
        );
      case SwitchReadingSubType(:final ReadingSubType subType):
        return ReduceOutput(
          state: _switchReadingSubType(state, paper, running, subType),
        );
      case SelectClozeBlank(:final QuestionNum num):
        return ReduceOutput(
          state: _selectClozeBlank(state, paper, running, num),
        );
      case SelectCarefulPassage(:final int passageIndex):
        return ReduceOutput(
          state: _selectCarefulPassage(state, paper, running, passageIndex),
        );
      case UpdateDraftText(:final SectionKind section, :final String text):
        return ReduceOutput(
          state: _updateDraftText(state, running, section, text),
        );
      case TickElapsed(:final Millis delta):
        return _tickElapsed(
          state: state,
          paper: paper,
          running: running,
          delta: delta,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
      case RevealPracticeAnswer(:final QuestionNum num):
        return _revealPracticeAnswer(
          state: state,
          paper: paper,
          running: running,
          num: num,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
      case SubmitAttempt(:final SectionKind? section):
        return _submitSection(
          state: state,
          paper: paper,
          running: running,
          targetSection: section ?? running.section,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
    }
  }

  static List<SectionKind> _computeSectionOrder(
    ExamPaper paper,
    SessionMode mode,
  ) {
    if (mode is PracticeMode) {
      final List<SectionKind> selected = <SectionKind>[
        for (final SectionKind s in _canonicalSections)
          if (mode.sections.contains(s)) s,
      ];
      if (selected.isNotEmpty) {
        return selected;
      }
    }
    return <SectionKind>[
      SectionKind.writing,
      if (paper.hasListening) SectionKind.listening,
      SectionKind.reading,
      SectionKind.translation,
    ];
  }

  static ReadingSubType _initialReadingSubType(
    ExamPaper paper,
    SessionMode mode,
  ) {
    final Set<ReadingSubType>? allowed =
        mode is PracticeMode ? mode.readingSubTypes : null;

    for (final ReadingSubType subType in _canonicalReadingSubTypes) {
      if (allowed != null && !allowed.contains(subType)) {
        continue;
      }
      if (_hasReadingSubType(paper, subType)) {
        return subType;
      }
    }

    if (allowed != null) {
      for (final ReadingSubType subType in _canonicalReadingSubTypes) {
        if (allowed.contains(subType)) {
          return subType;
        }
      }
    }

    for (final ReadingSubType subType in _canonicalReadingSubTypes) {
      if (_hasReadingSubType(paper, subType)) {
        return subType;
      }
    }

    return ReadingSubType.cloze;
  }

  static bool _isReadingSubTypeAllowed(
    ExamState state,
    ReadingSubType subType,
  ) {
    final SessionMode mode = state.mode;
    return mode is! PracticeMode ||
        mode.readingSubTypes.isEmpty ||
        mode.readingSubTypes.contains(subType);
  }

  static bool _hasReadingSubType(ExamPaper paper, ReadingSubType subType) {
    switch (subType) {
      case ReadingSubType.cloze:
        final ClozeSection? cloze = paper.cloze;
        return cloze != null && cloze.blankNums.isNotEmpty;
      case ReadingSubType.match:
        final MatchSection? match = paper.match;
        return match != null && match.statements.isNotEmpty;
      case ReadingSubType.careful:
        final CarefulSection? careful = paper.careful;
        return careful != null && careful.passages.isNotEmpty;
    }
  }

  static List<QuestionNum> _sortedMatchNums(ExamPaper paper) {
    final MatchSection? match = paper.match;
    if (match == null || match.statements.isEmpty) {
      return const <QuestionNum>[];
    }
    final List<QuestionNum> nums = <QuestionNum>[
      for (final MatchStatement s in match.statements) s.num,
    ];
    nums.sort((QuestionNum a, QuestionNum b) => a.value.compareTo(b.value));
    return nums;
  }

  static QuestionNum? _firstMatchQuestion(ExamPaper paper) {
    final List<QuestionNum> nums = _sortedMatchNums(paper);
    return nums.isEmpty ? null : nums.first;
  }

  static QuestionNum? _firstUnansweredMatch(
    ExamPaper paper,
    Map<QuestionNum, String> readingAnswers,
  ) {
    for (final QuestionNum q in _sortedMatchNums(paper)) {
      if (!_isAnswered(readingAnswers[q])) {
        return q;
      }
    }
    return null;
  }

  static QuestionNum? _nextUnansweredMatch(
    ExamPaper paper,
    Map<QuestionNum, String> readingAnswers, {
    required QuestionNum afterNum,
  }) {
    final List<QuestionNum> nums = _sortedMatchNums(paper);
    if (nums.isEmpty) {
      return null;
    }
    final int idx = nums.indexOf(afterNum);
    for (int offset = 1; offset <= nums.length; offset++) {
      final QuestionNum candidate = nums[(idx + offset) % nums.length];
      if (!_isAnswered(readingAnswers[candidate])) {
        return candidate;
      }
    }
    return null;
  }

  static QuestionNum? _defaultQuestionForSection({
    required ExamPaper paper,
    required SectionKind section,
    required ReadingSubType readingSubType,
    required int carefulPassage,
    required Map<QuestionNum, String> readingAnswers,
  }) {
    switch (section) {
      case SectionKind.writing || SectionKind.translation:
        return null;
      case SectionKind.listening:
        final List<McqQuestion> qs = paper.listeningQuestions;
        return qs.isEmpty ? null : qs.first.num;
      case SectionKind.reading:
        switch (readingSubType) {
          case ReadingSubType.cloze:
            final ClozeSection? cloze = paper.cloze;
            if (cloze == null || cloze.blankNums.isEmpty) {
              return null;
            }
            return cloze.blankNums.first;
          case ReadingSubType.match:
            return _firstUnansweredMatch(paper, readingAnswers) ??
                _firstMatchQuestion(paper);
          case ReadingSubType.careful:
            final CarefulSection? careful = paper.careful;
            if (careful == null || careful.passages.isEmpty) {
              return null;
            }
            final int clamped =
                carefulPassage.clamp(0, careful.passages.length - 1);
            final List<McqQuestion> qs = careful.passages[clamped].questions;
            return qs.isEmpty ? null : qs.first.num;
        }
    }
  }

  static bool _isAnswered(String? value) =>
      value != null && value.trim().isNotEmpty;

  static int? _carefulPassageIndexForQuestion(
    ExamPaper paper,
    QuestionNum num,
  ) {
    final CarefulSection? careful = paper.careful;
    if (careful == null) {
      return null;
    }
    for (int i = 0; i < careful.passages.length; i++) {
      for (final McqQuestion q in careful.passages[i].questions) {
        if (q.num == num) {
          return i;
        }
      }
    }
    return null;
  }

  static ExamState _selectQuestion(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    QuestionNum num,
  ) {
    switch (running.section) {
      case SectionKind.writing || SectionKind.translation:
        return state;
      case SectionKind.listening:
        final bool exists =
            paper.listeningQuestions.any((McqQuestion q) => q.num == num);
        if (!exists) {
          return state;
        }
        return state.copyWith(
          phase: RunningPhase(
            section: running.section,
            activeQuestion: num,
            activeCarefulPassage: running.activeCarefulPassage,
            elapsed: running.elapsed,
          ),
        );
      case SectionKind.reading:
        final ReadingSubType? subType = paper.readingQuestionSubType(num);
        if (subType == null || !_isReadingSubTypeAllowed(state, subType)) {
          return state;
        }
        switch (subType) {
          case ReadingSubType.cloze:
            return state.copyWith(
              activeReadingSubType: ReadingSubType.cloze,
              selectedClozeBlank: num,
              phase: RunningPhase(
                section: running.section,
                activeQuestion: num,
                activeCarefulPassage: running.activeCarefulPassage,
                elapsed: running.elapsed,
              ),
              statusMessage: null,
              statusIsWarning: false,
            );
          case ReadingSubType.match:
            return state.copyWith(
              activeReadingSubType: ReadingSubType.match,
              selectedMatchQuestion: num,
              phase: RunningPhase(
                section: running.section,
                activeQuestion: num,
                activeCarefulPassage: running.activeCarefulPassage,
                elapsed: running.elapsed,
              ),
              statusMessage: null,
              statusIsWarning: false,
            );
          case ReadingSubType.careful:
            final int passageIdx =
                _carefulPassageIndexForQuestion(paper, num) ??
                    running.activeCarefulPassage;
            return state.copyWith(
              activeReadingSubType: ReadingSubType.careful,
              activeCarefulPassage: passageIdx,
              phase: RunningPhase(
                section: running.section,
                activeQuestion: num,
                activeCarefulPassage: passageIdx,
                elapsed: running.elapsed,
              ),
              statusMessage: null,
              statusIsWarning: false,
            );
        }
    }
  }

  static List<QuestionNum> _sectionQuestionNums(
    ExamState state,
    ExamPaper paper,
    SectionKind section,
  ) {
    switch (section) {
      case SectionKind.writing || SectionKind.translation:
        return const <QuestionNum>[];
      case SectionKind.listening:
        return <QuestionNum>[
          for (final McqQuestion q in paper.listeningQuestions) q.num,
        ];
      case SectionKind.reading:
        final SessionMode mode = state.mode;
        final Set<ReadingSubType>? allowed =
            mode is PracticeMode ? mode.readingSubTypes : null;
        final List<QuestionNum> result = <QuestionNum>[];
        if ((allowed == null || allowed.contains(ReadingSubType.cloze)) &&
            paper.cloze != null) {
          result.addAll(paper.cloze!.blankNums);
        }
        if ((allowed == null || allowed.contains(ReadingSubType.match)) &&
            paper.match != null) {
          result.addAll(_sortedMatchNums(paper));
        }
        if ((allowed == null || allowed.contains(ReadingSubType.careful)) &&
            paper.careful != null) {
          for (final CarefulPassage p in paper.careful!.passages) {
            for (final McqQuestion q in p.questions) {
              result.add(q.num);
            }
          }
        }
        return result;
    }
  }

  static ExamState _stepQuestion(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    int delta,
  ) {
    if (delta == 0) {
      return state;
    }
    final List<QuestionNum> nums =
        _sectionQuestionNums(state, paper, running.section);
    if (nums.isEmpty) {
      return state;
    }
    final QuestionNum? active = running.activeQuestion;
    final int currentIndex = active == null ? -1 : nums.indexOf(active);
    final int nextIndex = currentIndex == -1
        ? (delta > 0 ? 0 : nums.length - 1)
        : (currentIndex + delta).clamp(0, nums.length - 1);
    return _selectQuestion(state, paper, running, nums[nextIndex]);
  }

  static ReduceOutput _pickOption({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required QuestionNum num,
    required String option,
    required bool hasAudio,
    required Map<QuestionNum, String> userListeningKeys,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final String trimmed = option.trim();
    if (trimmed.isEmpty) {
      return ReduceOutput(state: state);
    }

    switch (running.section) {
      case SectionKind.writing || SectionKind.translation:
        return ReduceOutput(state: state);
      case SectionKind.listening:
        if (!paper.listeningQuestions.any((McqQuestion q) => q.num == num)) {
          return ReduceOutput(state: state);
        }
        final String normalized = trimmed.toUpperCase();
        final Map<QuestionNum, String> nextAnswers =
            Map<QuestionNum, String>.of(state.listeningAnswers)
              ..[num] = normalized;
        ExamState nextState = state.copyWith(
          listeningAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
          phase: RunningPhase(
            section: running.section,
            activeQuestion: num,
            activeCarefulPassage: running.activeCarefulPassage,
            elapsed: running.elapsed,
          ),
          statusMessage: null,
          statusIsWarning: false,
        );
        final List<ExamEvent> events = <ExamEvent>[];
        final SessionMode mode = state.mode;
        if (mode is PracticeMode && mode.instantReveal) {
          final bool alreadyRevealed = state.revealedQuestions.contains(num);
          nextState = _markRevealed(nextState, num);
          if (!alreadyRevealed && hasAudio) {
            final MistakeRecordedEvent? mistake = _checkListeningMistake(
              paper: paper,
              num: num,
              userAnswer: normalized,
              userListeningKeys: userListeningKeys,
            );
            if (mistake != null) {
              events.add(mistake);
            }
          }
        }
        return ReduceOutput(state: nextState, events: events);

      case SectionKind.reading:
        final ReadingSubType? subType = paper.readingQuestionSubType(num);
        if (subType == null || !_isReadingSubTypeAllowed(state, subType)) {
          return ReduceOutput(state: state);
        }
        switch (subType) {
          case ReadingSubType.cloze:
            return _pickClozeOption(
              state: state,
              paper: paper,
              running: running,
              num: num,
              value: trimmed,
              userReadingKeys: userReadingKeys,
            );
          case ReadingSubType.match:
            return _pickMatchOption(
              state: state,
              paper: paper,
              running: running,
              num: num,
              letter: trimmed.toUpperCase(),
              userReadingKeys: userReadingKeys,
            );
          case ReadingSubType.careful:
            return _pickCarefulOption(
              state: state,
              paper: paper,
              running: running,
              num: num,
              letter: trimmed.toUpperCase(),
              userReadingKeys: userReadingKeys,
            );
        }
    }
  }

  static String _normalizeClozeToken(ClozeSection cloze, String raw) {
    final String upper = raw.trim().toUpperCase();
    if (upper.isEmpty) {
      return '';
    }
    for (final ClozeWordItem item in cloze.wordBank) {
      if (item.letter.trim().toUpperCase() == upper ||
          item.word.trim().toUpperCase() == upper) {
        return item.letter.trim().toUpperCase();
      }
    }
    return upper;
  }

  static ReduceOutput _pickClozeOption({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required QuestionNum num,
    required String value,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final ClozeSection? cloze = paper.cloze;
    if (cloze == null ||
        (cloze.blankNums.isNotEmpty && !cloze.blankNums.contains(num))) {
      return ReduceOutput(state: state);
    }
    final String normalizedValue = _normalizeClozeToken(cloze, value);
    for (final QuestionNum blank in cloze.blankNums) {
      if (blank == num) {
        continue;
      }
      final String existing =
          _normalizeClozeToken(cloze, state.readingAnswers[blank] ?? '');
      if (existing.isNotEmpty && existing == normalizedValue) {
        return ReduceOutput(
          state: state.copyWith(
            statusMessage: '词「$value」已用于第 ${blank.value} 空，请先清除或换一个词。',
            statusIsWarning: true,
          ),
        );
      }
    }

    final Map<QuestionNum, String> nextAnswers =
        Map<QuestionNum, String>.of(state.readingAnswers)..[num] = value;
    ExamState nextState = state.copyWith(
      readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
      activeReadingSubType: ReadingSubType.cloze,
      selectedClozeBlank: null,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: num,
        activeCarefulPassage: running.activeCarefulPassage,
        elapsed: running.elapsed,
      ),
      statusMessage: null,
      statusIsWarning: false,
    );

    final List<ExamEvent> events = <ExamEvent>[];
    final SessionMode mode = state.mode;
    if (mode is PracticeMode && mode.instantReveal) {
      final bool alreadyRevealed = state.revealedQuestions.contains(num);
      nextState = _markRevealed(nextState, num);
      if (!alreadyRevealed) {
        final MistakeRecordedEvent? mistake = _checkReadingMistake(
          paper: paper,
          num: num,
          userAnswer: value,
          subType: ReadingSubType.cloze,
          userReadingKeys: userReadingKeys,
        );
        if (mistake != null) {
          events.add(mistake);
        }
      }
    }
    return ReduceOutput(state: nextState, events: events);
  }

  static ReduceOutput _pickMatchOption({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required QuestionNum num,
    required String letter,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final Map<QuestionNum, String> nextAnswers =
        Map<QuestionNum, String>.of(state.readingAnswers)..[num] = letter;
    final QuestionNum? nextMatch = _nextUnansweredMatch(
      paper,
      nextAnswers,
      afterNum: num,
    );
    final String status = nextMatch != null
        ? '${num.value} → $letter，已选中 ${nextMatch.value}'
        : '${num.value} → $letter，全部题目已匹配';

    ExamState nextState = state.copyWith(
      readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
      activeReadingSubType: ReadingSubType.match,
      selectedMatchQuestion: nextMatch,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: nextMatch ?? num,
        activeCarefulPassage: running.activeCarefulPassage,
        elapsed: running.elapsed,
      ),
      statusMessage: status,
      statusIsWarning: false,
    );

    final List<ExamEvent> events = <ExamEvent>[];
    final SessionMode mode = state.mode;
    if (mode is PracticeMode && mode.instantReveal) {
      final bool alreadyRevealed = state.revealedQuestions.contains(num);
      nextState = _markRevealed(nextState, num);
      if (!alreadyRevealed) {
        final MistakeRecordedEvent? mistake = _checkReadingMistake(
          paper: paper,
          num: num,
          userAnswer: letter,
          subType: ReadingSubType.match,
          userReadingKeys: userReadingKeys,
        );
        if (mistake != null) {
          events.add(mistake);
        }
      }
    }
    return ReduceOutput(state: nextState, events: events);
  }

  static ReduceOutput _pickCarefulOption({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required QuestionNum num,
    required String letter,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final String current =
        (state.readingAnswers[num] ?? '').trim().toUpperCase();
    final bool deselect = current == letter;
    final Map<QuestionNum, String> nextAnswers =
        Map<QuestionNum, String>.of(state.readingAnswers);
    if (deselect) {
      nextAnswers.remove(num);
    } else {
      nextAnswers[num] = letter;
    }
    final int passageIdx = _carefulPassageIndexForQuestion(paper, num) ??
        running.activeCarefulPassage;

    ExamState nextState = state.copyWith(
      readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
      activeReadingSubType: ReadingSubType.careful,
      activeCarefulPassage: passageIdx,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: num,
        activeCarefulPassage: passageIdx,
        elapsed: running.elapsed,
      ),
      statusMessage: null,
      statusIsWarning: false,
    );

    final List<ExamEvent> events = <ExamEvent>[];
    final SessionMode mode = state.mode;
    if (!deselect && mode is PracticeMode && mode.instantReveal) {
      final bool alreadyRevealed = state.revealedQuestions.contains(num);
      nextState = _markRevealed(nextState, num);
      if (!alreadyRevealed) {
        final MistakeRecordedEvent? mistake = _checkReadingMistake(
          paper: paper,
          num: num,
          userAnswer: letter,
          subType: ReadingSubType.careful,
          userReadingKeys: userReadingKeys,
        );
        if (mistake != null) {
          events.add(mistake);
        }
      }
    }
    return ReduceOutput(state: nextState, events: events);
  }

  static ExamState _toggleEliminate(
    ExamState state,
    QuestionNum num,
    String option,
  ) {
    final String normalized = option.trim().toUpperCase();
    if (normalized.isEmpty) {
      return state;
    }
    final Map<QuestionNum, Set<String>> nextElims =
        Map<QuestionNum, Set<String>>.of(state.eliminations);
    final Set<String> current =
        Set<String>.of(nextElims[num] ?? const <String>{});
    if (!current.remove(normalized)) {
      current.add(normalized);
    }
    if (current.isEmpty) {
      nextElims.remove(num);
    } else {
      nextElims[num] = Set<String>.unmodifiable(current);
    }
    return state.copyWith(
      eliminations: Map<QuestionNum, Set<String>>.unmodifiable(nextElims),
    );
  }

  static ExamState _clearQuestionAnswer(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    QuestionNum num,
  ) {
    switch (running.section) {
      case SectionKind.writing || SectionKind.translation:
        return state;
      case SectionKind.listening:
        if (!state.listeningAnswers.containsKey(num)) {
          return state;
        }
        final Map<QuestionNum, String> nextAnswers =
            Map<QuestionNum, String>.of(state.listeningAnswers)..remove(num);
        return state.copyWith(
          listeningAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
        );
      case SectionKind.reading:
        final ReadingSubType? subType = paper.readingQuestionSubType(num);
        if (subType == null || !_isReadingSubTypeAllowed(state, subType)) {
          return state;
        }
        final Map<QuestionNum, String> nextAnswers =
            Map<QuestionNum, String>.of(state.readingAnswers)..remove(num);
        switch (subType) {
          case ReadingSubType.cloze:
            return state.copyWith(
              readingAnswers:
                  Map<QuestionNum, String>.unmodifiable(nextAnswers),
              activeReadingSubType: ReadingSubType.cloze,
              selectedClozeBlank: num,
              phase: RunningPhase(
                section: running.section,
                activeQuestion: num,
                activeCarefulPassage: running.activeCarefulPassage,
                elapsed: running.elapsed,
              ),
              statusMessage: null,
              statusIsWarning: false,
            );
          case ReadingSubType.match:
            return state.copyWith(
              readingAnswers:
                  Map<QuestionNum, String>.unmodifiable(nextAnswers),
              activeReadingSubType: ReadingSubType.match,
              selectedMatchQuestion: num,
              phase: RunningPhase(
                section: running.section,
                activeQuestion: num,
                activeCarefulPassage: running.activeCarefulPassage,
                elapsed: running.elapsed,
              ),
              statusMessage: null,
              statusIsWarning: false,
            );
          case ReadingSubType.careful:
            return state.copyWith(
              readingAnswers:
                  Map<QuestionNum, String>.unmodifiable(nextAnswers),
              statusMessage: null,
              statusIsWarning: false,
            );
        }
    }
  }

  static ExamState _clearAllReadingSubSection(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    ReadingSubType subType,
  ) {
    if (running.section != SectionKind.reading ||
        !_isReadingSubTypeAllowed(state, subType)) {
      return state;
    }
    final Map<QuestionNum, String> nextAnswers =
        Map<QuestionNum, String>.of(state.readingAnswers);
    switch (subType) {
      case ReadingSubType.cloze:
        final ClozeSection? cloze = paper.cloze;
        if (cloze != null) {
          for (final QuestionNum num in cloze.blankNums) {
            nextAnswers.remove(num);
          }
        }
        return state.copyWith(
          readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
          selectedClozeBlank: null,
          statusMessage: null,
          statusIsWarning: false,
        );
      case ReadingSubType.match:
        final List<QuestionNum> matchNums = _sortedMatchNums(paper);
        for (final QuestionNum num in matchNums) {
          nextAnswers.remove(num);
        }
        final QuestionNum? firstMatch =
            matchNums.isEmpty ? null : matchNums.first;
        return state.copyWith(
          readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
          selectedMatchQuestion: firstMatch,
          phase: running.section == SectionKind.reading &&
                  state.activeReadingSubType == ReadingSubType.match
              ? RunningPhase(
                  section: running.section,
                  activeQuestion: firstMatch,
                  activeCarefulPassage: running.activeCarefulPassage,
                  elapsed: running.elapsed,
                )
              : running,
          statusMessage: null,
          statusIsWarning: false,
        );
      case ReadingSubType.careful:
        final CarefulSection? careful = paper.careful;
        if (careful != null) {
          for (final CarefulPassage p in careful.passages) {
            for (final McqQuestion q in p.questions) {
              nextAnswers.remove(q.num);
            }
          }
        }
        return state.copyWith(
          readingAnswers: Map<QuestionNum, String>.unmodifiable(nextAnswers),
          statusMessage: null,
          statusIsWarning: false,
        );
    }
  }

  static ExamState _toggleFlag(ExamState state, QuestionNum num) {
    final Set<QuestionNum> nextFlags =
        Set<QuestionNum>.of(state.flaggedQuestions);
    if (!nextFlags.remove(num)) {
      nextFlags.add(num);
    }
    return state.copyWith(
      flaggedQuestions: Set<QuestionNum>.unmodifiable(nextFlags),
    );
  }

  static ExamState _jumpToSection(
    ExamState state,
    ExamPaper paper,
    SectionKind section,
  ) {
    if (!state.sectionOrder.contains(section)) {
      return state;
    }
    if (state.mode is StrictMockMode &&
        (state.sectionSubmitted[section] ?? false)) {
      return state;
    }

    final Millis elapsed = state.sectionElapsed[section] ?? const Millis(0);
    final QuestionNum? activeQuestion = _defaultQuestionForSection(
      paper: paper,
      section: section,
      readingSubType: state.activeReadingSubType,
      carefulPassage: state.activeCarefulPassage,
      readingAnswers: state.readingAnswers,
    );
    final QuestionNum? selectedMatch = section == SectionKind.reading &&
            state.activeReadingSubType == ReadingSubType.match
        ? (state.selectedMatchQuestion ??
            _firstUnansweredMatch(paper, state.readingAnswers) ??
            _firstMatchQuestion(paper))
        : state.selectedMatchQuestion;

    return state.copyWith(
      phase: RunningPhase(
        section: section,
        activeQuestion: activeQuestion,
        activeCarefulPassage: state.activeCarefulPassage,
        elapsed: elapsed,
      ),
      selectedMatchQuestion: selectedMatch,
      statusMessage: null,
      statusIsWarning: false,
    );
  }

  static ExamState _switchReadingSubType(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    ReadingSubType subType,
  ) {
    if (running.section != SectionKind.reading ||
        !_isReadingSubTypeAllowed(state, subType) ||
        !_hasReadingSubType(paper, subType)) {
      return state;
    }

    QuestionNum? nextMatch = state.selectedMatchQuestion;
    int nextPassage = state.activeCarefulPassage;
    if (subType == ReadingSubType.match) {
      nextMatch = nextMatch != null &&
              paper.readingQuestionSubType(nextMatch) == ReadingSubType.match
          ? nextMatch
          : (_firstUnansweredMatch(paper, state.readingAnswers) ??
              _firstMatchQuestion(paper));
    } else if (subType == ReadingSubType.careful && paper.careful != null) {
      nextPassage = nextPassage.clamp(0, paper.careful!.passages.length - 1);
    }

    final QuestionNum? activeQuestion = _defaultQuestionForSection(
      paper: paper,
      section: SectionKind.reading,
      readingSubType: subType,
      carefulPassage: nextPassage,
      readingAnswers: state.readingAnswers,
    );

    return state.copyWith(
      activeReadingSubType: subType,
      selectedMatchQuestion: nextMatch,
      activeCarefulPassage: nextPassage,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: subType == ReadingSubType.cloze
            ? (state.selectedClozeBlank ?? activeQuestion)
            : (subType == ReadingSubType.match ? nextMatch : activeQuestion),
        activeCarefulPassage: nextPassage,
        elapsed: running.elapsed,
      ),
      statusMessage: null,
      statusIsWarning: false,
    );
  }

  static ExamState _selectClozeBlank(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    QuestionNum num,
  ) {
    if (running.section != SectionKind.reading ||
        !_isReadingSubTypeAllowed(state, ReadingSubType.cloze)) {
      return state;
    }
    final ClozeSection? cloze = paper.cloze;
    if (cloze == null || !cloze.blankNums.contains(num)) {
      return state;
    }
    final QuestionNum? nextBlank = state.selectedClozeBlank == num ? null : num;
    return state.copyWith(
      activeReadingSubType: ReadingSubType.cloze,
      selectedClozeBlank: nextBlank,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: num,
        activeCarefulPassage: running.activeCarefulPassage,
        elapsed: running.elapsed,
      ),
      statusMessage: null,
      statusIsWarning: false,
    );
  }

  static ExamState _selectCarefulPassage(
    ExamState state,
    ExamPaper paper,
    RunningPhase running,
    int passageIndex,
  ) {
    if (running.section != SectionKind.reading ||
        !_isReadingSubTypeAllowed(state, ReadingSubType.careful)) {
      return state;
    }
    final CarefulSection? careful = paper.careful;
    if (careful == null ||
        passageIndex < 0 ||
        passageIndex >= careful.passages.length) {
      return state;
    }
    final List<McqQuestion> qs = careful.passages[passageIndex].questions;
    final QuestionNum? firstQ = qs.isEmpty ? null : qs.first.num;
    return state.copyWith(
      activeReadingSubType: ReadingSubType.careful,
      activeCarefulPassage: passageIndex,
      phase: RunningPhase(
        section: running.section,
        activeQuestion: firstQ,
        activeCarefulPassage: passageIndex,
        elapsed: running.elapsed,
      ),
      statusMessage: null,
      statusIsWarning: false,
    );
  }

  static ExamState _updateDraftText(
    ExamState state,
    RunningPhase running,
    SectionKind section,
    String text,
  ) {
    if (section != running.section) {
      return state;
    }
    switch (section) {
      case SectionKind.writing:
        return state.copyWith(writingDraft: text);
      case SectionKind.translation:
        return state.copyWith(translationDraft: text);
      case SectionKind.listening || SectionKind.reading:
        return state;
    }
  }

  static ReduceOutput _tickElapsed({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required Millis delta,
    required bool hasAudio,
    required Map<QuestionNum, String> userListeningKeys,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    if (delta.value <= 0) {
      return ReduceOutput(state: state);
    }
    final SectionKind section = running.section;
    final int recordedMs = state.sectionElapsed[section]?.value ?? 0;
    final int prevMs =
        running.elapsed.value > recordedMs ? running.elapsed.value : recordedMs;
    final Millis prevElapsed = Millis(prevMs);
    Millis nextElapsed = Millis(prevElapsed.value + delta.value);
    final Millis? poolLimit =
        state.mode is StrictMockMode ? timerPoolLimit(state, section) : null;
    bool limitReached = false;
    if (poolLimit != null) {
      int otherPoolMs = 0;
      for (final SectionKind s in timerPoolFor(section)) {
        if (s != section) {
          otherPoolMs += state.sectionElapsed[s]?.value ?? 0;
        }
      }
      final int remainingPoolMs =
          poolLimit.value - otherPoolMs - prevElapsed.value;
      if (delta.value >= remainingPoolMs) {
        limitReached = true;
        nextElapsed = Millis(
          prevElapsed.value + (remainingPoolMs > 0 ? remainingPoolMs : 0),
        );
      }
    }

    final Map<SectionKind, Millis> updatedElapsedMap =
        Map<SectionKind, Millis>.of(state.sectionElapsed)
          ..[section] = nextElapsed;
    final RunningPhase updatedRunning = RunningPhase(
      section: running.section,
      activeQuestion: running.activeQuestion,
      activeCarefulPassage: running.activeCarefulPassage,
      elapsed: nextElapsed,
    );
    final ExamState updatedState = state.copyWith(
      sectionElapsed: Map<SectionKind, Millis>.unmodifiable(updatedElapsedMap),
      phase: updatedRunning,
    );

    if (limitReached) {
      ReduceOutput output = _submitSection(
        state: updatedState,
        paper: paper,
        running: updatedRunning,
        targetSection: section,
        hasAudio: hasAudio,
        userListeningKeys: userListeningKeys,
        userReadingKeys: userReadingKeys,
      );
      final List<ExamEvent> allEvents = List<ExamEvent>.of(output.events);
      for (final SectionKind poolSection in timerPoolFor(section)) {
        if (poolSection == section) {
          continue;
        }
        final ExamPhase currentPhase = output.state.phase;
        if (currentPhase is! RunningPhase) {
          break;
        }
        if (!output.state.sectionOrder.contains(poolSection) ||
            (output.state.sectionSubmitted[poolSection] ?? false)) {
          continue;
        }
        output = _submitSection(
          state: output.state,
          paper: paper,
          running: currentPhase,
          targetSection: poolSection,
          hasAudio: hasAudio,
          userListeningKeys: userListeningKeys,
          userReadingKeys: userReadingKeys,
        );
        allEvents.addAll(output.events);
      }
      return ReduceOutput(
        state: output.state,
        events: List<ExamEvent>.unmodifiable(allEvents),
      );
    }
    return ReduceOutput(state: updatedState);
  }

  static ReduceOutput _revealPracticeAnswer({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required QuestionNum num,
    required bool hasAudio,
    required Map<QuestionNum, String> userListeningKeys,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final SessionMode mode = state.mode;
    if (mode is! PracticeMode) {
      return ReduceOutput(state: state);
    }
    final bool isListeningQuestion =
        paper.listeningQuestions.any((McqQuestion q) => q.num == num);
    final SectionKind questionSection =
        isListeningQuestion ? SectionKind.listening : SectionKind.reading;
    if (running.section != questionSection ||
        (mode.sections.isNotEmpty &&
            !mode.sections.contains(questionSection))) {
      return ReduceOutput(state: state);
    }
    ReadingSubType? readingSubType;
    if (!isListeningQuestion) {
      readingSubType = paper.readingQuestionSubType(num);
      if (readingSubType == null ||
          !_isReadingSubTypeAllowed(state, readingSubType)) {
        return ReduceOutput(state: state);
      }
    }

    final bool alreadyRevealed = state.revealedQuestions.contains(num);
    final ExamState nextState = _markRevealed(state, num);
    final List<ExamEvent> events = <ExamEvent>[];

    if (!alreadyRevealed) {
      if (isListeningQuestion) {
        if (hasAudio) {
          final String userAns =
              (state.listeningAnswers[num] ?? '').trim().toUpperCase();
          if (userAns.isNotEmpty) {
            final MistakeRecordedEvent? mistake = _checkListeningMistake(
              paper: paper,
              num: num,
              userAnswer: userAns,
              userListeningKeys: userListeningKeys,
            );
            if (mistake != null) {
              events.add(mistake);
            }
          }
        }
      } else if (readingSubType != null) {
        final String userAns = (state.readingAnswers[num] ?? '').trim();
        if (userAns.isNotEmpty) {
          final MistakeRecordedEvent? mistake = _checkReadingMistake(
            paper: paper,
            num: num,
            userAnswer: userAns,
            subType: readingSubType,
            userReadingKeys: userReadingKeys,
          );
          if (mistake != null) {
            events.add(mistake);
          }
        }
      }
    }

    return ReduceOutput(state: nextState, events: events);
  }

  static ReduceOutput _submitSection({
    required ExamState state,
    required ExamPaper paper,
    required RunningPhase running,
    required SectionKind targetSection,
    required bool hasAudio,
    required Map<QuestionNum, String> userListeningKeys,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    if (!state.sectionOrder.contains(targetSection) ||
        (state.sectionSubmitted[targetSection] ?? false)) {
      return ReduceOutput(state: state);
    }

    final Map<SectionKind, bool> updatedSubmitted =
        Map<SectionKind, bool>.of(state.sectionSubmitted)
          ..[targetSection] = true;
    final Map<SectionKind, Millis> updatedElapsed =
        Map<SectionKind, Millis>.of(state.sectionElapsed);
    final int existingRunningMs = updatedElapsed[running.section]?.value ?? 0;
    if (running.elapsed.value > existingRunningMs) {
      updatedElapsed[running.section] = running.elapsed;
    }
    final Millis sectionTime = updatedElapsed[targetSection] ?? const Millis(0);
    updatedElapsed[targetSection] = sectionTime;
    final Map<SectionKind, Millis> immutableElapsed =
        Map<SectionKind, Millis>.unmodifiable(updatedElapsed);

    final List<ExamEvent> events = <ExamEvent>[
      SectionCompletedEvent(section: targetSection, elapsed: sectionTime),
    ];

    SectionKind? nextSection;
    if (targetSection == running.section) {
      final int idx = state.sectionOrder.indexOf(targetSection);
      for (int offset = 1; offset < state.sectionOrder.length; offset++) {
        final SectionKind candidate =
            state.sectionOrder[(idx + offset) % state.sectionOrder.length];
        if (!(updatedSubmitted[candidate] ?? false)) {
          nextSection = candidate;
          break;
        }
      }
    } else {
      final bool allSubmitted = state.sectionOrder.every(
        (SectionKind s) => updatedSubmitted[s] ?? false,
      );
      if (!allSubmitted) {
        return ReduceOutput(
          state: state.copyWith(
            sectionSubmitted:
                Map<SectionKind, bool>.unmodifiable(updatedSubmitted),
            sectionElapsed: immutableElapsed,
          ),
          events: events,
        );
      }
    }

    if (nextSection != null) {
      final Millis nextElapsed = updatedElapsed[nextSection] ?? const Millis(0);
      final QuestionNum? activeQuestion = _defaultQuestionForSection(
        paper: paper,
        section: nextSection,
        readingSubType: state.activeReadingSubType,
        carefulPassage: state.activeCarefulPassage,
        readingAnswers: state.readingAnswers,
      );
      final QuestionNum? selectedMatch = nextSection == SectionKind.reading &&
              state.activeReadingSubType == ReadingSubType.match
          ? (state.selectedMatchQuestion ??
              _firstUnansweredMatch(paper, state.readingAnswers) ??
              _firstMatchQuestion(paper))
          : state.selectedMatchQuestion;
      return ReduceOutput(
        state: state.copyWith(
          sectionSubmitted:
              Map<SectionKind, bool>.unmodifiable(updatedSubmitted),
          sectionElapsed: immutableElapsed,
          phase: RunningPhase(
            section: nextSection,
            activeQuestion: activeQuestion,
            activeCarefulPassage: state.activeCarefulPassage,
            elapsed: nextElapsed,
          ),
          selectedMatchQuestion: selectedMatch,
          statusMessage: null,
          statusIsWarning: false,
        ),
        events: events,
      );
    }

    final GradingResult result = ExamGrader.grade(
      paper: paper,
      listeningAnswers: state.listeningAnswers,
      readingAnswers: state.readingAnswers,
      hasAudio: hasAudio,
      userListeningKeys: userListeningKeys,
      userReadingKeys: userReadingKeys,
    );

    if (hasAudio && state.sectionOrder.contains(SectionKind.listening)) {
      for (final QuestionGradeDetail detail in result.lDetails) {
        if (detail.isCorrect == false &&
            !state.revealedQuestions.contains(detail.num)) {
          events.add(
            MistakeRecordedEvent(
              paperId: paper.summary.id,
              section: SectionKind.listening,
              questionNum: detail.num,
              userAnswer: detail.userAnswer,
              correctAnswer: detail.correctAnswer,
            ),
          );
        }
      }
    }
    if (state.sectionOrder.contains(SectionKind.reading)) {
      final SessionMode mode = state.mode;
      for (final QuestionGradeDetail detail in result.rDetails) {
        if (detail.isCorrect != false ||
            state.revealedQuestions.contains(detail.num)) {
          continue;
        }
        if (mode is PracticeMode) {
          final ReadingSubType? subType =
              paper.readingQuestionSubType(detail.num);
          if (subType == null || !_isReadingSubTypeAllowed(state, subType)) {
            continue;
          }
        }
        events.add(
          MistakeRecordedEvent(
            paperId: paper.summary.id,
            section: SectionKind.reading,
            questionNum: detail.num,
            userAnswer: detail.userAnswer,
            correctAnswer: detail.correctAnswer,
          ),
        );
      }
    }

    int totalMs = 0;
    for (final Millis m in updatedElapsed.values) {
      totalMs += m.value;
    }

    events.add(
      AttemptSubmittedEvent(
        paperId: paper.summary.id,
        mode: state.mode,
        result: result,
        totalElapsed: Millis(totalMs),
      ),
    );

    return ReduceOutput(
      state: state.copyWith(
        sectionSubmitted: Map<SectionKind, bool>.unmodifiable(updatedSubmitted),
        sectionElapsed: immutableElapsed,
        phase: GradedPhase(result: result),
        statusMessage: null,
        statusIsWarning: false,
      ),
      events: events,
    );
  }

  static ExamState _markRevealed(ExamState state, QuestionNum num) {
    if (state.revealedQuestions.contains(num)) {
      return state;
    }
    final Set<QuestionNum> nextRevealed =
        Set<QuestionNum>.of(state.revealedQuestions)..add(num);
    return state.copyWith(
      revealedQuestions: Set<QuestionNum>.unmodifiable(nextRevealed),
    );
  }

  static MistakeRecordedEvent? _checkListeningMistake({
    required ExamPaper paper,
    required QuestionNum num,
    required String userAnswer,
    required Map<QuestionNum, String> userListeningKeys,
  }) {
    final String key =
        (userListeningKeys[num] ?? paper.listeningKeys[num] ?? '')
            .trim()
            .toUpperCase();
    if (key.isEmpty) {
      return null;
    }
    final String normalizedUser = userAnswer.trim().toUpperCase();
    if (normalizedUser == key) {
      return null;
    }
    return MistakeRecordedEvent(
      paperId: paper.summary.id,
      section: SectionKind.listening,
      questionNum: num,
      userAnswer: normalizedUser,
      correctAnswer: key,
    );
  }

  static MistakeRecordedEvent? _checkReadingMistake({
    required ExamPaper paper,
    required QuestionNum num,
    required String userAnswer,
    required ReadingSubType subType,
    required Map<QuestionNum, String> userReadingKeys,
  }) {
    final String key = (userReadingKeys[num] ?? paper.readingKeys[num] ?? '')
        .trim()
        .toUpperCase();
    if (key.isEmpty) {
      return null;
    }
    String normalizedUser = userAnswer.trim().toUpperCase();
    if (subType == ReadingSubType.cloze && paper.cloze != null) {
      for (final ClozeWordItem item in paper.cloze!.wordBank) {
        if (item.word.trim().toUpperCase() == normalizedUser) {
          normalizedUser = item.letter.trim().toUpperCase();
          break;
        }
      }
    }
    if (normalizedUser == key) {
      return null;
    }
    return MistakeRecordedEvent(
      paperId: paper.summary.id,
      section: SectionKind.reading,
      questionNum: num,
      userAnswer: normalizedUser,
      correctAnswer: key,
    );
  }
}
