import 'dart:convert';

import '../model/ai_grade.dart';
import '../model/report_scope.dart';

/// Why a pasted reply could not be turned into an [AiGrade].
enum AiGradeRejection {
  /// No fenced block carrying the contract at all.
  blockMissing('block_missing'),

  /// A block named the contract but its body is not valid JSON.
  invalidJson('invalid_json'),

  /// The block's contract version is not one this app knows.
  unsupportedVersion('unsupported_version'),

  /// An in-scope section has no score field.
  scoreMissing('score_missing'),

  /// A score is not a whole number.
  scoreNotInteger('score_not_integer'),

  /// A score is outside 0-15.
  scoreOutOfRange('score_out_of_range'),

  /// An in-scope section has no usable feedback text.
  feedbackMissing('feedback_missing'),

  /// `confidence` carries a value the contract does not define.
  confidenceInvalid('confidence_invalid');

  const AiGradeRejection(this.key);

  final String key;
}

sealed class AiGradeParseResult {
  const AiGradeParseResult();
}

final class AiGradeAccepted extends AiGradeParseResult {
  const AiGradeAccepted(this.grade);

  final AiGrade grade;
}

final class AiGradeRejected extends AiGradeParseResult {
  const AiGradeRejected({
    required this.reason,
    this.field = '',
    this.detail = '',
  });

  final AiGradeRejection reason;

  /// The contract field that failed, empty when the whole block is at fault.
  final String field;

  /// The offending value, for the message shown next to the paste box.
  final String detail;
}

/// Reads the AI grading contract out of a pasted reply.
///
/// The assistant is not trusted to format anything else exactly: prose before
/// the block, after it, or between several blocks is ignored. Only a fenced
/// block whose JSON names one of [AiGradeContract.supportedSchemas] is read,
/// and the block nearest the end of the reply wins, so a revised block
/// supersedes an earlier one. A section outside the attempt's scope is ignored,
/// so a write-only practice run accepts a block that also carries a translation
/// score. `notes` is informational and is dropped rather than rejected when it
/// is not a string.
abstract final class AiGradeParser {
  static final RegExp _fence = RegExp(r'```[^\n`]*\n([\s\S]*?)```');
  static final RegExp _closingFenceLine =
      RegExp(r'(?:^|\n)```[ \t]*(?:\r?\n|$)');

  static AiGradeParseResult parse(
    String reply, {
    required ReportScope scope,
    String? expectedSchema,
  }) {
    bool sawMalformedContract = false;
    bool sawSchemaMismatch = false;
    String mismatchedSchema = '';

    for (final String body in _fencedBlocks(reply).reversed) {
      final Object? decoded = _tryDecode(body);
      if (decoded is! Map<String, Object?>) {
        if (expectedSchema == null
            ? AiGradeContract.mentionsAnySchema(body)
            : body.contains(expectedSchema)) {
          sawMalformedContract = true;
          break;
        }
        if (expectedSchema != null && AiGradeContract.mentionsAnySchema(body)) {
          sawSchemaMismatch = true;
        }
        continue;
      }
      final Object? schema = decoded['schema'];
      if (!AiGradeContract.isSupportedSchema(schema)) {
        continue;
      }
      if (expectedSchema != null && schema != expectedSchema) {
        sawSchemaMismatch = true;
        mismatchedSchema = schema as String;
        continue;
      }
      return _read(decoded, scope);
    }

    final String? unclosed = _unclosedBlockTail(reply);
    if (unclosed != null) {
      final Object? decoded = _tryDecode(unclosed);
      if (decoded is Map<String, Object?>) {
        final Object? schema = decoded['schema'];
        if (AiGradeContract.isSupportedSchema(schema)) {
          if (expectedSchema != null && schema != expectedSchema) {
            sawSchemaMismatch = true;
            mismatchedSchema = schema as String;
          } else {
            return _read(decoded, scope);
          }
        }
      }
    }

    if (sawMalformedContract) {
      return const AiGradeRejected(
        reason: AiGradeRejection.invalidJson,
      );
    }
    if (sawSchemaMismatch) {
      return AiGradeRejected(
        reason: AiGradeRejection.invalidJson,
        field: 'schema',
        detail: mismatchedSchema,
      );
    }
    if (AiGradeContract.mentionsAnySchema(reply)) {
      return const AiGradeRejected(
        reason: AiGradeRejection.invalidJson,
      );
    }
    return const AiGradeRejected(
      reason: AiGradeRejection.blockMissing,
    );
  }

  static List<String> _fencedBlocks(String text) => <String>[
        for (final RegExpMatch match in _fence.allMatches(text))
          match.group(1)!,
      ];

