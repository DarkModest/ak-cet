import 'dart:io';

import 'package:ak_cet/adapters/storage/app_database.dart';
import 'package:ak_cet/adapters/storage/drift_app_storage_port.dart';
import 'package:cet_core/cet_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

const GradingResult _emptyGradingResult = GradingResult(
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
  hasAudio: false,
);

void _expectAiGradeEquals(AiGrade actual, AiGrade expected) {
  expect(actual.writing15, expected.writing15);
  expect(actual.translation15, expected.translation15);
  expect(actual.writing?.feedback, expected.writing?.feedback);
  expect(actual.translation?.feedback, expected.translation?.feedback);
  expect(actual.confidence, expected.confidence);
  expect(actual.notes, expected.notes);
}

void _expectSessionModeEquals(SessionMode actual, SessionMode expected) {
  if (expected is PracticeMode) {
    expect(actual, isA<PracticeMode>());
    final PracticeMode actualPractice = actual as PracticeMode;
    expect(actualPractice.sections, expected.sections);
    expect(actualPractice.readingSubTypes, expected.readingSubTypes);
    expect(actualPractice.countUpTimer, expected.countUpTimer);
    expect(actualPractice.instantReveal, expected.instantReveal);
    return;
  }
  expect(expected, isA<StrictMockMode>());
  expect(actual, isA<StrictMockMode>());
}

void _expectSnapshotEquals(
  ActiveSessionSnapshot actual,
  ActiveSessionSnapshot expected,
) {
  expect(actual.paperId.value, expected.paperId.value);
  _expectSessionModeEquals(actual.mode, expected.mode);
  expect(actual.currentSection, expected.currentSection);
  expect(actual.activeQuestion?.value, expected.activeQuestion?.value);
  expect(actual.activeReadingSubType, expected.activeReadingSubType);
  expect(actual.activeCarefulPassage, expected.activeCarefulPassage);
  expect(actual.sectionOrder, expected.sectionOrder);
  expect(actual.sectionElapsed, expected.sectionElapsed);
  expect(actual.sectionSubmitted, expected.sectionSubmitted);
  expect(actual.writingDraft, expected.writingDraft);
  expect(actual.translationDraft, expected.translationDraft);
  expect(actual.listeningAnswers, expected.listeningAnswers);
  expect(actual.readingAnswers, expected.readingAnswers);
  expect(actual.eliminations, expected.eliminations);
  expect(actual.flaggedQuestions, expected.flaggedQuestions);
  expect(actual.revealedQuestions, expected.revealedQuestions);
  expect(actual.savedAt, expected.savedAt);
}

void _expectQuestionDetailsEquals(
  List<QuestionGradeDetail> actual,
  List<QuestionGradeDetail> expected,
) {
  expect(actual.length, expected.length);
  for (int index = 0; index < expected.length; index++) {
    final QuestionGradeDetail actualDetail = actual[index];
    final QuestionGradeDetail expectedDetail = expected[index];
    expect(actualDetail.num.value, expectedDetail.num.value);
    expect(actualDetail.userAnswer, expectedDetail.userAnswer);
    expect(actualDetail.correctAnswer, expectedDetail.correctAnswer);
    expect(actualDetail.isCorrect, expectedDetail.isCorrect);
  }
}

void _expectGradingResultEquals(
  GradingResult actual,
  GradingResult expected,
) {
  expect(actual.l710, expected.l710);
  expect(actual.r710, expected.r710);
  _expectQuestionDetailsEquals(actual.lDetails, expected.lDetails);
  _expectQuestionDetailsEquals(actual.rDetails, expected.rDetails);
  expect(actual.lCorrect, expected.lCorrect);
  expect(actual.lTotal, expected.lTotal);
  expect(actual.rCorrect, expected.rCorrect);
  expect(actual.rTotal, expected.rTotal);
  expect(actual.hasKey, expected.hasKey);
  expect(actual.hasListeningKey, expected.hasListeningKey);
  expect(actual.hasReadingKey, expected.hasReadingKey);
  expect(actual.hasAudio, expected.hasAudio);
}

List<String> _attemptIds(List<AttemptRecord> attempts) {
  return <String>[
    for (final AttemptRecord attempt in attempts) attempt.id,
  ];
}

List<String> _mistakeIds(List<MistakeEntry> mistakes) {
  return <String>[
    for (final MistakeEntry mistake in mistakes) mistake.id,
  ];
}

