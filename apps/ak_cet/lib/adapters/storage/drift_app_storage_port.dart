import 'dart:convert';
import 'dart:developer' as developer;

import 'package:cet_core/cet_core.dart';
import 'package:drift/drift.dart';

import 'app_database.dart';

final class DriftAppStoragePort implements AppStoragePort {
  DriftAppStoragePort(this.database);

  static const int _preferencesRowId = 1;

  final AppDatabase database;

  @override
  Future<ActiveSessionSnapshot?> loadActiveSession(PaperId paperId) async {
    final ActiveSession? row =
        await (database.select(database.activeSessions)..where(
              ($ActiveSessionsTable t) => t.paperId.equals(paperId.value),
            ))
            .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return _tryDecodeActiveSession(row);
  }

  /// Returns the most recently saved readable active session in a single query.
  ///
  /// When [validPaperIds] is supplied, rows whose `paperId` is absent from the
  /// set are ignored so orphaned sessions never surface in the resume banner.
  Future<ActiveSessionSnapshot?> loadLatestActiveSession({
    Set<String>? validPaperIds,
  }) async {
    if (validPaperIds != null && validPaperIds.isEmpty) {
      return null;
    }
    final SimpleSelectStatement<$ActiveSessionsTable, ActiveSession> query =
        database.select(database.activeSessions)
          ..orderBy(<OrderClauseGenerator<$ActiveSessionsTable>>[
            ($ActiveSessionsTable t) => OrderingTerm.desc(t.savedAt),
          ]);
    if (validPaperIds != null) {
      query.where(($ActiveSessionsTable t) => t.paperId.isIn(validPaperIds));
    }
    final List<ActiveSession> rows = await query.get();
    for (final ActiveSession row in rows) {
      final ActiveSessionSnapshot? decoded = _tryDecodeActiveSession(row);
      if (decoded != null) {
        return decoded;
      }
    }
    return null;
  }

