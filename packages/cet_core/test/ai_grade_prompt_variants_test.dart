import 'dart:io';

import 'package:cet_core/cet_core.dart';
import 'package:test/test.dart';

import '../tool/ai_grade_eval/corpus.dart';
import '../tool/ai_grade_eval/exam_prompt.dart';
import '../tool/ai_grade_eval/prompt_variants.dart';

const String _writingDraft =
    'Nowadays, robots are becoming more and more popular in our life. '
    'They can help students find books in the library and send meals to the '
    'dormitory, so we can save a lot of time.';

const ReportScope _writingScope = ReportScope(
  isStrictMock: false,
  sections: <SectionKind>{SectionKind.writing},
  readingSubTypes: ReportScope.allReadingSubTypes,
);

const ReportScope _translationScope = ReportScope(
  isStrictMock: false,
  sections: <SectionKind>{SectionKind.translation},
  readingSubTypes: ReportScope.allReadingSubTypes,
);

const ReportScope _mockScope = ReportScope(
  isStrictMock: true,
  sections: ReportScope.allSections,
  readingSubTypes: ReportScope.allReadingSubTypes,
);

Directory _papersDir() {
  for (final String path in <String>['../../papers', 'papers', '../papers']) {
    final Directory dir = Directory(path);
    if (dir.existsSync()) {
      return dir;
    }
  }
  throw StateError('papers directory not found from ${Directory.current.path}');
}

CalibrationItem _item({required bool writing}) => CalibrationItem(
  id: writing ? 'w-mid-01' : 't-mid-01',
  section: writing ? SectionKind.writing : SectionKind.translation,
  band: CalibrationBand.mid,
  reference: 8,
  rationale: '结构完整但论据单薄。',
  draft: writing
      ? _writingDraft
      : 'Teachers are respected in China because they pass on knowledge to '
            'students and teach them how to be a good person.',
);

/// The first fenced sample block the contract section carries.
String _sampleBlock(String prompt) {
  final RegExpMatch? match = RegExp(
    '```${AiGradeContract.schema}\\n([\\s\\S]*?)```',
  ).firstMatch(prompt);
  expect(match, isNotNull, reason: 'the prompt must carry a sample block');
  return '```${AiGradeContract.schema}\n${match!.group(1)!}```';
}

String _contractTail(String prompt) {
  final int index = prompt.indexOf(GradingPromptVariants.marker);
  expect(index, greaterThan(0), reason: 'the prompt must carry a contract');
  return prompt.substring(index);
}

String _goldenPrompt() {
  for (final String path in <String>[
    'test/goldens/ai_prompt_2026_06_1.md',
    'packages/cet_core/test/goldens/ai_prompt_2026_06_1.md',
  ]) {
    final File file = File(path);
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  }
  throw StateError('prompt golden not found from ${Directory.current.path}');
}

