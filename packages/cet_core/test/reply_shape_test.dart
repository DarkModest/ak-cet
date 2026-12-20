import 'package:cet_core/cet_core.dart';
import 'package:test/test.dart';

import '../tool/ai_grade_eval/reply_shape.dart';

const ReportScope _writingScope = ReportScope(
  isStrictMock: true,
  sections: <SectionKind>{SectionKind.writing},
  readingSubTypes: ReportScope.allReadingSubTypes,
);

String _block(String body) => '```cet4-ai-grade\n$body\n```';

void main() {
  test('non-finite score is tagged out of range without throwing', () {
    final Set<String> tags = ReplyShape.inspect(
      _block(
        '{"schema": "cet4-ai-grade", "version": 1, '
        '"writing_15": 1e999, "writing_feedback": "还行。"}',
      ),
      scope: _writingScope,
    );

    expect(tags, contains('score_out_of_range'));
  });

  test('tags the last contract block while the parser rejects its text score',
      () {
    final String numeric = _block(
      '{"schema": "cet4-ai-grade", "version": 1, '
      '"writing_15": 5, "writing_feedback": "旧。"}',
    );
    final String textual = _block(
      '{"schema": "cet4-ai-grade", "version": 1, '
      '"writing_15": "eleven", "writing_feedback": "新。"}',
    );
    final String reply = '$numeric\n$textual';

    final AiGradeParseResult parsed = AiGradeParser.parse(
      reply,
      scope: _writingScope,
    );
    final Set<String> tags = ReplyShape.inspect(reply, scope: _writingScope);

    expect(parsed, isA<AiGradeRejected>());
    expect(
        (parsed as AiGradeRejected).reason, AiGradeRejection.scoreNotInteger);
    expect(tags, contains('score_as_string'));
  });

  test('inspects the latest contract block, matching the parser', () {
    final Set<String> tags = ReplyShape.inspect(
      '${_block('{"schema": "cet4-ai-grade", "version": 1, "writing_15": 5, "writing_feedback": "旧。"}')}\n'
      '${_block('{"schema": "cet4-ai-grade", "version": 1, "writing_15": 12, "extra": true, "writing_feedback": "新。"}')}',
      scope: _writingScope,
    );

    expect(tags, contains('multiple_contract_blocks'));
    expect(tags, contains('extra_fields'));
  });

  test('inspect respects expectedSchema for CET-6 replies', () {
    const String cet6Reply =
        '```cet6-ai-grade\n'
        '{"schema": "cet6-ai-grade", "version": 1, '
        '"writing_15": 11, "writing_feedback": "还行。", '
        '"confidence": "medium"}\n```';

    final Set<String> matchingTags = ReplyShape.inspect(
      cet6Reply,
      scope: _writingScope,
      expectedSchema: 'cet6-ai-grade',
    );
    expect(matchingTags, contains('score_integer'));
    expect(matchingTags, isNot(contains('no_contract')));

    final Set<String> mismatchedTags = ReplyShape.inspect(
      cet6Reply,
      scope: _writingScope,
      expectedSchema: 'cet4-ai-grade',
    );
    expect(mismatchedTags, contains('no_contract'));
  });
}
