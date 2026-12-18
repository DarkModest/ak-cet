import 'primitives.dart';
import 'session.dart';

/// Which sections one attempt covers, and whether it earns a 710 total.
///
/// A strict mock covers the whole paper and is the only shape that reports a
/// 710 total with a pass/fail tier. Practice mode covers only what the student
/// picked, so it reports per-section results and never a total: a practice run
/// did not sit the exam, so a 425 line would be a verdict it never earned.
/// Picking every section still makes it a practice run, not a mock.
final class ReportScope {
  const ReportScope({
    required this.isStrictMock,
    required this.sections,
    required this.readingSubTypes,
  });

  /// The scope of an attempt in [mode].
  ///
  /// An empty practice selection covers everything, mirroring `ExamReducer`'s
  /// own fallback for an empty section set.
  factory ReportScope.of(SessionMode mode) {
    final Set<SectionKind> sections = switch (mode) {
      StrictMockMode() => allSections,
      PracticeMode(:final Set<SectionKind> sections) =>
        sections.isEmpty ? allSections : sections,
    };
    final Set<ReadingSubType> readingSubTypes = switch (mode) {
      StrictMockMode() => allReadingSubTypes,
      PracticeMode(:final Set<ReadingSubType> readingSubTypes) =>
        readingSubTypes.isEmpty ? allReadingSubTypes : readingSubTypes,
    };
    return ReportScope(
      isStrictMock: mode is StrictMockMode,
      sections: sections,
      readingSubTypes: readingSubTypes,
    );
  }

  static const Set<SectionKind> allSections = <SectionKind>{
    SectionKind.writing,
    SectionKind.listening,
    SectionKind.reading,
    SectionKind.translation,
  };

  static const Set<ReadingSubType> allReadingSubTypes = <ReadingSubType>{
    ReadingSubType.cloze,
    ReadingSubType.match,
    ReadingSubType.careful,
  };

  static const List<SectionKind> _canonicalSections = <SectionKind>[
    SectionKind.writing,
    SectionKind.listening,
    SectionKind.reading,
    SectionKind.translation,
  ];

  /// Whether this attempt is a full strict mock.
  final bool isStrictMock;

  final Set<SectionKind> sections;
  final Set<ReadingSubType> readingSubTypes;

  /// Whether the 710 total, its tier, and a pass/fail colour apply.
  ///
  /// Only a strict mock earns them. A practice run reports its own sections'
  /// results instead, whatever it picked.
  bool get showsTotal710 => isStrictMock;

  bool includes(SectionKind section) => sections.contains(section);

  bool includesReading(ReadingSubType subType) =>
      readingSubTypes.contains(subType);

  bool get includesAllReading =>
      readingSubTypes.length == allReadingSubTypes.length;

  bool get hasWriting => includes(SectionKind.writing);

  bool get hasListening => includes(SectionKind.listening);

  bool get hasReading => includes(SectionKind.reading);

  bool get hasTranslation => includes(SectionKind.translation);

  /// Whether any in-scope section is graded against an answer key.
  bool get hasAutoGraded => hasListening || hasReading;

  List<SectionKind> get orderedSections => <SectionKind>[
    for (final SectionKind section in _canonicalSections)
      if (includes(section)) section,
  ];

  /// Auto-graded section names in canonical order, for example `听力/阅读`.
  List<String> get autoGradedNames => <String>[
    if (hasListening) sectionLabel(SectionKind.listening),
    if (hasReading) sectionLabel(SectionKind.reading),
  ];

  /// Sections that only earn an AI score.
  List<String> get subjectiveNames => <String>[
    if (hasWriting) sectionLabel(SectionKind.writing),
    if (hasTranslation) sectionLabel(SectionKind.translation),
  ];

  /// Whether any in-scope section is scored by the AI from a pasted reply.
  bool get hasSubjective => hasWriting || hasTranslation;

  /// Practice scope for prose, for example `写作、阅读（选词填空）`.
  String get label => <String>[
    for (final SectionKind section in orderedSections)
      section == SectionKind.reading
          ? '${sectionLabel(section)}（${_readingSubTypeLabels.join('、')}）'
          : sectionLabel(section),
  ].join('、');

  List<String> get _readingSubTypeLabels => <String>[
    for (final ReadingSubType subType in ReadingSubType.values)
      if (includesReading(subType)) readingSubTypeLabel(subType),
  ];

  static String sectionLabel(SectionKind section) => switch (section) {
    SectionKind.writing => '写作',
    SectionKind.listening => '听力',
    SectionKind.reading => '阅读',
    SectionKind.translation => '翻译',
  };

  static String readingSubTypeLabel(ReadingSubType subType) =>
      switch (subType) {
        ReadingSubType.cloze => '选词填空',
        ReadingSubType.match => '段落匹配',
        ReadingSubType.careful => '仔细阅读',
      };
}