Future<void> main() async {
  final ExamPromptSource source = ExamPromptSource.load(_papersDir().path);
  final String writingPrompt = source.build(_item(writing: true));
  final String translationPrompt = source.build(_item(writing: false));

  group('prompt variants keep the contract the parser accepts', () {
    for (final String variant in GradingPromptVariants.all) {
      test('$variant carries one parseable sample block', () {
        for (final (String prompt, ReportScope scope) in <(String, ReportScope)>[
          (
            GradingPromptVariants.apply(
              writingPrompt,
              scope: _writingScope,
              variant: variant,
            ),
            _writingScope,
          ),
          (
            GradingPromptVariants.apply(
              translationPrompt,
              scope: _translationScope,
              variant: variant,
            ),
            _translationScope,
          ),
          (
            GradingPromptVariants.apply(
              _goldenPrompt(),
              scope: _mockScope,
              variant: variant,
            ),
            _mockScope,
          ),
        ]) {
          final String sample = _sampleBlock(prompt);
          final AiGradeParseResult parsed = AiGradeParser.parse(
            sample,
            scope: scope,
          );
          expect(
            parsed,
            isA<AiGradeAccepted>(),
            reason: '$variant sample block must parse, got $parsed',
          );
          final AiGrade grade = (parsed as AiGradeAccepted).grade;
          expect(grade.isEmpty, isFalse);
        }
      });

      test('$variant lists only the in-scope section', () {
        final String writing = _contractTail(
          GradingPromptVariants.apply(
            writingPrompt,
            scope: _writingScope,
            variant: variant,
          ),
        );
        final String translation = _contractTail(
          GradingPromptVariants.apply(
            translationPrompt,
            scope: _translationScope,
            variant: variant,
          ),
        );
        expect(
          writing,
          contains(AiGradeContract.writingScoreField),
          reason: 'a writing-only run must ask for the writing score',
        );
        expect(
          writing,
          isNot(contains(AiGradeContract.translationScoreField)),
          reason: 'a writing-only run must not name the translation score',
        );
        expect(
          translation,
          contains(AiGradeContract.translationScoreField),
          reason: 'a translation-only run must ask for the translation score',
        );
        expect(
          translation,
          isNot(contains(AiGradeContract.writingScoreField)),
          reason: 'a translation-only run must not name the writing score',
        );
      });

      test('$variant leaves everything before the contract untouched', () {
        final String prompt = GradingPromptVariants.apply(
          writingPrompt,
          scope: _writingScope,
          variant: variant,
        );
        expect(prompt, startsWith('# SYSTEM INSTRUCTION'));
        expect(
          prompt.substring(0, prompt.indexOf(GradingPromptVariants.marker)),
          writingPrompt.substring(
            0,
            writingPrompt.indexOf(GradingPromptVariants.marker),
          ),
        );
      });

      test('$variant states the integer 15-point rule', () {
        final String tail = _contractTail(
          GradingPromptVariants.apply(
            writingPrompt,
            scope: _writingScope,
            variant: variant,
          ),
        );
        expect(tail, contains('15 分制'));
        expect(tail, contains('整数'));
        expect(tail, contains(AiGradeContract.confidenceField));
      });
    }

    test('the control arm is the production prompt, byte for byte', () {
      expect(
        GradingPromptVariants.apply(
          writingPrompt,
          scope: _writingScope,
          variant: GradingPromptVariants.control,
        ),
        writingPrompt,
      );
    });

    test('the anchor variants carry the five-band table', () {
      for (final String variant in <String>[
        GradingPromptVariants.anchors,
        GradingPromptVariants.first,
      ]) {
        final String tail = _contractTail(
          GradingPromptVariants.apply(
            writingPrompt,
            scope: _writingScope,
            variant: variant,
          ),
        );
        expect(tail, contains('| 档位 | 分数 | 判定标准 |'));
        expect(
          RegExp(r'^\| [^|]+ \| \d+-\d+ \|', multiLine: true).allMatches(tail).length,
          5,
          reason: 'five band rows: 0-3, 4-6, 7-9, 10-12, 13-15',
        );
      }
    });

    test('the first variant asks for the block before the report', () {
      final String tail = _contractTail(
        GradingPromptVariants.apply(
          writingPrompt,
          scope: _writingScope,
          variant: GradingPromptVariants.first,
        ),
      );
      expect(tail, contains('代码块放在回复的最开头'));
      expect(tail, contains('不超过 400 字'));
      expect(tail, contains('写成一行'));
      expect(tail, contains('只能出现这一个代码块'));
      expect(tail, contains('必须给出'));
    });

    test('an unknown variant is refused instead of falling back', () {
      expect(
        () => GradingPromptVariants.apply(
          writingPrompt,
          scope: _writingScope,
          variant: 'v3',
        ),
        throwsArgumentError,
      );
    });

    test('uses the passed ExamProfile schema and title instead of CET-4 literals',
        () {
      for (final String variant in <String>[
        GradingPromptVariants.anchors,
        GradingPromptVariants.first,
      ]) {
        final String tail = _contractTail(
          GradingPromptVariants.apply(
            writingPrompt,
            scope: _writingScope,
            variant: variant,
            profile: ExamProfile.cet6,
          ),
        );
        expect(tail, contains('cet6-ai-grade'));
        expect(tail, contains('六级'));
        expect(tail, isNot(contains('cet4-ai-grade')));
        expect(tail, isNot(contains('四级')));
      }
    });
  });
}