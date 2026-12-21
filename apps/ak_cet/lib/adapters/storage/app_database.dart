import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class ActiveSessions extends Table {
  TextColumn get paperId => text()();

  TextColumn get modeJson => text()();

  TextColumn get currentSection => text()();

  IntColumn get activeQuestion => integer().nullable()();

  TextColumn get activeReadingSubType => text()();

  IntColumn get activeCarefulPassage => integer()();

  TextColumn get sectionOrderJson => text()();

  TextColumn get sectionElapsedJson => text()();

  TextColumn get sectionSubmittedJson => text()();

  TextColumn get writingDraft => text()();

  TextColumn get translationDraft => text()();

  TextColumn get listeningAnswersJson => text()();

  TextColumn get readingAnswersJson => text()();

  TextColumn get eliminationsJson => text()();

  TextColumn get flaggedQuestionsJson => text()();

  TextColumn get revealedQuestionsJson => text()();

  IntColumn get savedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{paperId};
}

class Attempts extends Table {
  TextColumn get id => text()();

  TextColumn get paperId => text()();

  TextColumn get paperTitle => text()();

  IntColumn get submittedAt => integer()();
  TextColumn get modeJson => text()();

  TextColumn get resultJson => text()();

  IntColumn get totalElapsedMs => integer()();

  TextColumn get sectionElapsedJson =>
      text().withDefault(const Constant<String>(''))();

  TextColumn get writingDraft => text()();

  TextColumn get translationDraft => text()();

  TextColumn get listeningAnswersJson => text()();

  TextColumn get readingAnswersJson => text()();

  /// The AI grade the student pasted back, and the raw reply it came from.
  /// Both stay null until the paste-back step.
  TextColumn get aiGradeJson => text().nullable()();

  TextColumn get aiReply => text().nullable()();

  /// The exam level the attempt was sat at; rows older than v5 read CET-4.
  TextColumn get examLevel =>
      text().withDefault(const Constant<String>('cet4'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Mistakes extends Table {
  TextColumn get id => text()();

  TextColumn get paperId => text()();

  TextColumn get section => text()();

  IntColumn get questionNum => integer()();

  TextColumn get userAnswer => text().nullable()();

  TextColumn get correctAnswer => text()();

  IntColumn get recordedAt => integer()();

  IntColumn get wrongCount => integer()();

  BoolColumn get mastered => boolean()();

  /// The exam level the mistake was made at; rows older than v5 read CET-4.
  TextColumn get examLevel =>
      text().withDefault(const Constant<String>('cet4'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class UserKeys extends Table {
  TextColumn get paperId => text()();

  IntColumn get questionNum => integer()();

  TextColumn get answerKey => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    paperId,
    questionNum,
  };
}

class Preferences extends Table {
  IntColumn get id => integer()();

  BoolColumn get darkMode => boolean()();

  RealColumn get fontScale => real()();

  RealColumn get defaultPlaybackSpeed => real()();

  BoolColumn get showTimerInPractice => boolean()();

  BoolColumn get instantRevealInPractice => boolean()();

  TextColumn get language =>
      text().withDefault(const Constant<String>('en'))();

  /// The level the library preselects; rows older than v5 read CET-4.
  TextColumn get defaultExamLevel =>
      text().withDefault(const Constant<String>('cet4'))();

  /// Optional OpenAI-compatible AI grading provider; rows older than v7 read ''.
  TextColumn get aiBaseUrl =>
      text().withDefault(const Constant<String>(''))();

  TextColumn get aiApiKey =>
      text().withDefault(const Constant<String>(''))();

  TextColumn get aiModel =>
      text().withDefault(const Constant<String>(''))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DriftDatabase(
  tables: <Type>[
    ActiveSessions,
    Attempts,
    Mistakes,
    UserKeys,
    Preferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  static Future<AppDatabase> openDefault() async {
    final Directory dir = await getApplicationSupportDirectory();
    migrateLegacyDatabaseName(dir);
    final File file = File(p.join(dir.path, 'ak_cet.sqlite'));
    return AppDatabase(NativeDatabase.createInBackground(file));
  }

  /// Renames a pre-rename `ak_cet4.sqlite` (plus `-wal`/`-shm` sidecars) to
  /// `ak_cet.sqlite` when the new file does not exist yet.
  static void migrateLegacyDatabaseName(Directory dir) {
    final File file = File(p.join(dir.path, 'ak_cet.sqlite'));
    final File legacy = File(p.join(dir.path, 'ak_cet4.sqlite'));
    if (file.existsSync() || !legacy.existsSync()) {
      return;
    }
    legacy.renameSync(file.path);
    for (final String suffix in const <String>['-wal', '-shm']) {
      final File legacySidecar = File('${legacy.path}$suffix');
      if (legacySidecar.existsSync()) {
        legacySidecar.renameSync('${file.path}$suffix');
      }
    }
  }

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) => m.createAll(),
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(preferences, preferences.language);
          }
          if (from < 3) {
            await m.addColumn(attempts, attempts.sectionElapsedJson);
          }
          if (from < 4) {
            await m.addColumn(attempts, attempts.aiGradeJson);
            await m.addColumn(attempts, attempts.aiReply);
          }
          if (from < 5) {
            await m.addColumn(attempts, attempts.examLevel);
            await m.addColumn(mistakes, mistakes.examLevel);
            await m.addColumn(preferences, preferences.defaultExamLevel);
          }
          if (from < 6) {
            await m.database.customStatement(
              'DROP TABLE IF EXISTS audio_cache',
            );
          }
          if (from < 7) {
            await m.addColumn(preferences, preferences.aiBaseUrl);
            await m.addColumn(preferences, preferences.aiApiKey);
            await m.addColumn(preferences, preferences.aiModel);
          }
        },
      );
}
