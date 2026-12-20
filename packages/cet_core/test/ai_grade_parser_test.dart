import 'package:cet_core/cet_core.dart';
import 'package:test/test.dart';

const ReportScope _mockScope = ReportScope(
  isStrictMock: true,
  sections: ReportScope.allSections,
  readingSubTypes: ReportScope.allReadingSubTypes,
);

const ReportScope _writingOnlyScope = ReportScope(
  isStrictMock: false,
  sections: <SectionKind>{SectionKind.writing},
  readingSubTypes: ReportScope.allReadingSubTypes,
);

const String _validBlock = '''
```cet4-ai-grade
{
  "schema": "cet4-ai-grade",
  "version": 1,
  "writing_15": 11,
  "writing_feedback": "结构完整，但第三段论据单薄。",
  "translation_15": 9,
  "translation_feedback": "漏译了“无形的”，且两处搭配不准。",
  "confidence": "medium",
  "notes": "按 15 分制整体评分。"
}
```''';

AiGradeAccepted _accepted(
  String reply, {
  ReportScope scope = _mockScope,
}) {
  final AiGradeParseResult result = AiGradeParser.parse(reply, scope: scope);
  expect(
    result,
    isA<AiGradeAccepted>(),
    reason: 'expected an accepted grade, got $result',
  );
  return result as AiGradeAccepted;
}

AiGradeRejected _rejected(
  String reply, {
  ReportScope scope = _mockScope,
}) {
  final AiGradeParseResult result = AiGradeParser.parse(reply, scope: scope);
  expect(
    result,
    isA<AiGradeRejected>(),
    reason: 'expected a rejection, got $result',
  );
  return result as AiGradeRejected;
}

void main() {
  group('AiGradeParser accepts the contract', () {
    test('reads both scores, feedback, confidence, and notes', () {
      final AiGrade grade = _accepted(_validBlock).grade;

      expect(grade.writing15, 11);
      expect(grade.translation15, 9);
      expect(grade.writing!.feedback, contains('结构完整'));
      expect(grade.translation!.feedback, contains('漏译'));
      expect(grade.confidence, AiConfidence.medium);
      expect(grade.notes, '按 15 分制整体评分。');
    });

    test('ignores prose before and after the block', () {
      const String reply = '''
# 成绩分析报告

你的写作结构清晰，但论证不足。

```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 10, "writing_feedback": "论据不足。", "translation_15": 8, "translation_feedback": "漏译较多。"}
```

以上分数按四级 15 分制给出，回头见。''';

      final AiGrade grade = _accepted(reply).grade;

      expect(grade.writing15, 10);
      expect(grade.translation15, 8);
      expect(grade.confidence, isNull);
    });

    test('reads a block tagged json when the schema names the contract', () {
      const String reply = '''
```json
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 12, "writing_feedback": "切题。", "translation_15": 7, "translation_feedback": "信息点丢失。"}
```''';

      expect(_accepted(reply).grade.writing15, 12);
    });

    test('reads a final block whose closing fence is missing', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 13, "writing_feedback": "好。", "translation_15": 11, "translation_feedback": "基本达意。"}''';

      final AiGrade grade = _accepted(reply).grade;

      expect(grade.writing15, 13);
      expect(grade.translation15, 11);
    });

    test('a writing-only scope requires only the writing fields', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 14, "writing_feedback": "扣分只在拼写。", "translation_15": 3, "translation_feedback": "不在本次练习范围。"}
```''';

      final AiGrade grade = _accepted(
        reply,
        scope: _writingOnlyScope,
      ).grade;

      expect(grade.writing15, 14);
      expect(grade.translation, isNull);
    });

    test('stored JSON round-trips without losing a section', () {
      final AiGrade grade = _accepted(_validBlock).grade;
      final AiGrade? restored = AiGrade.fromStoredJson(grade.toJson());

      expect(restored, isNotNull);
      expect(restored!.writing15, 11);
      expect(restored.translation15, 9);
      expect(restored.writing!.feedback, grade.writing!.feedback);
      expect(restored.confidence, AiConfidence.medium);
      expect(restored.notes, grade.notes);
    });

    test('the 710 conversion keeps the section maximum reachable', () {
      expect(AiGrade.points710(0), 0);
      expect(AiGrade.points710(10), 71);
      expect(AiGrade.points710(15), 107);
    });
  });

  group('AiGradeParser rejects what it cannot trust', () {
    test('no block at all', () {
      final AiGradeRejected rejected = _rejected('这里只有分析正文，没有分数。');

      expect(rejected.reason, AiGradeRejection.blockMissing);
    });

    test('malformed JSON inside a contract block', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11,}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.invalidJson);
    });

    test('malformed latest contract block wins over an older valid block', () {
      final String reply = '$_validBlock\n```cet4-ai-grade\n'
          '{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11,}\n```';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.invalidJson);
    });

    test('non-finite score is rejected instead of throwing', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 1e999, "writing_feedback": "还行。", "translation_15": 9, "translation_feedback": "漏译。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.scoreOutOfRange);
      expect(rejected.field, AiGradeContract.writingScoreField);
    });

    test('a missing in-scope score', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11, "writing_feedback": "还行。", "translation_feedback": "漏译。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.scoreMissing);
      expect(rejected.field, AiGradeContract.translationScoreField);
    });

    test('a score outside the 15-point scale', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 16, "writing_feedback": "满分以上。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.scoreOutOfRange);
      expect(rejected.field, AiGradeContract.writingScoreField);
      expect(rejected.detail, '16');
    });

    test('a negative score', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": -1, "writing_feedback": "负分。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      expect(
        _rejected(reply).reason,
        AiGradeRejection.scoreOutOfRange,
      );
    });

    test('a fractional score', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11.5, "writing_feedback": "半分的写法。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.scoreNotInteger);
      expect(rejected.detail, '11.5');
    });

    test('a score handed in as text', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": "11", "writing_feedback": "字符串分数。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      expect(
        _rejected(reply).reason,
        AiGradeRejection.scoreNotInteger,
      );
    });

    test('empty feedback', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11, "writing_feedback": "  ", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.feedbackMissing);
      expect(rejected.field, AiGradeContract.writingFeedbackField);
    });

    test('an unknown contract version', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 2, "writing_15": 11, "writing_feedback": "新版本。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.unsupportedVersion);
      expect(rejected.field, 'version');
      expect(rejected.detail, '2');
    });

    test('an unknown confidence level', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11, "writing_feedback": "还行。", "translation_15": 9, "translation_feedback": "一般。", "confidence": "high-ish"}
