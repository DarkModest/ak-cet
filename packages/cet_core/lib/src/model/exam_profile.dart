import 'primitives.dart';

/// The exam a paper belongs to.
///
/// The key is what papers, indexes, and stored records carry; it is lower case
/// and ASCII so it can also prefix a paper id or name a directory.
enum ExamLevel {
  cet4('cet4'),
  cet6('cet6');

  const ExamLevel(this.key);

  final String key;

  /// Reads a level key, or null when [raw] is not one of [ExamLevel]'s keys.
  static ExamLevel? tryParse(Object? raw) {
    if (raw is! String) {
      return null;
    }
    final String value = raw.trim();
    for (final ExamLevel level in ExamLevel.values) {
      if (level.key == value) {
        return level;
      }
    }
    return null;
  }
}

/// One listening section's question range.
///
/// CET-4 and CET-6 both ask 25 listening questions, but the Section A/B
/// boundary differs: CET-4 B starts at 8, CET-6 B starts at 9.
final class ListeningSectionSpec {
  const ListeningSectionSpec({
    required this.name,
    required this.firstQuestion,
    required this.lastQuestion,
    required this.description,
  });

  final String name;
  final int firstQuestion;
  final int lastQuestion;

  /// The question type this section asks, for prompts and validation.
  final String description;

  bool contains(int question) =>
      question >= firstQuestion && question <= lastQuestion;

  int get count => lastQuestion - firstQuestion + 1;
}

/// One exam level's rules: timings, section shapes, score maxima, and the
/// prompt schema.
///
/// Everything the domain layer needs to tell the levels apart lives here, so
/// the reducer, grader, scorecard, and report builder read one source instead
/// of keeping their own CET-4 constants. A paper with no explicit level reads
/// as CET-4, so every pre-existing paper and test keeps its behaviour.
final class ExamProfile {
  const ExamProfile({
    required this.level,
    required this.displayName,
    required this.titlePrefix,
    required this.shortTitle,
    required this.platformLabel,
    required this.totalMinutes,
    required this.writingLimit,
    required this.listeningLimit,
    required this.readingLimit,
    required this.translationLimit,
    required this.unifiedReadingTranslationLimit,
    required this.listeningSections,
    required this.max710,
    required this.listeningMax710,
    required this.readingMax710,
    required this.subjectiveMax710,
    required this.noListeningMax710,
    required this.passLine710,
    required this.strongLine710,
    required this.writingWordsMin,
    required this.writingWordsMax,
    required this.translationCharsMin,
    required this.translationCharsMax,
    required this.defaultBiliBvid,
    required this.aiSchema,
    required this.aiPersona,
    required this.promptVersion,
    this.appVersion = defaultAppVersion,
  });

  /// Default prompt layout version shared with [MarkdownReportBuilder].
  static const String defaultPromptVersion = '2';

  /// Product version shown in AI prompt footers. Keep in sync with
  /// apps/ak_cet/pubspec.yaml `version:` and [AppVersion]; app_version_test
  /// enforces the match.
  static const String defaultAppVersion = '1.0.2';

  static const ExamProfile cet4 = ExamProfile(
    level: ExamLevel.cet4,
    displayName: 'CET-4',
    titlePrefix: 'CET-4',
    shortTitle: '四级',
    platformLabel: 'CET-4 全真模拟考试平台',
    totalMinutes: 125,
    writingLimit: Millis(1800000),
    listeningLimit: Millis(1500000),
    readingLimit: Millis(2400000),
    translationLimit: Millis(1800000),
    unifiedReadingTranslationLimit: Millis(4200000),
    listeningSections: <ListeningSectionSpec>[
      ListeningSectionSpec(
        name: 'Section A',
        firstQuestion: 1,
        lastQuestion: 7,
        description: '新闻',
      ),
      ListeningSectionSpec(
        name: 'Section B',
        firstQuestion: 8,
        lastQuestion: 15,
        description: '长对话',
      ),
      ListeningSectionSpec(
        name: 'Section C',
        firstQuestion: 16,
        lastQuestion: 25,
        description: '短文',
      ),
    ],
    max710: 710,
    listeningMax710: 248.5,
    readingMax710: 248.5,
    subjectiveMax710: 106.5,
    noListeningMax710: 461.5,
    passLine710: 425,
    strongLine710: 500,
    writingWordsMin: 120,
    writingWordsMax: 180,
    translationCharsMin: 140,
    translationCharsMax: 160,
    defaultBiliBvid: StandardListening.defaultBiliBvid,
    aiSchema: 'cet4-ai-grade',
    aiPersona: cet4AiPersona,
    promptVersion: defaultPromptVersion,
  );

