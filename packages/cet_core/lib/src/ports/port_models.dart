import '../model/models.dart';

final class ActiveSessionSnapshot {
  const ActiveSessionSnapshot({
    required this.paperId,
    required this.mode,
    required this.currentSection,
    this.activeQuestion,
    this.activeReadingSubType = ReadingSubType.cloze,
    this.activeCarefulPassage = 0,
    required this.sectionOrder,
    required this.sectionElapsed,
    required this.sectionSubmitted,
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswers,
    required this.readingAnswers,
    this.eliminations = const <QuestionNum, Set<String>>{},
    this.flaggedQuestions = const <QuestionNum>{},
    this.revealedQuestions = const <QuestionNum>{},
    required this.savedAt,
  });

  final PaperId paperId;
  final SessionMode mode;
  final SectionKind currentSection;
  final QuestionNum? activeQuestion;
  final ReadingSubType activeReadingSubType;
  final int activeCarefulPassage;
  final List<SectionKind> sectionOrder;
  final Map<SectionKind, Millis> sectionElapsed;
  final Map<SectionKind, bool> sectionSubmitted;
  final String writingDraft;
  final String translationDraft;
  final Map<QuestionNum, String> listeningAnswers;
  final Map<QuestionNum, String> readingAnswers;
  final Map<QuestionNum, Set<String>> eliminations;
  final Set<QuestionNum> flaggedQuestions;
  final Set<QuestionNum> revealedQuestions;
  final DateTime savedAt;
}

final class AttemptRecord {
  const AttemptRecord({
    required this.id,
    required this.paperId,
    required this.paperTitle,
    required this.submittedAt,
    required this.mode,
    required this.result,
    required this.totalElapsed,
    this.sectionElapsed = const <SectionKind, Millis>{},
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswers,
    required this.readingAnswers,
    this.examLevel = ExamLevel.cet4,
    this.aiGrade,
    this.aiReply,
  });

  final String id;
  final PaperId paperId;
  final String paperTitle;
  final DateTime submittedAt;
  final SessionMode mode;

  /// The exam level the attempt was sat at.
  ///
  /// Defaults to CET-4 so attempts stored before levels existed keep their
  /// meaning without a data rewrite.
  final ExamLevel examLevel;

  /// The objective grade, frozen at submit.
  final GradingResult result;
  final Millis totalElapsed;

  /// Per-section time on task. Empty on attempts saved before it was recorded.
  final Map<SectionKind, Millis> sectionElapsed;

  final String writingDraft;
  final String translationDraft;
  final Map<QuestionNum, String> listeningAnswers;
  final Map<QuestionNum, String> readingAnswers;

  /// The writing and translation grade the AI returned, once it was pasted back.
  final AiGrade? aiGrade;

  /// The raw AI reply [aiGrade] was parsed from.
  final String? aiReply;

  /// The same attempt with the AI's grade attached.
  AttemptRecord withAiGrade({
    required AiGrade grade,
    required String reply,
  }) {
    return AttemptRecord(
      id: id,
      paperId: paperId,
      paperTitle: paperTitle,
      submittedAt: submittedAt,
      mode: mode,
      result: result,
      totalElapsed: totalElapsed,
      sectionElapsed: sectionElapsed,
      writingDraft: writingDraft,
      translationDraft: translationDraft,
      listeningAnswers: listeningAnswers,
      readingAnswers: readingAnswers,
      examLevel: examLevel,
      aiGrade: grade,
      aiReply: reply,
    );
  }

  /// The same attempt at another exam level, every other field unchanged.
  AttemptRecord copyWith({ExamLevel? examLevel}) {
    return AttemptRecord(
      id: id,
      paperId: paperId,
      paperTitle: paperTitle,
      submittedAt: submittedAt,
      mode: mode,
      result: result,
      totalElapsed: totalElapsed,
      sectionElapsed: sectionElapsed,
      writingDraft: writingDraft,
      translationDraft: translationDraft,
      listeningAnswers: listeningAnswers,
      readingAnswers: readingAnswers,
      examLevel: examLevel ?? this.examLevel,
      aiGrade: aiGrade,
      aiReply: aiReply,
    );
  }
}

final class MistakeEntry {
  const MistakeEntry({
    required this.id,
    required this.paperId,
    required this.section,
    required this.questionNum,
    required this.userAnswer,
    required this.correctAnswer,
    required this.recordedAt,
    this.examLevel = ExamLevel.cet4,
    this.wrongCount = 1,
    this.mastered = false,
  });

  final String id;
  final PaperId paperId;
  final SectionKind section;
  final QuestionNum questionNum;
  final String userAnswer;
  final String correctAnswer;
  final DateTime recordedAt;

  /// The exam level the mistake was made at.
  final ExamLevel examLevel;
  final int wrongCount;
  final bool mastered;

