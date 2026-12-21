import '../model/ai_grade.dart';
import '../model/exam_profile.dart';
import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';
import '../model/report_scope.dart';
import '../model/session.dart';

/// What one in-scope section's own result is.
///
/// The states are mutually exclusive on purpose: a section that could not be
/// sat, one with no answer key, and one whose draft the AI has not graded yet
/// each earn nothing on their own, and none of them is a zero score.
enum SectionScoreState {
  /// The section was attempted and has points.
  scored,

  /// A writing or translation draft the AI grade has not been pasted for.
  awaitingAi,

  /// The section was in scope but the student left it blank.
  blank,

  /// The section could not be sat at all, as listening without audio.
  skipped,

  /// The section was attempted but the paper has no answer key for it.
  noKey,
}

/// One in-scope section's own result, with no 710 total attached.
final class SectionScore {
  const SectionScore({
    required this.section,
    required this.state,
    required this.max710,
    this.points710,
    this.correct = 0,
    this.graded = 0,
  });

  final SectionKind section;
  final SectionScoreState state;

  /// The section's share of the 710 scale: 106.5 or 248.5.
  final double max710;

  /// Points on the 710 scale, or null when the section earned none.
  final int? points710;

  final int correct;
  final int graded;

  bool get attempted => state == SectionScoreState.scored;

  /// The section's own maximum as displayed, for example `106.5`.
  String get max710Text => max710.toStringAsFixed(1);

  /// The section's points against its own maximum, as displayed, for example
  /// `106.5 / 106.5`.
  ///
  /// A perfect section's points round a half point above [max710], so the
  /// pair takes the maximum instead. Only a scored section has one; every other
  /// state reads its own label.
  String? get points710Ratio {
    final int? points = points710;
    if (points == null) {
      return null;
    }
    return '${displayScore(points, max710)} / $max710Text';
  }
}

/// The in-scope sections' own results for one attempt.
///
/// This is the single place that turns a grade into per-section numbers, so the
/// AI prompt, the results screen, and the library history row cannot disagree.
/// It is also the only place that assembles the 710 total, because that total
/// needs the AI's writing and translation scores as well as the objective grade.
final class SectionScorecard {
  const SectionScorecard(
    this.scores, {
    required this.hasAudio,
    this.profile = ExamProfile.cet4,
    this.usesPartialAnswerKeys = false,
  });

  factory SectionScorecard.of({
    required ExamPaper paper,
    required ExamState state,
    required GradingResult result,
    required ReportScope scope,
    AiGrade? aiGrade,
  }) {
    final List<QuestionGradeDetail> reading = inScopeReading(
      paper: paper,
      result: result,
      scope: scope,
    );
    int readingGraded = 0;
    int readingCorrect = 0;
    for (final QuestionGradeDetail detail in reading) {
      if (detail.isCorrect == null) {
        continue;
      }
      readingGraded++;
      if (detail.isCorrect!) {
        readingCorrect++;
      }
    }

    final ExamProfile profile = paper.profile;

    // A subjective section carries no score until the AI grade arrives. The
    // app does not estimate one, so there is nothing to fall back to.
    SectionScore subjective({
      required SectionKind section,
      required SubjectiveGrade? grade,
    }) {
      if (grade == null) {
        return SectionScore(
          section: section,
          state: SectionScoreState.awaitingAi,
          max710: profile.subjectiveMax710,
        );
      }
      return SectionScore(
        section: section,
        state: SectionScoreState.scored,
        max710: profile.subjectiveMax710,
        points710:
            AiGrade.points710(grade.score15, max710: profile.subjectiveMax710),
      );
    }

    return SectionScorecard(
      <SectionScore>[
        if (scope.hasWriting)
          subjective(
            section: SectionKind.writing,
            grade: aiGrade?.writing,
          ),
        if (scope.hasListening)
          SectionScore(
            section: SectionKind.listening,
            state: !result.hasAudio
                ? SectionScoreState.skipped
                : !result.hasListeningKey
                    ? SectionScoreState.noKey
                    : SectionScoreState.scored,
            max710: profile.listeningMax710,
            points710:
                result.hasListeningKey && result.hasAudio ? result.l710 : null,
            correct:
                result.hasListeningKey && result.hasAudio ? result.lCorrect : 0,
            graded:
                result.hasListeningKey && result.hasAudio ? result.lTotal : 0,
          ),
        if (scope.hasReading)
          SectionScore(
            section: SectionKind.reading,
            state: !result.hasReadingKey
                ? SectionScoreState.noKey
                : readingGraded > 0
                    ? SectionScoreState.scored
                    : SectionScoreState.blank,
            max710: profile.readingMax710,
            points710: result.hasReadingKey && readingGraded > 0
                ? ((readingCorrect / readingGraded) * profile.readingMax710)
                    .round()
                : null,
            correct: readingCorrect,
            graded: readingGraded,
          ),
        if (scope.hasTranslation)
          subjective(
            section: SectionKind.translation,
            grade: aiGrade?.translation,
          ),
      ],
      hasAudio: result.hasAudio,
      profile: profile,
      usesPartialAnswerKeys: paper.summary.keysState == KeysState.partial,
    );
  }