  static const ExamProfile cet6 = ExamProfile(
    level: ExamLevel.cet6,
    displayName: 'CET-6',
    titlePrefix: 'CET-6',
    shortTitle: '六级',
    platformLabel: 'CET-6 全真模拟考试平台',
    totalMinutes: 130,
    writingLimit: Millis(1800000),
    listeningLimit: Millis(1800000),
    readingLimit: Millis(2400000),
    translationLimit: Millis(1800000),
    unifiedReadingTranslationLimit: Millis(4200000),
    listeningSections: <ListeningSectionSpec>[
      ListeningSectionSpec(
        name: 'Section A',
        firstQuestion: 1,
        lastQuestion: 8,
        description: '长对话',
      ),
      ListeningSectionSpec(
        name: 'Section B',
        firstQuestion: 9,
        lastQuestion: 15,
        description: '篇章',
      ),
      ListeningSectionSpec(
        name: 'Section C',
        firstQuestion: 16,
        lastQuestion: 25,
        description: '讲座/讲话',
      ),
    ],
    max710: 710,
    listeningMax710: 248.5,
    readingMax710: 248.5,
    subjectiveMax710: 106.5,
    noListeningMax710: 461.5,
    passLine710: 425,
    strongLine710: 500,
    writingWordsMin: 150,
    writingWordsMax: 200,
    translationCharsMin: 180,
    translationCharsMax: 200,
    // CET-6 must name its own audio; inheriting the CET-4 default would play
    // the wrong paper's listening track.
    defaultBiliBvid: null,
    aiSchema: 'cet6-ai-grade',
    aiPersona: cet6AiPersona,
    promptVersion: defaultPromptVersion,
  );

  final ExamLevel level;
  final String displayName;
  final String titlePrefix;
  final String shortTitle;

  /// The label the report footer names the app by.
  final String platformLabel;

  final int totalMinutes;
  final Millis writingLimit;
  final Millis listeningLimit;
  final Millis readingLimit;
  final Millis translationLimit;

  /// The single pool a full mock gives reading and translation together.
  final Millis unifiedReadingTranslationLimit;

  final List<ListeningSectionSpec> listeningSections;

  final double max710;
  final double listeningMax710;
  final double readingMax710;
  final double subjectiveMax710;
  final double noListeningMax710;
  final int passLine710;
  final int strongLine710;

  final int writingWordsMin;
  final int writingWordsMax;
  final int translationCharsMin;
  final int translationCharsMax;

  /// The Bilibili track a paper may fall back to, or null when the level has
  /// no safe default and every paper must name its own.
  final String? defaultBiliBvid;

  /// The AI reply schema this level's grading contract asks for.
  final String aiSchema;

  /// The assistant identity the report prompt opens with.
  final String aiPersona;

  final String promptVersion;
  final String appVersion;

  static ExamProfile of(ExamLevel level) => switch (level) {
        ExamLevel.cet4 => cet4,
        ExamLevel.cet6 => cet6,
      };

  /// The section's own share of the 710 scale.
  double sectionMax710(SectionKind section) => switch (section) {
        SectionKind.writing => subjectiveMax710,
        SectionKind.listening => listeningMax710,
        SectionKind.reading => readingMax710,
        SectionKind.translation => subjectiveMax710,
      };

  /// How long the section may run on its own.
  Millis sectionLimit(SectionKind section) => switch (section) {
        SectionKind.writing => writingLimit,
        SectionKind.listening => listeningLimit,
        SectionKind.reading => readingLimit,
        SectionKind.translation => translationLimit,
      };

  /// [max710] as the report shows it, without a trailing `.0`.
  String get max710Text => _formatMax(max710);

  /// [noListeningMax710] as the report shows it.
  String get noListeningMax710Text => _formatMax(noListeningMax710);

  /// How the report names the reference line in a score sentence.
  ///
  /// CET-4 keeps the historical "425 及格线" wording so its prompt stays
  /// byte-identical; CET-6 says "425+（参考通过线）" because 425 is a reference
  /// line there, not an official pass mark.
  String get passLineNote =>
      level == ExamLevel.cet6 ? '425+（参考通过线）' : '$passLine710 及格线';

  /// The same reference line in the "总分 (档位，…)" label position.
  String get passLineLabel =>
      level == ExamLevel.cet6 ? '425+（参考通过线）' : '及格线 $passLine710';
}

String _formatMax(double value) => value == value.roundToDouble()
    ? '${value.round()}'
    : value.toStringAsFixed(1);

/// The CET-4 assistant identity, shared by the profile and its rubric so the
/// two cannot drift.
const String cet4AiPersona =
    '你是一位经验丰富的中国大学英语四级（CET-4）备考辅导专家，已经辅导过上百名学生通过四级。你熟悉四级的评分标准、各题型的命题规律，以及中国学生在英语学习中常见的薄弱环节。';

/// The CET-6 assistant identity.
const String cet6AiPersona =
    '你是一位经验丰富的中国大学英语六级（CET-6）备考辅导专家，已经辅导过上百名学生通过六级。你熟悉六级的评分标准、各题型的命题规律，以及中国学生在英语学习中常见的薄弱环节。';