  /// The body of a final block whose closing fence is missing.
  ///
  /// An assistant that forgets the closing fence still gets its scores read,
  /// as long as the JSON itself runs to the end of the reply.
  static String? _unclosedBlockTail(String reply) {
    int marker = -1;
    for (final String tag in <String>[
      ...AiGradeContract.supportedSchemas,
      'json',
    ]) {
      final String fence = '```$tag';
      int searchFrom = reply.length;
      while (searchFrom >= 0) {
        final int index = reply.lastIndexOf(fence, searchFrom);
        if (index < 0 || index <= marker) {
          break;
        }
        final bool atLineStart = index == 0 || reply[index - 1] == '\n';
        final int afterFence = index + fence.length;
        final bool validTagEnd = afterFence < reply.length &&
            (reply[afterFence] == '\n' ||
                reply[afterFence] == '\r' ||
                reply[afterFence] == ' ' ||
                reply[afterFence] == '\t');
        if (atLineStart && validTagEnd) {
          final String afterMarker = reply.substring(index);
          final int newline = afterMarker.indexOf('\n');
          if (newline >= 0 &&
              !_closingFenceLine.hasMatch(afterMarker.substring(newline + 1))) {
            marker = index;
            break;
          }
        }
        searchFrom = index - 1;
      }
    }
    if (marker < 0) {
      return null;
    }
    final String afterMarker = reply.substring(marker);
    final int newline = afterMarker.indexOf('\n');
    if (newline < 0) {
      return null;
    }
    String body = afterMarker.substring(newline + 1).trimRight();
    if (body.endsWith('```')) {
      body = body.substring(0, body.length - 3).trimRight();
    }
    return body;
  }

  static Object? _tryDecode(String body) {
    try {
      return jsonDecode(body.trim());
    } on FormatException {
      return null;
    }
  }

  static AiGradeParseResult _read(
    Map<String, Object?> block,
    ReportScope scope,
  ) {
    final AiGradeRejected? versionError = _checkVersion(block);
    if (versionError != null) {
      return versionError;
    }

    final SubjectiveGrade? writing;
    final AiGradeRejected? writingError;
    if (scope.hasWriting) {
      final (SubjectiveGrade?, AiGradeRejected?) read = _readSection(
        block,
        scoreField: AiGradeContract.writingScoreField,
        feedbackField: AiGradeContract.writingFeedbackField,
      );
      writing = read.$1;
      writingError = read.$2;
    } else {
      writing = null;
      writingError = null;
    }
    if (writingError != null) {
      return writingError;
    }

    final SubjectiveGrade? translation;
    final AiGradeRejected? translationError;
    if (scope.hasTranslation) {
      final (SubjectiveGrade?, AiGradeRejected?) read = _readSection(
        block,
        scoreField: AiGradeContract.translationScoreField,
        feedbackField: AiGradeContract.translationFeedbackField,
      );
      translation = read.$1;
      translationError = read.$2;
    } else {
      translation = null;
      translationError = null;
    }
    if (translationError != null) {
      return translationError;
    }

    AiConfidence? confidence;
    final Object? rawConfidence = block[AiGradeContract.confidenceField];
    if (rawConfidence != null) {
      confidence = AiConfidence.fromKey(rawConfidence);
      if (confidence == null) {
        return AiGradeRejected(
          reason: AiGradeRejection.confidenceInvalid,
          field: AiGradeContract.confidenceField,
          detail: '$rawConfidence',
        );
      }
    }

    final Object? rawNotes = block[AiGradeContract.notesField];
    return AiGradeAccepted(
      AiGrade(
        writing: writing,
        translation: translation,
        confidence: confidence,
        notes:
            rawNotes is String && rawNotes.trim().isNotEmpty ? rawNotes : null,
      ),
    );
  }

  static AiGradeRejected? _checkVersion(Map<String, Object?> block) {
    final Object? version = block['version'];
    if (version is int && version == AiGradeContract.version) {
      return null;
    }
    return AiGradeRejected(
      reason: AiGradeRejection.unsupportedVersion,
      field: 'version',
      detail: '$version',
    );
  }

  static (SubjectiveGrade?, AiGradeRejected?) _readSection(
    Map<String, Object?> block, {
    required String scoreField,
    required String feedbackField,
  }) {
    final Object? rawScore = block[scoreField];
    if (rawScore == null) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.scoreMissing,
          field: scoreField,
        ),
      );
    }
    if (rawScore is! num) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.scoreNotInteger,
          field: scoreField,
          detail: '$rawScore',
        ),
      );
    }
    if (rawScore is double && !rawScore.isFinite) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.scoreOutOfRange,
          field: scoreField,
          detail: '$rawScore',
        ),
      );
    }
    if (rawScore != rawScore.roundToDouble()) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.scoreNotInteger,
          field: scoreField,
          detail: '$rawScore',
        ),
      );
    }
    final int score = rawScore.toInt();
    if (score < 0 || score > AiGradeContract.maxScore15) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.scoreOutOfRange,
          field: scoreField,
          detail: '$score',
        ),
      );
    }
    final Object? rawFeedback = block[feedbackField];
    if (rawFeedback is! String || rawFeedback.trim().isEmpty) {
      return (
        null,
        AiGradeRejected(
          reason: AiGradeRejection.feedbackMissing,
          field: feedbackField,
        ),
      );
    }
    return (
      SubjectiveGrade(score15: score, feedback: rawFeedback),
      null,
    );
  }
}