```''';

      final AiGradeRejected rejected = _rejected(reply);

      expect(rejected.reason, AiGradeRejection.confidenceInvalid);
      expect(rejected.detail, 'high-ish');
    });

    test('a writing-only scope still requires writing', () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeRejected rejected = _rejected(
        reply,
        scope: _writingOnlyScope,
      );

      expect(rejected.reason, AiGradeRejection.scoreMissing);
      expect(rejected.field, AiGradeContract.writingScoreField);
    });

    test('a broken stored grade reads as null instead of throwing', () {
      expect(AiGrade.fromStoredJson(const <String, Object?>{}), isNull);
      expect(AiGrade.fromStoredJson('not a map'), isNull);
      expect(
        AiGrade.fromStoredJson(const <String, Object?>{
          'writing': <String, Object?>{'score15': 'x', 'feedback': 'y'},
        }),
        isNull,
      );
    });

    test('SubjectiveGrade.fromJson rejects out-of-range scores', () {
      expect(
        SubjectiveGrade.fromJson(const <String, Object?>{
          'score15': -1,
          'feedback': 'neg',
        }),
        isNull,
      );
      expect(
        SubjectiveGrade.fromJson(const <String, Object?>{
          'score15': 16,
          'feedback': 'too high',
        }),
        isNull,
      );
      expect(
        SubjectiveGrade.fromJson(const <String, Object?>{
          'score15': 0,
          'feedback': 'blank',
        })?.score15,
        0,
      );
      expect(
        SubjectiveGrade.fromJson(const <String, Object?>{
          'score15': 15,
          'feedback': 'perfect',
        })?.score15,
        15,
      );
      expect(
        AiGrade.fromStoredJson(const <String, Object?>{
          'writing': <String, Object?>{'score15': 99, 'feedback': 'bad'},
        }),
        isNull,
      );
    });

    test('expectedSchema rejects mismatched supported schema', () {
      const String cet6Reply = '''
```cet6-ai-grade
{"schema": "cet6-ai-grade", "version": 1, "writing_15": 11, "writing_feedback": "还行。", "translation_15": 9, "translation_feedback": "一般。"}
```''';

      final AiGradeParseResult result = AiGradeParser.parse(
        cet6Reply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeRejected>());
      final AiGradeRejected rejected = result as AiGradeRejected;
      expect(rejected.reason, AiGradeRejection.invalidJson);
      expect(rejected.field, 'schema');
      expect(rejected.detail, 'cet6-ai-grade');
    });

    test('expectedSchema skips mismatched block when a matching block exists',
        () {
      const String mixedReply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 10, "writing_feedback": "匹配。", "translation_15": 8, "translation_feedback": "匹配。"}
```
```cet6-ai-grade
{"schema": "cet6-ai-grade", "version": 1, "writing_15": 14, "writing_feedback": "不匹配。", "translation_15": 14, "translation_feedback": "不匹配。"}
```''';

      final AiGradeParseResult result = AiGradeParser.parse(
        mixedReply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeAccepted>());
      final AiGrade grade = (result as AiGradeAccepted).grade;
      expect(grade.writing15, 10);
      expect(grade.translation15, 8);
    });

    test('reads an unclosed json fence at the end of the reply', () {
      const String unclosedJson = '''
