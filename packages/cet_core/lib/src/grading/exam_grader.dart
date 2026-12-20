import '../model/exam_profile.dart';
import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';

abstract final class ExamGrader {
  /// Grades the objective sections against their answer keys.
  ///
  /// It grades nothing the app cannot prove from a key. Writing and translation
  /// carry no score here; their points come from the AI grade the student pastes
  /// back after the attempt, and [SectionScorecard] composes them.
  static GradingResult grade({
    required ExamPaper paper,
    required Map<QuestionNum, String> listeningAnswers,
    required Map<QuestionNum, String> readingAnswers,
    required bool hasAudio,
    Map<QuestionNum, String> userListeningKeys = const <QuestionNum, String>{},
    Map<QuestionNum, String> userReadingKeys = const <QuestionNum, String>{},
  }) {
    final Map<QuestionNum, String> effectiveListeningKeys =
        <QuestionNum, String>{
      ...paper.listeningKeys,
      ...userListeningKeys,
    };
    final Map<QuestionNum, String> effectiveReadingKeys = <QuestionNum, String>{
      ...paper.readingKeys,
      ...userReadingKeys,
    };

    final bool hasListeningKey = effectiveListeningKeys.isNotEmpty;
    final bool hasReadingKey = effectiveReadingKeys.isNotEmpty;
    final bool hasKey = hasListeningKey || hasReadingKey;

    int lCorrect = 0;
    int lTotal = 0;
    final List<QuestionGradeDetail> lDetails = <QuestionGradeDetail>[];
    if (hasListeningKey) {
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(effectiveListeningKeys)) {
        lTotal++;
        final String user =
            (listeningAnswers[entry.key] ?? '').trim().toUpperCase();
        final String correct = entry.value;
        final bool ok = user == correct.trim().toUpperCase();
        if (ok) {
          lCorrect++;
        }
        lDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: user,
            correctAnswer: correct,
            isCorrect: ok,
          ),
        );
      }
    } else {
      lTotal = listeningAnswers.length;
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(listeningAnswers)) {
        lDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: entry.value.trim().toUpperCase(),
            correctAnswer: '',
          ),
        );
      }
    }

    final Map<String, String> wordToLetter = clozeWordToLetter(paper.cloze);

    int rCorrect = 0;
    int rTotal = 0;
    final List<QuestionGradeDetail> rDetails = <QuestionGradeDetail>[];
    if (hasReadingKey) {
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(effectiveReadingKeys)) {
        rTotal++;
        String user = (readingAnswers[entry.key] ?? '').trim().toUpperCase();
        if (paper.readingQuestionSubType(entry.key) == ReadingSubType.cloze) {
          user = wordToLetter[user] ?? user;
        }
        final String correct = entry.value;
        final bool ok = user == correct.trim().toUpperCase();
        if (ok) {
          rCorrect++;
        }
        rDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: user,
            correctAnswer: correct,
            isCorrect: ok,
          ),
        );
      }
    } else {
      rTotal = readingAnswers.length;
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(readingAnswers)) {
        final String display = entry.value.trim().toUpperCase();
        final String user =
            paper.readingQuestionSubType(entry.key) == ReadingSubType.cloze
                ? (wordToLetter[display] ?? display)
                : display;
        rDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: user,
            correctAnswer: '',
          ),
        );
      }
    }

    final ExamProfile profile = paper.profile;
    final int l710 =
        lTotal > 0 ? ((lCorrect / lTotal) * profile.listeningMax710).round() : 0;
    final int r710 =
        rTotal > 0 ? ((rCorrect / rTotal) * profile.readingMax710).round() : 0;

    return GradingResult(
      l710: l710,
      r710: r710,
      lDetails: lDetails,
      rDetails: rDetails,
      lCorrect: lCorrect,
      lTotal: lTotal,
      rCorrect: rCorrect,
      rTotal: rTotal,
      hasKey: hasKey,
      hasListeningKey: hasListeningKey,
      hasReadingKey: hasReadingKey,
      hasAudio: hasAudio,
    );
  }

  /// Builds a first-wins uppercase word-to-letter map for a cloze word bank.
  static Map<String, String> clozeWordToLetter(ClozeSection? cloze) {
    if (cloze == null) {
      return const <String, String>{};
    }
    final Map<String, String> wordToLetter = <String, String>{};
    for (final ClozeWordItem item in cloze.wordBank) {
      final String normalizedWord = item.word.trim().toUpperCase();
      final String normalizedLetter = item.letter.trim().toUpperCase();
      if (normalizedWord.isEmpty || normalizedLetter.isEmpty) {
        continue;
      }
      wordToLetter.putIfAbsent(normalizedWord, () => normalizedLetter);
    }
    return wordToLetter;
  }

  /// Maps a cloze word to its bank letter (first-wins on duplicate words);
  /// letters and unknown tokens are returned trimmed and uppercased.
  static String normalizeClozeAnswer(ClozeSection? cloze, String raw) {
    final String upper = raw.trim().toUpperCase();
    if (upper.isEmpty || cloze == null) {
      return upper;
    }
    return clozeWordToLetter(cloze)[upper] ?? upper;
  }

  static List<MapEntry<QuestionNum, String>> _sortedEntries(
    Map<QuestionNum, String> source,
  ) {
    final List<MapEntry<QuestionNum, String>> entries = source.entries.toList()
      ..sort(
        (MapEntry<QuestionNum, String> a, MapEntry<QuestionNum, String> b) =>
            a.key.value.compareTo(b.key.value),
      );
    return entries;
  }
}