  ActiveSessionSnapshot? _tryDecodeActiveSession(ActiveSession row) {
    try {
      return ActiveSessionSnapshot(
        paperId: PaperId(row.paperId),
        mode: _decodeSessionMode(row.modeJson, throwOnInvalid: true),
        currentSection: _decodeEnumOrDefault(
          row.currentSection,
          SectionKind.values,
          SectionKind.writing,
        ),
        activeQuestion: row.activeQuestion == null
            ? null
            : QuestionNum(row.activeQuestion!),
        activeReadingSubType: _decodeEnumOrDefault(
          row.activeReadingSubType,
          ReadingSubType.values,
          ReadingSubType.cloze,
        ),
        activeCarefulPassage: row.activeCarefulPassage,
        sectionOrder: _decodeSectionOrder(row.sectionOrderJson),
        sectionElapsed: _decodeSectionElapsed(row.sectionElapsedJson),
        sectionSubmitted: _decodeSectionSubmitted(row.sectionSubmittedJson),
        writingDraft: row.writingDraft,
        translationDraft: row.translationDraft,
        listeningAnswers: _decodeQuestionAnswers(
          row.listeningAnswersJson,
          throwOnInvalid: true,
        ),
        readingAnswers: _decodeQuestionAnswers(
          row.readingAnswersJson,
          throwOnInvalid: true,
        ),
        eliminations: _decodeEliminations(row.eliminationsJson),
        flaggedQuestions: _decodeQuestionSet(row.flaggedQuestionsJson),
        revealedQuestions: _decodeQuestionSet(row.revealedQuestionsJson),
        savedAt: DateTime.fromMicrosecondsSinceEpoch(row.savedAt),
      );
    } catch (error, stackTrace) {
      developer.log(
        'Skipping corrupt active session row for paper "${row.paperId}"',
        name: 'DriftAppStoragePort',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  @override
  Future<void> saveActiveSession(ActiveSessionSnapshot snapshot) async {
    await database
        .into(database.activeSessions)
        .insertOnConflictUpdate(
          ActiveSessionsCompanion.insert(
            paperId: snapshot.paperId.value,
            modeJson: _encodeSessionMode(snapshot.mode),
            currentSection: snapshot.currentSection.name,
            activeQuestion: Value<int?>(snapshot.activeQuestion?.value),
            activeReadingSubType: snapshot.activeReadingSubType.name,
            activeCarefulPassage: snapshot.activeCarefulPassage,
            sectionOrderJson: _encodeSectionOrder(snapshot.sectionOrder),
            sectionElapsedJson: _encodeSectionElapsed(snapshot.sectionElapsed),
            sectionSubmittedJson: _encodeSectionSubmitted(
              snapshot.sectionSubmitted,
            ),
            writingDraft: snapshot.writingDraft,
            translationDraft: snapshot.translationDraft,
            listeningAnswersJson: _encodeQuestionAnswers(
              snapshot.listeningAnswers,
            ),
            readingAnswersJson: _encodeQuestionAnswers(snapshot.readingAnswers),
            eliminationsJson: _encodeEliminations(snapshot.eliminations),
            flaggedQuestionsJson: _encodeQuestionSet(snapshot.flaggedQuestions),
            revealedQuestionsJson: _encodeQuestionSet(
              snapshot.revealedQuestions,
            ),
            savedAt: snapshot.savedAt.microsecondsSinceEpoch,
          ),
        );
  }

  @override
  Future<void> clearActiveSession(PaperId paperId) async {
    await (database.delete(
      database.activeSessions,
    )..where(($ActiveSessionsTable t) => t.paperId.equals(paperId.value))).go();
  }

  @override
  Future<List<AttemptRecord>> listAttempts({PaperId? paperId}) async {
    final SimpleSelectStatement<$AttemptsTable, Attempt> query = database
        .select(database.attempts);
    if (paperId != null) {
      query.where(($AttemptsTable t) => t.paperId.equals(paperId.value));
    }
    query.orderBy(<OrderClauseGenerator<$AttemptsTable>>[
      ($AttemptsTable t) => OrderingTerm.desc(t.submittedAt),
    ]);
    final List<Attempt> rows = await query.get();
    final List<AttemptRecord> records = <AttemptRecord>[];
    for (final Attempt row in rows) {
      try {
        records.add(
          AttemptRecord(
            id: row.id,
            paperId: PaperId(row.paperId),
            paperTitle: row.paperTitle,
            submittedAt: DateTime.fromMicrosecondsSinceEpoch(row.submittedAt),
            mode: _decodeSessionMode(row.modeJson),
            result: _decodeGradingResult(row.resultJson),
            totalElapsed: Millis(row.totalElapsedMs),
            sectionElapsed: _decodeSectionElapsed(row.sectionElapsedJson),
            writingDraft: row.writingDraft,
            translationDraft: row.translationDraft,
            listeningAnswers: _decodeQuestionAnswers(row.listeningAnswersJson),
            readingAnswers: _decodeQuestionAnswers(row.readingAnswersJson),
            examLevel: ExamLevel.tryParse(row.examLevel) ?? ExamLevel.cet4,
            aiGrade: _decodeAiGrade(row.aiGradeJson),
            aiReply: row.aiReply,
          ),
        );
      } catch (error, stackTrace) {
        developer.log(
          'Skipping corrupt attempt row "${row.id}"',
          name: 'DriftAppStoragePort',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    return List<AttemptRecord>.unmodifiable(records);
  }

  @override
  Future<void> saveAttempt(AttemptRecord attempt) async {
    await database
        .into(database.attempts)
        .insertOnConflictUpdate(
          AttemptsCompanion.insert(
            id: attempt.id,
            paperId: attempt.paperId.value,
            paperTitle: attempt.paperTitle,
            submittedAt: attempt.submittedAt.microsecondsSinceEpoch,
            modeJson: _encodeSessionMode(attempt.mode),
            resultJson: _encodeGradingResult(attempt.result),
            totalElapsedMs: attempt.totalElapsed.value,
            sectionElapsedJson: Value<String>(
              _encodeSectionElapsed(attempt.sectionElapsed),
            ),
            writingDraft: attempt.writingDraft,
            translationDraft: attempt.translationDraft,
            listeningAnswersJson: _encodeQuestionAnswers(
              attempt.listeningAnswers,
            ),
            readingAnswersJson: _encodeQuestionAnswers(attempt.readingAnswers),
            aiGradeJson: Value<String?>(
              attempt.aiGrade == null
                  ? null
                  : jsonEncode(attempt.aiGrade!.toJson()),
            ),
            aiReply: Value<String?>(attempt.aiReply),
            examLevel: Value<String>(attempt.examLevel.name),
          ),
        );
  }

  @override
  Future<void> saveAttemptAndClearActiveSession(
    AttemptRecord attempt,
    PaperId paperId,
  ) async {
    await database.transaction(() async {
      await saveAttempt(attempt);
      await clearActiveSession(paperId);
    });
  }

  @override
  Future<List<MistakeEntry>> listMistakes({PaperId? paperId}) async {
    final SimpleSelectStatement<$MistakesTable, Mistake> query = database
        .select(database.mistakes);
    if (paperId != null) {
      query.where(($MistakesTable t) => t.paperId.equals(paperId.value));
    }
    query.orderBy(<OrderClauseGenerator<$MistakesTable>>[
      ($MistakesTable t) => OrderingTerm.desc(t.recordedAt),
    ]);
    final List<Mistake> rows = await query.get();
    final Map<String, SectionKind> sectionByName = SectionKind.values
        .asNameMap();
    final List<MistakeEntry> entries = <MistakeEntry>[];
    for (final Mistake row in rows) {
      final SectionKind? section = sectionByName[row.section];
      if (section == null) {
        continue;
      }
      entries.add(
        MistakeEntry(
          id: row.id,
          paperId: PaperId(row.paperId),
          section: section,
          questionNum: QuestionNum(row.questionNum),
          userAnswer: row.userAnswer ?? '',
          correctAnswer: row.correctAnswer,
          recordedAt: DateTime.fromMicrosecondsSinceEpoch(row.recordedAt),
          examLevel: ExamLevel.tryParse(row.examLevel) ?? ExamLevel.cet4,
          wrongCount: row.wrongCount,
          mastered: row.mastered,
        ),
      );
    }
    return List<MistakeEntry>.unmodifiable(entries);
  }

  @override
  Future<void> upsertMistake(MistakeEntry entry) async {
    await database
        .into(database.mistakes)
        .insertOnConflictUpdate(
          MistakesCompanion.insert(
            id: entry.id,
            paperId: entry.paperId.value,
            section: entry.section.name,
            questionNum: entry.questionNum.value,
            userAnswer: Value<String?>(entry.userAnswer),
            correctAnswer: entry.correctAnswer,
            recordedAt: entry.recordedAt.microsecondsSinceEpoch,
            examLevel: Value<String>(entry.examLevel.name),
            wrongCount: entry.wrongCount,
            mastered: entry.mastered,
          ),
        );
  }

  @override
  Future<void> setMistakeMastered(String mistakeId, bool mastered) async {
    await (database.update(database.mistakes)
          ..where(($MistakesTable t) => t.id.equals(mistakeId)))
        .write(MistakesCompanion(mastered: Value<bool>(mastered)));
  }

  @override
  Future<UserPreferences> loadPreferences() async {
    final Preference? row =
        await (database.select(database.preferences)
              ..where(($PreferencesTable t) => t.id.equals(_preferencesRowId)))
            .getSingleOrNull();
    if (row == null) {
      return const UserPreferences();
    }
    return UserPreferences(
      darkMode: row.darkMode,
      fontScale: row.fontScale.isFinite ? row.fontScale.clamp(0.75, 2.0) : 1.0,
      defaultPlaybackSpeed: row.defaultPlaybackSpeed.isFinite
          ? row.defaultPlaybackSpeed.clamp(0.5, 2.0)
          : 1.0,
      showTimerInPractice: row.showTimerInPractice,
      instantRevealInPractice: row.instantRevealInPractice,
      language: AppLanguage.fromCode(row.language),
      defaultExamLevel:
          ExamLevel.tryParse(row.defaultExamLevel) ?? ExamLevel.cet4,
      aiBaseUrl: row.aiBaseUrl,
      aiApiKey: row.aiApiKey,
      aiModel: row.aiModel,
    );
  }

  @override
  Future<void> savePreferences(UserPreferences prefs) async {
    await database
        .into(database.preferences)
        .insertOnConflictUpdate(
          PreferencesCompanion.insert(
            id: const Value<int>(_preferencesRowId),
            darkMode: prefs.darkMode,
            fontScale: prefs.fontScale,
            defaultPlaybackSpeed: prefs.defaultPlaybackSpeed,
            showTimerInPractice: prefs.showTimerInPractice,
            instantRevealInPractice: prefs.instantRevealInPractice,
            language: Value<String>(prefs.language.code),
            defaultExamLevel: Value<String>(prefs.defaultExamLevel.name),
            aiBaseUrl: Value<String>(prefs.aiBaseUrl),
            aiApiKey: Value<String>(prefs.aiApiKey),
            aiModel: Value<String>(prefs.aiModel),
          ),
        );
  }

  @override
  Future<Map<QuestionNum, String>> loadUserKeys(PaperId paperId) async {
    final List<UserKey> rows = await (database.select(
      database.userKeys,
    )..where(($UserKeysTable t) => t.paperId.equals(paperId.value))).get();
    if (rows.isEmpty) {
      return const <QuestionNum, String>{};
    }
    final Map<QuestionNum, String> result = <QuestionNum, String>{
      for (final UserKey row in rows)
        QuestionNum(row.questionNum): row.answerKey,
    };
    return Map<QuestionNum, String>.unmodifiable(result);
  }

  @override
  Future<void> saveUserKeys(
    PaperId paperId,
    Map<QuestionNum, String> keys,
  ) async {
    await database.transaction(() async {
      await (database.delete(
        database.userKeys,
      )..where(($UserKeysTable t) => t.paperId.equals(paperId.value))).go();
      if (keys.isEmpty) {
        return;
      }
      await database.batch((Batch batch) {
        batch.insertAll(database.userKeys, <UserKeysCompanion>[
          for (final MapEntry<QuestionNum, String> entry in keys.entries)
            UserKeysCompanion.insert(
              paperId: paperId.value,
              questionNum: entry.key.value,
              answerKey: entry.value,
            ),
        ]);
      });
    });
  }
}

Map<String, Object?> _decodeJsonMap(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! Map<String, Object?>) {
    throw FormatException('Expected JSON object, got ${decoded.runtimeType}.');
  }
  return decoded;
}

List<Object?> _decodeJsonList(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! List<Object?>) {
    throw FormatException('Expected JSON array, got ${decoded.runtimeType}.');
  }
  return decoded;
}

T _decodeEnumOrDefault<T extends Enum>(
  String? name,
  List<T> values,
  T fallback,
) {
  if (name == null) {
    return fallback;
  }
  return values.asNameMap()[name] ?? fallback;
}

Set<T> _decodeEnumSet<T extends Enum>(Object? rawList, List<T> values) {
  if (rawList is! List<Object?>) {
    return <T>{};
  }
  final Map<String, T> byName = values.asNameMap();
  final Set<T> result = <T>{};
  for (final Object? item in rawList) {
    if (item is String) {
      final T? value = byName[item];
      if (value != null) {
        result.add(value);
      }
    }
  }
  return result;
}

String _encodeSessionMode(SessionMode mode) {
  switch (mode) {
    case StrictMockMode():
      return jsonEncode(<String, Object?>{'kind': 'strictMock'});
    case PracticeMode():
      return jsonEncode(<String, Object?>{
        'kind': 'practice',
        'sections': <String>[for (final SectionKind s in mode.sections) s.name],
        'readingSubTypes': <String>[
          for (final ReadingSubType r in mode.readingSubTypes) r.name,
        ],
        'countUpTimer': mode.countUpTimer,
        'instantReveal': mode.instantReveal,
      });
  }
}

SessionMode _decodeSessionMode(String raw, {bool throwOnInvalid = false}) {
  try {
    final Map<String, Object?> map = _decodeJsonMap(raw);
    final Object? kind = map['kind'];
    if (kind == 'practice') {
      final Object? countUp = map['countUpTimer'];
      final Object? instantReveal = map['instantReveal'];
      return PracticeMode(
        sections: _decodeEnumSet(map['sections'], SectionKind.values),
        readingSubTypes: _decodeEnumSet(
          map['readingSubTypes'],
          ReadingSubType.values,
        ),
        countUpTimer: countUp is bool ? countUp : true,
        instantReveal: instantReveal is bool ? instantReveal : false,
      );
    }
  } catch (_) {
    if (throwOnInvalid) {
      rethrow;
    }
    // Fall back to strict mock mode on corrupt or unknown session mode payloads.
  }
  return const StrictMockMode();
}

String _encodeSectionOrder(List<SectionKind> order) {
  return jsonEncode(<String>[for (final SectionKind s in order) s.name]);
}

List<SectionKind> _decodeSectionOrder(String raw) {
  try {
    final List<Object?> list = _decodeJsonList(raw);
    final Map<String, SectionKind> byName = SectionKind.values.asNameMap();
    final List<SectionKind> result = <SectionKind>[];
    for (final Object? item in list) {
      if (item is String) {
        final SectionKind? section = byName[item];
        if (section != null) {
          result.add(section);
        }
      }
    }
    return List<SectionKind>.unmodifiable(result);
  } catch (_) {
    return const <SectionKind>[
      SectionKind.writing,
      SectionKind.listening,
      SectionKind.reading,
      SectionKind.translation,
    ];
  }
}

String _encodeSectionElapsed(Map<SectionKind, Millis> elapsed) {
  return jsonEncode(<String, int>{
    for (final MapEntry<SectionKind, Millis> entry in elapsed.entries)
      entry.key.name: entry.value.value,
  });
}

Map<SectionKind, Millis> _decodeSectionElapsed(String raw) {
  try {
    final Map<String, Object?> map = _decodeJsonMap(raw);
    final Map<String, SectionKind> byName = SectionKind.values.asNameMap();
    final Map<SectionKind, Millis> result = <SectionKind, Millis>{};
    for (final MapEntry<String, Object?> entry in map.entries) {
      final SectionKind? section = byName[entry.key];
      final Object? value = entry.value;
      if (section != null && value is int) {
        result[section] = Millis(value);
      }
    }
    return Map<SectionKind, Millis>.unmodifiable(result);
  } catch (_) {
    return const <SectionKind, Millis>{};
  }
}

String _encodeSectionSubmitted(Map<SectionKind, bool> submitted) {
  return jsonEncode(<String, bool>{
    for (final MapEntry<SectionKind, bool> entry in submitted.entries)
      entry.key.name: entry.value,
  });
}

Map<SectionKind, bool> _decodeSectionSubmitted(String raw) {
  try {
    final Map<String, Object?> map = _decodeJsonMap(raw);
    final Map<String, SectionKind> byName = SectionKind.values.asNameMap();
    final Map<SectionKind, bool> result = <SectionKind, bool>{};
    for (final MapEntry<String, Object?> entry in map.entries) {
      final SectionKind? section = byName[entry.key];
      final Object? value = entry.value;
      if (section != null && value is bool) {
        result[section] = value;
      }
    }
    return Map<SectionKind, bool>.unmodifiable(result);
  } catch (_) {
    return const <SectionKind, bool>{};
  }
}

String _encodeQuestionAnswers(Map<QuestionNum, String> answers) {
  return jsonEncode(<String, String>{
    for (final MapEntry<QuestionNum, String> entry in answers.entries)
      entry.key.value.toString(): entry.value,
  });
}

Map<QuestionNum, String> _decodeQuestionAnswers(
  String raw, {
  bool throwOnInvalid = false,
}) {
  try {
    final Map<String, Object?> map = _decodeJsonMap(raw);
    final Map<QuestionNum, String> result = <QuestionNum, String>{};
    for (final MapEntry<String, Object?> entry in map.entries) {
      final int? num = int.tryParse(entry.key);
      final Object? value = entry.value;
      if (num != null && value is String) {
        result[QuestionNum(num)] = value;
      }
    }
    return Map<QuestionNum, String>.unmodifiable(result);
  } catch (error, stackTrace) {
    if (throwOnInvalid) {
      rethrow;
    }
    developer.log(
      'Failed to decode question answers JSON',
      name: 'DriftAppStoragePort',
      error: error,
      stackTrace: stackTrace,
    );
    return const <QuestionNum, String>{};
  }
}

String _encodeEliminations(Map<QuestionNum, Set<String>> eliminations) {
  return jsonEncode(<String, List<String>>{
    for (final MapEntry<QuestionNum, Set<String>> entry in eliminations.entries)
      entry.key.value.toString(): entry.value.toList(growable: false),
  });
}

Map<QuestionNum, Set<String>> _decodeEliminations(String raw) {
  try {
    final Map<String, Object?> map = _decodeJsonMap(raw);
    final Map<QuestionNum, Set<String>> result = <QuestionNum, Set<String>>{};
    for (final MapEntry<String, Object?> entry in map.entries) {
      final int? num = int.tryParse(entry.key);
      final Object? value = entry.value;
      if (num == null || value is! List<Object?>) {
        continue;
      }
      result[QuestionNum(num)] = Set<String>.unmodifiable(<String>{
        for (final Object? option in value)
          if (option is String) option,
      });
    }
    return Map<QuestionNum, Set<String>>.unmodifiable(result);
  } catch (error, stackTrace) {
    developer.log(
      'Failed to decode eliminations JSON',
      name: 'DriftAppStoragePort',
      error: error,
      stackTrace: stackTrace,
    );
    return const <QuestionNum, Set<String>>{};
  }
}

String _encodeQuestionSet(Set<QuestionNum> questions) {
  return jsonEncode(<int>[for (final QuestionNum q in questions) q.value]);
}

Set<QuestionNum> _decodeQuestionSet(String raw) {
  try {
    final List<Object?> list = _decodeJsonList(raw);
    return Set<QuestionNum>.unmodifiable(<QuestionNum>{
      for (final Object? item in list)
        if (item is int) QuestionNum(item),
    });
  } catch (error, stackTrace) {
    developer.log(
      'Failed to decode question set JSON',
      name: 'DriftAppStoragePort',
      error: error,
      stackTrace: stackTrace,
    );
    return const <QuestionNum>{};
  }
}

Map<String, Object?> _questionDetailToMap(QuestionGradeDetail detail) {
  return <String, Object?>{
    'num': detail.num.value,
    'userAnswer': detail.userAnswer,
    'correctAnswer': detail.correctAnswer,
    'isCorrect': detail.isCorrect,
  };
}

List<QuestionGradeDetail> _decodeQuestionDetails(Object? rawList) {
  if (rawList is! List<Object?>) {
    return const <QuestionGradeDetail>[];
  }
  final List<QuestionGradeDetail> result = <QuestionGradeDetail>[];
  for (final Object? item in rawList) {
    if (item is! Map<String, Object?>) {
      continue;
    }
    final Object? num = item['num'];
    final Object? userAnswer = item['userAnswer'];
    final Object? correctAnswer = item['correctAnswer'];
    final Object? isCorrect = item['isCorrect'];
    if (num is int &&
        userAnswer is String &&
        correctAnswer is String &&
        (isCorrect == null || isCorrect is bool)) {
      result.add(
        QuestionGradeDetail(
          num: QuestionNum(num),
          userAnswer: userAnswer,
          correctAnswer: correctAnswer,
          isCorrect: isCorrect as bool?,
        ),
      );
    }
  }
  return List<QuestionGradeDetail>.unmodifiable(result);
}

/// The stored objective grade.
///
/// Writing and translation are not here: their score comes from the AI reply
/// stored beside the attempt, so a stored grade never freezes a guess at them.
/// Rows written before the AI flow still decode, because this decoder reads only
/// the objective keys and ignores whatever else the old JSON carries.
/// The AI grade stored beside an attempt.
///
/// A row whose JSON no longer decodes keeps the attempt and drops the grade
/// rather than failing the whole history load.
AiGrade? _decodeAiGrade(String? raw) {
  if (raw == null || raw.isEmpty) {
    return null;
  }
  try {
    return AiGrade.fromStoredJson(jsonDecode(raw));
  } on FormatException {
    return null;
  }
}

String _encodeGradingResult(GradingResult result) {
  return jsonEncode(<String, Object?>{
    'l710': result.l710,
    'r710': result.r710,
    'lDetails': <Map<String, Object?>>[
      for (final QuestionGradeDetail d in result.lDetails)
        _questionDetailToMap(d),
    ],
    'rDetails': <Map<String, Object?>>[
      for (final QuestionGradeDetail d in result.rDetails)
        _questionDetailToMap(d),
    ],
    'lCorrect': result.lCorrect,
    'lTotal': result.lTotal,
    'rCorrect': result.rCorrect,
    'rTotal': result.rTotal,
    'hasKey': result.hasKey,
    'hasListeningKey': result.hasListeningKey,
    'hasReadingKey': result.hasReadingKey,
    'hasAudio': result.hasAudio,
  });
}

GradingResult _decodeGradingResult(String raw) {
  final Map<String, Object?> map = _decodeJsonMap(raw);
  int readInt(String key) {
    final Object? value = map[key];
    if (value is! int) {
      throw FormatException('Expected int for "$key", got ${value.runtimeType}.');
    }
    return value;
  }

  bool readBool(String key) {
    final Object? value = map[key];
    if (value is! bool) {
      throw FormatException('Expected bool for "$key", got ${value.runtimeType}.');
    }
    return value;
  }

  return GradingResult(
    l710: readInt('l710'),
    r710: readInt('r710'),
    lDetails: _decodeQuestionDetails(map['lDetails']),
    rDetails: _decodeQuestionDetails(map['rDetails']),
    lCorrect: readInt('lCorrect'),
    lTotal: readInt('lTotal'),
    rCorrect: readInt('rCorrect'),
    rTotal: readInt('rTotal'),
    hasKey: readBool('hasKey'),
    hasListeningKey: readBool('hasListeningKey'),
    hasReadingKey: readBool('hasReadingKey'),
    hasAudio: readBool('hasAudio'),
  );
}
