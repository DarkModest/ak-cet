import 'grading.dart';
import 'paper.dart';
import 'primitives.dart';

sealed class SessionMode {
  const SessionMode();
}

final class StrictMockMode extends SessionMode {
  const StrictMockMode();
}

final class PracticeMode extends SessionMode {
  const PracticeMode({
    required this.sections,
    this.readingSubTypes = const <ReadingSubType>{
      ReadingSubType.cloze,
      ReadingSubType.match,
      ReadingSubType.careful,
    },
    this.countUpTimer = true,
    this.instantReveal = false,
  });

  final Set<SectionKind> sections;
  final Set<ReadingSubType> readingSubTypes;
  final bool countUpTimer;
  final bool instantReveal;
}

sealed class ExamPhase {
  const ExamPhase();
}

final class LibraryPhase extends ExamPhase {
  const LibraryPhase();
}

final class RunningPhase extends ExamPhase {
  const RunningPhase({
    required this.section,
    this.activeQuestion,
    this.activeCarefulPassage = 0,
    this.elapsed = const Millis(0),
  });

  final SectionKind section;
  final QuestionNum? activeQuestion;
  final int activeCarefulPassage;
  final Millis elapsed;
}

final class PausedVeilPhase extends ExamPhase {
  const PausedVeilPhase({
    required this.resumeTo,
  });

  final RunningPhase resumeTo;
}

final class GradedPhase extends ExamPhase {
  const GradedPhase({
    required this.result,
  });

  final GradingResult result;
}

enum AudioControlAction { play, pause, togglePlayPause, seek, setSpeed }

sealed class ExamCommand {
  const ExamCommand();
}

final class SelectQuestion extends ExamCommand {
  const SelectQuestion(this.num);

  final QuestionNum num;
}

final class StepQuestion extends ExamCommand {
  const StepQuestion(this.delta);

  final int delta;
}

final class PickOption extends ExamCommand {
  const PickOption({
    required this.num,
    required this.option,
  });

  final QuestionNum num;
  final String option;
}

final class ToggleEliminate extends ExamCommand {
  const ToggleEliminate({
    required this.num,
    required this.option,
  });

  final QuestionNum num;
  final String option;
}

final class ClearQuestionAnswer extends ExamCommand {
  const ClearQuestionAnswer(this.num);

  final QuestionNum num;
}

final class ToggleFlag extends ExamCommand {
  const ToggleFlag(this.num);

  final QuestionNum num;
}

final class JumpToSection extends ExamCommand {
  const JumpToSection(this.section);

  final SectionKind section;
}

final class SwitchReadingSubType extends ExamCommand {
  const SwitchReadingSubType(this.subType);

  final ReadingSubType subType;
}

final class SelectClozeBlank extends ExamCommand {
  const SelectClozeBlank(this.num);

  final QuestionNum num;
}

final class SelectCarefulPassage extends ExamCommand {
  const SelectCarefulPassage(this.passageIndex);

  final int passageIndex;
}

final class ClearAllReadingSubSection extends ExamCommand {
  const ClearAllReadingSubSection(this.subType);

  final ReadingSubType subType;
}

final class TogglePauseVeil extends ExamCommand {
  const TogglePauseVeil();
}

final class UpdateDraftText extends ExamCommand {
  const UpdateDraftText({
    required this.section,
    required this.text,
  });

  final SectionKind section;
  final String text;
}

final class TickElapsed extends ExamCommand {
  const TickElapsed(this.delta);

  final Millis delta;
}

final class AudioControl extends ExamCommand {
  const AudioControl({
    required this.action,
    this.position,
    this.speed,
  });

  final AudioControlAction action;
  final Millis? position;
  final double? speed;
}

final class RevealPracticeAnswer extends ExamCommand {
  const RevealPracticeAnswer(this.num);

  final QuestionNum num;
}

final class SubmitAttempt extends ExamCommand {
  const SubmitAttempt({this.section});

  final SectionKind? section;
}

/// Localisation-neutral status emitted by the practice reducer.
///
/// The core never builds user-facing prose; the UI maps [code] + arguments to
/// a translated string so English builds no longer leak Chinese text.
enum PracticeStatusCode { clozeWordAlreadyUsed, matchSelectedNext, matchAllMatched }

final class PracticeStatus {
  const PracticeStatus.clozeWordAlreadyUsed({required this.word, required this.blank})
      : code = PracticeStatusCode.clozeWordAlreadyUsed,
        from = null,
        letter = null,
        next = null;

  const PracticeStatus.matchSelectedNext({
    required this.from,
    required this.letter,
    required this.next,
  })  : code = PracticeStatusCode.matchSelectedNext,
        word = null,
        blank = null;

  const PracticeStatus.matchAllMatched({required this.from, required this.letter})
      : code = PracticeStatusCode.matchAllMatched,
        word = null,
        blank = null,
        next = null;

  final PracticeStatusCode code;
  final String? word;
  final int? blank;
  final int? from;
  final String? letter;
  final int? next;
}

