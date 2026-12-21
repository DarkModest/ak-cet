import 'dart:async';
import 'dart:convert';

import 'package:ak_cet/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet/app/ak_cet_app.dart';
import 'package:ak_cet/app/ak_cet_controller.dart';
import 'package:ak_cet/l10n/app_strings.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _legacyPaperText = '''
=== META ===
id: legacy_2014_06_1
title: 2014 Legacy No Listening Paper
session: 2014.06
set: 1
format: legacy
source_mode: synthetic
listening_mode: none
answer_source: synthetic fixture

=== WRITING ===
Write about a healthy campus routine.

=== READING:Cloze ===
Legacy students [36] the plan and [37] the result.

=== READING:ClozeBank ===
A) absorb
B) balance
C) collect

=== READING:Match:Passages ===
A) Legacy paragraph one explains planning.

=== READING:Match:Statements ===
46. The legacy paragraph mentions planning.

=== READING:Careful:Passage 1 ===
Legacy careful passage about planning a healthy week.

56. What is the legacy passage about?
A) Planning a healthy week
B) Buying a new phone
C) Watching a film
D) Cooking dinner

=== TRANSLATION ===
传统的校园生活需要计划。

=== KEYS:Reading ===
36: A
46: B
56: A
''';

const String _modernPaperText = '''
=== META ===
id: modern_2024_06_1
title: 2024 Modern Flow Paper
session: 2024.06
set: 1
format: modern
source_mode: synthetic
listening_mode: standard
bili_page: 12
answer_source: synthetic fixture
warnings: []

=== WRITING ===
Write a short essay about keeping a balanced campus life. Mention study, exercise and rest.

=== LISTENING:Section A ===
1. What does the speaker suggest for a balanced week?
A) Alpha plan
B) Beta plan
C) Gamma plan
D) Delta plan
2. Why is the reading room quiet?
A) It is closed today.
B) It has quiet rules.
C) It is newly built.
D) It is very small.

=== READING:Cloze ===
Students should [26] the weekly plan and [27] the final result carefully.

=== READING:ClozeBank ===
A) absorb
B) balance
C) collect
D) deliver

=== READING:Match:Passages ===
A) The first paragraph explains how balance supports steady progress.
B) The second paragraph explains why rest protects concentration.

=== READING:Match:Statements ===
36. The first paragraph connects balance with steady progress.

=== READING:Careful:Passage 1 ===
A balanced campus life combines regular study, exercise and rest. Students who plan their week can protect both energy and focus.

46. What does the passage focus on?
A) A balanced routine
B) A faster routine
C) A costly routine
D) A lonely routine

=== TRANSLATION ===
平衡的校园生活需要合理的计划。

=== KEYS:Listening ===
1: A
2: B

=== KEYS:Reading ===
26: A
36: B
46: A

=== REFERENCE:Writing ===
A balanced campus life combines study, exercise and rest. Students should plan the week carefully and keep enough time for sleep.
''';

const String _noListeningPaperText = '''
=== META ===
id: no_listen_2022_12_1
title: 2022 No Listening Paper
session: 2022.12
set: 1
format: modern
source_mode: synthetic
listening_mode: none
answer_source: synthetic fixture

=== WRITING ===
Write about planning quiet study time.

=== READING:Cloze ===
Students [26] a quiet hour and [27] the result.

=== READING:ClozeBank ===
A) reserve
B) collect
C) deliver
D) ignore

=== READING:Match:Passages ===
A) Quiet study supports focus.

=== READING:Match:Statements ===
36. Quiet study supports focus.

=== READING:Careful:Passage 1 ===
Quiet study time helps students focus and rest.

46. What helps students focus?
A) Quiet study time
B) Loud music
C) Late nights
D) Fast food

=== TRANSLATION ===
安静的学习时间有助于集中注意力。

=== KEYS:Reading ===
26: A
27: B
36: A
46: A
''';

const String _cet6PaperText = '''
=== META ===
id: cet6_2025_06_1
title: 2025 CET-6 Synthetic Paper
session: 2025.06
level: cet6
set: 1
format: modern
source_mode: synthetic
listening_mode: none
answer_source: synthetic fixture

=== WRITING ===
Write a short essay about balancing a demanding campus week.

=== READING:Cloze ===
Students should [26] the weekly plan and [27] the final result carefully.

=== READING:ClozeBank ===
A) absorb
B) balance
C) collect
D) deliver

=== READING:Match:Passages ===
A) The first paragraph explains how planning protects focus.

=== READING:Match:Statements ===
36. The first paragraph connects planning with focus.

=== READING:Careful:Passage 1 ===
A demanding campus week needs a plan that protects study, rest and focus.

46. What does the passage focus on?
A) A careful plan
B) A faster routine
C) A costly routine
D) A lonely routine

=== TRANSLATION ===
繁忙的校园生活需要合理的计划。

