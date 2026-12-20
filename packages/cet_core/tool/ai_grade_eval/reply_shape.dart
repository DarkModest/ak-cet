import 'dart:convert';

import 'package:cet_core/cet_core.dart';

/// What shape a raw judge reply had, as tags the report can count.
///
/// The parser tells us whether a reply was usable. These tags say why: prose
/// around the block, a fence that never closes, extra fields, a score given as
/// text or on the 710 scale. They are diagnostics only and never change what
/// the parser accepts.
abstract final class ReplyShape {
  static final RegExp _fenceOpen = RegExp(r'```[^\n`]*\n');
  static final Set<String> _knownFields = <String>{
    'schema',
    'version',
    AiGradeContract.writingScoreField,
    AiGradeContract.writingFeedbackField,
    AiGradeContract.translationScoreField,
    AiGradeContract.translationFeedbackField,
    AiGradeContract.confidenceField,
    AiGradeContract.notesField,
  };

  static Set<String> inspect(
    String reply, {
    required ReportScope scope,
    String expectedSchema = AiGradeContract.schema,
  }) {
    final Set<String> tags = <String>{};
    final List<_Block> blocks = _blocks(reply, tags);

    _Block? contract;
    int contractCount = 0;
    for (final _Block block in blocks) {
      final Map<String, Object?>? decoded = _decode(block.body);
      if (decoded == null || decoded['schema'] != expectedSchema) {
        continue;
      }
      contractCount++;
      contract = block;
    }
    if (contractCount > 1) {
      tags.add('multiple_contract_blocks');
    }
    if (contract == null) {
      if (!reply.contains(expectedSchema)) {
        tags.add('no_contract');
      } else if (blocks.isNotEmpty) {
        tags.add('contract_block_invalid');
      } else if (reply.contains('{')) {
        tags.add('bare_json_no_fence');
      } else {
        tags.add('schema_mentioned_without_block');
      }
      return tags;
    }

    if (contract.infoString.trim() == 'json') {
      tags.add('json_fence_tag');
    }
    if (reply.substring(0, contract.openStart).trim().isNotEmpty) {
      tags.add('prose_before_block');
    }
    if (contract.closeEnd < 0) {
      tags.add('unclosed_fence');
    } else if (reply.substring(contract.closeEnd).trim().isNotEmpty) {
      tags.add('prose_after_block');
    }

    final Map<String, Object?> decoded = _decode(contract.body)!;
    if (decoded.keys.any((String key) => !_knownFields.contains(key))) {
      tags.add('extra_fields');
    }
    if (decoded['version'] != AiGradeContract.version) {
      tags.add('wrong_version');
    }
    for (final String field in <String>[
      if (scope.hasWriting) AiGradeContract.writingScoreField,
      if (scope.hasTranslation) AiGradeContract.translationScoreField,
    ]) {
      _scoreTags(decoded[field], field, tags);
    }
    for (final String field in <String>[
      if (scope.hasWriting) AiGradeContract.writingFeedbackField,
      if (scope.hasTranslation) AiGradeContract.translationFeedbackField,
    ]) {
      final Object? value = decoded[field];
      if (value is! String || value.trim().isEmpty) {
        tags.add('feedback_missing');
      } else if (value.trim().length > 120) {
        tags.add('feedback_long');
      }
    }
    final Object? confidence = decoded[AiGradeContract.confidenceField];
    if (confidence == null) {
      tags.add('confidence_absent');
    } else if (AiConfidence.fromKey(confidence) == null) {
      tags.add('confidence_invalid');
    }
    return tags;
  }

  static void _scoreTags(Object? value, String field, Set<String> tags) {
    if (value == null) {
      tags.add('score_field_missing');
      return;
    }
    if (value is String) {
      tags.add('score_as_string');
      return;
    }
    if (value is! num) {
      tags.add('score_not_a_number');
      return;
    }
    if (value is double && !value.isFinite) {
      tags.add('score_out_of_range');
      return;
    }
    if (value is double && value != value.roundToDouble()) {
      tags.add('score_fractional');
    }
    if (value < 0 || value > AiGradeContract.maxScore15) {
      tags.add('score_out_of_range');
      // 30-107 is the writing or translation slice of the 710 scale, so a
      // number in that window is a scale mix-up rather than a typo.
      if (value >= 30 && value <= 106.5) {
        tags.add('score_on_710_scale');
      }
    }
    if (value is int) {
      tags.add('score_integer');
    }
  }

  /// Fenced blocks with their offsets, plus the tag a broken fence deserves.
  static List<_Block> _blocks(String reply, Set<String> tags) {
    final List<_Block> blocks = <_Block>[];
    int cursor = 0;
    bool unclosed = false;
    for (final RegExpMatch open in _fenceOpen.allMatches(reply)) {
      if (open.start < cursor) {
        continue;
      }
      final int bodyStart = open.end;
      final int close = reply.indexOf('```', bodyStart);
      final String info = reply.substring(open.start + 3, open.end - 1).trim();
      if (close < 0) {
        blocks.add(
          _Block(
            openStart: open.start,
            body: reply.substring(bodyStart).trimRight(),
            closeEnd: -1,
            infoString: info,
          ),
        );
        unclosed = true;
        break;
      }
      blocks.add(
        _Block(
          openStart: open.start,
          body: reply.substring(bodyStart, close),
          closeEnd: close + 3,
          infoString: info,
        ),
      );
      cursor = close + 3;
    }
    if (unclosed) {
      tags.add('unclosed_fence');
    }
    return blocks;
  }

  static Map<String, Object?>? _decode(String body) {
    try {
      final Object? decoded = jsonDecode(body.trim());
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}

final class _Block {
  const _Block({
    required this.openStart,
    required this.body,
    required this.closeEnd,
    required this.infoString,
  });

  final int openStart;
  final String body;

  /// Offset just past the closing fence, or -1 when the fence never closes.
  final int closeEnd;
  final String infoString;
}