  final List<SectionScore> scores;

  /// Whether the attempt included listening. Without it the 710 total is scaled
  /// up from the sections that could be sat.
  final bool hasAudio;

  /// The paper's exam level rules for the scale and the no-listening base.
  final ExamProfile profile;

  /// Whether the objective answers came from a paper whose keys are only
  /// partially available. Scores are still computed from the graded subset,
  /// but callers must label them as estimates.
  final bool usesPartialAnswerKeys;

  /// The attempt's 710 total, or null while a subjective section waits for AI.
  ///
  /// A section that could not be scored contributes nothing, which is how the
  /// objective grade always counted a blank or keyless section.
  int? get total710 {
    int sum = 0;
    for (final SectionScore score in scores) {
      switch (score.state) {
        case SectionScoreState.awaitingAi:
          return null;
        case SectionScoreState.scored:
          sum += score.points710!;
        case SectionScoreState.blank:
        case SectionScoreState.skipped:
        case SectionScoreState.noKey:
          break;
      }
    }
    return hasAudio
        ? sum
        : (sum / profile.noListeningMax710 * profile.max710).round();
  }

  /// [total710] as displayed, never above the scale's own 710.
  String? get total710Text {
    final int? total = total710;
    return total == null ? null : displayScore(total, profile.max710);
  }

  /// Everything scored without listening, against its own 461.5 maximum.
  ///
  /// Shown only when the attempt had no listening audio, where the total scales
  /// these points up to 710.
  String get rawSubtotalText {
    int sum = 0;
    for (final SectionScore score in scores) {
      if (score.section == SectionKind.listening) {
        continue;
      }
      if (score.state == SectionScoreState.scored) {
        sum += score.points710!;
      }
    }
    return displayScore(sum, profile.noListeningMax710);
  }

  /// Reading answer details that carry a standard answer and are in scope.
  static List<QuestionGradeDetail> inScopeReading({
    required ExamPaper paper,
    required GradingResult result,
    required ReportScope scope,
  }) {
    if (scope.includesAllReading) {
      return result.rDetails;
    }
    return <QuestionGradeDetail>[
      for (final QuestionGradeDetail detail in result.rDetails)
        if (paper.readingQuestionSubType(detail.num)
            case final ReadingSubType subType
            when scope.includesReading(subType))
          detail,
    ];
  }

  SectionScore? forSection(SectionKind section) {
    for (final SectionScore score in scores) {
      if (score.section == section) {
        return score;
      }
    }
    return null;
  }

  /// Whether a subjective section still needs an AI grade.
  bool get isAwaitingAi => scores.any(
        (SectionScore score) => score.state == SectionScoreState.awaitingAi,
      );

  /// Objective hits across the in-scope sections only.
  int get objectiveCorrect => scores.fold<int>(
        0,
        (int sum, SectionScore s) => sum + s.correct,
      );

  /// Objective questions graded across the in-scope sections only.
  int get objectiveGraded => scores.fold<int>(
        0,
        (int sum, SectionScore s) => sum + s.graded,
      );
}