=== KEYS:Reading ===
26: A
36: B
46: A
''';

final class _TestAssetBundle extends CachingAssetBundle {
  _TestAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final String? content = _files[key];
    if (content == null) {
      throw StateError('Missing test asset: $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

final class _RecordingBiliAudioFetcher implements BiliAudioFetcherPort {
  final InMemoryBiliAudioFetcherPort _delegate = InMemoryBiliAudioFetcherPort();
  final List<(String bvid, int page)> cachedLookups = <(String, int)>[];
  final List<(String bvid, int page)> fetchedTracks = <(String, int)>[];

  @override
  Future<String?> cachedAudioPath(String bvid, int page) {
    cachedLookups.add((bvid, page));
    return _delegate.cachedAudioPath(bvid, page);
  }

  @override
  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  }) {
    fetchedTracks.add((bvid, page));
    return _delegate.fetchAudio(bvid, page, sessData: sessData);
  }
}

final class _ControlledBiliAudioFetcher implements BiliAudioFetcherPort {
  // ignore: close_sinks
  final StreamController<AudioFetchEvent> controller =
      StreamController<AudioFetchEvent>.broadcast();

  @override
  Future<String?> cachedAudioPath(String bvid, int page) async => null;

  @override
  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  }) => controller.stream;
}

final class _FailingCommitStorage extends InMemoryAppStoragePort {
  @override
  Future<void> saveAttemptAndClearActiveSession(
    AttemptRecord attempt,
    PaperId paperId,
  ) async {
    throw StateError('simulated commit failure');
  }
}

final class _DelayedPauseAudioEngine implements AudioEnginePort {
  final InMemoryAudioEnginePort _delegate = InMemoryAudioEnginePort();
  Completer<void>? _pauseGate;
  Completer<void>? _pauseStarted;

  @override
  Stream<AudioPlaybackState> get stateStream => _delegate.stateStream;

  @override
  AudioPlaybackState get currentState => _delegate.currentState;

  @override
  Future<void> loadFile(String filePath) => _delegate.loadFile(filePath);

  @override
  Future<void> play() => _delegate.play();

  @override
  Future<void> pause() async {
    final Completer<void>? started = _pauseStarted;
    if (started != null && !started.isCompleted) {
      started.complete();
    }
    final Completer<void>? gate = _pauseGate;
    if (gate != null) {
      await gate.future;
    }
    await _delegate.pause();
  }

  @override
  Future<void> seek(Millis position) => _delegate.seek(position);

  @override
  Future<void> setSpeed(double speed) => _delegate.setSpeed(speed);

  @override
  Future<void> dispose() => _delegate.dispose();

  (Future<void>, Completer<void>) blockNextPause() {
    final Completer<void> started = Completer<void>();
    final Completer<void> gate = Completer<void>();
    _pauseStarted = started;
    _pauseGate = gate;
    return (started.future, gate);
  }

  void releasePause() {
    final Completer<void>? gate = _pauseGate;
    if (gate != null && !gate.isCompleted) {
      gate.complete();
    }
    _pauseGate = null;
    _pauseStarted = null;
  }
}

final class _FlowHarness {
  const _FlowHarness({
    required this.controller,
    required this.storage,
    required this.exporter,
    required this.audioEngine,
  });

  final AkCetController controller;
  final InMemoryAppStoragePort storage;
  final InMemoryExportPort exporter;
  final AudioEnginePort audioEngine;
}

String _buildIndexJson({bool includeCet6 = false}) {
  final List<Map<String, Object?>> entries = <Map<String, Object?>>[
    <String, Object?>{
      'id': 'legacy_2014_06_1',
      'title': '2014 Legacy No Listening Paper',
      'session': '2014.06',
      'set': 1,
      'format': 'legacy',
      'source_mode': 'synthetic',
      'listening_mode': 'none',
      'shared_reading_from': null,
      'bili_page': 'none',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': false,
      'has_reading_keys': true,
      'has_ref_writing': false,
      'has_ref_translation': false,
      'path': 'legacy_2014_06_1.txt',
      'warnings': <String>[],
    },
    <String, Object?>{
      'id': 'modern_2024_06_1',
      'title': '2024 Modern Flow Paper',
      'session': '2024.06',
      'set': 1,
      'format': 'modern',
      'source_mode': 'synthetic',
      'listening_mode': 'standard',
      'shared_reading_from': null,
      'bili_page': '12',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': true,
      'has_reading_keys': true,
      'has_ref_writing': true,
      'has_ref_translation': false,
      'path': 'modern_2024_06_1.txt',
      'warnings': <String>[],
    },
    <String, Object?>{
      'id': 'no_listen_2022_12_1',
      'title': '2022 No Listening Paper',
      'session': '2022.12',
      'set': 1,
      'format': 'modern',
      'source_mode': 'synthetic',
      'listening_mode': 'none',
      'shared_reading_from': null,
      'bili_page': 'none',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': false,
      'has_reading_keys': true,
      'has_ref_writing': false,
      'has_ref_translation': false,
      'path': 'no_listen_2022_12_1.txt',
      'warnings': <String>[],
    },
  ];
  if (includeCet6) {
    entries.add(<String, Object?>{
      'id': 'cet6_2025_06_1',
      'title': '2025 CET-6 Synthetic Paper',
      'session': '2025.06',
      'level': 'cet6',
      'set': 1,
      'format': 'modern',
      'source_mode': 'synthetic',
      'listening_mode': 'none',
      'shared_reading_from': null,
      'bili_page': 'none',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': false,
      'has_reading_keys': true,
      'has_ref_writing': false,
      'has_ref_translation': false,
      'path': 'cet6_2025_06_1.txt',
      'warnings': <String>[],
    });
  }
  return jsonEncode(entries);
}

_TestAssetBundle _buildAssetBundle({bool includeCet6 = false}) {
  return _TestAssetBundle(<String, String>{
    'assets/papers/papers_index.json': _buildIndexJson(
      includeCet6: includeCet6,
    ),
    'assets/papers/legacy_2014_06_1.txt': _legacyPaperText,
    'assets/papers/modern_2024_06_1.txt': _modernPaperText,
    'assets/papers/no_listen_2022_12_1.txt': _noListeningPaperText,
    if (includeCet6) 'assets/papers/cet6_2025_06_1.txt': _cet6PaperText,
  });
}

_FlowHarness _createHarness({
  bool includeCet6 = false,
  UserPreferences preferences = const UserPreferences(),
}) {
  final InMemoryAppStoragePort storage = InMemoryAppStoragePort(
    initialPreferences: preferences,
  );
  final InMemoryExportPort exporter = InMemoryExportPort();
  final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
  final FlutterPaperAssetSource source = FlutterPaperAssetSource(
    bundle: _buildAssetBundle(includeCet6: includeCet6),
  );
  final AkCetController controller = AkCetController(
    source,
    storage,
    InMemoryBiliAudioFetcherPort(),
    audioEngine,
    exporter,
    enableTicker: false,
  );
  return _FlowHarness(
    controller: controller,
    storage: storage,
    exporter: exporter,
    audioEngine: audioEngine,
  );
}

_FlowHarness _createHarnessWithAudio(AudioEnginePort audioEngine) {
  final InMemoryAppStoragePort storage = InMemoryAppStoragePort();
  final InMemoryExportPort exporter = InMemoryExportPort();
  final FlutterPaperAssetSource source = FlutterPaperAssetSource(
    bundle: _buildAssetBundle(),
  );
  final AkCetController controller = AkCetController(
    source,
    storage,
    InMemoryBiliAudioFetcherPort(),
    audioEngine,
    exporter,
    enableTicker: false,
  );
  return _FlowHarness(
    controller: controller,
    storage: storage,
    exporter: exporter,
    audioEngine: audioEngine,
  );
}

void _configureDesktopView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpApp(WidgetTester tester, AkCetController controller) async {
  await tester.pumpWidget(AkCetApp(controller: controller));
  await tester.pumpAndSettle();
}

Future<_FlowHarness> _initializeHarness(
  WidgetTester tester, {
  bool includeCet6 = false,
  UserPreferences preferences = const UserPreferences(),
}) async {
  _configureDesktopView(tester);
  final _FlowHarness harness = _createHarness(
    includeCet6: includeCet6,
    preferences: preferences,
  );
  addTearDown(harness.controller.dispose);
  addTearDown(harness.audioEngine.dispose);
  await harness.controller.initialize();
  await _pumpApp(tester, harness.controller);
  return harness;
}

PaperSummary _findSummary(AkCetController controller, String id) {
  return controller.papers.firstWhere(
    (PaperSummary summary) => summary.id.value == id,
  );
}

GradingResult _liveResult(AkCetController controller) =>
    controller.currentReport()!.result;

SectionScorecard _liveScorecard(AkCetController controller) =>
    controller.currentAttemptView()!.scorecard;

/// A reply that carries the grading contract, built with a real JSON encoder so
/// it is exactly what a well-behaved assistant would send.
String _aiReply({
  int? writing15,
  int? translation15,
  String writingFeedback = '结构完整，但第三段论据单薄。',
  String translationFeedback = '漏译了"无形的"，另有两处搭配不准。',
  String? confidence = 'medium',
}) {
  final Map<String, Object?> block = <String, Object?>{
    'schema': AiGradeContract.schema,
    'version': AiGradeContract.version,
    'notes': '按四级 15 分制整体评分。',
  };
  if (writing15 != null) {
    block[AiGradeContract.writingScoreField] = writing15;
    block[AiGradeContract.writingFeedbackField] = writingFeedback;
  }
  if (translation15 != null) {
    block[AiGradeContract.translationScoreField] = translation15;
    block[AiGradeContract.translationFeedbackField] = translationFeedback;
  }
  if (confidence != null) {
    block['confidence'] = confidence;
  }
  return '以上是本次成绩分析。\n\n'
      '```${AiGradeContract.schema}\n${jsonEncode(block)}\n```';
}

/// Scrolls the results list until [finder] is built and on screen.
///
/// The list builds only the children it shows, so an off-screen score tile or
/// section card cannot be found without scrolling to it first.
Future<void> _reveal(
  WidgetTester tester,
  Finder finder, {
  double delta = 300,
}) async {
  // `find.byType(Scrollable)` alone matches the TextFields' inner scrollables
  // too, and the results list is the first one in the tree.
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> _applyAiReply(WidgetTester tester, String reply) async {
  final Finder field = find.byKey(const Key('aiGradeReplyField'));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, reply);
  await tester.pump();
  final Finder apply = find.text('Apply AI Grade');
  await tester.ensureVisible(apply);
  await tester.pumpAndSettle();
  await tester.tap(apply);
  await tester.pumpAndSettle();
}

Future<void> _selectPaperFromDropdowns(
  WidgetTester tester, {
  required String year,
  required String monthLabel,
  required String setLabel,
}) async {
  await tester.tap(find.text('YEAR'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(year).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('MONTH'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(monthLabel).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('NO.'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(setLabel).last);
  await tester.pumpAndSettle();
}

const String _perfectWritingDraft =
    'Keeping a balanced campus life matters for every student. Write this '
    'short essay about keeping a balanced campus life with study, exercise and '
    'rest in the same week. Mention study first, because a balanced campus '
    'life starts with a clear plan for every class. Mention exercise as well, '
    'because keeping a strong body helps a student focus on study and rest. '
    'Mention rest at last, because keeping a calm mind about study and '
    'exercise needs enough sleep every night. A short essay about keeping a '
    'balanced campus life should mention study, exercise and rest three times. '
    'Keeping a balanced campus life is about keeping a healthy week for every '
    'student on campus, and about keeping a clear plan for study and exercise '
    'and rest every single day.';

const String _perfectTranslationDraft =
    'A balanced campus life needs a reasonable plan for every week. Students '
    'should keep study, exercise and rest balanced every day. A short plan '
    'helps a student protect both energy and focus.';

void main() {
  group('Library cascading dropdown selector', () {
    testWidgets(
      'default state hides papers, cascading selection reveals inline labels '
      'and options, and Clear resets',
      (WidgetTester tester) async {
        await _initializeHarness(tester);

        expect(find.text('YEAR'), findsOneWidget);
        expect(find.text('MONTH'), findsOneWidget);
        expect(find.text('NO.'), findsOneWidget);
        // The newest CET-4 paper is pre-selected, so the tab lands on a paper
        // instead of an empty cascade.
        expect(find.text('Select year'), findsNothing);
        expect(find.text('June 2024 · Paper 1'), findsOneWidget);
        expect(find.text('June 2014 · Paper 1'), findsNothing);
        expect(find.text('2022 No Listening Paper'), findsNothing);
        expect(find.text('Start Strict Mock'), findsOneWidget);
        expect(find.text('Practice Builder'), findsOneWidget);

        await tester.tap(find.text('MONTH'));
        await tester.pumpAndSettle();
        expect(find.text('06'), findsWidgets);

        await tester.tap(find.text('NO.'));
        await tester.pumpAndSettle();
        expect(find.text('Set 1'), findsWidgets);

        await _selectPaperFromDropdowns(
          tester,
          year: '2014',
          monthLabel: '06',
          setLabel: 'Set 1',
        );

        expect(find.text('June 2014 · Paper 1'), findsOneWidget);
        expect(find.text('2014.06  •  Set 1'), findsNothing);
        expect(find.text('Legacy'), findsOneWidget);
        expect(find.text('No Listening'), findsOneWidget);
        expect(find.text('Answer Keys'), findsOneWidget);
        expect(find.text('Start Strict Mock'), findsOneWidget);
        expect(find.text('Practice Builder'), findsOneWidget);
        expect(find.text('Start Practice'), findsOneWidget);
        expect(find.text('Pre-fetch Audio'), findsNothing);

        await tester.tap(find.text('YEAR'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2024').last);
        await tester.pumpAndSettle();

        expect(find.text('June 2014 · Paper 1'), findsNothing);
        expect(find.text('Start Strict Mock'), findsNothing);
        expect(find.text('Month'), findsOneWidget);
        expect(find.text('Set NO.'), findsOneWidget);

        await tester.tap(find.text('MONTH'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('06').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('NO.'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Set 1').last);
        await tester.pumpAndSettle();

        expect(find.text('June 2024 · Paper 1'), findsOneWidget);
        expect(find.text('2024.06  •  Set 1'), findsNothing);
        expect(find.text('Standard Audio'), findsOneWidget);
        expect(find.text('Answer Keys'), findsOneWidget);
        expect(find.text('Pre-fetch Audio'), findsOneWidget);
        expect(find.text('Start Strict Mock'), findsOneWidget);
        expect(find.text('Practice Builder'), findsOneWidget);

        await tester.tap(find.byTooltip('Clear selection'));
        await tester.pumpAndSettle();

        expect(find.text('June 2024 · Paper 1'), findsNothing);
        expect(find.text('Start Strict Mock'), findsNothing);
        expect(find.text('Practice Builder'), findsNothing);
        expect(find.text('Select year'), findsOneWidget);
        expect(find.text('Month'), findsOneWidget);
        expect(find.text('Set NO.'), findsOneWidget);
      },
    );

    testWidgets('a local audio choice wins over a late prefetch completion', (
      WidgetTester tester,
    ) async {
      final _ControlledBiliAudioFetcher fetcher = _ControlledBiliAudioFetcher();
      addTearDown(fetcher.controller.close);
      final InMemoryAppStoragePort storage = InMemoryAppStoragePort();
      final InMemoryAudioEnginePort audio = InMemoryAudioEnginePort();
      addTearDown(audio.dispose);
      final AkCetController controller = AkCetController(
        FlutterPaperAssetSource(bundle: _buildAssetBundle()),
        storage,
        fetcher,
        audio,
        InMemoryExportPort(),
        enableTicker: false,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      final Future<void> fetching = controller.fetchBiliAudioForPaper(summary);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.runAsync(
        () => controller.loadLocalAudioFile('/tmp/local-choice.mp3'),
      );
      fetcher.controller.add(
        const AudioFetchCompleted(localPath: '/tmp/remote-prefetch.mp3'),
      );
      await tester.pump();

      expect(audio.currentState.sourcePath, '/tmp/local-choice.mp3');
      unawaited(fetching);
    });

    testWidgets(
      'starting the next exam invalidates the previous audio prefetch',
      (WidgetTester tester) async {
        final _ControlledBiliAudioFetcher fetcher =
            _ControlledBiliAudioFetcher();
        addTearDown(fetcher.controller.close);
        final InMemoryAudioEnginePort audio = InMemoryAudioEnginePort();
        addTearDown(audio.dispose);
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          InMemoryAppStoragePort(),
          fetcher,
          audio,
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary first = _findSummary(controller, 'modern_2024_06_1');
        final PaperSummary second = _findSummary(
          controller,
          'no_listen_2022_12_1',
        );

        final Future<void> fetching = controller.fetchBiliAudioForPaper(first);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await controller.startExam(second, const StrictMockMode());
        fetcher.controller.add(
          const AudioFetchCompleted(localPath: '/tmp/stale-first.mp3'),
        );
        await tester.pump();

        expect(controller.audioFetchEvent, isNull);
        unawaited(fetching);
        expect(
          controller.examState!.paper!.summary.id.value,
          'no_listen_2022_12_1',
        );
      },
    );

    testWidgets('a graded exit keeps an earlier unfinished paper resumable', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary earlier = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );
      final PaperSummary later = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        earlier,
        const PracticeMode(sections: <SectionKind>{SectionKind.writing}),
      );
      await controller.exitToLibrary();
      expect(controller.pendingResume?.paperId, earlier.id);

      await controller.startExam(later, const StrictMockMode());
      for (int i = 0; i < 4; i++) {
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await controller.exitToLibrary();

      expect(controller.pendingResume?.paperId, earlier.id);
    });

    testWidgets(
      'a failed attempt commit leaves no half-written attempt and snapshot',
      (WidgetTester tester) async {
        final _FailingCommitStorage storage = _FailingCommitStorage();
        final InMemoryAudioEnginePort audio = InMemoryAudioEnginePort();
        addTearDown(audio.dispose);
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          storage,
          InMemoryBiliAudioFetcherPort(),
          audio,
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary summary = _findSummary(
          controller,
          'no_listen_2022_12_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        for (int i = 0; i < 3; i++) {
          controller.dispatch(const SubmitAttempt());
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(await storage.listAttempts(), isEmpty);
        expect(
          await storage.loadActiveSession(summary.id),
          isNotNull,
          reason: 'the live snapshot must survive a failed commit',
        );
      },
    );

    testWidgets(
      'exitToLibrary does not tear down a new exam started during pause',
      (WidgetTester tester) async {
        final _DelayedPauseAudioEngine audio = _DelayedPauseAudioEngine();
        final _FlowHarness harness = _createHarnessWithAudio(audio);
        addTearDown(harness.controller.dispose);
        await harness.controller.initialize();
        final PaperSummary first = _findSummary(
          harness.controller,
          'modern_2024_06_1',
        );
        final PaperSummary second = _findSummary(
          harness.controller,
          'no_listen_2022_12_1',
        );

        await harness.controller.startExam(first, const StrictMockMode());
        final (Future<void> pauseStarted, Completer<void> pauseGate) = audio
            .blockNextPause();
        final Future<void> exiting = harness.controller.exitToLibrary();
        await pauseStarted;

        await harness.controller.startExam(second, const StrictMockMode());
        pauseGate.complete();
        await exiting;

        expect(harness.controller.examState, isNotNull);
        expect(
          harness.controller.examState!.paper!.summary.id.value,
          'no_listen_2022_12_1',
        );
        expect(harness.controller.pendingResume, isNull);

        harness.controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'B'),
        );
        for (int i = 0; i < 3; i++) {
          harness.controller.dispatch(const SubmitAttempt());
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(harness.controller.attempts, hasLength(1));
        expect(harness.controller.mistakes, isNotEmpty);
      },
    );

    testWidgets(
      'Start Strict Mock and Start Practice launch directly from the inline '
      'panel',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;

        await _selectPaperFromDropdowns(
          tester,
          year: '2024',
          monthLabel: '06',
          setLabel: 'Set 1',
        );

        await tester.tap(find.text('Start Strict Mock'));
        await tester.pumpAndSettle();

        expect(controller.examState, isNotNull);
        expect(controller.examState!.mode, isA<StrictMockMode>());
        expect(
          controller.examState!.paper!.summary.id.value,
          'modern_2024_06_1',
        );
        expect(find.text('Part I · Writing'), findsOneWidget);

        await tester.tap(find.byTooltip('Back to Library'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
        expect(controller.examState, isNull);
        expect(controller.pendingResume, isNotNull);
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();

        await _selectPaperFromDropdowns(
          tester,
          year: '2022',
          monthLabel: '12',
          setLabel: 'Set 1',
        );
        expect(find.text('December 2022 · Paper 1'), findsOneWidget);

        await tester.ensureVisible(find.text('Instant Answer Reveal'));
        await tester.tap(find.text('Instant Answer Reveal'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Start Practice'));
        await tester.tap(find.text('Start Practice'));
        await tester.pumpAndSettle();

        expect(controller.examState, isNotNull);
        expect(controller.examState!.mode, isA<PracticeMode>());
        expect(
          (controller.examState!.mode as PracticeMode).instantReveal,
          isTrue,
        );
        expect(
          controller.examState!.paper!.summary.id.value,
          'no_listen_2022_12_1',
        );
        expect(find.text('Part I · Writing'), findsOneWidget);
      },
    );
  });

  group('Resume banner flow', () {
    testWidgets('Resume restores the active session cleanly', (
      WidgetTester tester,
    ) async {
      _configureDesktopView(tester);
      final _FlowHarness harness = _createHarness();
      addTearDown(harness.controller.dispose);
      addTearDown(harness.audioEngine.dispose);

      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('modern_2024_06_1'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.writing,
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.listening,
          SectionKind.reading,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(90000),
        },
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: 'Resumed draft text that should survive.',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        savedAt: DateTime(2024, 6, 1, 9, 30),
      );
      await harness.storage.saveActiveSession(snapshot);
      await harness.controller.initialize();
      await _pumpApp(tester, harness.controller);

      expect(
        find.textContaining('In-progress session: June 2024 · Paper 1'),
        findsOneWidget,
      );
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();

      final ExamState? state = harness.controller.examState;
      expect(state, isNotNull);
      expect(state!.phase, isA<RunningPhase>());
      expect((state.phase as RunningPhase).section, SectionKind.writing);
      expect(state.writingDraft, 'Resumed draft text that should survive.');
      expect(harness.controller.pendingResume, isNull);
      expect(find.text('Part I · Writing'), findsOneWidget);
    });

    testWidgets('Discard clears the pending session from storage', (
      WidgetTester tester,
    ) async {
      _configureDesktopView(tester);
      final _FlowHarness harness = _createHarness();
      addTearDown(harness.controller.dispose);
      addTearDown(harness.audioEngine.dispose);

      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('no_listen_2022_12_1'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.reading,
        activeQuestion: const QuestionNum(26),
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.reading,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.reading: Millis(60000),
        },
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'A'},
        savedAt: DateTime(2022, 12, 1, 10, 15),
      );
      await harness.storage.saveActiveSession(snapshot);
      await harness.controller.initialize();
      await _pumpApp(tester, harness.controller);

      expect(
        find.textContaining('In-progress session: December 2022 · Paper 1'),
        findsOneWidget,
      );

      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(harness.controller.pendingResume, isNull);
      expect(
        find.textContaining('In-progress session: December 2022 · Paper 1'),
        findsNothing,
      );
      expect(
        await harness.storage.loadActiveSession(
          const PaperId('no_listen_2022_12_1'),
        ),
        isNull,
      );
    });
  });

  group('Practice results flow', () {
    testWidgets('instant reveal, grammar errors, key editing, export and tabs', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.writing,
            SectionKind.listening,
            SectionKind.reading,
          },
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
          instantReveal: true,
        ),
      );
      await tester.pumpAndSettle();

      const String essay =
          'Yesterday i go to university and teh pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern '
          'society. i i forget to write the final sentence without a period';
      await tester.enterText(find.byType(TextField).first, essay);
      await tester.pump();
      expect(controller.examState!.writingDraft, essay);

      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Beta plan'));
      await tester.pump();
      expect(controller.examState!.listeningAnswers[const QuestionNum(1)], 'B');
      expect(find.textContaining('Answer Key: A'), findsOneWidget);

      controller.dispatch(const PickOption(num: QuestionNum(2), option: 'B'));
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('balance'));
      await tester.pump();
      expect(controller.examState!.readingAnswers[const QuestionNum(26)], 'B');
      expect(find.textContaining('Answer Key: A'), findsOneWidget);

      await tester.tap(find.text('[27]'));
      await tester.pump();
      await tester.tap(find.text('collect'));
      await tester.pump();
      expect(controller.examState!.readingAnswers[const QuestionNum(27)], 'C');
      expect(
        find.textContaining('No answer key available for Q27'),
        findsOneWidget,
      );

      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      expect(_liveResult(controller).hasAudio, isTrue);
      final int readingPointsBefore = _liveScorecard(controller)
          .forSection(SectionKind.reading)!
          .points710!;
      // A practice run shows its own sections and never a 710 total, a tier,
      // or a pass/fail verdict.
      expect(find.text('Section Results'), findsOneWidget);
      expect(find.text('Score Breakdown'), findsNothing);
      expect(find.text('/ 710'), findsNothing);
      expect(find.textContaining('Below 425'), findsNothing);
      expect(find.textContaining('Passing (425+)'), findsNothing);
      expect(find.textContaining('Strong (500+)'), findsNothing);
      expect(
        find.textContaining('no 710 total and no pass/fail verdict'),
        findsOneWidget,
      );
      // Only the practised sections get a tile: writing, listening, reading.
      await _reveal(tester, find.text('Section Results'), delta: -300);
      for (final SectionKind section in <SectionKind>[
        SectionKind.writing,
        SectionKind.listening,
        SectionKind.reading,
      ]) {
        expect(
          find.byKey(Key('sectionTile-${section.name}')),
          findsOneWidget,
          reason: section.name,
        );
      }
      expect(
        find.byKey(Key('sectionTile-${SectionKind.translation.name}')),
        findsNothing,
      );
      // Writing is practised but not scored: the AI card is where its score
      // comes from, and nothing invents one before that.
      expect(find.text('AI Grading'), findsOneWidget);
      expect(find.text('Awaiting AI grading'), findsWidgets);
      expect(find.textContaining('enviroment'), findsNothing);
      expect(find.textContaining('spelling'), findsNothing);

      expect(
        find.text('Missing Answer Keys (1) — User Key Editor'),
        findsOneWidget,
      );
      final Finder keyField = find.byKey(const Key('userKeyField-27'));
      await tester.ensureVisible(keyField);
      await tester.pumpAndSettle();
      await tester.enterText(keyField, 'C');
      await tester.pumpAndSettle();

      final int readingPointsAfter = _liveScorecard(controller)
          .forSection(SectionKind.reading)!
          .points710!;
      expect(readingPointsAfter, isNot(readingPointsBefore));
      expect(
        find.text('Missing Answer Keys (1) — User Key Editor'),
        findsNothing,
      );
      expect(find.textContaining('User Answer Key Overrides'), findsOneWidget);
      expect(find.byKey(const Key('userKeyField-26')), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      // The edited key moves the reading tile, and still no 710 appears.
      expect(find.text('/ 710'), findsNothing);
      // The reading tile carries the scoped cloze score, not the full paper's.
      expect(
        find.textContaining('/ 248.5'),
        findsNWidgets(2),
        reason: 'listening and reading each carry their own 248.5 tile',
      );

      final Finder referenceButton = find.text('Show [REFERENCE]');
      await tester.ensureVisible(referenceButton);
      await tester.pumpAndSettle();
      await tester.tap(referenceButton);
      await tester.pumpAndSettle();
      expect(find.text('[REFERENCE]'), findsOneWidget);
      expect(find.text('Hide [REFERENCE]'), findsOneWidget);

      await tester.tap(find.text('Export .md'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastMarkdownFileName,
        'modern_2024_06_1_report.md',
      );
      expect(harness.exporter.lastMarkdownContent, isNotNull);
      expect(
        harness.exporter.lastMarkdownContent,
        contains('2024 Modern Flow Paper'),
      );

      await tester.tap(find.text('Back to Library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(controller.examState, isNull);
      expect(find.text('AK CET'), findsOneWidget);

      await tester.tap(find.text('History (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Attempt History'), findsOneWidget);
      expect(find.text('June 2024 · Paper 1'), findsOneWidget);

      await tester.tap(find.text('Mistakes (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Mistake Notebook'), findsOneWidget);
      expect(find.text('Q1'), findsOneWidget);
      expect(find.text('Q26'), findsOneWidget);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(
        controller.mistakes.where((MistakeEntry m) => m.mastered).length,
        1,
      );
      final List<MistakeEntry> storedMistakes = await harness.storage
          .listMistakes();
      expect(storedMistakes, hasLength(2));

      await tester.tap(find.widgetWithText(FilterChip, 'Unmastered only'));
      await tester.pumpAndSettle();
      expect(find.text('Mastered'), findsOneWidget);
    });

    testWidgets(
      'a no-listening practice run drops the 461.5 to 710 scale note',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'no_listen_2022_12_1',
        );

        await controller.startExam(
          summary,
          const PracticeMode(
            sections: <SectionKind>{SectionKind.reading},
            readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
            instantReveal: true,
          ),
        );
        await tester.pumpAndSettle();

        controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'A'),
        );
        controller.dispatch(const SelectClozeBlank(QuestionNum(27)));
        controller.dispatch(
          const PickOption(num: QuestionNum(27), option: 'B'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        expect(_liveResult(controller).hasAudio, isFalse);
        // The composition still knows a subtotal, but a practice run shows no
        // 710 total, so the pro-rating note would explain a number it omits.
        expect(_liveScorecard(controller).total710, isNotNull);
        expect(_liveScorecard(controller).total710, lessThan(710));
        expect(
          find.textContaining('Listening was skipped/inactive'),
          findsNothing,
        );
        expect(find.textContaining('/ 461.5'), findsNothing);
        expect(find.textContaining('pro-rated to'), findsNothing);
        expect(find.textContaining('/ 710'), findsNothing);
        expect(find.text('Skipped (461.5 base)'), findsNothing);
        // Reading was the practised section, so it is the only tile.
        expect(find.textContaining('/ 248.5'), findsOneWidget);
        expect(find.text('Listening'), findsNothing);
        expect(find.text('Writing'), findsNothing);
        expect(find.text('Translation'), findsNothing);
      },
    );

    testWidgets(
      'a no-listening strict mock waits for AI, then shows the 461.5 note',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'no_listen_2022_12_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(
          const PickOption(num: QuestionNum(36), option: 'A'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(46), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        // Before the AI grade there is no total to explain, so neither the total
        // nor the pro-rating note appears.
        expect(_liveResult(controller).hasAudio, isFalse);
        expect(find.text('Score Breakdown'), findsOneWidget);
        expect(find.text('Awaiting AI grading'), findsWidgets);
        expect(find.text('/ 710'), findsNothing);
        expect(
          find.textContaining('Listening was skipped/inactive'),
          findsNothing,
        );
        expect(find.text('Skipped (461.5 base)'), findsOneWidget);

        await _applyAiReply(tester, _aiReply(writing15: 11, translation15: 9));

        final SectionScorecard scorecard = _liveScorecard(controller);
        expect(scorecard.total710, isNotNull);
        await _reveal(tester, find.text('Score Breakdown'), delta: -300);
        expect(find.text('${scorecard.total710Text}'), findsOneWidget);
        expect(find.text('/ 710'), findsOneWidget);
        expect(
          find.textContaining('Listening was skipped/inactive'),
          findsOneWidget,
        );
        expect(
          find.textContaining('pro-rated to ${scorecard.total710Text} / 710'),
          findsOneWidget,
        );
        expect(find.text('Skipped (461.5 base)'), findsOneWidget);
      },
    );

    testWidgets(
      'library hides Shared Audio badge and shows Pre-fetch Audio for 2020_07_1',
      (WidgetTester tester) async {
        _configureDesktopView(tester);
        final String customIndex = jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'id': '2020_07_1',
            'title': '2020年7月大学英语四级真题（第1套）',
            'session': '2020.07',
            'set': 1,
            'format': 'modern',
            'source_mode': 'pdf',
            'listening_mode': 'standard',
            'shared_reading_from': null,
            'bili_page': '27',
            'bili_bvid': 'BV1kdz3YkEET',
            'answer_source': 'synthetic fixture',
            'has_listening_keys': true,
            'has_reading_keys': true,
            'has_ref_writing': false,
            'has_ref_translation': false,
            'path': 'modern_2024_06_1.txt',
            'warnings': <String>[],
          },
          <String, Object?>{
            'id': 'modern_2024_06_1',
            'title': '2024 Modern Flow Paper',
            'session': '2024.06',
            'set': 1,
            'format': 'modern',
            'source_mode': 'synthetic',
            'listening_mode': 'standard',
            'shared_reading_from': null,
            'bili_page': '12',
            'answer_source': 'synthetic fixture',
            'has_listening_keys': true,
            'has_reading_keys': true,
            'has_ref_writing': true,
            'has_ref_translation': false,
            'path': 'modern_2024_06_1.txt',
            'warnings': <String>[],
          },
          <String, Object?>{
            'id': 'no_listen_2022_12_1',
            'title': '2022 No Listening Paper',
            'session': '2022.12',
            'set': 1,
            'format': 'modern',
            'source_mode': 'synthetic',
            'listening_mode': 'none',
            'shared_reading_from': null,
            'bili_page': 'none',
            'answer_source': 'synthetic fixture',
            'has_listening_keys': false,
            'has_reading_keys': true,
            'has_ref_writing': false,
            'has_ref_translation': false,
            'path': 'no_listen_2022_12_1.txt',
            'warnings': <String>[],
          },
        ]);
        final _RecordingBiliAudioFetcher fetcher = _RecordingBiliAudioFetcher();
        final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(
            bundle: _TestAssetBundle(<String, String>{
              'assets/papers/papers_index.json': customIndex,
              'assets/papers/modern_2024_06_1.txt': _modernPaperText,
              'assets/papers/no_listen_2022_12_1.txt': _noListeningPaperText,
            }),
          ),
          InMemoryAppStoragePort(),
          fetcher,
          audioEngine,
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        addTearDown(audioEngine.dispose);

        await controller.initialize();
        await _pumpApp(tester, controller);

        await _selectPaperFromDropdowns(
          tester,
          year: '2022',
          monthLabel: '12',
          setLabel: 'Set 1',
        );
        expect(find.text('Shared Audio'), findsNothing);
        expect(find.text('No Listening'), findsOneWidget);

        await tester.tap(find.byTooltip('Clear selection'));
        await tester.pumpAndSettle();
        await _selectPaperFromDropdowns(
          tester,
          year: '2020',
          monthLabel: '07',
          setLabel: 'Set 1',
        );
        expect(find.text('Standard Audio'), findsOneWidget);
        expect(find.text('Shared Audio'), findsNothing);
        expect(find.text('Pre-fetch Audio'), findsOneWidget);
        await tester.tap(find.text('Pre-fetch Audio'));
        await tester.pump();
      },
    );

    test(
      'fetchBiliAudioForPaper passes custom and default biliBvid to fetcher',
      () async {
        final String customIndex = jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'id': '2020_07_1',
            'title': '2020年7月大学英语四级真题（第1套）',
            'session': '2020.07',
            'set': 1,
            'format': 'modern',
            'source_mode': 'pdf',
            'listening_mode': 'standard',
            'shared_reading_from': null,
            'bili_page': '27',
            'bili_bvid': 'BV1kdz3YkEET',
            'answer_source': 'synthetic fixture',
            'has_listening_keys': true,
            'has_reading_keys': true,
            'has_ref_writing': false,
            'has_ref_translation': false,
            'path': 'modern_2024_06_1.txt',
            'warnings': <String>[],
          },
          <String, Object?>{
            'id': 'modern_2024_06_1',
            'title': '2024 Modern Flow Paper',
            'session': '2024.06',
            'set': 1,
            'format': 'modern',
            'source_mode': 'synthetic',
            'listening_mode': 'standard',
            'shared_reading_from': null,
            'bili_page': '12',
            'answer_source': 'synthetic fixture',
            'has_listening_keys': true,
            'has_reading_keys': true,
            'has_ref_writing': true,
            'has_ref_translation': false,
            'path': 'modern_2024_06_1.txt',
            'warnings': <String>[],
          },
        ]);
        final _RecordingBiliAudioFetcher fetcher = _RecordingBiliAudioFetcher();
        final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(
            bundle: _TestAssetBundle(<String, String>{
              'assets/papers/papers_index.json': customIndex,
              'assets/papers/modern_2024_06_1.txt': _modernPaperText,
            }),
          ),
          InMemoryAppStoragePort(),
          fetcher,
          audioEngine,
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        addTearDown(audioEngine.dispose);

        await controller.initialize();
        await controller.fetchBiliAudioForPaper(
          _findSummary(controller, '2020_07_1'),
        );
        await controller.fetchBiliAudioForPaper(
          _findSummary(controller, 'modern_2024_06_1'),
        );

        expect(fetcher.cachedLookups, <(String, int)>[
          ('BV1kdz3YkEET', 27),
          (StandardListening.defaultBiliBvid, 12),
        ]);
        expect(fetcher.fetchedTracks, <(String, int)>[
          ('BV1kdz3YkEET', 27),
          (StandardListening.defaultBiliBvid, 12),
        ]);
      },
    );
  });

  group('AI prompt copy flow', () {
    testWidgets('library history copy reports the attempt elapsed time', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.writing, SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(const TickElapsed(Millis(90000)));
      await tester.pump();
      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'A'));
      controller.dispatch(const SubmitAttempt());
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final AttemptRecord record = controller.attempts.single;
      expect(record.sectionElapsed[SectionKind.writing], const Millis(90000));

      await tester.tap(find.text('Back to Library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      await tester.tap(find.text('History (1)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();

      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, contains('- 各 Section 实际用时: 写作 1 分 30 秒'));
      expect(copied, isNot(contains('写作 0 分 0 秒')));
      expect(copied, contains('## 写作 (Writing)'));
    });

    testWidgets(
      'an answer key edited on the results screen reaches copy and export',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const PickOption(num: QuestionNum(1), option: 'A'));
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'B'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(27), option: 'C'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(36), option: 'B'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(46), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        /// The prompt's own reading line, built from the live scorecard so the
        /// expectation cannot drift from the number the screen shows.
        String readingLine() {
          final SectionScore reading = _liveScorecard(controller)
              .forSection(SectionKind.reading)!;
          return '- 阅读: ${reading.points710Ratio} '
              '(正确 ${reading.correct} / ${reading.graded})';
        }

        await tester.tap(find.text('Copy AI Prompt').first);
        await tester.pumpAndSettle();
        final String beforeLine = readingLine();
        expect(harness.exporter.lastCopiedText, contains(beforeLine));

        final Finder keyField = find.byKey(const Key('userKeyField-27'));
        await _reveal(tester, keyField);
        await tester.enterText(keyField, 'C');
        await tester.pumpAndSettle();

        expect(readingLine(), isNot(beforeLine));

        await tester.tap(find.text('Copy AI Prompt').first);
        await tester.pumpAndSettle();
        expect(harness.exporter.lastCopiedText, contains(readingLine()));
        expect(harness.exporter.lastCopiedText, isNot(contains(beforeLine)));

        await tester.tap(find.text('Export .md'));
        await tester.pumpAndSettle();
        expect(harness.exporter.lastMarkdownContent, contains(readingLine()));
      },
    );

    testWidgets('strict mock copy and export carry the same full prompt', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'A'));
      controller.dispatch(const PickOption(num: QuestionNum(27), option: 'B'));
      controller.dispatch(const PickOption(num: QuestionNum(36), option: 'A'));
      controller.dispatch(const PickOption(num: QuestionNum(46), option: 'A'));
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy AI Prompt').first);
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, startsWith('# SYSTEM INSTRUCTION'));
      // The prompt is what the AI grades from, so it can never carry the total
      // it has not produced yet. It carries the contract instead.
      expect(copied, contains('- 总分: 待 AI 评分后由 App 计算'));
      expect(copied, contains('- 写作: 等待 AI 评分'));
      expect(copied, contains('- 翻译: 等待 AI 评分'));
      expect(copied, contains('```${AiGradeContract.schema}'));
      expect(copied, contains('"${AiGradeContract.writingScoreField}"'));
      expect(copied, contains('## 写作 (Writing)'));
      expect(copied, contains('## 翻译 (Translation)'));
      expect(copied, contains('- 各 Section 实际用时: '));
      expect(copied, contains('- 选词填空: '));
      expect(copied, contains('- 段落匹配: '));
      expect(
        copied,
        contains('prompt v${MarkdownReportBuilder.promptVersion}'),
      );

      await tester.tap(find.text('Export .md'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastMarkdownFileName,
        'no_listen_2022_12_1_report.md',
      );
      expect(harness.exporter.lastMarkdownContent, copied);
    });

    testWidgets('practice copy scopes the prompt to the practiced subtype', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'B'));
      controller.dispatch(const PickOption(num: QuestionNum(27), option: 'C'));
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, contains('- 练习范围: 阅读（选词填空）'));
      expect(copied, contains('**选词填空答题卡:**'));
      expect(copied, contains('- 选词填空: '));
      expect(copied, isNot(contains('- 总分:')));
      expect(copied, isNot(contains('## 写作 (Writing)')));
      expect(copied, isNot(contains('### 段落匹配')));
      expect(copied, isNot(contains('### 仔细阅读')));
    });
  });

  group('Strict mock results screen', () {
    testWidgets(
      'an untouched strict mock waits for the AI grade, then totals',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'no_listen_2022_12_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        // Submit every section without answering anything.
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        expect(controller.examState!.phase, isA<GradedPhase>());
        expect(find.text('Score Breakdown'), findsOneWidget);
        expect(find.text('Section Results'), findsNothing);
        // Every section gets a tile, including the untouched ones.
        await _reveal(tester, find.text('Score Breakdown'), delta: -300);
        for (final SectionKind section in SectionKind.values) {
          expect(
            find.byKey(Key('sectionTile-${section.name}')),
            findsOneWidget,
            reason: section.name,
          );
        }
        // Without the AI grade there is no total and no tier to show.
        expect(find.text('Awaiting AI grading'), findsWidgets);
        expect(find.text('/ 710'), findsNothing);
        expect(find.textContaining('425'), findsNothing);
        expect(
          find.text(
            'The 710 total is calculated once the AI scores are applied.',
          ),
          findsOneWidget,
        );

        await _applyAiReply(tester, _aiReply(writing15: 12, translation15: 8));

        final SectionScorecard scorecard = _liveScorecard(controller);
        expect(scorecard.total710Text, isNotNull);
        await _reveal(tester, find.text('Score Breakdown'), delta: -300);
        expect(find.text('${scorecard.total710Text}'), findsOneWidget);
        expect(find.text('/ 710'), findsOneWidget);
        // The tier badge and its pass/fail wording come back with the total.
        expect(find.textContaining('425'), findsWidgets);
        expect(find.text('Awaiting AI grading'), findsNothing);
        expect(
          find.text(
            'The 710 total is calculated once the AI scores are applied.',
          ),
          findsNothing,
        );
      },
    );
  });

  group('History list and live score agreement', () {
    testWidgets('a history row shows the same regraded score as its prompt', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      // Answer the whole reading section before submitting it.
      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'A'));
      controller.dispatch(const PickOption(num: QuestionNum(36), option: 'A'));
      // The paper's own key for Q46 is A, so answering B grades as wrong.
      controller.dispatch(const PickOption(num: QuestionNum(46), option: 'B'));
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      // The AI grade is the only source of the subjective points, and it was
      // pasted before any answer key changed.
      await _applyAiReply(tester, _aiReply(writing15: 11, translation15: 9));
      final int beforeEditTotal = _liveScorecard(controller).total710!;
      final int frozenReadingCorrect =
          controller.attempts.single.result.rCorrect;

      // Correct a key the paper got wrong, so a regrade moves the score.
      await controller.saveUserKey(const QuestionNum(46), 'B');
      final int regradedTotal = _liveScorecard(controller).total710!;
      expect(regradedTotal, isNot(beforeEditTotal));

      // The stored objective grade stays frozen at submit; only a regrade knows
      // about the edited key, and the AI grade is stored beside it.
      expect(controller.attempts.single.result.rCorrect, frozenReadingCorrect);
      expect(controller.attempts.single.aiGrade?.writing15, 11);
      expect(controller.attempts.single.aiGrade?.translation15, 9);

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      // The row must show the regraded total, not the pre-edit one.
      expect(find.text('$regradedTotal / 710'), findsOneWidget);
      expect(find.text('$beforeEditTotal / 710'), findsNothing);

      // And the prompt the same row copies must carry the same objective line
      // the row's total was composed from.
      final AttemptView stored = await controller.attemptView(
        controller.attempts.single,
      );
      final SectionScore reading = stored.scorecard.forSection(
        SectionKind.reading,
      )!;
      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastCopiedText,
        contains('- 阅读: ${reading.points710Ratio}'),
      );
      expect(
        harness.exporter.lastCopiedText,
        contains('(正确 ${reading.correct} / ${reading.graded})'),
      );
    });

    testWidgets('a practice history row shows its sections and no 710', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'B'));
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      expect(find.textContaining('/ 710'), findsNothing);
      expect(find.textContaining('Reading '), findsOneWidget);

      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, contains('## 分项得分'));
      expect(copied, isNot(contains('- 总分:')));
      expect(copied, isNot(contains('## 得分总览')));
    });
  });

  group('Score display', () {
    testWidgets(
      'a perfect AI grade lands each subjective section on its maximum',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField).first,
          _perfectWritingDraft,
        );
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pump();

        controller.dispatch(const PickOption(num: QuestionNum(1), option: 'A'));
        controller.dispatch(const PickOption(num: QuestionNum(2), option: 'B'));
        controller.dispatch(const SubmitAttempt());
        await tester.pump();

        controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'A'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(36), option: 'B'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(46), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();

        await tester.enterText(
          find.byType(TextField).first,
          _perfectTranslationDraft,
        );
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        // Until the AI reply arrives, the subjective sections have no score and
        // no total is shown.
        expect(find.text('Awaiting AI grading'), findsWidgets);
        expect(find.text('/ 710'), findsNothing);
        expect(find.text('106.5 / 106.5'), findsNothing);

        await _applyAiReply(tester, _aiReply(writing15: 15, translation15: 15));

        // The composed points round each fractional maximum up; the display
        // keeps every section, and the total, inside its own maximum.
        final SectionScorecard scorecard = _liveScorecard(controller);
        expect(scorecard.total710, greaterThan(710));
        await _reveal(tester, find.text('Score Breakdown'), delta: -300);
        expect(find.text('106.5 / 106.5'), findsNWidgets(2));
        expect(find.text('248.5 / 248.5'), findsNWidgets(2));
        expect(find.text('107 / 106.5'), findsNothing);
        expect(find.text('710'), findsOneWidget);
        expect(find.text('${scorecard.total710}'), findsNothing);
        // The AI's own 15-point scores show in the section cards.
        await _reveal(
          tester,
          find.byKey(Key('subjectiveCard-${SectionKind.writing.name}')),
        );
        expect(find.text('AI score 15 / 15'), findsWidgets);
        expect(find.text('结构完整，但第三段论据单薄。'), findsOneWidget);
        await _reveal(
          tester,
          find.byKey(Key('subjectiveCard-${SectionKind.translation.name}')),
        );
        expect(find.text('AI score 15 / 15'), findsNWidgets(2));
        expect(find.text('漏译了"无形的"，另有两处搭配不准。'), findsOneWidget);

        await tester.tap(find.text('Copy AI Prompt').first);
        await tester.pumpAndSettle();
        final String? copied = harness.exporter.lastCopiedText;
        // The prompt stays an input for the AI: it never echoes a score back.
        expect(copied, contains('- 写作: 等待 AI 评分'));
        expect(copied, contains('- 翻译: 等待 AI 评分'));
        expect(copied, isNot(contains('- 总分: 710 / 710')));

        await tester.tap(find.text('Back to Library'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('History'));
        await tester.pumpAndSettle();

        expect(find.text('710 / 710'), findsOneWidget);
        expect(find.text('${scorecard.total710} / 710'), findsNothing);
      },
    );

    testWidgets('a perfect practice row reads 106.5 / 106.5 around its slash', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.writing, SectionKind.translation},
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectWritingDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectTranslationDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await _applyAiReply(tester, _aiReply(writing15: 15, translation15: 15));

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      expect(find.textContaining('/ 710'), findsNothing);
      expect(
        find.text('Writing 106.5 / 106.5 · Translation 106.5 / 106.5'),
        findsOneWidget,
      );
    });
  });
  group('AI grading flow', () {
    testWidgets('copy, paste, and display the AI scores end to end', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(sections: <SectionKind>{SectionKind.writing}),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'A balanced campus routine keeps study, exercise and rest in one week.',
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      // Step 1: the prompt the student copies asks for the contract, and asks
      // only for the section it practised.
      expect(find.text('Awaiting AI grading'), findsWidgets);
      await tester.tap(find.text('Copy AI Prompt').first);
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, contains('```${AiGradeContract.schema}'));
      expect(copied, contains('"${AiGradeContract.writingScoreField}"'));
      expect(
        copied,
        isNot(contains('"${AiGradeContract.translationScoreField}"')),
      );

      // Step 2: paste a reply with prose on both sides of the block.
      const String feedback = '论点清楚，但第二段缺少具体例子。';
      await _applyAiReply(
        tester,
        '${_aiReply(writing15: 10, writingFeedback: feedback)}\n\n希望对你有帮助。',
      );

      // Step 3: the app reads the scores and the feedback from the reply.
      expect(controller.activeAiGrade?.writing15, 10);
      expect(find.text(feedback), findsOneWidget);
      expect(find.text('AI score 10 / 15'), findsOneWidget);
      final int writingPoints = AiGrade.points710(10);
      await _reveal(tester, find.text('Section Results'), delta: -300);
      expect(find.text('$writingPoints / 106.5'), findsOneWidget);
      expect(find.textContaining('outside 0-15'), findsNothing);
      expect(find.text('Awaiting AI grading'), findsNothing);

      // The grade and the raw reply are stored with the attempt.
      final List<AttemptRecord> stored = await harness.storage.listAttempts();
      expect(stored.single.aiGrade?.writing15, 10);
      expect(stored.single.aiReply, contains(AiGradeContract.schema));

      // Step 4: history shows the AI-derived score.
      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();
      expect(find.text('Writing $writingPoints / 106.5'), findsOneWidget);
      expect(find.textContaining('Awaiting AI grading'), findsNothing);
    });

    testWidgets('a malformed reply shows the error and keeps the paste UI', (
      WidgetTester tester,
    ) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCetController controller = harness.controller;
      final PaperSummary summary = _findSummary(controller, 'modern_2024_06_1');

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.writing, SectionKind.translation},
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'A balanced campus routine keeps study, exercise and rest in one week.',
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'A balanced campus life needs a sensible weekly plan.',
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      // No contract block at all.
      await _applyAiReply(tester, '只有文字分析，没有分数。');
      expect(controller.activeAiGrade, isNull);
      expect(
        find.textContaining('No grading-contract block was found'),
        findsOneWidget,
      );
      expect(find.text('Awaiting AI grading'), findsWidgets);

      // A score outside the 15-point scale names the offending field.
      await _applyAiReply(tester, _aiReply(writing15: 16, translation15: 9));
      expect(controller.activeAiGrade, isNull);
      expect(find.textContaining('outside 0-15'), findsOneWidget);
      expect(find.textContaining('(writing_15)'), findsOneWidget);

      // A missing score for a section in scope.
      await _applyAiReply(tester, _aiReply(writing15: 9));
      expect(controller.activeAiGrade, isNull);
      expect(find.textContaining('A score is missing'), findsOneWidget);
      expect(find.textContaining('(translation_15)'), findsOneWidget);

      // A usable reply clears the error and fills both sections.
      await _applyAiReply(tester, _aiReply(writing15: 9, translation15: 7));
      expect(controller.activeAiGrade?.writing15, 9);
      expect(controller.activeAiGrade?.translation15, 7);
      expect(find.textContaining('outside 0-15'), findsNothing);
      expect(find.textContaining('A score is missing'), findsNothing);
      await _reveal(
        tester,
        find.byKey(Key('subjectiveCard-${SectionKind.writing.name}')),
      );
      expect(find.text('AI score 9 / 15'), findsOneWidget);
      await _reveal(
        tester,
        find.byKey(Key('subjectiveCard-${SectionKind.translation.name}')),
      );
      expect(find.text('AI score 7 / 15'), findsOneWidget);
    });
  });

  group('Exam level selection', () {
    testWidgets(
      'the level switcher filters papers and explains missing CET-6 corpora',
      (WidgetTester tester) async {
        await _initializeHarness(tester);

        expect(find.text('CET-4'), findsOneWidget);
        expect(find.text('CET-6'), findsOneWidget);
        expect(find.text('June 2024 · Paper 1'), findsOneWidget);

        await tester.tap(find.text('CET-6'));
        await tester.pumpAndSettle();

        expect(
          find.text('No CET-6 papers yet — stay tuned.'),
          findsOneWidget,
        );
        expect(find.text('June 2024 · Paper 1'), findsNothing);
        // With no papers the cascade itself is gone, so no stale CET-4 year
        // can remain selected.
        expect(find.text('YEAR'), findsNothing);

        await tester.tap(find.text('CET-4'));
        await tester.pumpAndSettle();

        expect(find.text('June 2024 · Paper 1'), findsOneWidget);
        expect(find.text('No CET-6 papers yet — stay tuned.'), findsNothing);
      },
    );

    testWidgets('the stored default level picks the starting tab', (
      WidgetTester tester,
    ) async {
      await _initializeHarness(
        tester,
        includeCet6: true,
        preferences: const UserPreferences(defaultExamLevel: ExamLevel.cet6),
      );

      expect(find.text('June 2025 · Paper 1'), findsOneWidget);
      expect(find.text('June 2024 · Paper 1'), findsNothing);
    });

    testWidgets(
      'a synthetic CET-6 paper runs end to end and its history is level-aware',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(
          tester,
          includeCet6: true,
        );
        final AkCetController controller = harness.controller;

        await tester.tap(find.text('CET-6'));
        await tester.pumpAndSettle();
        expect(find.text('June 2025 · Paper 1'), findsOneWidget);

        final PaperSummary summary = _findSummary(
          controller,
          'cet6_2025_06_1',
        );
        expect(summary.examLevel, ExamLevel.cet6);

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(
          const PickOption(num: QuestionNum(26), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(
          const PickOption(num: QuestionNum(36), option: 'B'),
        );
        controller.dispatch(
          const PickOption(num: QuestionNum(46), option: 'A'),
        );
        controller.dispatch(const SubmitAttempt());
        await tester.pump();
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        final AttemptRecord attempt = controller.attempts.single;
        expect(attempt.examLevel, ExamLevel.cet6);
        expect(controller.currentAttemptView()!.scorecard.profile.level,
            ExamLevel.cet6);

        final GradingReport report = controller.currentReport()!;
        expect(report.fileName, contains('cet6_2025_06_1'));
        expect(
          RegExp(r'[\\/:*?"<>|]').hasMatch(report.fileName),
          isFalse,
          reason: 'export names must never carry a path or reserved character',
        );
        expect(report.markdown, contains('CET-6'));

        final ExportOutcome outcome = await controller.exportCurrentReport();
        expect(outcome, isA<ExportSaved>());
        expect(
          harness.exporter.lastMarkdownFileName,
          report.fileName,
        );

        await controller.exitToLibrary();
        await tester.pumpAndSettle();
        // A fresh library screen starts on the stored default level (CET-4),
        // so switch back before checking the CET-6 history row.
        await tester.tap(find.text('CET-6'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History (1)'));
        await tester.pumpAndSettle();

        expect(find.text('June 2025 · Paper 1'), findsOneWidget);
        expect(find.text('CET-6'), findsWidgets);

        await tester.tap(find.text('CET-4'));
        await tester.pumpAndSettle();
        expect(find.text('No completed attempts yet'), findsOneWidget);
        expect(find.text('June 2025 · Paper 1'), findsNothing);
      },
    );

    testWidgets(
      'rejects a CET-4 AI grading block when grading a CET-6 paper',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(
          tester,
          includeCet6: true,
        );
        final AkCetController controller = harness.controller;
        final PaperSummary cet6 = _findSummary(controller, 'cet6_2025_06_1');

        await controller.startExam(cet6, const StrictMockMode());
        controller.dispatch(const SubmitAttempt());
        controller.dispatch(const SubmitAttempt());
        controller.dispatch(const SubmitAttempt());
        await tester.pumpAndSettle();

        final AiGradeParseResult rejected = await controller.applyAiGrade(
          _aiReply(writing15: 10, translation15: 9),
        );
        expect(rejected, isA<AiGradeRejected>());
        expect(
          (rejected as AiGradeRejected).reason,
          AiGradeRejection.invalidJson,
        );
        expect(controller.activeAiGrade, isNull);
      },
    );

    testWidgets(
      'clears isFetchingAudio when the fetch stream closes prematurely',
      (WidgetTester tester) async {
        final _ControlledBiliAudioFetcher fetcher =
            _ControlledBiliAudioFetcher();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          InMemoryAppStoragePort(),
          fetcher,
          InMemoryAudioEnginePort(),
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        final Future<void> fetchFuture = controller.fetchBiliAudioForPaper(
          summary,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        fetcher.controller.add(
          const AudioFetchProgress(receivedBytes: 128, totalBytes: 1024),
        );
        await tester.pump();
        expect(controller.isFetchingAudio, isTrue);

        await fetcher.controller.close();
        await fetchFuture;

        expect(controller.isFetchingAudio, isFalse);
        expect(controller.audioFetchEvent, isNull);
      },
    );

    testWidgets(
      'rolls back optimistic user key change when storage save fails',
      (WidgetTester tester) async {
        final _FailingUserKeyStorage storage = _FailingUserKeyStorage();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          storage,
          InMemoryBiliAudioFetcherPort(),
          InMemoryAudioEnginePort(),
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );
        await controller.startExam(summary, const StrictMockMode());

        await controller.saveUserKey(const QuestionNum(27), 'C');

        expect(controller.activeUserKeys.containsKey(const QuestionNum(27)), isFalse);
        expect(controller.errorMessage, isNotNull);
      },
    );

    test('AppStrings.practiceStatus localizes core status codes', () {
      const AppStrings en = AppStrings.en();
      const AppStrings zh = AppStrings.zh();
      const PracticeStatus cloze = PracticeStatus.clozeWordAlreadyUsed(
        word: 'abundant',
        blank: 27,
      );
      const PracticeStatus match = PracticeStatus.matchSelectedNext(
        from: 37,
        letter: 'D',
        next: 38,
      );

      expect(en.practiceStatus(cloze), contains('abundant'));
      expect(en.practiceStatus(cloze), contains('27'));
      expect(en.practiceStatus(cloze), isNot(contains('已')));
      expect(zh.practiceStatus(cloze), contains('已用于'));

      expect(en.practiceStatus(match), contains('37'));
      expect(en.practiceStatus(match), contains('38'));
      expect(en.practiceStatus(match), isNot(contains('已选中')));
      expect(zh.practiceStatus(match), contains('已选中'));
    });

    test('AppStrings.aiGradeRejected formats schema mismatch clearly', () {
      const AppStrings en = AppStrings.en();
      const AppStrings zh = AppStrings.zh();

      final String enMsg = en.aiGradeRejected(
        AiGradeRejection.invalidJson,
        'schema',
        'cet6-ai-grade',
        schema: 'cet4-ai-grade',
      );
      expect(enMsg, contains('cet4-ai-grade'));
      expect(enMsg, contains('cet6-ai-grade'));
      expect(enMsg, isNot(contains('not valid JSON')));

      final String zhMsg = zh.aiGradeRejected(
        AiGradeRejection.invalidJson,
        'schema',
        'cet4-ai-grade',
        schema: 'cet6-ai-grade',
      );
      expect(zhMsg, contains('cet6-ai-grade'));
      expect(zhMsg, contains('cet4-ai-grade'));
      expect(zhMsg, isNot(contains('无法解析')));

      final String enEmpty = en.aiGradeRejected(
        AiGradeRejection.invalidJson,
        'schema',
        '',
        schema: 'cet4-ai-grade',
      );
      expect(enEmpty, contains('unknown'));
    });

    testWidgets(
      'error banner dismiss button clears error and exitToLibrary clears stale errors only',
      (WidgetTester tester) async {
        final _FailingUserKeyStorage storage = _FailingUserKeyStorage();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          storage,
          InMemoryBiliAudioFetcherPort(),
          InMemoryAudioEnginePort(),
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        await tester.pumpWidget(AkCetApp(controller: controller));
        await tester.pumpAndSettle();

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();
        await controller.saveUserKey(const QuestionNum(27), 'C');
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNotNull);
        expect(find.byTooltip('Close'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNull);
        expect(find.byTooltip('Close'), findsNothing);

        // Stale error clears when exiting cleanly to library.
        await controller.saveUserKey(const QuestionNum(27), 'C');
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNotNull);
        await controller.exitToLibrary();
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNull);

        // A new persistence failure raised inside exitToLibrary is preserved.
        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();
        storage.failSaveActiveSession = true;
        await controller.exitToLibrary();
        await tester.pumpAndSettle();
        expect(controller.errorMessage, contains('session write failed'));
        expect(find.byTooltip('Close'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNull);
      },
    );

    testWidgets(
      'results key editor enforces section letter regex and reverts unfocused rolled-back input',
      (WidgetTester tester) async {
        final _FailingUserKeyStorage storage = _FailingUserKeyStorage();
        final AkCetController controller = AkCetController(
          FlutterPaperAssetSource(bundle: _buildAssetBundle()),
          storage,
          InMemoryBiliAudioFetcherPort(),
          InMemoryAudioEnginePort(),
          InMemoryExportPort(),
          enableTicker: false,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        await tester.pumpWidget(AkCetApp(controller: controller));
        await tester.pumpAndSettle();

        await controller.startExam(summary, const StrictMockMode());
        for (int i = 0; i < 4; i++) {
          controller.dispatch(const SubmitAttempt());
        }
        await tester.pumpAndSettle();

        // modern_2024_06_1 cloze bank has A-D, so Q27 rejects Z and accepts C.
        final Finder keyField = find.byKey(const Key('userKeyField-27'));
        await _reveal(tester, keyField);
        await tester.enterText(keyField, 'Z');
        await tester.pumpAndSettle();
        final TextField fieldAfterZ = tester.widget<TextField>(keyField);
        expect(fieldAfterZ.controller!.text, isEmpty);

        // Enter C (allowed), let storage fail while focused, then unfocus to verify revert.
        await tester.enterText(keyField, 'C');
        await tester.pumpAndSettle();
        expect(controller.activeUserKeys.containsKey(const QuestionNum(27)), isFalse);
        expect(find.byTooltip('Close'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(controller.errorMessage, isNull);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final TextField fieldAfterBlur = tester.widget<TextField>(keyField);
        expect(fieldAfterBlur.controller!.text, isEmpty);
      },
    );

    testWidgets(
      'ExamScreen preserves active IME composing range during draft sync',
      (WidgetTester tester) async {
        final _FlowHarness harness = await _initializeHarness(tester);
        final AkCetController controller = harness.controller;
        final PaperSummary summary = _findSummary(
          controller,
          'modern_2024_06_1',
        );

        await controller.startExam(summary, const StrictMockMode());
        await tester.pumpAndSettle();

        final Finder editorFinder = find.byType(TextField).first;
        final TextField editor = tester.widget<TextField>(editorFinder);
        const TextEditingValue composingVal = TextEditingValue(
          text: 'nihao',
          selection: TextSelection.collapsed(offset: 5),
          composing: TextRange(start: 0, end: 5),
        );
        editor.controller!.value = composingVal;
        controller.dispatch(
          const UpdateDraftText(section: SectionKind.writing, text: 'other'),
        );
        await tester.pump();

        expect(editor.controller!.value.composing, const TextRange(start: 0, end: 5));
        expect(editor.controller!.text, 'nihao');
      },
    );
  });
}

final class _FailingUserKeyStorage extends InMemoryAppStoragePort {
  bool failSaveActiveSession = false;

  @override
  Future<void> saveUserKeys(
    PaperId paperId,
    Map<QuestionNum, String> keys,
  ) async {
    throw StateError('disk full');
  }

  @override
  Future<void> saveActiveSession(ActiveSessionSnapshot snapshot) async {
    if (failSaveActiveSession) {
      throw StateError('session write failed');
    }
    return super.saveActiveSession(snapshot);
  }
}