void main() {
  late AppDatabase database;
  late DriftAppStoragePort port;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    port = DriftAppStoragePort(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('Legacy database rename', () {
    test('renames ak_cet4.sqlite and sidecars to ak_cet.sqlite', () {
      final Directory dir =
          Directory.systemTemp.createTempSync('ak_cet_rename');
      addTearDown(() => dir.deleteSync(recursive: true));
      File(p.join(dir.path, 'ak_cet4.sqlite')).writeAsStringSync('main');
      File(p.join(dir.path, 'ak_cet4.sqlite-wal')).writeAsStringSync('wal');
      File(p.join(dir.path, 'ak_cet4.sqlite-shm')).writeAsStringSync('shm');

      AppDatabase.migrateLegacyDatabaseName(dir);

      expect(
        File(p.join(dir.path, 'ak_cet.sqlite')).readAsStringSync(),
        'main',
      );
      expect(
        File(p.join(dir.path, 'ak_cet.sqlite-wal')).readAsStringSync(),
        'wal',
      );
      expect(
        File(p.join(dir.path, 'ak_cet.sqlite-shm')).readAsStringSync(),
        'shm',
      );
      expect(File(p.join(dir.path, 'ak_cet4.sqlite')).existsSync(), isFalse);
    });

    test('does not overwrite an existing ak_cet.sqlite', () {
      final Directory dir =
          Directory.systemTemp.createTempSync('ak_cet_rename_keep');
      addTearDown(() => dir.deleteSync(recursive: true));
      File(p.join(dir.path, 'ak_cet.sqlite')).writeAsStringSync('current');
      File(p.join(dir.path, 'ak_cet4.sqlite')).writeAsStringSync('legacy');

      AppDatabase.migrateLegacyDatabaseName(dir);

      expect(
        File(p.join(dir.path, 'ak_cet.sqlite')).readAsStringSync(),
        'current',
      );
      expect(File(p.join(dir.path, 'ak_cet4.sqlite')).existsSync(), isTrue);
    });
  });

  group('Preferences', () {
    test('loadPreferences returns defaults when no row is stored', () async {
      final UserPreferences preferences = await port.loadPreferences();

      expect(preferences.darkMode, isFalse);
      expect(preferences.fontScale, 1.0);
      expect(preferences.defaultPlaybackSpeed, 1.0);
      expect(preferences.showTimerInPractice, isTrue);
      expect(preferences.instantRevealInPractice, isFalse);
      expect(preferences.language, AppLanguage.en);
    });

    test('savePreferences updates the single row and round-trips', () async {
      const UserPreferences first = UserPreferences(
        darkMode: true,
        fontScale: 1.25,
        defaultPlaybackSpeed: 1.5,
        showTimerInPractice: false,
        instantRevealInPractice: true,
        language: AppLanguage.zh,
      );
      await port.savePreferences(first);

      final UserPreferences loaded = await port.loadPreferences();
      expect(loaded.darkMode, isTrue);
      expect(loaded.fontScale, 1.25);
      expect(loaded.defaultPlaybackSpeed, 1.5);
      expect(loaded.showTimerInPractice, isFalse);
      expect(loaded.instantRevealInPractice, isTrue);
      expect(loaded.language, AppLanguage.zh);

      const UserPreferences second = UserPreferences(
        darkMode: false,
        fontScale: 0.85,
        defaultPlaybackSpeed: 2.0,
        showTimerInPractice: true,
        instantRevealInPractice: false,
        language: AppLanguage.en,
      );
      await port.savePreferences(second);

      final UserPreferences reloaded = await port.loadPreferences();
      expect(reloaded.darkMode, isFalse);
      expect(reloaded.fontScale, 0.85);
      expect(reloaded.defaultPlaybackSpeed, 2.0);
      expect(reloaded.showTimerInPractice, isTrue);
      expect(reloaded.instantRevealInPractice, isFalse);
      expect(reloaded.language, AppLanguage.en);
    });

    test(
        'migrates a v1 database to v6 with default language, level, and empty section timing',
        () async {
      await database.close();
      final Directory tempDir =
          await Directory.systemTemp.createTemp('ak_cet_v1_migrate_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final File dbFile = File(p.join(tempDir.path, 'legacy_v1.sqlite'));
      final sqlite.Database rawDb = sqlite.sqlite3.open(dbFile.path);
      rawDb.execute('''
        CREATE TABLE preferences (
          id INTEGER NOT NULL PRIMARY KEY,
          dark_mode INTEGER NOT NULL,
          font_scale REAL NOT NULL,
          default_playback_speed REAL NOT NULL,
          show_timer_in_practice INTEGER NOT NULL,
          instant_reveal_in_practice INTEGER NOT NULL
        );
        INSERT INTO preferences (
          id,
          dark_mode,
          font_scale,
          default_playback_speed,
          show_timer_in_practice,
          instant_reveal_in_practice
        ) VALUES (1, 1, 1.2, 1.5, 0, 1);
        CREATE TABLE attempts (
          id TEXT NOT NULL PRIMARY KEY,
          paper_id TEXT NOT NULL,
          paper_title TEXT NOT NULL,
          submitted_at INTEGER NOT NULL,
          mode_json TEXT NOT NULL,
          result_json TEXT NOT NULL,
          total_elapsed_ms INTEGER NOT NULL,
          writing_draft TEXT NOT NULL,
          translation_draft TEXT NOT NULL,
          listening_answers_json TEXT NOT NULL,
          reading_answers_json TEXT NOT NULL
        );
        INSERT INTO attempts (
          id, paper_id, paper_title, submitted_at, mode_json, result_json,
          total_elapsed_ms, writing_draft, translation_draft,
          listening_answers_json, reading_answers_json
        ) VALUES (
          'legacy-attempt', 'paper-v1', 'Legacy Paper', 1700000000000000,
          '{"kind":"strictMock"}',
          '{"total710":0,"rawSubtotal":0,"w710":0,"l710":0,"r710":0,"t710":0,"writing15":0,"translation15":0,"wErrors":[],"tErrors":[],"lDetails":[],"rDetails":[],"lCorrect":0,"lTotal":0,"rCorrect":0,"rTotal":0,"hasKey":false,"hasListeningKey":false,"hasReadingKey":false,"hasAudio":false}',
          1200000, '', '', '{}', '{}'
        );
        CREATE TABLE mistakes (
          id TEXT NOT NULL PRIMARY KEY,
          paper_id TEXT NOT NULL,
          section TEXT NOT NULL,
          question_num INTEGER NOT NULL,
          user_answer TEXT,
          correct_answer TEXT NOT NULL,
          recorded_at INTEGER NOT NULL,
          wrong_count INTEGER NOT NULL,
          mastered INTEGER NOT NULL
        );
        PRAGMA user_version = 1;
      ''');
      rawDb.close();

      final AppDatabase migratedDb = AppDatabase(NativeDatabase(dbFile));
      try {
        final DriftAppStoragePort migratedPort = DriftAppStoragePort(migratedDb);

        final versionRows = await migratedDb
            .customSelect('PRAGMA user_version')
            .get();
        expect(versionRows.single.read<int>('user_version'), 7);

        final UserPreferences loaded = await migratedPort.loadPreferences();

        expect(loaded.darkMode, isTrue);
        expect(loaded.fontScale, closeTo(1.2, 0.0001));
        expect(loaded.defaultPlaybackSpeed, closeTo(1.5, 0.0001));
        expect(loaded.showTimerInPractice, isFalse);
        expect(loaded.instantRevealInPractice, isTrue);
        expect(loaded.language, AppLanguage.en);
        expect(
          loaded.defaultExamLevel,
          ExamLevel.cet4,
          reason: 'rows written before levels existed keep CET-4 meaning',
        );

        await migratedPort.savePreferences(
          loaded.copyWith(language: AppLanguage.zh),
        );
        final UserPreferences reloaded = await migratedPort.loadPreferences();
        expect(reloaded.language, AppLanguage.zh);
        expect(reloaded.darkMode, isTrue);
        expect(reloaded.fontScale, closeTo(1.2, 0.0001));

        final List<AttemptRecord> attempts =
            await migratedPort.listAttempts();
        expect(attempts, hasLength(1));
        expect(attempts.single.id, 'legacy-attempt');
        expect(attempts.single.mode, isA<StrictMockMode>());
        expect(attempts.single.totalElapsed.value, 1200000);
        expect(
          attempts.single.sectionElapsed,
          isEmpty,
          reason:
              'rows saved before section timing was recorded read back empty',
        );
        // The v1 row's grade JSON carries the deleted writing/translation
        // fields. The decoder reads only the objective keys, so it loads the
        // row instead of failing the whole history.
        expect(attempts.single.result.l710, 0);
        expect(attempts.single.result.hasAudio, isFalse);
        expect(
          attempts.single.aiGrade,
          isNull,
          reason: 'a row saved before the AI flow has no AI grade',
        );
        expect(attempts.single.aiReply, isNull);
        expect(attempts.single.examLevel, ExamLevel.cet4);
      } finally {
        await migratedDb.close();
      }
    });

    test(
        'migrates a fully populated v4 database to v6, drops audio_cache, and keeps it readable',
        () async {
      await database.close();
      final Directory tempDir =
          await Directory.systemTemp.createTemp('ak_cet_v4_migrate_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final File dbFile = File(p.join(tempDir.path, 'legacy_v4.sqlite'));
      final sqlite.Database rawDb = sqlite.sqlite3.open(dbFile.path);
      rawDb.execute('''
        CREATE TABLE preferences (
          id INTEGER NOT NULL PRIMARY KEY,
          dark_mode INTEGER NOT NULL,
          font_scale REAL NOT NULL,
          default_playback_speed REAL NOT NULL,
          show_timer_in_practice INTEGER NOT NULL,
          instant_reveal_in_practice INTEGER NOT NULL,
          language TEXT NOT NULL DEFAULT 'en'
        );
        INSERT INTO preferences VALUES (1, 0, 1.1, 1.25, 1, 0, 'zh');
        CREATE TABLE active_sessions (
          paper_id TEXT NOT NULL PRIMARY KEY,
          mode_json TEXT NOT NULL,
          current_section TEXT NOT NULL,
          active_question INTEGER,
          active_reading_sub_type TEXT NOT NULL,
          active_careful_passage INTEGER NOT NULL,
          section_order_json TEXT NOT NULL,
          section_elapsed_json TEXT NOT NULL,
          section_submitted_json TEXT NOT NULL,
          writing_draft TEXT NOT NULL,
          translation_draft TEXT NOT NULL,
          listening_answers_json TEXT NOT NULL,
          reading_answers_json TEXT NOT NULL,
          eliminations_json TEXT NOT NULL,
          flagged_questions_json TEXT NOT NULL,
          revealed_questions_json TEXT NOT NULL,
          saved_at INTEGER NOT NULL
        );
        INSERT INTO active_sessions VALUES (
          'paper-v4', '{"kind":"strictMock"}', 'listening', 3, '', 0,
          '["listening","reading","writing","translation"]', '{}', '[]',
          'v4 draft', '', '{}', '{}', '{}', '[]', '[]', 1700000000000000
        );
        CREATE TABLE attempts (
          id TEXT NOT NULL PRIMARY KEY,
          paper_id TEXT NOT NULL,
          paper_title TEXT NOT NULL,
          submitted_at INTEGER NOT NULL,
          mode_json TEXT NOT NULL,
          result_json TEXT NOT NULL,
          total_elapsed_ms INTEGER NOT NULL,
          section_elapsed_json TEXT NOT NULL DEFAULT '',
          writing_draft TEXT NOT NULL,
          translation_draft TEXT NOT NULL,
          listening_answers_json TEXT NOT NULL,
          reading_answers_json TEXT NOT NULL,
          ai_grade_json TEXT,
          ai_reply TEXT
        );
        INSERT INTO attempts VALUES (
          'attempt-v4', 'paper-v4', 'V4 Paper', 1700000000000000,
          '{"kind":"strictMock"}',
          '{"total710":0,"rawSubtotal":0,"w710":0,"l710":0,"r710":0,"t710":0,"writing15":0,"translation15":0,"wErrors":[],"tErrors":[],"lDetails":[],"rDetails":[],"lCorrect":0,"lTotal":0,"rCorrect":0,"rTotal":0,"hasKey":false,"hasListeningKey":false,"hasReadingKey":false,"hasAudio":false}',
          1200000, '{"listening":60000}', '', '', '{}', '{}', NULL, NULL
        );
        CREATE TABLE mistakes (
          id TEXT NOT NULL PRIMARY KEY,
          paper_id TEXT NOT NULL,
          section TEXT NOT NULL,
          question_num INTEGER NOT NULL,
          user_answer TEXT,
          correct_answer TEXT NOT NULL,
          recorded_at INTEGER NOT NULL,
          wrong_count INTEGER NOT NULL,
          mastered INTEGER NOT NULL
        );
        INSERT INTO mistakes VALUES (
          'mistake-v4', 'paper-v4', 'reading', 46, 'A', 'B',
          1700000000000000, 2, 0
        );
        CREATE TABLE user_keys (
          paper_id TEXT NOT NULL,
          question_num INTEGER NOT NULL,
          answer_key TEXT NOT NULL,
          PRIMARY KEY (paper_id, question_num)
        );
        INSERT INTO user_keys VALUES ('paper-v4', 46, 'A');
        CREATE TABLE audio_cache (
          cache_key TEXT NOT NULL PRIMARY KEY,
          bvid TEXT NOT NULL,
          page INTEGER NOT NULL,
          local_path TEXT NOT NULL,
          byte_length INTEGER NOT NULL,
          tier_used TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        );
        INSERT INTO audio_cache VALUES (
          'BV1old_p1', 'BV1old', 1, '/tmp/old.m4a', 100, 'tier1', 1700000000000000
        );
        PRAGMA user_version = 4;
      ''');
      rawDb.close();

      final AppDatabase migratedDb = AppDatabase(NativeDatabase(dbFile));
      try {
        final DriftAppStoragePort migratedPort = DriftAppStoragePort(migratedDb);
        final versionRows = await migratedDb
            .customSelect('PRAGMA user_version')
            .get();
        expect(versionRows.single.read<int>('user_version'), 7);
        final audioCacheTable = await migratedDb
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='audio_cache'",
            )
            .get();
        expect(audioCacheTable, isEmpty);

        final UserPreferences prefs = await migratedPort.loadPreferences();
        expect(prefs.language, AppLanguage.zh);
        expect(prefs.fontScale, closeTo(1.1, 0.0001));
        expect(
          prefs.defaultExamLevel,
          ExamLevel.cet4,
          reason: 'a v4 preferences row predates levels and reads as CET-4',
        );
        expect(prefs.aiBaseUrl, '');
        expect(prefs.aiApiKey, '');
        expect(prefs.aiModel, '');

        final List<AttemptRecord> attempts = await migratedPort.listAttempts();
        expect(attempts, hasLength(1));
        expect(attempts.single.id, 'attempt-v4');
        expect(attempts.single.examLevel, ExamLevel.cet4);
        expect(attempts.single.sectionElapsed[SectionKind.listening]!.value,
            60000);

        final List<MistakeEntry> mistakes = await migratedPort.listMistakes();
        expect(mistakes, hasLength(1));
        expect(mistakes.single.examLevel, ExamLevel.cet4);
        expect(mistakes.single.wrongCount, 2);

        final ActiveSessionSnapshot? snapshot =
            await migratedPort.loadActiveSession(const PaperId('paper-v4'));
        expect(snapshot, isNotNull);
        expect(snapshot!.currentSection, SectionKind.listening);
        expect(snapshot.activeQuestion, const QuestionNum(3));
        expect(snapshot.writingDraft, 'v4 draft');
        expect(snapshot.savedAt, DateTime.fromMicrosecondsSinceEpoch(
          1700000000000000,
        ));

        expect(
          await migratedPort.loadUserKeys(const PaperId('paper-v4')),
          <QuestionNum, String>{const QuestionNum(46): 'A'},
        );

        await migratedPort.savePreferences(
          prefs.copyWith(
            defaultExamLevel: ExamLevel.cet6,
            aiBaseUrl: 'https://api.example.com/v1',
            aiApiKey: 'sk-test-key',
            aiModel: 'my-model',
          ),
        );
        await migratedPort.saveAttempt(
          attempts.single.copyWith(examLevel: ExamLevel.cet6),
        );
        await migratedPort.upsertMistake(
          mistakes.single.copyWith(examLevel: ExamLevel.cet6),
        );

        final UserPreferences savedPrefs = await migratedPort.loadPreferences();
        expect(savedPrefs.defaultExamLevel, ExamLevel.cet6);
        expect(savedPrefs.aiBaseUrl, 'https://api.example.com/v1');
        expect(savedPrefs.aiApiKey, 'sk-test-key');
        expect(savedPrefs.aiModel, 'my-model');
        expect(
          (await migratedPort.listAttempts()).single.examLevel,
          ExamLevel.cet6,
        );
        expect(
          (await migratedPort.listMistakes()).single.examLevel,
          ExamLevel.cet6,
        );
      } finally {
        await migratedDb.close();
      }
    });
  });

  group('ActiveSessions', () {
    test('round-trips a strict mock snapshot', () async {
      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('paper-strict'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.reading,
        activeQuestion: const QuestionNum(42),
        activeReadingSubType: ReadingSubType.careful,
        activeCarefulPassage: 2,
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.listening,
          SectionKind.reading,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(600000),
          SectionKind.listening: Millis(1500000),
        },
        sectionSubmitted: const <SectionKind, bool>{
          SectionKind.writing: true,
          SectionKind.listening: false,
        },
        writingDraft: 'Writing draft body.',
        translationDraft: '翻译草稿。',
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): 'A',
          QuestionNum(2): 'B',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(42): 'C',
        },
        eliminations: const <QuestionNum, Set<String>>{
          QuestionNum(1): <String>{'A', 'C'},
        },
        flaggedQuestions: const <QuestionNum>{QuestionNum(2), QuestionNum(42)},
        revealedQuestions: const <QuestionNum>{QuestionNum(1)},
        savedAt: DateTime(2025, 3, 4, 5, 6, 7, 250, 750),
      );

      await port.saveActiveSession(snapshot);

      final ActiveSessionSnapshot? loadedNullable = await port
          .loadActiveSession(const PaperId('paper-strict'));
      expect(loadedNullable, isNotNull);
      _expectSnapshotEquals(loadedNullable!, snapshot);
    });

    test('round-trips a practice mode snapshot', () async {
      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('paper-practice'),
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening, SectionKind.reading},
          readingSubTypes: <ReadingSubType>{
            ReadingSubType.cloze,
            ReadingSubType.match,
          },
          countUpTimer: false,
          instantReveal: true,
        ),
        currentSection: SectionKind.listening,
        sectionOrder: const <SectionKind>[
          SectionKind.reading,
          SectionKind.listening,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.listening: Millis(125000),
        },
        sectionSubmitted: const <SectionKind, bool>{
          SectionKind.listening: true,
        },
        writingDraft: 'Practice writing draft.',
        translationDraft: '练习翻译草稿。',
        listeningAnswers: const <QuestionNum, String>{QuestionNum(3): 'D'},
        readingAnswers: const <QuestionNum, String>{QuestionNum(27): 'B'},
        eliminations: const <QuestionNum, Set<String>>{
          QuestionNum(3): <String>{'A', 'B'},
        },
        flaggedQuestions: const <QuestionNum>{QuestionNum(27)},
        revealedQuestions: const <QuestionNum>{QuestionNum(3), QuestionNum(27)},
        savedAt: DateTime(2025, 4, 5, 6, 7, 8),
      );

      await port.saveActiveSession(snapshot);

      final ActiveSessionSnapshot? loadedNullable = await port
          .loadActiveSession(const PaperId('paper-practice'));
      expect(loadedNullable, isNotNull);
      final ActiveSessionSnapshot loaded = loadedNullable!;
      _expectSnapshotEquals(loaded, snapshot);

      final PracticeMode mode = loaded.mode as PracticeMode;
      expect(mode.sections, const <SectionKind>{
        SectionKind.listening,
        SectionKind.reading,
      });
      expect(mode.readingSubTypes, const <ReadingSubType>{
        ReadingSubType.cloze,
        ReadingSubType.match,
      });
      expect(mode.countUpTimer, isFalse);
      expect(mode.instantReveal, isTrue);
    });

    test('saveActiveSession overwrites an existing snapshot', () async {
      final ActiveSessionSnapshot initial = ActiveSessionSnapshot(
        paperId: const PaperId('paper-overwrite'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.writing,
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(30000),
        },
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: 'First draft.',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        savedAt: DateTime(2025, 5, 6, 7, 8, 9),
      );
      await port.saveActiveSession(initial);

      final ActiveSessionSnapshot replacement = ActiveSessionSnapshot(
        paperId: const PaperId('paper-overwrite'),
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          countUpTimer: true,
          instantReveal: false,
        ),
        currentSection: SectionKind.reading,
        activeQuestion: const QuestionNum(26),
        activeReadingSubType: ReadingSubType.careful,
        activeCarefulPassage: 3,
        sectionOrder: const <SectionKind>[
          SectionKind.reading,
          SectionKind.writing,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.reading: Millis(90000),
          SectionKind.writing: Millis(45000),
        },
        sectionSubmitted: const <SectionKind, bool>{
          SectionKind.writing: true,
        },
        writingDraft: 'Replacement writing draft.',
        translationDraft: 'Replacement translation draft.',
        listeningAnswers: const <QuestionNum, String>{QuestionNum(5): 'A'},
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'D'},
        eliminations: const <QuestionNum, Set<String>>{
          QuestionNum(26): <String>{'A', 'B', 'C'},
        },
        flaggedQuestions: const <QuestionNum>{QuestionNum(26)},
        revealedQuestions: const <QuestionNum>{QuestionNum(26)},
        savedAt: DateTime(2025, 5, 7, 8, 9, 10),
      );
      await port.saveActiveSession(replacement);

      final ActiveSessionSnapshot? loadedNullable = await port
          .loadActiveSession(const PaperId('paper-overwrite'));
      expect(loadedNullable, isNotNull);
      _expectSnapshotEquals(loadedNullable!, replacement);
    });

    test('clearActiveSession removes only the requested snapshot', () async {
      final ActiveSessionSnapshot doomed = ActiveSessionSnapshot(
        paperId: const PaperId('paper-clear'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.writing,
        sectionOrder: const <SectionKind>[SectionKind.writing],
        sectionElapsed: const <SectionKind, Millis>{},
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: 'Doomed draft.',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        savedAt: DateTime(2025, 6, 7, 8, 9, 10),
      );
      final ActiveSessionSnapshot keeper = ActiveSessionSnapshot(
        paperId: const PaperId('paper-keep'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.translation,
        sectionOrder: const <SectionKind>[SectionKind.translation],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.translation: Millis(30000),
        },
        sectionSubmitted: const <SectionKind, bool>{
          SectionKind.writing: true,
        },
        writingDraft: '',
        translationDraft: 'Keep this draft.',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        savedAt: DateTime(2025, 6, 7, 9, 0, 0),
      );
      await port.saveActiveSession(doomed);
      await port.saveActiveSession(keeper);

      await port.clearActiveSession(const PaperId('paper-clear'));
      expect(
        await port.loadActiveSession(const PaperId('paper-clear')),
        isNull,
      );

      final ActiveSessionSnapshot? keeperNullable = await port
          .loadActiveSession(const PaperId('paper-keep'));
      expect(keeperNullable, isNotNull);
      _expectSnapshotEquals(keeperNullable!, keeper);

      // Clearing a missing snapshot is a no-op.
      await port.clearActiveSession(const PaperId('paper-clear'));
      expect(
        await port.loadActiveSession(const PaperId('paper-clear')),
        isNull,
      );
    });
  });

  group('Attempts', () {
    const PaperId paperA = PaperId('paper-attempts-a');
    const PaperId paperB = PaperId('paper-attempts-b');

    test('saves attempts, filters by paper and round-trips grading results',
        () async {
      const GradingResult gradingResult = GradingResult(
        l710: 129,
        r710: 141,
        lDetails: <QuestionGradeDetail>[
          QuestionGradeDetail(
            num: QuestionNum(1),
            userAnswer: 'A',
            correctAnswer: 'B',
            isCorrect: false,
          ),
          QuestionGradeDetail(
            num: QuestionNum(2),
            userAnswer: 'C',
            correctAnswer: 'C',
            isCorrect: true,
          ),
          QuestionGradeDetail(
            num: QuestionNum(3),
            userAnswer: '',
            correctAnswer: 'D',
          ),
        ],
        rDetails: <QuestionGradeDetail>[
          QuestionGradeDetail(
            num: QuestionNum(26),
            userAnswer: 'B',
            correctAnswer: 'B',
            isCorrect: true,
          ),
        ],
        lCorrect: 2,
        lTotal: 3,
        rCorrect: 1,
        rTotal: 1,
        hasKey: true,
        hasListeningKey: true,
        hasReadingKey: true,
        hasAudio: true,
      );

      final AttemptRecord attemptA = AttemptRecord(
        id: 'attempt-a-1',
        paperId: paperA,
        paperTitle: '2024 Modern Paper',
        submittedAt: DateTime(2025, 1, 10, 9, 0, 0),
        mode: const StrictMockMode(),
        result: gradingResult,
        totalElapsed: const Millis(7500000),
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(1500000),
          SectionKind.listening: Millis(1800000),
          SectionKind.reading: Millis(2700000),
          SectionKind.translation: Millis(1500000),
        },
        writingDraft: 'Essay draft',
        translationDraft: '翻译草稿',
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): 'A',
          QuestionNum(2): 'C',
        },
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'B'},
        aiGrade: const AiGrade(
          writing: SubjectiveGrade(score15: 11, feedback: '论点清楚。'),
          translation: SubjectiveGrade(score15: 9, feedback: '漏译一处。'),
          confidence: AiConfidence.medium,
          notes: '按四级 15 分制整体评分。',
        ),
        aiReply: '```cet4-ai-grade\n{"schema":"cet4-ai-grade"}\n```',
      );
      final AttemptRecord attemptB = AttemptRecord(
        id: 'attempt-b-1',
        paperId: paperB,
        paperTitle: '2023 Legacy Paper',
        submittedAt: DateTime(2025, 2, 11, 10, 30, 0),
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
        ),
        result: _emptyGradingResult,
        totalElapsed: const Millis(900000),
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'C'},
      );

      await port.saveAttempt(attemptA);
      await port.saveAttempt(attemptB);

      final List<AttemptRecord> paperAAttempts = await port.listAttempts(
        paperId: paperA,
      );
      expect(paperAAttempts.length, 1);
      final AttemptRecord loaded = paperAAttempts.first;
      expect(loaded.id, 'attempt-a-1');
      expect(loaded.paperId.value, 'paper-attempts-a');
      expect(loaded.paperTitle, '2024 Modern Paper');
      expect(loaded.submittedAt, DateTime(2025, 1, 10, 9, 0, 0));
      expect(loaded.mode, isA<StrictMockMode>());
      expect(loaded.totalElapsed.value, 7500000);
      expect(loaded.sectionElapsed, const <SectionKind, Millis>{
        SectionKind.writing: Millis(1500000),
        SectionKind.listening: Millis(1800000),
        SectionKind.reading: Millis(2700000),
        SectionKind.translation: Millis(1500000),
      });
      expect(loaded.writingDraft, 'Essay draft');
      expect(loaded.translationDraft, '翻译草稿');
      expect(loaded.listeningAnswers, const <QuestionNum, String>{
        QuestionNum(1): 'A',
        QuestionNum(2): 'C',
      });
      expect(loaded.readingAnswers, const <QuestionNum, String>{
        QuestionNum(26): 'B',
      });
      expect(loaded.result.hasAudio, isTrue);
      _expectGradingResultEquals(loaded.result, gradingResult);
      expect(loaded.aiGrade, isNotNull);
      _expectAiGradeEquals(loaded.aiGrade!, attemptA.aiGrade!);
      expect(loaded.aiReply, attemptA.aiReply);

      final List<AttemptRecord> paperBAttempts = await port.listAttempts(
        paperId: paperB,
      );
      expect(paperBAttempts.length, 1);
      expect(paperBAttempts.first.id, 'attempt-b-1');
      expect(paperBAttempts.first.mode, isA<PracticeMode>());
      expect(paperBAttempts.first.aiGrade, isNull);
      expect(paperBAttempts.first.aiReply, isNull);
      expect(
        paperBAttempts.first.sectionElapsed,
        isEmpty,
        reason: 'an attempt saved without section timing reads back empty',
      );

      expect(
        await port.listAttempts(
          paperId: const PaperId('paper-attempts-missing'),
        ),
        isEmpty,
      );
    });

    test('listAttempts orders newest first across papers', () async {
      final AttemptRecord oldest = AttemptRecord(
        id: 'attempt-oldest',
        paperId: paperA,
        paperTitle: 'Oldest paper',
        submittedAt: DateTime(2024, 1, 1, 8, 0, 0),
        mode: const StrictMockMode(),
        result: _emptyGradingResult,
        totalElapsed: const Millis(1000),
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
      );
      final AttemptRecord middle = AttemptRecord(
        id: 'attempt-middle',
        paperId: paperB,
        paperTitle: 'Middle paper',
        submittedAt: DateTime(2024, 6, 1, 8, 0, 0),
        mode: const PracticeMode(
          sections: <SectionKind>{SectionKind.listening},
        ),
        result: _emptyGradingResult,
        totalElapsed: const Millis(2000),
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
      );
      final AttemptRecord newest = AttemptRecord(
        id: 'attempt-newest',
        paperId: paperA,
        paperTitle: 'Newest paper',
        submittedAt: DateTime(2025, 1, 1, 8, 0, 0),
        mode: const StrictMockMode(),
        result: _emptyGradingResult,
        totalElapsed: const Millis(3000),
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
      );

      await port.saveAttempt(middle);
      await port.saveAttempt(oldest);
      await port.saveAttempt(newest);

      final List<AttemptRecord> all = await port.listAttempts();
      expect(_attemptIds(all), <String>[
        'attempt-newest',
        'attempt-middle',
        'attempt-oldest',
      ]);

      final List<AttemptRecord> paperAAttempts = await port.listAttempts(
        paperId: paperA,
      );
      expect(_attemptIds(paperAAttempts), <String>[
        'attempt-newest',
        'attempt-oldest',
      ]);
    });
  });

  group('Mistakes', () {
    const PaperId paperA = PaperId('paper-mistakes-a');
    const PaperId paperB = PaperId('paper-mistakes-b');

    test('upserts mistakes newest first and filters by paper', () async {
      final MistakeEntry oldest = MistakeEntry(
        id: 'mistake-oldest',
        paperId: paperA,
        section: SectionKind.listening,
        questionNum: const QuestionNum(4),
        userAnswer: 'B',
        correctAnswer: 'A',
        recordedAt: DateTime(2025, 1, 2, 8, 0, 0),
      );
      final MistakeEntry middle = MistakeEntry(
        id: 'mistake-middle',
        paperId: paperB,
        section: SectionKind.reading,
        questionNum: const QuestionNum(26),
        userAnswer: 'D',
        correctAnswer: 'C',
        recordedAt: DateTime(2025, 2, 3, 9, 30, 0),
        wrongCount: 2,
      );
      final MistakeEntry newest = MistakeEntry(
        id: 'mistake-newest',
        paperId: paperA,
        section: SectionKind.translation,
        questionNum: const QuestionNum(56),
        userAnswer: '',
        correctAnswer: '标准答案',
        recordedAt: DateTime(2025, 3, 4, 10, 45, 0),
        wrongCount: 3,
        mastered: true,
      );

      await port.upsertMistake(oldest);
      await port.upsertMistake(newest);
      await port.upsertMistake(middle);

      final List<MistakeEntry> all = await port.listMistakes();
      expect(_mistakeIds(all), <String>[
        'mistake-newest',
        'mistake-middle',
        'mistake-oldest',
      ]);

      final List<MistakeEntry> paperAMistakes = await port.listMistakes(
        paperId: paperA,
      );
      expect(_mistakeIds(paperAMistakes), <String>[
        'mistake-newest',
        'mistake-oldest',
      ]);

      final MistakeEntry loadedNewest = paperAMistakes.first;
      expect(loadedNewest.paperId.value, 'paper-mistakes-a');
      expect(loadedNewest.section, SectionKind.translation);
      expect(loadedNewest.questionNum.value, 56);
      expect(loadedNewest.userAnswer, '');
      expect(loadedNewest.correctAnswer, '标准答案');
      expect(loadedNewest.recordedAt, DateTime(2025, 3, 4, 10, 45, 0));
      expect(loadedNewest.wrongCount, 3);
      expect(loadedNewest.mastered, isTrue);

      expect(
        await port.listMistakes(
          paperId: const PaperId('paper-mistakes-missing'),
        ),
        isEmpty,
      );
    });

    test('updates wrongCount and userAnswer and toggles mastered', () async {
      final MistakeEntry initial = MistakeEntry(
        id: 'mistake-update',
        paperId: paperA,
        section: SectionKind.listening,
        questionNum: const QuestionNum(8),
        userAnswer: 'A',
        correctAnswer: 'C',
        recordedAt: DateTime(2025, 5, 1, 12, 0, 0),
      );
      await port.upsertMistake(initial);

      final MistakeEntry updated = MistakeEntry(
        id: 'mistake-update',
        paperId: paperA,
        section: SectionKind.listening,
        questionNum: const QuestionNum(8),
        userAnswer: 'D',
        correctAnswer: 'C',
        recordedAt: DateTime(2025, 5, 2, 12, 0, 0),
        wrongCount: 5,
      );
      await port.upsertMistake(updated);

      final List<MistakeEntry> rows = await port.listMistakes(paperId: paperA);
      expect(rows.length, 1);
      final MistakeEntry loaded = rows.first;
      expect(loaded.id, 'mistake-update');
      expect(loaded.wrongCount, 5);
      expect(loaded.userAnswer, 'D');
      expect(loaded.recordedAt, DateTime(2025, 5, 2, 12, 0, 0));
      expect(loaded.mastered, isFalse);

      await port.setMistakeMastered('mistake-update', true);
      final List<MistakeEntry> masteredRows = await port.listMistakes(
        paperId: paperA,
      );
      expect(masteredRows.length, 1);
      expect(masteredRows.first.mastered, isTrue);
      expect(masteredRows.first.wrongCount, 5);
      expect(masteredRows.first.userAnswer, 'D');

      await port.setMistakeMastered('mistake-update', false);
      final List<MistakeEntry> unmasteredRows = await port.listMistakes(
        paperId: paperA,
      );
      expect(unmasteredRows.length, 1);
      expect(unmasteredRows.first.mastered, isFalse);
      expect(unmasteredRows.first.wrongCount, 5);
    });
  });

  group('UserKeys', () {
    const PaperId paperA = PaperId('paper-keys-a');
    const PaperId paperB = PaperId('paper-keys-b');

    test('saves and loads user keys per paper', () async {
      await port.saveUserKeys(paperA, const <QuestionNum, String>{
        QuestionNum(36): 'A',
        QuestionNum(37): 'B',
      });
      await port.saveUserKeys(paperB, const <QuestionNum, String>{
        QuestionNum(36): 'C',
      });

      expect(
        await port.loadUserKeys(paperA),
        const <QuestionNum, String>{QuestionNum(36): 'A', QuestionNum(37): 'B'},
      );
      expect(
        await port.loadUserKeys(paperB),
        const <QuestionNum, String>{QuestionNum(36): 'C'},
      );
      expect(
        await port.loadUserKeys(const PaperId('paper-keys-missing')),
        isEmpty,
      );
    });

    test('replacing keys removes omissions and leaves other papers intact',
        () async {
      await port.saveUserKeys(paperA, const <QuestionNum, String>{
        QuestionNum(36): 'A',
        QuestionNum(37): 'B',
        QuestionNum(38): 'C',
      });
      await port.saveUserKeys(paperB, const <QuestionNum, String>{
        QuestionNum(36): 'D',
      });

      await port.saveUserKeys(paperA, const <QuestionNum, String>{
        QuestionNum(36): 'A',
        QuestionNum(38): 'D',
      });

      expect(
        await port.loadUserKeys(paperA),
        const <QuestionNum, String>{QuestionNum(36): 'A', QuestionNum(38): 'D'},
      );
      expect(
        await port.loadUserKeys(paperB),
        const <QuestionNum, String>{QuestionNum(36): 'D'},
      );

      // Saving an empty map clears the paper's keys inside the transaction.
      await port.saveUserKeys(paperA, const <QuestionNum, String>{});
      expect(await port.loadUserKeys(paperA), isEmpty);
      expect(
        await port.loadUserKeys(paperB),
        const <QuestionNum, String>{QuestionNum(36): 'D'},
      );
    });
  });

  group('Resilience and clamping', () {
    test('loadPreferences clamps out-of-range and non-finite numeric values',
        () async {
      await database.customStatement(
        '''
        INSERT INTO preferences (
          id, dark_mode, font_scale, default_playback_speed,
          show_timer_in_practice, instant_reveal_in_practice, language, default_exam_level
        ) VALUES (1, 0, 9.5, 0.1, 1, 0, 'en', 'cet4')
        ''',
      );

      final UserPreferences loaded = await port.loadPreferences();
      expect(loaded.fontScale, 2.0);
      expect(loaded.defaultPlaybackSpeed, 0.5);
    });

    test('corrupt non-core active session JSON fields do not crash loadActiveSession',
        () async {
      await database.customStatement(
        '''
        INSERT INTO active_sessions (
          paper_id, mode_json, current_section, active_question,
          active_reading_sub_type, active_careful_passage,
          section_order_json, section_elapsed_json, section_submitted_json,
          writing_draft, translation_draft,
          listening_answers_json, reading_answers_json,
          eliminations_json, flagged_questions_json, revealed_questions_json,
          saved_at
        ) VALUES (
          'corrupt-session', '{"kind":"strictMock"}', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'kept draft', '',
          '{"bad":"A","1":123,"2":"B"}', '{"26":"A"}',
          '{"bad":["A"],"3":["C",42]}', '[1,"x",2]', '{oops}',
          1700000000000000
        )
        ''',
      );

      final ActiveSessionSnapshot? loaded = await port.loadActiveSession(
        const PaperId('corrupt-session'),
      );
      expect(loaded, isNotNull);
      expect(loaded!.writingDraft, 'kept draft');
      expect(loaded.listeningAnswers, const <QuestionNum, String>{
        QuestionNum(2): 'B',
      });
      expect(loaded.readingAnswers, const <QuestionNum, String>{
        QuestionNum(26): 'A',
      });
      expect(loaded.eliminations, const <QuestionNum, Set<String>>{
        QuestionNum(3): <String>{'C'},
      });
      expect(loaded.flaggedQuestions, const <QuestionNum>{
        QuestionNum(1),
        QuestionNum(2),
      });
      expect(loaded.revealedQuestions, isEmpty);
    });

    test(
        'corrupt core JSON in active session skips the row instead of shadowing older rows',
        () async {
      await database.customStatement(
        '''
        INSERT INTO active_sessions (
          paper_id, mode_json, current_section, active_question,
          active_reading_sub_type, active_careful_passage,
          section_order_json, section_elapsed_json, section_submitted_json,
          writing_draft, translation_draft,
          listening_answers_json, reading_answers_json,
          eliminations_json, flagged_questions_json, revealed_questions_json,
          saved_at
        ) VALUES (
          'intact-older', '{"kind":"strictMock"}', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'intact draft', '', '{}', '{}', '{}', '[]', '[]',
          1700000000000001
        ), (
          'bad-mode', '{bad', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'bad mode', '', '{}', '{}', '{}', '[]', '[]',
          1700000000000009
        ), (
          'bad-listening-root', '{"kind":"strictMock"}', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'bad listening', '', '[]', '{}', '{}', '[]', '[]',
          1700000000000008
        ), (
          'bad-reading-json', '{"kind":"strictMock"}', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'bad reading', '', '{}', 'not-json', '{}', '[]', '[]',
          1700000000000007
        )
        ''',
      );

      expect(await port.loadActiveSession(const PaperId('bad-mode')), isNull);
      expect(
        await port.loadActiveSession(const PaperId('bad-listening-root')),
        isNull,
      );
      expect(
        await port.loadActiveSession(const PaperId('bad-reading-json')),
        isNull,
      );
      final ActiveSessionSnapshot? latest =
          await port.loadLatestActiveSession();
      expect(latest?.paperId.value, 'intact-older');
    });

    test('listAttempts skips corrupt rows and keeps readable attempts',
        () async {
      await database.customStatement(
        '''
        INSERT INTO attempts (
          id, paper_id, paper_title, submitted_at, mode_json, result_json,
          total_elapsed_ms, section_elapsed_json, writing_draft,
          translation_draft, listening_answers_json, reading_answers_json,
          ai_grade_json, ai_reply, exam_level
        ) VALUES (
          'bad-attempt', 'paper-bad', 'Bad', 1700000000000002,
          '{}', '{"l710":"oops"}',
          100, '{}', '', '', '{}', '{}', NULL, NULL, 'cet4'
        )
        ''',
      );
      await port.saveAttempt(
        AttemptRecord(
          id: 'good-attempt',
          paperId: const PaperId('paper-good'),
          paperTitle: 'Good',
          submittedAt: DateTime.fromMicrosecondsSinceEpoch(1700000000000001),
          mode: const StrictMockMode(),
          result: _emptyGradingResult,
          totalElapsed: const Millis(500),
          writingDraft: '',
          translationDraft: '',
          listeningAnswers: const <QuestionNum, String>{},
          readingAnswers: const <QuestionNum, String>{},
        ),
      );

      final List<AttemptRecord> attempts = await port.listAttempts();
      expect(_attemptIds(attempts), <String>['good-attempt']);
    });

    test('loadLatestActiveSession returns newest readable session', () async {
      await database.customStatement(
        '''
        INSERT INTO active_sessions (
          paper_id, mode_json, current_section, active_question,
          active_reading_sub_type, active_careful_passage,
          section_order_json, section_elapsed_json, section_submitted_json,
          writing_draft, translation_draft,
          listening_answers_json, reading_answers_json,
          eliminations_json, flagged_questions_json, revealed_questions_json,
          saved_at
        ) VALUES (
          'older', '{"kind":"strictMock"}', 'writing', NULL,
          'cloze', 0,
          '["writing"]', '{}', '{}',
          'older draft', '', '{}', '{}', '{}', '[]', '[]',
          1700000000000001
        ), (
          'newer', '{"kind":"strictMock"}', 'listening', 1,
          'cloze', 0,
          '["listening"]', '{}', '{}',
          'newer draft', '', '{}', '{}', '{}', '[]', '[]',
          1700000000000009
        )
        ''',
      );

      final ActiveSessionSnapshot? latest =
          await port.loadLatestActiveSession();
      expect(latest?.paperId.value, 'newer');

      final ActiveSessionSnapshot? filtered =
          await port.loadLatestActiveSession(
            validPaperIds: const <String>{'older'},
          );
      expect(filtered?.paperId.value, 'older');

      final ActiveSessionSnapshot? empty = await port.loadLatestActiveSession(
        validPaperIds: const <String>{},
      );
      expect(empty, isNull);
    });
  });
}