final class ExamState {
  const ExamState({
    this.paper,
    this.mode = const StrictMockMode(),
    this.phase = const LibraryPhase(),
    this.sectionOrder = const <SectionKind>[
      SectionKind.writing,
      SectionKind.listening,
      SectionKind.reading,
      SectionKind.translation,
    ],
    this.sectionElapsed = const <SectionKind, Millis>{},
    this.sectionSubmitted = const <SectionKind, bool>{},
    this.writingDraft = '',
    this.translationDraft = '',
    this.listeningAnswers = const <QuestionNum, String>{},
    this.readingAnswers = const <QuestionNum, String>{},
    this.eliminations = const <QuestionNum, Set<String>>{},
    this.flaggedQuestions = const <QuestionNum>{},
    this.revealedQuestions = const <QuestionNum>{},
    this.activeReadingSubType = ReadingSubType.cloze,
    this.selectedClozeBlank,
    this.selectedMatchQuestion,
    this.activeCarefulPassage = 0,
    this.status,
  });

  static const Object _unset = Object();

  final ExamPaper? paper;
  final SessionMode mode;
  final ExamPhase phase;
  final List<SectionKind> sectionOrder;
  final Map<SectionKind, Millis> sectionElapsed;
  final Map<SectionKind, bool> sectionSubmitted;
  final String writingDraft;
  final String translationDraft;
  final Map<QuestionNum, String> listeningAnswers;
  final Map<QuestionNum, String> readingAnswers;
  final Map<QuestionNum, Set<String>> eliminations;
  final Set<QuestionNum> flaggedQuestions;
  final Set<QuestionNum> revealedQuestions;
  final ReadingSubType activeReadingSubType;
  final QuestionNum? selectedClozeBlank;
  final QuestionNum? selectedMatchQuestion;
  final int activeCarefulPassage;
  final PracticeStatus? status;

  ExamState copyWith({
    Object? paper = _unset,
    SessionMode? mode,
    ExamPhase? phase,
    List<SectionKind>? sectionOrder,
    Map<SectionKind, Millis>? sectionElapsed,
    Map<SectionKind, bool>? sectionSubmitted,
    String? writingDraft,
    String? translationDraft,
    Map<QuestionNum, String>? listeningAnswers,
    Map<QuestionNum, String>? readingAnswers,
    Map<QuestionNum, Set<String>>? eliminations,
    Set<QuestionNum>? flaggedQuestions,
    Set<QuestionNum>? revealedQuestions,
    ReadingSubType? activeReadingSubType,
    Object? selectedClozeBlank = _unset,
    Object? selectedMatchQuestion = _unset,
    int? activeCarefulPassage,
    Object? status = _unset,
  }) {
    return ExamState(
      paper: identical(paper, _unset) ? this.paper : paper as ExamPaper?,
      mode: mode ?? this.mode,
      phase: phase ?? this.phase,
      sectionOrder: sectionOrder ?? this.sectionOrder,
      sectionElapsed: sectionElapsed ?? this.sectionElapsed,
      sectionSubmitted: sectionSubmitted ?? this.sectionSubmitted,
      writingDraft: writingDraft ?? this.writingDraft,
      translationDraft: translationDraft ?? this.translationDraft,
      listeningAnswers: listeningAnswers ?? this.listeningAnswers,
      readingAnswers: readingAnswers ?? this.readingAnswers,
      eliminations: eliminations ?? this.eliminations,
      flaggedQuestions: flaggedQuestions ?? this.flaggedQuestions,
      revealedQuestions: revealedQuestions ?? this.revealedQuestions,
      activeReadingSubType: activeReadingSubType ?? this.activeReadingSubType,
      selectedClozeBlank: identical(selectedClozeBlank, _unset)
          ? this.selectedClozeBlank
          : selectedClozeBlank as QuestionNum?,
      selectedMatchQuestion: identical(selectedMatchQuestion, _unset)
          ? this.selectedMatchQuestion
          : selectedMatchQuestion as QuestionNum?,
      activeCarefulPassage: activeCarefulPassage ?? this.activeCarefulPassage,
      status: identical(status, _unset) ? this.status : status as PracticeStatus?,
    );
  }
}

sealed class ExamEvent {
  const ExamEvent();
}

final class MistakeRecordedEvent extends ExamEvent {
  const MistakeRecordedEvent({
    required this.paperId,
    required this.section,
    required this.questionNum,
    required this.userAnswer,
    required this.correctAnswer,
  });

  final PaperId paperId;
  final SectionKind section;
  final QuestionNum questionNum;
  final String userAnswer;
  final String correctAnswer;
}

final class SectionCompletedEvent extends ExamEvent {
  const SectionCompletedEvent({
    required this.section,
    required this.elapsed,
  });

  final SectionKind section;
  final Millis elapsed;
}

final class AttemptSubmittedEvent extends ExamEvent {
  const AttemptSubmittedEvent({
    required this.paperId,
    required this.mode,
    required this.result,
    required this.totalElapsed,
  });

  final PaperId paperId;
  final SessionMode mode;
  final GradingResult result;
  final Millis totalElapsed;
}