以下是分析报告。
```json
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 12, "writing_feedback": "好。", "translation_15": 10, "translation_feedback": "准。"}''';

      final AiGradeParseResult accepted = AiGradeParser.parse(
        unclosedJson,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(accepted, isA<AiGradeAccepted>());
      expect((accepted as AiGradeAccepted).grade.writing15, 12);
      expect(accepted.grade.translation15, 10);

      final AiGradeParseResult mismatched = AiGradeParser.parse(
        unclosedJson,
        scope: _mockScope,
        expectedSchema: 'cet6-ai-grade',
      );
      expect(mismatched, isA<AiGradeRejected>());
      expect(
        (mismatched as AiGradeRejected).reason,
        AiGradeRejection.invalidJson,
      );
      expect(mismatched.detail, 'cet4-ai-grade');
    });

    test('inline backtick json phrase does not shadow unclosed contract fence',
        () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11, "writing_feedback": "ok ```json note", "translation_15": 9, "translation_feedback": "ok"}''';

      final AiGradeParseResult result = AiGradeParser.parse(
        reply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeAccepted>());
      expect((result as AiGradeAccepted).grade.writing15, 11);
      expect(result.grade.translation15, 9);
    });

    test('closed trailing json block does not shadow earlier contract fence',
        () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 13, "writing_feedback": "好。", "translation_15": 10, "translation_feedback": "准。"}
```json
{"other": true}
```''';

      final AiGradeParseResult result = AiGradeParser.parse(
        reply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeAccepted>());
      expect((result as AiGradeAccepted).grade.writing15, 13);
      expect(result.grade.translation15, 10);
    });

    test(
        'later valid unclosed block wins over earlier malformed closed block',
        () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11,}
```
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 12, "writing_feedback": "改进后。", "translation_15": 10, "translation_feedback": "准确。"}''';

      final AiGradeParseResult result = AiGradeParser.parse(
        reply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeAccepted>());
      expect((result as AiGradeAccepted).grade.writing15, 12);
      expect(result.grade.translation15, 10);
    });

    test(
        'malformed closed expected-schema block is not overridden by mismatched unclosed block',
        () {
      const String reply = '''
```cet4-ai-grade
{"schema": "cet4-ai-grade", "version": 1, "writing_15": 11,}
```
```cet6-ai-grade
{"schema": "cet6-ai-grade", "version": 1, "writing_15": 12, "writing_feedback": "错。", "translation_15": 10, "translation_feedback": "错。"}''';

      final AiGradeParseResult result = AiGradeParser.parse(
        reply,
        scope: _mockScope,
        expectedSchema: 'cet4-ai-grade',
      );
      expect(result, isA<AiGradeRejected>());
      final AiGradeRejected rejected = result as AiGradeRejected;
      expect(rejected.reason, AiGradeRejection.invalidJson);
      expect(rejected.field, isEmpty);
    });
  });
}
