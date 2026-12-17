import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

AttemptRecord _attempt({ExamLevel examLevel = ExamLevel.cet4}) {
  return AttemptRecord(
    id: 'a1',
    paperId: const PaperId('2026_06_1'),
    paperTitle: 'Attempt',
    submittedAt: DateTime.utc(2026, 6, 1),
    mode: const StrictMockMode(),
    result: const GradingResult(
      l710: 0,
      r710: 0,
      lDetails: <QuestionGradeDetail>[],
      rDetails: <QuestionGradeDetail>[],
      lCorrect: 0,
      lTotal: 0,
      rCorrect: 0,
      rTotal: 0,
      hasKey: false,
      hasListeningKey: false,
      hasReadingKey: false,
      hasAudio: true,
    ),
    totalElapsed: const Millis(0),
    writingDraft: '',
    translationDraft: '',
    listeningAnswers: const <QuestionNum, String>{},
    readingAnswers: const <QuestionNum, String>{},
    examLevel: examLevel,
  );
}

void main() {
  group('exam level on stored records', () {
    test('attempts default to CET-4', () {
      expect(_attempt().examLevel, ExamLevel.cet4);
    });

    test('attempt copyWith moves the level and keeps the rest', () {
      final AttemptRecord original = _attempt();
      final AttemptRecord moved = original.copyWith(examLevel: ExamLevel.cet6);
      expect(moved.examLevel, ExamLevel.cet6);
      expect(moved.id, original.id);
      expect(moved.paperId, original.paperId);
      expect(moved.submittedAt, original.submittedAt);
      expect(moved.totalElapsed, original.totalElapsed);
    });

    test('withAiGrade keeps the exam level', () {
      final AttemptRecord graded = _attempt(examLevel: ExamLevel.cet6)
          .withAiGrade(
        grade: const AiGrade(
          writing: SubjectiveGrade(score15: 10, feedback: 'ok'),
        ),
        reply: 'reply',
      );
      expect(graded.examLevel, ExamLevel.cet6);
      expect(graded.aiGrade!.writing15, 10);
    });

    test('mistakes default to CET-4 and copyWith carries level and mastery', () {
      final MistakeEntry entry = MistakeEntry(
        id: 'm1',
        paperId: const PaperId('2026_06_1'),
        section: SectionKind.reading,
        questionNum: const QuestionNum(46),
        userAnswer: 'A',
        correctAnswer: 'B',
        recordedAt: DateTime.utc(2026, 6, 1),
      );
      expect(entry.examLevel, ExamLevel.cet4);
      expect(entry.mastered, isFalse);

      final MistakeEntry moved = entry.copyWith(
        examLevel: ExamLevel.cet6,
        mastered: true,
      );
      expect(moved.examLevel, ExamLevel.cet6);
      expect(moved.mastered, isTrue);
      expect(moved.wrongCount, entry.wrongCount);
      expect(moved.questionNum, entry.questionNum);
    });
  });

  group('UserPreferences defaultExamLevel', () {
    test('defaults to CET-4', () {
      expect(const UserPreferences().defaultExamLevel, ExamLevel.cet4);
    });

    test('copyWith carries the level and every other field', () {
      const UserPreferences prefs = UserPreferences(
        darkMode: true,
        fontScale: 1.2,
        language: AppLanguage.zh,
      );
      final UserPreferences moved = prefs.copyWith(
        defaultExamLevel: ExamLevel.cet6,
      );
      expect(moved.defaultExamLevel, ExamLevel.cet6);
      expect(moved.darkMode, isTrue);
      expect(moved.fontScale, 1.2);
      expect(moved.language, AppLanguage.zh);
    });
  });
}