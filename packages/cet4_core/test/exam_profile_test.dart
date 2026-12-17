import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

void main() {
  group('ExamProfile CET-4', () {
    const ExamProfile profile = ExamProfile.cet4;

    test('keeps the timing the CET-4 engine already ships', () {
      expect(profile.level, ExamLevel.cet4);
      expect(profile.totalMinutes, 125);
      expect(profile.writingLimit.value, 1800000);
      expect(profile.listeningLimit.value, 1500000);
      expect(profile.readingLimit.value, 2400000);
      expect(profile.translationLimit.value, 1800000);
      expect(profile.unifiedReadingTranslationLimit.value, 4200000);
    });

    test('keeps the 25-minute listening question ranges', () {
      expect(profile.listeningSections, hasLength(3));
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.name),
        <String>['Section A', 'Section B', 'Section C'],
      );
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.firstQuestion),
        <int>[1, 8, 16],
      );
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.lastQuestion),
        <int>[7, 15, 25],
      );
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.description),
        <String>['新闻', '长对话', '短文'],
      );
      expect(profile.listeningSections.first.contains(7), isTrue);
      expect(profile.listeningSections.first.contains(8), isFalse);
    });

    test('keeps the 710 scale and CET-4 maxima', () {
      expect(profile.max710, 710);
      expect(profile.listeningMax710, 248.5);
      expect(profile.readingMax710, 248.5);
      expect(profile.subjectiveMax710, 106.5);
      expect(profile.noListeningMax710, 461.5);
      expect(profile.passLine710, 425);
      expect(profile.strongLine710, 500);
      expect(profile.max710Text, '710');
      expect(profile.noListeningMax710Text, '461.5');
      expect(profile.sectionMax710(SectionKind.writing), 106.5);
      expect(profile.sectionMax710(SectionKind.listening), 248.5);
      expect(profile.sectionMax710(SectionKind.reading), 248.5);
      expect(profile.sectionMax710(SectionKind.translation), 106.5);
    });

    test('keeps the CET-4 word and character targets', () {
      expect(profile.writingWordsMin, 120);
      expect(profile.writingWordsMax, 180);
      expect(profile.translationCharsMin, 140);
      expect(profile.translationCharsMax, 160);
    });

    test('keeps the CET-4 BVID default and AI contract', () {
      expect(profile.defaultBiliBvid, StandardListening.defaultBiliBvid);
      expect(profile.aiSchema, 'cet4-ai-grade');
      expect(profile.promptVersion, '2');
      expect(profile.aiPersona, contains('CET-4'));
    });
  });

  group('ExamProfile CET-6', () {
    const ExamProfile profile = ExamProfile.cet6;

    test('uses the 130-minute shape with a 30-minute listening section', () {
      expect(profile.level, ExamLevel.cet6);
      expect(profile.totalMinutes, 130);
      expect(profile.writingLimit.value, 1800000);
      expect(profile.listeningLimit.value, 1800000);
      expect(profile.readingLimit.value, 2400000);
      expect(profile.translationLimit.value, 1800000);
      expect(profile.unifiedReadingTranslationLimit.value, 4200000);
    });

    test('moves the Section A/B boundary to 8/9', () {
      expect(profile.listeningSections, hasLength(3));
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.firstQuestion),
        <int>[1, 9, 16],
      );
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.lastQuestion),
        <int>[8, 15, 25],
      );
      expect(
        profile.listeningSections.map((ListeningSectionSpec s) => s.description),
        <String>['长对话', '篇章', '讲座/讲话'],
      );
      expect(profile.listeningSections.first.contains(8), isTrue);
      expect(profile.listeningSections[1].contains(8), isFalse);
    });

    test('keeps the 710 scale and CET-6 word targets', () {
      expect(profile.max710, 710);
      expect(profile.listeningMax710, 248.5);
      expect(profile.readingMax710, 248.5);
      expect(profile.subjectiveMax710, 106.5);
      expect(profile.noListeningMax710, 461.5);
      expect(profile.passLine710, 425);
      expect(profile.strongLine710, 500);
      expect(profile.writingWordsMin, 150);
      expect(profile.writingWordsMax, 200);
      expect(profile.translationCharsMin, 180);
      expect(profile.translationCharsMax, 200);
    });

    test('has no default BVID and its own AI schema', () {
      expect(profile.defaultBiliBvid, isNull);
      expect(profile.aiSchema, 'cet6-ai-grade');
      expect(profile.promptVersion, '2');
      expect(profile.aiPersona, contains('CET-6'));
    });
  });

  group('ExamProfile lookups', () {
    test('of maps every level to its profile', () {
      expect(ExamProfile.of(ExamLevel.cet4), same(ExamProfile.cet4));
      expect(ExamProfile.of(ExamLevel.cet6), same(ExamProfile.cet6));
    });

    test('sectionLimit returns the profile timing for each section', () {
      expect(ExamProfile.cet4.sectionLimit(SectionKind.listening).value, 1500000);
      expect(ExamProfile.cet6.sectionLimit(SectionKind.listening).value, 1800000);
      for (final SectionKind section in <SectionKind>[
        SectionKind.writing,
        SectionKind.reading,
        SectionKind.translation,
      ]) {
        expect(
          ExamProfile.cet6.sectionLimit(section),
          ExamProfile.cet4.sectionLimit(section),
          reason: 'only listening differs between the two levels',
        );
      }
    });

    test('ExamLevel.tryParse reads exactly the two ASCII keys', () {
      expect(ExamLevel.tryParse('cet4'), ExamLevel.cet4);
      expect(ExamLevel.tryParse('cet6'), ExamLevel.cet6);
      expect(ExamLevel.tryParse(' CET-6 '), isNull);
      expect(ExamLevel.tryParse('cet'), isNull);
      expect(ExamLevel.tryParse(null), isNull);
      expect(ExamLevel.tryParse(6), isNull);
    });

    test('report prompt version agrees with the builder', () {
      expect(
        MarkdownReportBuilder.promptVersion,
        ExamProfile.cet4.promptVersion,
      );
    });

    test('AiGradeContract accepts both level schemas', () {
      expect(
        AiGradeContract.supportedSchemas,
        <String>{'cet4-ai-grade', 'cet6-ai-grade'},
      );
      expect(AiGradeContract.isSupportedSchema(ExamProfile.cet4.aiSchema), isTrue);
      expect(AiGradeContract.isSupportedSchema(ExamProfile.cet6.aiSchema), isTrue);
      expect(AiGradeContract.isSupportedSchema('cet5-ai-grade'), isFalse);
      expect(AiGradeContract.isSupportedSchema(null), isFalse);
    });
  });
  group('Reducer timing follows the paper profile', () {
    ExamState stateFor(String levelLine) {
      final String raw = '''
=== META ===
id: timer_paper
title: Timer
session: 2020.09
set: 1
format: modern
${levelLine}
listening_mode: none
''';
      return ExamReducer.initialState(paper: PaperCorpusParser.parsePaper(raw));
    }

    test('CET-4 keeps the 25-minute listening limit', () {
      final ExamState state = stateFor('');
      expect(
        ExamReducer.timerPoolLimit(state, SectionKind.listening)!.value,
        1500000,
      );
      expect(
        ExamReducer.timerPoolLimit(state, SectionKind.writing)!.value,
        1800000,
      );
    });

    test('CET-6 asks for the 30-minute listening limit', () {
      final ExamState state = stateFor('level: cet6');
      expect(
        ExamReducer.timerPoolLimit(state, SectionKind.listening)!.value,
        1800000,
      );
      expect(
        ExamReducer.timerPoolLimit(state, SectionKind.writing)!.value,
        1800000,
      );
    });

    test('both levels pool reading and translation into 70 minutes', () {
      for (final String levelLine in <String>['', 'level: cet6']) {
        final ExamState state = stateFor(levelLine);
        expect(
          ExamReducer.timerPoolLimit(state, SectionKind.reading)!.value,
          4200000,
          reason: 'level line: $levelLine',
        );
        expect(
          ExamReducer.timerPoolLimit(state, SectionKind.translation)!.value,
          4200000,
        );
      }
    });
  });
}