  /// The same mistake with another mastery flag or exam level.
  MistakeEntry copyWith({ExamLevel? examLevel, bool? mastered}) {
    return MistakeEntry(
      id: id,
      paperId: paperId,
      section: section,
      questionNum: questionNum,
      userAnswer: userAnswer,
      correctAnswer: correctAnswer,
      recordedAt: recordedAt,
      examLevel: examLevel ?? this.examLevel,
      wrongCount: wrongCount,
      mastered: mastered ?? this.mastered,
    );
  }
}

enum AppLanguage {
  en('en'),
  zh('zh');

  const AppLanguage(this.code);

  final String code;

  static AppLanguage fromCode(String? raw) {
    final String? normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      'zh' || 'zh-cn' || 'zh_cn' => AppLanguage.zh,
      _ => AppLanguage.en,
    };
  }
}

final class UserPreferences {
  const UserPreferences({
    this.darkMode = false,
    this.fontScale = 1.0,
    this.defaultPlaybackSpeed = 1.0,
    this.showTimerInPractice = true,
    this.instantRevealInPractice = false,
    this.language = AppLanguage.en,
    this.defaultExamLevel = ExamLevel.cet4,
    this.aiBaseUrl = '',
    this.aiApiKey = '',
    this.aiModel = '',
  });

  final bool darkMode;
  final double fontScale;
  final double defaultPlaybackSpeed;
  final bool showTimerInPractice;
  final bool instantRevealInPractice;
  final AppLanguage language;

  /// The level a fresh library screen preselects.
  final ExamLevel defaultExamLevel;

  /// Optional OpenAI-compatible endpoint for one-click AI grading.
  final String aiBaseUrl;
  final String aiApiKey;
  final String aiModel;

  /// True only when all three custom AI provider fields are populated.
  bool get hasCustomAiProvider =>
      aiBaseUrl.trim().isNotEmpty &&
      aiApiKey.trim().isNotEmpty &&
      aiModel.trim().isNotEmpty;

  UserPreferences copyWith({
    bool? darkMode,
    double? fontScale,
    double? defaultPlaybackSpeed,
    bool? showTimerInPractice,
    bool? instantRevealInPractice,
    AppLanguage? language,
    ExamLevel? defaultExamLevel,
    String? aiBaseUrl,
    String? aiApiKey,
    String? aiModel,
  }) {
    return UserPreferences(
      darkMode: darkMode ?? this.darkMode,
      fontScale: fontScale ?? this.fontScale,
      defaultPlaybackSpeed: defaultPlaybackSpeed ?? this.defaultPlaybackSpeed,
      showTimerInPractice: showTimerInPractice ?? this.showTimerInPractice,
      instantRevealInPractice:
          instantRevealInPractice ?? this.instantRevealInPractice,
      language: language ?? this.language,
      defaultExamLevel: defaultExamLevel ?? this.defaultExamLevel,
      aiBaseUrl: aiBaseUrl ?? this.aiBaseUrl,
      aiApiKey: aiApiKey ?? this.aiApiKey,
      aiModel: aiModel ?? this.aiModel,
    );
  }
}

sealed class AudioFetchEvent {
  const AudioFetchEvent();
}

final class AudioFetchProgress extends AudioFetchEvent {
  const AudioFetchProgress({
    required this.receivedBytes,
    this.totalBytes,
  });

  final int receivedBytes;
  final int? totalBytes;

  double? get fraction {
    final int? total = totalBytes;
    if (total == null || total <= 0) {
      return null;
    }
    return receivedBytes / total;
  }
}

final class AudioFetchCompleted extends AudioFetchEvent {
  const AudioFetchCompleted({
    required this.localPath,
  });

  final String localPath;
}

final class AudioFetchFailed extends AudioFetchEvent {
  const AudioFetchFailed({
    required this.message,
  });

  final String message;
}

enum AudioPlaybackStatus { idle, loading, playing, paused, completed, error }

final class AudioPlaybackState {
  const AudioPlaybackState({
    required this.status,
    this.position = const Millis(0),
    this.duration = const Millis(0),
    this.speed = 1.0,
    this.sourcePath,
    this.errorMessage,
  });

  final AudioPlaybackStatus status;
  final Millis position;
  final Millis duration;
  final double speed;
  final String? sourcePath;
  final String? errorMessage;
}

sealed class ExportOutcome {
  const ExportOutcome();
}

final class ExportSaved extends ExportOutcome {
  const ExportSaved({
    required this.location,
  });

  final String location;
}

final class ExportCancelled extends ExportOutcome {
  const ExportCancelled();
}

final class ExportFailed extends ExportOutcome {
  const ExportFailed({
    required this.message,
  });

  final String message;
}
