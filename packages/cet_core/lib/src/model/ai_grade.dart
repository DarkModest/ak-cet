/// The machine-readable block an AI assistant ends its grading reply with.
///
/// The app no longer scores writing or translation on its own. It asks the
/// student to paste the assistant's reply, and reads the scores from the block
/// this contract defines. The names here are the single source for the parser,
/// the prompt, and the storage round trip.
abstract final class AiGradeContract {
  static const String schema = 'cet4-ai-grade';

  /// Every reply schema the parser accepts.
  ///
  /// CET-4 keeps its historical value; CET-6 has its own so a reply written
  /// for one level cannot silently score the other.
  static const Set<String> supportedSchemas = <String>{
    schema,
    'cet6-ai-grade',
  };

  static bool isSupportedSchema(Object? raw) =>
      raw is String && supportedSchemas.contains(raw);

  /// Whether [text] names any accepted schema, used to tell a malformed block
  /// from a reply that carries no block at all.
  static bool mentionsAnySchema(String text) {
    for (final String supported in supportedSchemas) {
      if (text.contains(supported)) {
        return true;
      }
    }
    return false;
  }

  static const int version = 1;

  static const String writingScoreField = 'writing_15';
  static const String writingFeedbackField = 'writing_feedback';
  static const String translationScoreField = 'translation_15';
  static const String translationFeedbackField = 'translation_feedback';
  static const String confidenceField = 'confidence';
  static const String notesField = 'notes';

  /// The largest score the 15-point scale allows.
  static const int maxScore15 = 15;
}

enum AiConfidence {
  high('high'),
  medium('medium'),
  low('low');

  const AiConfidence(this.key);

  final String key;

  static AiConfidence? fromKey(Object? raw) {
    for (final AiConfidence level in AiConfidence.values) {
      if (level.key == raw) {
        return level;
      }
    }
    return null;
  }
}

/// One section's AI score and the assistant's reason for it.
final class SubjectiveGrade {
  const SubjectiveGrade({
    required this.score15,
    required this.feedback,
  });

  final int score15;
  final String feedback;

  Map<String, Object?> toJson() => <String, Object?>{
    'score15': score15,
    'feedback': feedback,
  };

  static SubjectiveGrade? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? score = raw['score15'];
    final Object? feedback = raw['feedback'];
    if (score is! int ||
        score < 0 ||
        score > AiGradeContract.maxScore15 ||
        feedback is! String ||
        feedback.trim().isEmpty) {
      return null;
    }
    return SubjectiveGrade(score15: score, feedback: feedback);
  }
}

/// The writing and translation scores an AI assistant returned for one attempt.
///
/// Each section is present only when its draft was in scope, so a
/// writing-only practice run carries no translation grade.
final class AiGrade {
  const AiGrade({
    this.writing,
    this.translation,
    this.confidence,
    this.notes,
  });

  final SubjectiveGrade? writing;
  final SubjectiveGrade? translation;
  final AiConfidence? confidence;
  final String? notes;

  int? get writing15 => writing?.score15;

  int? get translation15 => translation?.score15;

  /// Whether this grade carries at least one section.
  bool get isEmpty => writing == null && translation == null;

  /// Points on the 710 scale for a 15-point AI score.
  ///
  /// The writing and translation sections are worth 106.5 each in CET-4, so
  /// this is the same conversion the objective sections use for their own
  /// maxima. The section maximum comes from the paper's profile; the default
  /// keeps the CET-4 scale for callers that only show a CET-4 score.
  static int points710(int score15, {double max710 = 106.5}) =>
      (score15 / 15 * max710).round();

  Map<String, Object?> toJson() => <String, Object?>{
    'writing': writing?.toJson(),
    'translation': translation?.toJson(),
    'confidence': confidence?.key,
    'notes': notes,
  };

  /// Reads a grade back from storage.
  ///
  /// Storage holds only what the parser accepted, so this decoder is tolerant
  /// by design: a missing or broken section drops that section instead of
  /// throwing, and a grade with no section at all reads as null.
  static AiGrade? fromStoredJson(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final SubjectiveGrade? writing = SubjectiveGrade.fromJson(raw['writing']);
    final SubjectiveGrade? translation = SubjectiveGrade.fromJson(
      raw['translation'],
    );
    if (writing == null && translation == null) {
      return null;
    }
    final Object? notes = raw['notes'];
    return AiGrade(
      writing: writing,
      translation: translation,
      confidence: AiConfidence.fromKey(raw['confidence']),
      notes: notes is String && notes.trim().isNotEmpty ? notes : null,
    );
  }
}