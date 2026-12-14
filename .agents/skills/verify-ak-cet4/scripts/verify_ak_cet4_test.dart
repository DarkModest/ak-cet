import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/adapters/storage/app_database.dart';
import 'package:ak_cet4/adapters/storage/drift_app_storage_port.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:crypto/crypto.dart';
import 'package:cet4_core/cet4_core.dart';
import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _paperId = '2016_06_1';
const String _paperTitle = '2016年6月大学英语四级真题（第1套）';
const String _draft =
    'Verification proof draft: a learner can resume a real paper.';

Future<T> _runRealAsync<T>(
  WidgetTester tester,
  Future<T> Function() action,
) async {
  T? result;
  await tester.runAsync(() async {
    result = await action();
  });
  return result as T;
}

Future<void> _waitUntilRealAsync(
  WidgetTester tester,
  FutureOr<bool> Function() condition, {
  required String reason,
  Duration timeout = const Duration(seconds: 10),
}) async {
  final Stopwatch stopwatch = Stopwatch()..start();
  bool satisfied = false;
  while (stopwatch.elapsed < timeout) {
    await tester.pump();
    satisfied = await _runRealAsync(tester, () async => await condition());
    if (satisfied) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
  await tester.pump();
  satisfied = await _runRealAsync(tester, () async => await condition());
  expect(satisfied, isTrue, reason: reason);
}

Future<ActiveSession?> _queryActiveSession(AppDatabase database) {
  return (database.select(database.activeSessions)
        ..where(($ActiveSessionsTable row) => row.paperId.equals(_paperId)))
      .getSingleOrNull();
}

String get _databasePath {
  final String? value = Platform.environment['AK_CET4_VERIFY_DB'];
  if (value == null || value.isEmpty) {
    throw StateError(
      'AK_CET4_VERIFY_DB must point to the isolated run database.',
    );
  }
  return value;
}

String get _proofDirectory {
  final String? value = Platform.environment['AK_CET4_VERIFY_PROOF_DIR'];
  if (value == null || value.isEmpty) {
    throw StateError(
      'AK_CET4_VERIFY_PROOF_DIR must point to the named proof directory.',
    );
  }
  return value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('verify-ak-cet4 doctor opens isolated Drift SQLite', () async {
    final File databaseFile = File(_databasePath);
    expect(
      await databaseFile.parent.exists(),
      isTrue,
      reason: 'launch must create the empty isolated data directory',
    );
    expect(
      await databaseFile.exists(),
      isFalse,
      reason: 'doctor must start with a new SQLite file',
    );

    final AppDatabase database = AppDatabase(NativeDatabase(databaseFile));
    try {
      final DriftAppStoragePort storage = DriftAppStoragePort(database);
      final UserPreferences defaults = await storage.loadPreferences();
      expect(defaults.darkMode, isFalse);
      expect(defaults.fontScale, 1.0);
      expect(defaults.defaultPlaybackSpeed, 1.0);
      expect(defaults.showTimerInPractice, isTrue);
      expect(defaults.instantRevealInPractice, isFalse);
      expect(defaults.language, AppLanguage.en);

      final List<QueryRow> versionRows = await database
          .customSelect('PRAGMA user_version')
          .get();
      expect(versionRows.single.read<int>('user_version'), 4);

      final List<QueryRow> tableRows = await database
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final Set<String> tables = <String>{
        for (final QueryRow row in tableRows) row.read<String>('name'),
      };
      expect(
        tables,
        containsAll(<String>{
          'active_sessions',
          'attempts',
          'mistakes',
          'user_keys',
          'preferences',
          'audio_cache',
        }),
      );
      expect(await databaseFile.exists(), isTrue);
      stdout.writeln(
        'DOCTOR SQLITE OK: ${databaseFile.path}; tables=${tables.length}; '
        'defaults=loaded; bytes=${await databaseFile.length()}',
      );
    } finally {
      await database.close();
    }
  }, timeout: const Timeout(Duration(seconds: 45)));

  testWidgets('verify-ak-cet4 drive: real library, exam, resume, and SQLite proof', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final File databaseFile = File(_databasePath);
    expect(await _runRealAsync(tester, databaseFile.parent.exists), isTrue);
    final AppDatabase database = AppDatabase(NativeDatabase(databaseFile));
    final DriftAppStoragePort storage = DriftAppStoragePort(database);
    final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
    final FlutterPaperAssetSource assetSource = FlutterPaperAssetSource();
    final AkCet4Controller controller = AkCet4Controller(
      assetSource,
      storage,
      InMemoryBiliAudioFetcherPort(),
      audioEngine,
      InMemoryExportPort(),
      enableTicker: false,
    );
    bool disposed = false;
    addTearDown(() async {
      if (!disposed) {
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        await _runRealAsync(tester, database.close);
      }
    });

    await _runRealAsync(tester, controller.initialize);
    final int indexedPaperCount = controller.papers.length;
    expect(indexedPaperCount, 70);
    final PaperSummary summary = controller.papers.singleWhere(
      (PaperSummary paper) => paper.id.value == _paperId,
    );
    expect(summary.title, _paperTitle);
    final String realPaperText = await _runRealAsync(
      tester,
      () => assetSource.loadPaperText(summary.path),
    );
    expect(realPaperText, isNotEmpty);
    expect(realPaperText, contains('=== WRITING ==='));

    final List<String> actions = <String>[];
    final List<String> visibleStates = <String>[];
    await tester.pumpWidget(AkCet4App(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('AK CET-4'), findsOneWidget);
    expect(find.text('Select year'), findsOneWidget);
    expect(find.text(_paperTitle), findsNothing);
    expect(find.text('Start Strict Mock'), findsNothing);
    visibleStates.add(
      'Library rendered empty by default with Year, Month, and NO. dropdowns.',
    );

    await tester.tap(find.text('YEAR'));
    await tester.pumpAndSettle();
    final Finder yearOption = find.text('2016').last;
    await tester.ensureVisible(yearOption);
    await tester.tap(yearOption);
    await tester.pumpAndSettle();

    await tester.tap(find.text('MONTH'));
    await tester.pumpAndSettle();
    final Finder monthOption = find.text('06月').last;
    await tester.ensureVisible(monthOption);
    await tester.tap(monthOption);
    await tester.pumpAndSettle();

    await tester.tap(find.text('NO.'));
    await tester.pumpAndSettle();
    final Finder setOption = find.text('Set 1 (第1套)').last;
    await tester.ensureVisible(setOption);
    await tester.tap(setOption);
    await tester.pumpAndSettle();

    expect(find.text(_paperTitle), findsOneWidget);
    expect(find.text('Start Strict Mock'), findsOneWidget);
    actions.add('Select 2016 -> 06月 -> Set 1 (第1套) from cascading dropdowns.');
    visibleStates.add(
      'Inline paper panel rendered $_paperTitle and Start Strict Mock.',
    );

    await tester.tap(find.text('Start Strict Mock'));
    await _waitUntilRealAsync(
      tester,
      () => controller.examState != null && !controller.isLoading,
      reason: 'startExam must resolve paper and finish loading',
    );
    await tester.pumpAndSettle();
    expect(controller.examState, isNotNull);
    expect(controller.examState!.phase, isA<RunningPhase>());
    expect(
      (controller.examState!.phase as RunningPhase).section,
      SectionKind.writing,
    );
    expect(find.text('Part I · Writing'), findsOneWidget);
    expect(find.text('Your Composition'), findsOneWidget);
    actions.add('Choose Start Strict Mock.');
    visibleStates.add(
      'Exam workspace rendered Part I · Writing and Your Composition.',
    );

    await tester.enterText(find.byType(TextField), _draft);
    await tester.pumpAndSettle();
    expect(controller.examState!.writingDraft, _draft);
    actions.add('Type a draft in the visible Your Composition editor.');

    ActiveSession? persistedRow;
    await _waitUntilRealAsync(tester, () async {
      persistedRow = await _queryActiveSession(database);
      return persistedRow?.writingDraft == _draft;
    }, reason: 'a real active_sessions row must be saved to disk');
    expect(
      persistedRow,
      isNotNull,
      reason: 'a real active_sessions row must be saved to disk',
    );
    expect(persistedRow!.paperId, _paperId);
    expect(persistedRow!.currentSection, SectionKind.writing.name);
    expect(persistedRow!.writingDraft, _draft);
    visibleStates.add(
      'SQLite active_sessions row persisted the writing draft.',
    );

    await tester.tap(find.byTooltip('Back to Library'));
    await _waitUntilRealAsync(
      tester,
      () => controller.pendingResume != null && !controller.isLoading,
      reason: 'exitToLibrary must persist and load pendingResume',
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('In-progress session: $_paperTitle'),
      findsOneWidget,
    );
    expect(find.text('Resume'), findsOneWidget);
    expect(controller.pendingResume?.paperId.value, _paperId);
    actions.add('Choose Back to Library from the exam header.');
    visibleStates.add(
      'Library displays the in-progress session and Resume action.',
    );

    await tester.tap(find.text('Resume'));
    await _waitUntilRealAsync(
      tester,
      () => controller.examState != null && !controller.isLoading,
      reason: 'resumePendingSession must restore examState and finish loading',
    );
    await tester.pumpAndSettle();
    expect(controller.examState, isNotNull);
    expect(controller.examState!.phase, isA<RunningPhase>());
    expect(
      (controller.examState!.phase as RunningPhase).section,
      SectionKind.writing,
    );
    expect(controller.examState!.writingDraft, _draft);
    expect(find.text('Part I · Writing'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      _draft,
    );
    expect(controller.pendingResume, isNull);
    actions.add('Choose Resume from the library banner.');
    visibleStates.add('Writing workspace restored with the saved draft.');

    persistedRow = await _runRealAsync(
      tester,
      () => _queryActiveSession(database),
    );
    expect(persistedRow, isNotNull);
    expect(persistedRow!.writingDraft, _draft);
    final Map<String, Object?> databaseRow = <String, Object?>{
      'paperId': persistedRow!.paperId,
      'currentSection': persistedRow!.currentSection,
      'activeQuestion': persistedRow!.activeQuestion,
      'writingDraft': persistedRow!.writingDraft,
      'savedAtMicros': persistedRow!.savedAt,
    };

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await _runRealAsync(tester, database.close);
    disposed = true;

    final Directory proof = Directory(_proofDirectory);
    late final File snapshot;
    late final List<int> dbBytes;
    late final ActiveSession? snapshotRow;
    await _runRealAsync(tester, () async {
      await proof.create(recursive: true);
      snapshot = await databaseFile.copy(
        '${proof.path}${Platform.pathSeparator}database.snapshot.sqlite',
      );
      dbBytes = await snapshot.readAsBytes();
      final AppDatabase reopened = AppDatabase(NativeDatabase(snapshot));
      try {
        snapshotRow = await _queryActiveSession(reopened);
      } finally {
        await reopened.close();
      }
    });
    expect(dbBytes, isNotEmpty);
    expect(snapshotRow, isNotNull);
    expect(snapshotRow!.paperId, _paperId);
    expect(snapshotRow!.currentSection, SectionKind.writing.name);
    expect(snapshotRow!.writingDraft, _draft);

    final Map<String, Object?> evidence = <String, Object?>{
      'format': 'ak-cet4-verification/v1',
      'featureId': 'library-resume-real-assets-drift-sqlite',
      'result': 'passed',
      'recordedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'surface':
          'AkCet4App via flutter test WidgetTester; rootBundle asset source',
      'paper': <String, Object?>{
        'id': _paperId,
        'title': _paperTitle,
        'indexAsset': 'assets/papers/papers_index.json',
        'paperAsset': 'assets/papers/${summary.path}',
        'indexCount': indexedPaperCount,
        'paperTextBytesUtf8': utf8.encode(realPaperText).length,
      },
      'actions': actions,
      'visibleStates': visibleStates,
      'sqlite': <String, Object?>{
        'table': 'active_sessions',
        'row': databaseRow,
        'scratchDatabasePath': databaseFile.path,
        'scratchDbBytesBeforeCleanup': dbBytes.length,
        'snapshotPath': snapshot.path,
        'snapshotBytes': dbBytes.length,
        'snapshotSha256': sha256.convert(dbBytes).toString(),
        'snapshotContainsPersistedSession': snapshotRow != null,
      },
      'sideEffects': <String, Object?>{
        'activeSessionRowCreated': true,
        'draftRestoredThroughResumeUi': true,
        'networkCalls': 0,
        'externalAudioCalls': 0,
        'platformExportCalls': 0,
      },
      'artifacts': <String, Object?>{
        'json': '${proof.path}${Platform.pathSeparator}evidence.json',
        'markdown': '${proof.path}${Platform.pathSeparator}evidence.md',
        'stdout': '${proof.path}${Platform.pathSeparator}stdout.txt',
        'sqliteSnapshot': snapshot.path,
      },
    };
    final File jsonFile = File(
      '${proof.path}${Platform.pathSeparator}evidence.json',
    );
    final File markdownFile = File(
      '${proof.path}${Platform.pathSeparator}evidence.md',
    );
    await _runRealAsync(tester, () async {
      await jsonFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(evidence),
      );
      await markdownFile.writeAsString(
        <String>[
          '# ak-cet4 verification proof',
          '',
          '- Result: **passed**',
          '- Feature: `library-resume-real-assets-drift-sqlite`',
          '- Real paper: `$_paperId` — $_paperTitle',
          '- Asset source: `assets/papers/papers_index.json` and `assets/papers/${summary.path}`',
          '- Actions: ${actions.join(' → ')}',
          '- Visible states: ${visibleStates.join(' → ')}',
          '- SQLite row: `${jsonEncode(databaseRow)}`',
          '- SQLite snapshot: `${snapshot.path}` (${dbBytes.length} bytes, SHA-256 `${sha256.convert(dbBytes)}`)',
          '- External network/audio/export calls: 0',
          '',
          'The snapshot is copied after closing the temp database. Cleanup removes only the scratch directory; this proof directory is independent.',
          '',
        ].join('\n'),
      );
    });
    stdout.writeln(
      'DRIVE PROOF OK: paper=$_paperId; indexed=$indexedPaperCount; '
      'active_sessions row persisted and draft restored; sqlite_snapshot_bytes=${dbBytes.length}; '
      'sha256=${sha256.convert(dbBytes)}; proof=${proof.path}',
    );
  }, timeout: const Timeout(Duration(seconds: 45)));
}
