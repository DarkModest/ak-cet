import 'primitives.dart';

final class QuestionGradeDetail {
  const QuestionGradeDetail({
    required this.num,
    required this.userAnswer,
    required this.correctAnswer,
    this.isCorrect,
  });

  final QuestionNum num;
  final String userAnswer;
  final String correctAnswer;
  final bool? isCorrect;
}

/// A score as displayed against the maximum it is shown against.
///
/// The scale's maxima are fractional (106.5, 248.5, 461.5), and each section's
/// points are whole numbers rounded from a fraction, so a perfect section lands
/// a half point above its own maximum: 15/15 is 106.5, and 106.5 rounds to 107.
/// A displayed score never passes its maximum. It reads the maximum instead, at
/// the maximum's own precision, so a perfect translation reads 106.5 / 106.5
/// rather than 107 / 106.5.
String displayScore(int points, double max) {
  if (points <= max) {
    return '$points';
  }
  return max == max.roundToDouble()
      ? '${max.round()}'
      : max.toStringAsFixed(1);
}

/// The grade the exam itself can prove: listening and reading, against keys.
///
/// Writing and translation are absent on purpose. The app does not evaluate
/// those drafts, so there is no score to derive from them; their points arrive
/// with the AI grade the student pastes back, and [SectionScorecard] assembles
/// the 710 total once it does.
final class GradingResult {
  const GradingResult({
    required this.l710,
    required this.r710,
    required this.lDetails,
    required this.rDetails,
    required this.lCorrect,
    required this.lTotal,
    required this.rCorrect,
    required this.rTotal,
    required this.hasKey,
    required this.hasListeningKey,
    required this.hasReadingKey,
    required this.hasAudio,
  });

  final int l710;
  final int r710;
  final List<QuestionGradeDetail> lDetails;
  final List<QuestionGradeDetail> rDetails;
  final int lCorrect;
  final int lTotal;
  final int rCorrect;
  final int rTotal;
  final bool hasKey;
  final bool hasListeningKey;
  final bool hasReadingKey;
  final bool hasAudio;
}