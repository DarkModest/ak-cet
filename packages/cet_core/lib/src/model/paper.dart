import 'exam_profile.dart';
import 'primitives.dart';

/// Completeness of a paper's objective answer keys.
///
/// * [full] — both listening (25) and reading (30) keys are complete.
/// * [partial] — at least one key is present but not all sections are complete.
/// * [none] — no objective keys at all.
/// * [unknown] — index entry predates keys-state tracking (legacy CET-4 data).
enum KeysState { full, partial, none, unknown }

final class PaperSummary {
  const PaperSummary({
    required this.id,
    required this.title,
    required this.session,
    required this.setNumber,
    required this.format,
    required this.sourceMode,
    required this.listeningSource,
    this.examLevel = ExamLevel.cet4,
    this.sharedReadingFrom,
    required this.answerSource,
    required this.hasListeningKeys,
    required this.hasReadingKeys,
    required this.hasRefWriting,
    required this.hasRefTranslation,
    required this.path,
    this.warnings = const <String>[],
    this.listeningKeysCount = 0,
    this.readingKeysCount = 0,
    this.keysState = KeysState.unknown,
  });

  final PaperId id;
  final String title;
  final String session;
  final int setNumber;
  final PaperFormat format;
  final String sourceMode;
  final ListeningSource listeningSource;
  final ExamLevel examLevel;
  final PaperId? sharedReadingFrom;
  final String answerSource;
  final bool hasListeningKeys;
  final bool hasReadingKeys;
  final bool hasRefWriting;
  final bool hasRefTranslation;
  final String path;
  final List<String> warnings;

  /// Number of listening answer keys present (0-25).
  final int listeningKeysCount;

  /// Number of reading answer keys present (0-30).
  final int readingKeysCount;

  /// Completeness of the objective answer keys.
  final KeysState keysState;
}

final class PaperKeyIndex {
  PaperKeyIndex(Iterable<PaperSummary> summaries)
      : _byId = <PaperId, PaperSummary>{
          for (final PaperSummary summary in summaries) summary.id: summary,
        };

  final Map<PaperId, PaperSummary> _byId;

  bool hasObjectiveKeys(PaperSummary summary) {
    return summary.hasListeningKeys || _hasReadingKeys(summary.id, <PaperId>{});
  }

  bool _hasReadingKeys(PaperId id, Set<PaperId> visiting) {
    if (!visiting.add(id)) {
      return false;
    }
    final PaperSummary? summary = _byId[id];
    if (summary == null) {
      return false;
    }
    if (summary.hasReadingKeys) {
      return true;
    }
    final PaperId? sourceId = summary.sharedReadingFrom;
    return sourceId != null && _hasReadingKeys(sourceId, visiting);
  }
}

final class McqQuestion {
  const McqQuestion({
    required this.num,
    required this.stem,
    required this.options,
  });

  final QuestionNum num;
  final String stem;
  final List<String> options;
}

final class ListeningSection {
  const ListeningSection({
    required this.name,
    required this.questions,
    required this.rawText,
  });

  final String name;
  final List<McqQuestion> questions;
  final String rawText;
}

final class ClozeWordItem {
  const ClozeWordItem({
    required this.letter,
    required this.word,
  });

  final String letter;
  final String word;
}

final class ClozeSection {
  const ClozeSection({
    required this.passage,
    required this.blankNums,
    required this.wordBank,
    required this.minNum,
    required this.maxNum,
  });

  final String passage;
  final List<QuestionNum> blankNums;
  final List<ClozeWordItem> wordBank;
  final int minNum;
  final int maxNum;
}

final class MatchParagraph {
  const MatchParagraph({
    required this.letter,
    required this.text,
  });

  final String letter;
  final String text;
}

final class MatchStatement {
  const MatchStatement({
    required this.num,
    required this.stem,
  });

  final QuestionNum num;
  final String stem;
}

final class MatchSection {
  const MatchSection({
    required this.paragraphs,
    required this.statements,
    required this.minNum,
    required this.maxNum,
  });

  final List<MatchParagraph> paragraphs;
  final List<MatchStatement> statements;
  final int minNum;
  final int maxNum;
}

final class CarefulPassage {
  const CarefulPassage({
    required this.index,
    required this.title,
    required this.prose,
    required this.questions,
  });

  final int index;
  final String title;
  final String prose;
  final List<McqQuestion> questions;
}

final class CarefulSection {
  const CarefulSection({
    required this.passages,
    required this.minNum,
    required this.maxNum,
  });

  final List<CarefulPassage> passages;
  final int minNum;
  final int maxNum;
}

final class PaperReferences {
  const PaperReferences({
    this.writing,
    this.translation,
  });

  final String? writing;
  final String? translation;
}

final class ExamPaper {
  const ExamPaper({
    required this.summary,
    required this.writingPrompt,
    required this.listeningSections,
    this.cloze,
    this.match,
    this.careful,
    required this.translationZh,
    required this.listeningKeys,
    required this.readingKeys,
    required this.references,
  });

  final PaperSummary summary;
  final String writingPrompt;
  final List<ListeningSection> listeningSections;
  final ClozeSection? cloze;
  final MatchSection? match;
  final CarefulSection? careful;
  final String translationZh;
  final Map<QuestionNum, String> listeningKeys;
  final Map<QuestionNum, String> readingKeys;
  final PaperReferences references;

  bool get isLegacy => summary.format == PaperFormat.legacy;

  /// This paper's exam level rules.
  ExamProfile get profile => ExamProfile.of(summary.examLevel);

  bool get hasListening => listeningSections.any(
        (ListeningSection section) =>
            section.questions.isNotEmpty || section.rawText.trim().isNotEmpty,
      );

  List<McqQuestion> get listeningQuestions => <McqQuestion>[
        for (final ListeningSection section in listeningSections)
          ...section.questions,
      ];

  ReadingSubType? readingQuestionSubType(QuestionNum q) {
    final ClozeSection? clozeSection = cloze;
    if (clozeSection != null &&
        (clozeSection.blankNums.isNotEmpty
            ? clozeSection.blankNums.contains(q)
            : _inRange(q, clozeSection.minNum, clozeSection.maxNum))) {
      return ReadingSubType.cloze;
    }

    final MatchSection? matchSection = match;
    if (matchSection != null &&
        (matchSection.statements.isNotEmpty
            ? matchSection.statements.any((MatchStatement s) => s.num == q)
            : _inRange(q, matchSection.minNum, matchSection.maxNum))) {
      return ReadingSubType.match;
    }

    final CarefulSection? carefulSection = careful;
    if (carefulSection != null &&
        (carefulSection.passages.isNotEmpty
            ? findCarefulQuestion(q) != null
            : _inRange(q, carefulSection.minNum, carefulSection.maxNum))) {
      return ReadingSubType.careful;
    }

    return null;
  }

  McqQuestion? findCarefulQuestion(QuestionNum q) {
    final CarefulSection? carefulSection = careful;
    if (carefulSection == null) {
      return null;
    }
    for (final CarefulPassage passage in carefulSection.passages) {
      for (final McqQuestion question in passage.questions) {
        if (question.num == q) {
          return question;
        }
      }
    }
    return null;
  }

  static bool _inRange(QuestionNum q, int minNum, int maxNum) =>
      minNum > 0 && q.value >= minNum && q.value <= maxNum;
}
