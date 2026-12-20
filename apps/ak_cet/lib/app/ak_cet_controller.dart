import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:flutter/foundation.dart';

import '../adapters/ai/ai_grader_port.dart';
import '../adapters/assets/flutter_paper_asset_source.dart';
import '../adapters/storage/drift_app_storage_port.dart';
import '../l10n/app_strings.dart';

/// Outcome of sending the current attempt's grading prompt to the custom AI provider.
sealed class AiAutoGradeOutcome {
  const AiAutoGradeOutcome();
}

final class AiAutoGradeAccepted extends AiAutoGradeOutcome {
  const AiAutoGradeAccepted(this.grade, {required this.elapsedMs});

  final AiGrade grade;
  final int elapsedMs;
}

final class AiAutoGradeRejected extends AiAutoGradeOutcome {
  const AiAutoGradeRejected({required this.reply, required this.rejection});

  final String reply;
  final AiGradeRejected rejection;
}

final class AiAutoGradeFailed extends AiAutoGradeOutcome {
  const AiAutoGradeFailed({required this.message});

  final String message;
}

final class AkCetController extends ChangeNotifier {
  AkCetController(
    this.assetSource,
    this.storage,
    this.audioFetcher,
    this.audioEngine,
    this.exporter, {
    this.enableTicker = true,
    AiGraderPort? aiGrader,
  }) : aiGrader = aiGrader ?? OpenAiCompatibleAiGrader(),
       _audioState = audioEngine.currentState {
    _audioStateSub = audioEngine.stateStream.listen(_onAudioState);
  }

  static const Duration _tickInterval = Duration(seconds: 1);
  static const Duration _tickSnapshotThrottle = Duration(seconds: 5);
  static final RegExp _windowsReservedNameRe = RegExp(
    r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$',
    caseSensitive: false,
  );

  final FlutterPaperAssetSource assetSource;
  final AppStoragePort storage;
  final BiliAudioFetcherPort audioFetcher;
  final AudioEnginePort audioEngine;
  final ExportPort exporter;
  final AiGraderPort aiGrader;
  final bool enableTicker;

  List<PaperSummary> _papers = const <PaperSummary>[];
  PaperKeyIndex _paperKeys = PaperKeyIndex(<PaperSummary>[]);
  PaperSummary? _selectedPaper;
  UserPreferences _prefs = const UserPreferences();
  ActiveSessionSnapshot? _pendingResume;
  List<AttemptRecord> _attempts = const <AttemptRecord>[];
  List<MistakeEntry> _mistakes = const <MistakeEntry>[];
  ExamController? _examController;
  AudioPlaybackState _audioState;
  AudioFetchEvent? _audioFetchEvent;
  PaperId? _audioFetchPaperId;
  bool _isLoading = false;
  String? _errorMessage;
  final Map<String, String> _paragraphNotes = <String, String>{};
  final Set<String> _highlights = <String>{};
  Map<QuestionNum, String> _activeUserKeys = <QuestionNum, String>{};

  final Map<QuestionNum, String> _examListeningKeys = <QuestionNum, String>{};
  final Map<QuestionNum, String> _examReadingKeys = <QuestionNum, String>{};

  /// The writing and translation grade parsed from the pasted AI reply, for the
  /// attempt on screen. Null until the student pastes one.
  AiGrade? _activeAiGrade;
  String? _activeAiReply;

  /// The stored attempt the live grade belongs to, so pasting scores back
  /// updates the same row the history list shows.
  String? _activeAttemptId;
  int _keysRevision = 0;

  StreamSubscription<AudioPlaybackState>? _audioStateSub;
  StreamSubscription<AudioFetchEvent>? _audioFetchSub;
  StreamSubscription<ExamState>? _examStateSub;
  StreamSubscription<ExamEvent>? _examEventSub;
  Timer? _tickerTimer;
  DateTime _lastSnapshotSavedAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _sessionEpoch = 0;
  int _audioFetchEpoch = 0;
  bool _isFetchingAudio = false;
  Completer<void>? _activeFetchCompleter;
  Future<void> _pendingKeyWrite = Future<void>.value();
  Future<void> _pendingPersistence = Future<void>.value();
  bool _disposed = false;

  List<PaperSummary> get papers => _papers;
  bool paperHasObjectiveKeys(PaperSummary summary) =>
      _paperKeys.hasObjectiveKeys(summary);
  PaperSummary? get selectedPaper => _selectedPaper;
  UserPreferences get prefs => _prefs;
  ActiveSessionSnapshot? get pendingResume => _pendingResume;
  List<AttemptRecord> get attempts => _attempts;
  List<MistakeEntry> get mistakes => _mistakes;
  ExamController? get examController => _examController;
  AudioPlaybackState get audioState => _audioState;
  AudioFetchEvent? get audioFetchEvent => _audioFetchEvent;
  PaperId? get audioFetchPaperId => _audioFetchPaperId;
  bool get isFetchingAudio =>
      _isFetchingAudio || _audioFetchEvent is AudioFetchProgress;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_disposed || _errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  Map<String, String> get paragraphNotes =>
      Map<String, String>.unmodifiable(_paragraphNotes);
  Set<String> get highlights => Set<String>.unmodifiable(_highlights);
  Map<QuestionNum, String> get activeUserKeys =>
      Map<QuestionNum, String>.unmodifiable(_activeUserKeys);

  /// Bumped on every answer-key change, so a cached live grade can tell that
  /// its keys moved and regrade.
  int get keysRevision => _keysRevision;

  ExamState? get examState => _examController?.state;
  AiGrade? get activeAiGrade => _activeAiGrade;
  String? get activeAiReply => _activeAiReply;
  ExamPaper? get currentPaper => _examController?.state.paper;
  bool get isDarkMode => _prefs.darkMode;
  double get fontScale => _prefs.fontScale;
  AppLanguage get language => _prefs.language;
  AppStrings get strings => AppStrings.forLanguage(_prefs.language);

  Future<void> initialize() async {
    if (_disposed) {
      return;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<PaperSummary> loadedPapers = await assetSource
          .loadAllSummaries();
      final UserPreferences loadedPrefs = await storage.loadPreferences();
      final List<AttemptRecord> loadedAttempts = await storage.listAttempts();
      final List<MistakeEntry> loadedMistakes = await storage.listMistakes();
      final ActiveSessionSnapshot? latestSnapshot =
          await _findLatestActiveSnapshot(loadedPapers);

      if (_disposed) {
        return;
      }
      _papers = loadedPapers;
      _paperKeys = PaperKeyIndex(loadedPapers);
      _prefs = loadedPrefs;
      _attempts = loadedAttempts;
      _mistakes = loadedMistakes;
      _pendingResume = latestSnapshot;
    } catch (error) {
      if (_disposed) {
        return;
      }
      _errorMessage = error.toString();
    } finally {
      if (!_disposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _enqueuePersistence(Future<void> Function() action) {
    final Future<void> next = _pendingPersistence.then((_) => action());
    _pendingPersistence = next.catchError((Object _) {});
    return next;
  }

  Future<void> _pauseAudioSafely() async {
    try {
      await audioEngine.pause();
    } catch (error) {
      if (!_disposed) {
        _errorMessage ??= error.toString();
      }
    }
  }

  Future<ActiveSessionSnapshot?> _findLatestActiveSnapshot(
    List<PaperSummary> summaries,
  ) async {
    final PaperSummary? current = _selectedPaper;
    if (current != null) {
      final ActiveSessionSnapshot? currentSnap = await storage
          .loadActiveSession(current.id);
      if (currentSnap != null) {
        return currentSnap;
      }
    }

    final AppStoragePort port = storage;
    if (port is DriftAppStoragePort) {
      final Set<String> validPaperIds = <String>{
        for (final PaperSummary summary in summaries) summary.id.value,
      };
      return port.loadLatestActiveSession(validPaperIds: validPaperIds);
    }

    final List<ActiveSessionSnapshot?> snaps = await Future.wait(
      summaries.map(
        (PaperSummary summary) => storage.loadActiveSession(summary.id),
      ),
    );
    ActiveSessionSnapshot? latest;
    for (final ActiveSessionSnapshot? snap in snaps) {
      if (snap != null &&
          (latest == null || snap.savedAt.isAfter(latest.savedAt))) {
        latest = snap;
      }
    }
    return latest;
  }

  Future<void> startExam(
    PaperSummary summary,
    SessionMode mode, {
    bool withAudio = true,
  }) async {
    if (_disposed) {
      return;
    }
    final int epoch = ++_sessionEpoch;
    ++_audioFetchEpoch;
    _completeActiveFetch();
    _isFetchingAudio = false;
    _audioFetchEvent = null;
    _audioFetchPaperId = null;
    unawaited(_audioFetchSub?.cancel());
    _audioFetchSub = null;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      unawaited(_pauseAudioSafely());
      final ExamPaper paper = await assetSource.resolveFullPaper(summary.id);
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      await _pendingKeyWrite;
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      final Map<QuestionNum, String> userKeys = await storage.loadUserKeys(
        summary.id,
      );
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }

      _paragraphNotes.clear();
      _highlights.clear();
      _pendingResume = null;
      _selectedPaper = summary;
      _clearAiGrade();

      final ExamState initialState = ExamReducer.initialState(
        paper: paper,
        mode: mode,
      );
      final bool hasAudio =
          withAudio &&
          initialState.sectionOrder.contains(SectionKind.listening) &&
          paper.hasListening;
      await _activateExamController(
        paper: paper,
        initialState: initialState,
        userKeys: userKeys,
        hasAudio: hasAudio,
        epoch: epoch,
      );
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      await _persistSnapshot(initialState);
    } catch (error) {
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      _errorMessage = error.toString();
    } finally {
      if (!_disposed && epoch == _sessionEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> resumePendingSession() async {
    final ActiveSessionSnapshot? snapshot = _pendingResume;
    if (_disposed || snapshot == null) {
      return;
    }
    final int epoch = ++_sessionEpoch;
    ++_audioFetchEpoch;
    _completeActiveFetch();
    _isFetchingAudio = false;
    _audioFetchEvent = null;
    _audioFetchPaperId = null;
    unawaited(_audioFetchSub?.cancel());
    _audioFetchSub = null;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      unawaited(_pauseAudioSafely());
      final ExamPaper paper = await assetSource.resolveFullPaper(
        snapshot.paperId,
      );
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      await _pendingKeyWrite;
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      final Map<QuestionNum, String> userKeys = await storage.loadUserKeys(
        snapshot.paperId,
      );
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }

      PaperSummary matchedSummary = paper.summary;
      for (final PaperSummary candidate in _papers) {
        if (candidate.id == snapshot.paperId) {
          matchedSummary = candidate;
          break;
        }
      }
      _paragraphNotes.clear();
      _highlights.clear();
      _selectedPaper = matchedSummary;
      _pendingResume = null;
      _clearAiGrade();

      final Millis sectionMs =
          snapshot.sectionElapsed[snapshot.currentSection] ?? const Millis(0);
      final ExamState restored = ExamState(
        paper: paper,
        mode: snapshot.mode,
        phase: RunningPhase(
          section: snapshot.currentSection,
          activeQuestion: snapshot.activeQuestion,
          activeCarefulPassage: snapshot.activeCarefulPassage,
          elapsed: sectionMs,
        ),
        sectionOrder: snapshot.sectionOrder,
        sectionElapsed: snapshot.sectionElapsed,
        sectionSubmitted: snapshot.sectionSubmitted,
        writingDraft: snapshot.writingDraft,
        translationDraft: snapshot.translationDraft,
        listeningAnswers: snapshot.listeningAnswers,
        readingAnswers: snapshot.readingAnswers,
        eliminations: snapshot.eliminations,
        flaggedQuestions: snapshot.flaggedQuestions,
        revealedQuestions: snapshot.revealedQuestions,
        activeReadingSubType: snapshot.activeReadingSubType,
        selectedClozeBlank:
            snapshot.activeReadingSubType == ReadingSubType.cloze
            ? snapshot.activeQuestion
            : null,
        selectedMatchQuestion:
            snapshot.activeReadingSubType == ReadingSubType.match
            ? snapshot.activeQuestion
            : null,
        activeCarefulPassage: snapshot.activeCarefulPassage,
      );

      final bool hasAudio =
          snapshot.sectionOrder.contains(SectionKind.listening) &&
          paper.hasListening;
      await _activateExamController(
        paper: paper,
        initialState: restored,
        userKeys: userKeys,
        hasAudio: hasAudio,
        restoreState: restored,
        epoch: epoch,
      );
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
    } catch (error) {
      if (_disposed || epoch != _sessionEpoch) {
        return;
      }
      _errorMessage = error.toString();
    } finally {
      if (!_disposed && epoch == _sessionEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> discardPendingSession() async {
    final ActiveSessionSnapshot? snapshot = _pendingResume;
    if (_disposed || snapshot == null) {
      return;
    }
    _pendingResume = null;
    notifyListeners();
    try {
      await _enqueuePersistence(
        () => storage.clearActiveSession(snapshot.paperId),
      );
    } catch (error) {
      if (!_disposed) {
        _errorMessage = error.toString();
        notifyListeners();
      }
    }
  }

  /// Persists any active attempt, pauses audio, and returns to the library view.
  Future<void> exitToLibrary() async {
    if (_disposed) {
      return;
    }
    final int exitEpoch = ++_sessionEpoch;
    ++_audioFetchEpoch;
    _isLoading = false;
    _isFetchingAudio = false;
    _errorMessage = null;
    final ExamController? prev = _examController;
    final ExamState? state = prev?.state;
    final PaperId? activeId = state?.paper?.summary.id;
    final StreamSubscription<ExamState>? prevStateSub = _examStateSub;
    final StreamSubscription<ExamEvent>? prevEventSub = _examEventSub;
    final StreamSubscription<AudioFetchEvent>? prevFetchSub = _audioFetchSub;
    _examStateSub = null;
    _examEventSub = null;
    _audioFetchSub = null;
    _tickerTimer?.cancel();
    _tickerTimer = null;
    _examController = null;
    _audioFetchEvent = null;
    _audioFetchPaperId = null;
    _completeActiveFetch();
    notifyListeners();

    // Tear down only the controller and subscriptions captured above. A new
    // exam may start while a persist or pause await is in flight, and must not
    // lose its own controller or subscriptions to this cleanup.
    unawaited(prevStateSub?.cancel());
    unawaited(prevEventSub?.cancel());
    unawaited(prevFetchSub?.cancel());
    prev?.dispose();

    if (state != null &&
        (state.phase is RunningPhase || state.phase is PausedVeilPhase)) {
      try {
        await _persistSnapshot(state);
      } catch (error) {
        if (!_disposed && exitEpoch == _sessionEpoch) {
          _errorMessage = error.toString();
        }
      }
    } else {
      await _pendingPersistence;
    }
    if (_disposed || exitEpoch != _sessionEpoch) {
      return;
    }
    await _pauseAudioSafely();
    if (_disposed || exitEpoch != _sessionEpoch) {
      return;
    }
    _examListeningKeys.clear();
    _examReadingKeys.clear();
    _clearAiGrade();
    try {
      if (activeId != null && state?.phase is! GradedPhase) {
        final ActiveSessionSnapshot? resumed = await storage.loadActiveSession(
          activeId,
        );
        if (_disposed || exitEpoch != _sessionEpoch) {
          return;
        }
        _pendingResume = resumed;
      } else {
        final ActiveSessionSnapshot? latest = await _findLatestActiveSnapshot(
          _papers,
        );
        if (_disposed || exitEpoch != _sessionEpoch) {
          return;
        }
        _pendingResume = latest;
      }
    } catch (error) {
      if (!_disposed && exitEpoch == _sessionEpoch) {
        _errorMessage ??= error.toString();
      }
    }
    if (!_disposed && exitEpoch == _sessionEpoch) {
      notifyListeners();
    }
  }

  void dispatch(ExamCommand cmd) {
    if (_disposed) {
      return;
    }
    if (cmd is AudioControl) {
      _handleAudioControl(cmd);
      return;
    }

    final ExamController? controller = _examController;
    if (controller == null) {
      return;
    }
    controller.dispatch(cmd);

    final ExamState state = controller.state;
    if (state.phase is RunningPhase || state.phase is PausedVeilPhase) {
      if (cmd is TickElapsed) {
        final DateTime now = DateTime.now();
        if (now.difference(_lastSnapshotSavedAt) >= _tickSnapshotThrottle) {
          unawaited(_persistSnapshotBestEffort(state));
        }
      } else if (_shouldPersistImmediately(cmd)) {
        unawaited(_persistSnapshotBestEffort(state));
      }
    }
  }

  void _completeActiveFetch() {
    final Completer<void>? completer = _activeFetchCompleter;
    _activeFetchCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  Future<void> fetchBiliAudioForPaper(
    PaperSummary summary, {
    String? sessData,
  }) async {
    if (_disposed) {
      return;
    }
    final ListeningSource listeningSource = summary.listeningSource;
    if (listeningSource is! StandardListening) {
      return;
    }
    final int? biliPage = listeningSource.biliPage;
    if (biliPage == null) {
      return;
    }
    final String biliBvid = listeningSource.biliBvid;

    final int fetchEpoch = ++_audioFetchEpoch;
    _completeActiveFetch();
    await _audioFetchSub?.cancel();
    _audioFetchSub = null;
    if (_disposed || fetchEpoch != _audioFetchEpoch) {
      return;
    }

    _isFetchingAudio = true;
    _audioFetchEvent = null;
    _audioFetchPaperId = summary.id;
    notifyListeners();

    Completer<void>? completer;
    try {
      final String? cached = await audioFetcher.cachedAudioPath(
        biliBvid,
        biliPage,
      );
      if (_disposed || fetchEpoch != _audioFetchEpoch) {
        return;
      }
      if (cached != null && cached.isNotEmpty) {
        _audioFetchEvent = AudioFetchCompleted(localPath: cached);
        notifyListeners();
        try {
          await _loadAudioWithDefaultSpeed(cached, epoch: fetchEpoch);
        } catch (error) {
          if (!_disposed && fetchEpoch == _audioFetchEpoch) {
            _audioFetchEvent = AudioFetchFailed(message: error.toString());
            notifyListeners();
          }
        }
        return;
      }

      _audioFetchEvent = const AudioFetchProgress(receivedBytes: 0);
      notifyListeners();

      final Completer<void> fetchCompleter = Completer<void>();
      completer = fetchCompleter;
      _activeFetchCompleter = fetchCompleter;
      _audioFetchSub = audioFetcher
          .fetchAudio(biliBvid, biliPage, sessData: sessData)
          .listen(
            (AudioFetchEvent event) async {
              if (_disposed || fetchEpoch != _audioFetchEpoch) {
                if (!fetchCompleter.isCompleted) {
                  fetchCompleter.complete();
                }
                return;
              }
              _audioFetchEvent = event;
              notifyListeners();
              if (event is AudioFetchCompleted) {
                try {
                  await _loadAudioWithDefaultSpeed(
                    event.localPath,
                    epoch: fetchEpoch,
                  );
                } catch (error) {
                  if (!_disposed && fetchEpoch == _audioFetchEpoch) {
                    _audioFetchEvent = AudioFetchFailed(
                      message: error.toString(),
                    );
                    notifyListeners();
                  }
                } finally {
                  if (!fetchCompleter.isCompleted) {
                    fetchCompleter.complete();
                  }
                }
              } else if (event is AudioFetchFailed) {
                if (!fetchCompleter.isCompleted) {
                  fetchCompleter.complete();
                }
              }
            },
            onError: (Object error) {
              if (!_disposed && fetchEpoch == _audioFetchEpoch) {
                _audioFetchEvent = AudioFetchFailed(message: error.toString());
                notifyListeners();
              }
              if (!fetchCompleter.isCompleted) {
                fetchCompleter.complete();
              }
            },
            onDone: () {
              if (!_disposed &&
                  fetchEpoch == _audioFetchEpoch &&
                  _audioFetchEvent is AudioFetchProgress) {
                _audioFetchEvent = null;
                _audioFetchPaperId = null;
                _isFetchingAudio = false;
                notifyListeners();
              }
              if (!fetchCompleter.isCompleted) {
                fetchCompleter.complete();
              }
            },
          );
      await fetchCompleter.future;
    } finally {
      if (fetchEpoch == _audioFetchEpoch) {
        _isFetchingAudio = false;
        if (completer != null && identical(_activeFetchCompleter, completer)) {
          _activeFetchCompleter = null;
        }
        if (!_disposed) {
          notifyListeners();
        }
      }
    }
  }

  Future<void> loadLocalAudioFile(String filePath) async {
    if (_disposed) {
      return;
    }
    // A local file is an explicit user choice: invalidate any in-flight Bili
    // prefetch so its late completion cannot replace this file.
    final int localEpoch = ++_audioFetchEpoch;
    _completeActiveFetch();
    _isFetchingAudio = false;
    unawaited(_audioFetchSub?.cancel());
    _audioFetchSub = null;
    if (_disposed || localEpoch != _audioFetchEpoch) {
      return;
    }
    _audioFetchEvent = AudioFetchCompleted(localPath: filePath);
    _audioFetchPaperId = currentPaper?.summary.id ?? _selectedPaper?.id;
    notifyListeners();
    await _loadAudioWithDefaultSpeed(filePath, epoch: localEpoch);
  }

  Future<void> _loadAudioWithDefaultSpeed(
    String filePath, {
    required int epoch,
  }) async {
    await audioEngine.loadFile(filePath);
    if (_disposed || epoch != _audioFetchEpoch) {
      return;
    }
    await audioEngine.setSpeed(_prefs.defaultPlaybackSpeed);
  }

  Future<void> updatePreferences(
    UserPreferences Function(UserPreferences current) transform,
  ) async {
    if (_disposed) {
      return;
    }
    _prefs = transform(_prefs);
    notifyListeners();
    await storage.savePreferences(_prefs);
  }

  Future<void> toggleDarkMode() => updatePreferences(
    (UserPreferences p) => p.copyWith(darkMode: !p.darkMode),
  );

  Future<void> setDarkMode(bool darkMode) =>
      updatePreferences((UserPreferences p) => p.copyWith(darkMode: darkMode));

  Future<void> setFontScale(double scale) {
    final double clamped = scale.clamp(0.75, 2.0);
    return updatePreferences(
      (UserPreferences p) => p.copyWith(fontScale: clamped),
    );
  }

  Future<void> setLanguage(AppLanguage language) =>
      updatePreferences((UserPreferences p) => p.copyWith(language: language));

  Future<void> setDefaultPlaybackSpeed(double speed) async {
    final double clamped = speed.clamp(0.5, 2.0);
    await updatePreferences(
      (UserPreferences p) => p.copyWith(defaultPlaybackSpeed: clamped),
    );
    if (!_disposed && _audioState.sourcePath != null) {
      unawaited(audioEngine.setSpeed(clamped));
    }
  }

  Future<void> setDefaultExamLevel(ExamLevel level) => updatePreferences(
    (UserPreferences p) => p.copyWith(defaultExamLevel: level),
  );

  Future<void> setShowTimerInPractice(bool show) => updatePreferences(
    (UserPreferences p) => p.copyWith(showTimerInPractice: show),
  );

  Future<void> setInstantRevealInPractice(bool instant) => updatePreferences(
    (UserPreferences p) => p.copyWith(instantRevealInPractice: instant),
  );

  Future<void> setAiProviderConfig({
    String? baseUrl,
    String? apiKey,
    String? model,
  }) => updatePreferences(
    (UserPreferences p) => p.copyWith(
      aiBaseUrl: baseUrl?.trim(),
      aiApiKey: apiKey?.trim(),
      aiModel: model?.trim(),
    ),
  );

  Future<void> clearAiProviderConfig() => updatePreferences(
    (UserPreferences p) =>
        p.copyWith(aiBaseUrl: '', aiApiKey: '', aiModel: ''),
  );

  Future<AiGradeRequestResult> testAiProviderConnection({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) => aiGrader.testConnection(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
  );

  /// Sends the current attempt's grading prompt to the configured AI provider
  /// and applies its scores when the returned contract block parses cleanly.
  Future<AiAutoGradeOutcome> gradeCurrentAttemptWithAi() async {
    if (_disposed) {
      return AiAutoGradeFailed(message: strings.aiSessionClosedMessage);
    }
    if (!_prefs.hasCustomAiProvider) {
      return AiAutoGradeFailed(message: strings.aiProviderNotConfiguredMessage);
    }
    final GradingReport? report = currentReport();
    if (report == null) {
      return AiAutoGradeFailed(message: strings.aiNoGradedExamMessage);
    }
    final AiGradeRequestResult response = await aiGrader.sendPrompt(
      baseUrl: _prefs.aiBaseUrl,
      apiKey: _prefs.aiApiKey,
      model: _prefs.aiModel,
      prompt: report.markdown,
    );
    if (_disposed) {
      return AiAutoGradeFailed(message: strings.aiSessionClosedMessage);
    }
    if (response is AiGradeRequestFailure) {
      return AiAutoGradeFailed(
        message: strings.aiRequestError(response.kind.name, response.message),
      );
    }
    final AiGradeRequestSuccess success = response as AiGradeRequestSuccess;
    final AiGradeParseResult parsed = await applyAiGrade(success.reply);
    return switch (parsed) {
      AiGradeAccepted(:final AiGrade grade) => AiAutoGradeAccepted(
        grade,
        elapsedMs: success.elapsedMs,
      ),
      final AiGradeRejected rejection => AiAutoGradeRejected(
        reply: success.reply,
        rejection: rejection,
      ),
    };
  }

  void toggleHighlight(String key) {
    if (_disposed) {
      return;
    }
    if (!_highlights.remove(key)) {
      _highlights.add(key);
    }
    notifyListeners();
  }

  void setParagraphNote(String key, String note) {
    if (_disposed) {
      return;
    }
    if (note.isEmpty) {
      _paragraphNotes.remove(key);
    } else {
      _paragraphNotes[key] = note;
    }
    notifyListeners();
  }

  Future<void> saveUserKey(QuestionNum num, String key) async {
    if (_disposed) {
      return;
    }
    final bool hadPrevious = _activeUserKeys.containsKey(num);
    final String? previousValue = _activeUserKeys[num];
    final String normalized = key.trim().toUpperCase();
    final String? appliedValue = normalized.isEmpty ? null : normalized;
    if (appliedValue == null) {
      _activeUserKeys.remove(num);
    } else {
      _activeUserKeys[num] = appliedValue;
    }

    final ExamPaper? paper = currentPaper;
    if (paper != null) {
      _syncExamKeyMaps(paper, _activeUserKeys);
    }
    _keysRevision++;
    notifyListeners();

    final PaperId? paperId = paper?.summary.id ?? _selectedPaper?.id;
    if (paperId != null) {
      final Map<QuestionNum, String> snapshot =
          Map<QuestionNum, String>.unmodifiable(_activeUserKeys);
      _pendingKeyWrite = _pendingKeyWrite.then((_) async {
        if (_disposed) {
          return;
        }
        try {
          await storage.saveUserKeys(paperId, snapshot);
        } catch (error) {
          if (!_disposed) {
            final ExamPaper? activePaper = currentPaper;
            final PaperId? activePaperId =
                activePaper?.summary.id ?? _selectedPaper?.id;
            if (activePaperId == paperId &&
                _activeUserKeys[num] == appliedValue) {
              if (hadPrevious && previousValue != null) {
                _activeUserKeys[num] = previousValue;
              } else {
                _activeUserKeys.remove(num);
              }
              if (activePaper != null) {
                _syncExamKeyMaps(activePaper, _activeUserKeys);
              }
              _keysRevision++;
            }
            _errorMessage = strings.failedToSaveUserKeys(error);
            notifyListeners();
          }
        }
      });
      await _pendingKeyWrite;
    }
  }

  Future<void> toggleMistakeMastered(String id, bool mastered) async {
    if (_disposed) {
      return;
    }
    final int idx = _mistakes.indexWhere((MistakeEntry m) => m.id == id);
    if (idx >= 0) {
      final MistakeEntry existing = _mistakes[idx];
      final List<MistakeEntry> updated = List<MistakeEntry>.of(_mistakes);
      updated[idx] = existing.copyWith(mastered: mastered);
      _mistakes = List<MistakeEntry>.unmodifiable(updated);
      notifyListeners();
    }
    await storage.setMistakeMastered(id, mastered);
  }

  /// Replaces characters that file pickers and Windows reject, blocks `..`
  /// traversal segments, and prefixes Windows reserved device names so a paper
  /// id can never break the save dialog or land an unopenable file.
  static String _safeFileName(String name) {
    String cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
        .replaceAll('..', '_')
        .trim();
    cleaned = cleaned.replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
    if (cleaned.isEmpty) {
      return 'report.md';
    }
    if (_windowsReservedNameRe.hasMatch(cleaned)) {
      return '_$cleaned';
    }
    return cleaned;
  }

  Future<ExportOutcome> exportCurrentReport() async {
    final GradingReport? report = currentReport();
    if (report == null) {
      return ExportFailed(message: strings.noActiveExamToExport);
    }
    return exporter.exportMarkdown(
      suggestedFileName: report.fileName,
      content: report.markdown,
    );
  }

  Future<void> copyCurrentReport() async {
    final GradingReport? report = currentReport();
    if (report == null) {
      return;
    }
    await exporter.copyToClipboard(report.markdown);
  }

  Future<void> _activateExamController({
    required ExamPaper paper,
    required ExamState initialState,
    required Map<QuestionNum, String> userKeys,
    required bool hasAudio,
    required int epoch,
    ExamState? restoreState,
  }) async {
    await _teardownExam();
    if (_disposed || epoch != _sessionEpoch) {
      return;
    }

    _activeUserKeys = Map<QuestionNum, String>.of(userKeys);
    _syncExamKeyMaps(paper, _activeUserKeys);
    _keysRevision++;

    final ExamController controller = ExamController(
      initialState: initialState,
      hasAudio: hasAudio,
      userListeningKeys: _examListeningKeys,
      userReadingKeys: _examReadingKeys,
    );
    if (restoreState != null) {
      controller.restore(restoreState);
    }

    _examController = controller;
    _examStateSub = controller.stateStream.listen(_onExamState);
    _examEventSub = controller.events.listen(_onExamEvent);

    if (enableTicker) {
      _tickerTimer = Timer.periodic(_tickInterval, _onTicker);
    }
  }

  Future<void> _teardownExam() async {
    _tickerTimer?.cancel();
    _tickerTimer = null;
    await _examStateSub?.cancel();
    _examStateSub = null;
    await _examEventSub?.cancel();
    _examEventSub = null;
    _examController?.dispose();
    _examController = null;
    _examListeningKeys.clear();
    _examReadingKeys.clear();
    _clearAiGrade();
  }

  void _clearAiGrade() {
    _activeAiGrade = null;
    _activeAiReply = null;
    _activeAttemptId = null;
  }

  void _syncExamKeyMaps(ExamPaper paper, Map<QuestionNum, String> source) {
    final _UserKeySplit keys = _splitUserKeys(paper, source);
    _examListeningKeys
      ..clear()
      ..addAll(keys.listening);
    _examReadingKeys
      ..clear()
      ..addAll(keys.reading);
  }

  static _UserKeySplit _splitUserKeys(
    ExamPaper paper,
    Map<QuestionNum, String> userKeys,
  ) {
    final Set<QuestionNum> listeningNums = <QuestionNum>{
      for (final McqQuestion q in paper.listeningQuestions) q.num,
    };
    final Map<QuestionNum, String> listening = <QuestionNum, String>{};
    final Map<QuestionNum, String> reading = <QuestionNum, String>{};
    for (final MapEntry<QuestionNum, String> entry in userKeys.entries) {
      if (listeningNums.contains(entry.key)) {
        listening[entry.key] = entry.value;
      } else if (paper.readingQuestionSubType(entry.key) != null) {
        reading[entry.key] = entry.value;
      }
    }
    return _UserKeySplit(listening: listening, reading: reading);
  }

  void _onTicker(Timer timer) {
    if (_disposed) {
      timer.cancel();
      return;
    }
    final ExamController? controller = _examController;
    if (controller != null && controller.phase is RunningPhase) {
      dispatch(const TickElapsed(Millis(1000)));
    }
  }

  void _onAudioState(AudioPlaybackState state) {
    if (_disposed) {
      return;
    }
    _audioState = state;
    notifyListeners();
  }

  void _onExamState(ExamState state) {
    if (_disposed) {
      return;
    }
    if (state.phase is GradedPhase) {
      _tickerTimer?.cancel();
      _tickerTimer = null;
    }
    notifyListeners();
  }

  void _onExamEvent(ExamEvent event) {
    if (_disposed) {
      return;
    }
    switch (event) {
      case MistakeRecordedEvent():
        _recordMistake(event);
      case AttemptSubmittedEvent():
        _recordAttempt(event);
      case SectionCompletedEvent():
        break;
    }
  }

  void _recordMistake(MistakeRecordedEvent event) {
    final int existingIdx = _mistakes.indexWhere(
      (MistakeEntry m) =>
          m.paperId == event.paperId &&
          m.section == event.section &&
          m.questionNum == event.questionNum,
    );
    final String id = existingIdx >= 0
        ? _mistakes[existingIdx].id
        : '${event.paperId.value}_${event.section.name}_${event.questionNum.value}';
    final int wrongCount = existingIdx >= 0
        ? _mistakes[existingIdx].wrongCount + 1
        : 1;
    final ExamLevel level =
        _examController?.state.paper?.summary.examLevel ??
        _selectedPaper?.examLevel ??
        ExamLevel.cet4;

    final MistakeEntry entry = MistakeEntry(
      id: id,
      paperId: event.paperId,
      section: event.section,
      questionNum: event.questionNum,
      userAnswer: event.userAnswer,
      correctAnswer: event.correctAnswer,
      recordedAt: DateTime.now(),
      examLevel: level,
      wrongCount: wrongCount,
      mastered: false,
    );

    final List<MistakeEntry> updated = List<MistakeEntry>.of(_mistakes);
    if (existingIdx >= 0) {
      updated.removeAt(existingIdx);
    }
    updated.insert(0, entry);
    _mistakes = List<MistakeEntry>.unmodifiable(updated);
    notifyListeners();
    unawaited(_persistMistake(entry));
  }

  Future<void> _persistMistake(MistakeEntry entry) async {
    try {
      await storage.upsertMistake(entry);
    } catch (error) {
      if (!_disposed) {
        _errorMessage = error.toString();
        notifyListeners();
      }
    }
  }

  void _recordAttempt(AttemptSubmittedEvent event) {
    final ExamState? state = _examController?.state;
    if (state == null) {
      return;
    }
    final DateTime now = DateTime.now();
    final String title =
        state.paper?.summary.title ??
        _selectedPaper?.title ??
        event.paperId.value;
    final ExamLevel level =
        state.paper?.summary.examLevel ??
        _selectedPaper?.examLevel ??
        ExamLevel.cet4;

    final AttemptRecord record = AttemptRecord(
      id: '${event.paperId.value}_${now.microsecondsSinceEpoch}',
      paperId: event.paperId,
      paperTitle: title,
      submittedAt: now,
      mode: event.mode,
      result: event.result,
      totalElapsed: event.totalElapsed,
      sectionElapsed: state.sectionElapsed,
      writingDraft: state.writingDraft,
      translationDraft: state.translationDraft,
      listeningAnswers: state.listeningAnswers,
      readingAnswers: state.readingAnswers,
      examLevel: level,
    );

    _attempts = List<AttemptRecord>.unmodifiable(<AttemptRecord>[
      record,
      ..._attempts,
    ]);
    _activeAttemptId = record.id;
    notifyListeners();
    unawaited(_persistSubmittedAttempt(record, event.paperId));
  }

  Future<void> _persistSubmittedAttempt(
    AttemptRecord record,
    PaperId paperId,
  ) async {
    try {
      await _enqueuePersistence(
        () => storage.saveAttemptAndClearActiveSession(record, paperId),
      );
    } catch (error) {
      if (!_disposed) {
        _errorMessage = strings.failedToSaveAttempt(error);
        notifyListeners();
      }
    }
  }

  Future<void> _persistSnapshotBestEffort(ExamState state) async {
    try {
      await _persistSnapshot(state);
    } catch (error) {
      if (!_disposed) {
        _errorMessage = error.toString();
        notifyListeners();
      }
    }
  }

  Future<void> _persistSnapshot(ExamState state) async {
    final ExamPaper? paper = state.paper;
    if (paper == null) {
      return;
    }
    final RunningPhase? running = switch (state.phase) {
      final RunningPhase r => r,
      PausedVeilPhase(:final resumeTo) => resumeTo,
      LibraryPhase() || GradedPhase() => null,
    };
    if (running == null) {
      return;
    }
    final DateTime now = DateTime.now();
    _lastSnapshotSavedAt = now;

    final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
      paperId: paper.summary.id,
      mode: state.mode,
      currentSection: running.section,
      activeQuestion: running.activeQuestion,
      activeReadingSubType: state.activeReadingSubType,
      activeCarefulPassage: running.activeCarefulPassage,
      sectionOrder: state.sectionOrder,
      sectionElapsed: state.sectionElapsed,
      sectionSubmitted: state.sectionSubmitted,
      writingDraft: state.writingDraft,
      translationDraft: state.translationDraft,
      listeningAnswers: state.listeningAnswers,
      readingAnswers: state.readingAnswers,
      eliminations: state.eliminations,
      flaggedQuestions: state.flaggedQuestions,
      revealedQuestions: state.revealedQuestions,
      savedAt: now,
    );
    await _enqueuePersistence(() => storage.saveActiveSession(snapshot));
  }

  void _handleAudioControl(AudioControl cmd) {
    switch (cmd.action) {
      case AudioControlAction.play:
        unawaited(audioEngine.play());
      case AudioControlAction.pause:
        unawaited(audioEngine.pause());
      case AudioControlAction.togglePlayPause:
        if (_audioState.status == AudioPlaybackStatus.playing) {
          unawaited(audioEngine.pause());
        } else {
          unawaited(audioEngine.play());
        }
      case AudioControlAction.seek:
        final Millis? pos = cmd.position;
        if (pos != null) {
          unawaited(audioEngine.seek(pos));
        }
      case AudioControlAction.setSpeed:
        final double? speed = cmd.speed;
        if (speed != null) {
          unawaited(audioEngine.setSpeed(speed));
        }
    }
  }

  /// The AI grading prompt for the attempt currently on screen.
  ///
  /// Rebuilt from the live state and the current answer keys on every call, so
  /// the score the prompt carries is the score the screen renders.
  GradingReport? currentReport() {
    final ExamController? controller = _examController;
    final ExamState? state = controller?.state;
    final ExamPaper? paper = state?.paper;
    if (controller == null || state == null || paper == null) {
      return null;
    }
    return buildReport(
      paper: paper,
      state: state,
      hasAudio: controller.hasAudio,
      userKeys: _activeUserKeys,
    );
  }

  /// The AI grading prompt for a stored attempt, graded against the current
  /// answer keys of its paper.
  Future<GradingReport> reportForAttempt(AttemptRecord record) async {
    return (await attemptView(record)).report;
  }

  /// Everything one stored attempt renders, graded against the paper's current
  /// answer keys.
  ///
  /// The history row and the copied prompt both read this, so the number the
  /// list shows is the number the prompt carries. The stored grade is only a
  /// fallback: it is the score frozen at submit, and an edited answer key makes
  /// it stale.
  Future<AttemptView> attemptView(AttemptRecord record) async {
    final ExamPaper paper = await assetSource.resolveFullPaper(record.paperId);
    final Map<QuestionNum, String> userKeys = await storage.loadUserKeys(
      record.paperId,
    );
    final ExamState state = ExamState(
      paper: paper,
      mode: record.mode,
      phase: GradedPhase(result: record.result),
      sectionElapsed: record.sectionElapsed,
      writingDraft: record.writingDraft,
      translationDraft: record.translationDraft,
      listeningAnswers: record.listeningAnswers,
      readingAnswers: record.readingAnswers,
    );
    final ReportScope scope = ReportScope.of(record.mode);
    final GradingReport report = buildReport(
      paper: paper,
      state: state,
      hasAudio: record.result.hasAudio,
      userKeys: userKeys,
      reportDate: record.submittedAt,
    );
    return AttemptView(
      report: report,
      scope: scope,
      scorecard: SectionScorecard.of(
        paper: paper,
        state: state,
        result: report.result,
        scope: scope,
        aiGrade: record.aiGrade,
      ),
    );
  }

  /// The attempt on screen as the results screen renders it.
  ///
  /// The report, its scope, and the composed scorecard come from one grade, so
  /// the numbers on screen and the copied prompt cannot disagree.
  AttemptView? currentAttemptView() {
    final ExamState? state = examState;
    final ExamPaper? paper = currentPaper;
    final GradingReport? report = currentReport();
    if (_disposed || state == null || paper == null || report == null) {
      return null;
    }
    final ReportScope scope = ReportScope.of(state.mode);
    return AttemptView(
      report: report,
      scope: scope,
      scorecard: SectionScorecard.of(
        paper: paper,
        state: state,
        result: report.result,
        scope: scope,
        aiGrade: _activeAiGrade,
      ),
    );
  }

  /// Parses a pasted AI reply and applies its scores to the attempt on screen.
  ///
  /// A reply the parser rejects changes nothing: the attempt keeps its awaiting
  /// state, no score is invented, and the rejection goes back to the screen to
  /// show next to the paste box.
  Future<AiGradeParseResult> applyAiGrade(String reply) async {
    final ExamState? state = examState;
    final ExamPaper? paper = state?.paper;
    if (_disposed || state == null || paper == null) {
      return const AiGradeRejected(reason: AiGradeRejection.blockMissing);
    }
    final ReportScope scope = ReportScope.of(state.mode);
    if (!scope.hasSubjective) {
      return const AiGradeRejected(reason: AiGradeRejection.blockMissing);
    }
    final AiGradeParseResult parsed = AiGradeParser.parse(
      reply,
      scope: scope,
      expectedSchema: paper.profile.aiSchema,
    );
    if (parsed is AiGradeRejected) {
      return parsed;
    }
    final AiGrade grade = (parsed as AiGradeAccepted).grade;
    _activeAiGrade = grade;
    _activeAiReply = reply;

    final String? attemptId = _activeAttemptId;
    AttemptRecord? updated;
    if (attemptId != null) {
      final int index = _attempts.indexWhere(
        (AttemptRecord attempt) => attempt.id == attemptId,
      );
      if (index >= 0) {
        updated = _attempts[index].withAiGrade(grade: grade, reply: reply);
        final List<AttemptRecord> next = List<AttemptRecord>.of(_attempts);
        next[index] = updated;
        _attempts = List<AttemptRecord>.unmodifiable(next);
      }
    }
    notifyListeners();
    if (updated != null) {
      unawaited(_persistAiGrade(updated));
    }
    return parsed;
  }

  Future<void> _persistAiGrade(AttemptRecord record) async {
    try {
      await _enqueuePersistence(() => storage.saveAttempt(record));
    } catch (error) {
      if (!_disposed) {
        _errorMessage = strings.failedToSaveAttempt(error);
        notifyListeners();
      }
    }
  }

  /// Live views of stored attempts, keyed by attempt id, for the history list.
  ///
  /// A stored attempt keeps the grade frozen at submit, so the list regrades
  /// each row once and reuses the result until the stored set changes. A key
  /// edit rebuilds the list because the caller recomputes on notify.
  Future<Map<String, AttemptView>> attemptViews(
    List<AttemptRecord> records,
  ) async {
    final Map<String, AttemptView> views = <String, AttemptView>{};
    for (final AttemptRecord record in records) {
      try {
        views[record.id] = await attemptView(record);
      } on Object {
        // A paper that no longer resolves keeps the frozen grade rather than
        // dropping the row; the copy path reports the failure on its own.
        continue;
      }
    }
    return views;
  }

  /// Grades an attempt against the current answer keys and assembles its prompt.
  ///
  /// [state] carries the answers, drafts, mode, and elapsed time; [paper] is the
  /// paper they belong to. Every prompt surface reads the returned object, so no
  /// screen shows a grade the prompt does not carry.
  GradingReport buildReport({
    required ExamPaper paper,
    required ExamState state,
    required bool hasAudio,
    required Map<QuestionNum, String> userKeys,
    DateTime? reportDate,
  }) {
    final GradingResult result = _grade(
      paper: paper,
      state: state,
      hasAudio: hasAudio,
      userKeys: userKeys,
    );
    return GradingReport(
      fileName: _safeFileName('${paper.summary.id.value}_report.md'),
      markdown: MarkdownReportBuilder.build(
        paper: paper,
        state: state,
        result: result,
        reportDate: reportDate,
      ),
      result: result,
    );
  }

  GradingResult _grade({
    required ExamPaper paper,
    required ExamState state,
    required bool hasAudio,
    required Map<QuestionNum, String> userKeys,
  }) {
    final _UserKeySplit keys = _splitUserKeys(paper, userKeys);
    return ExamGrader.grade(
      paper: paper,
      listeningAnswers: state.listeningAnswers,
      readingAnswers: state.readingAnswers,
      hasAudio: hasAudio,
      userListeningKeys: keys.listening,
      userReadingKeys: keys.reading,
    );
  }

  static bool _shouldPersistImmediately(ExamCommand cmd) {
    return switch (cmd) {
      PickOption() ||
      ClearQuestionAnswer() ||
      ClearAllReadingSubSection() ||
      UpdateDraftText() ||
      JumpToSection() ||
      SwitchReadingSubType() ||
      SelectQuestion() ||
      StepQuestion() ||
      SelectClozeBlank() ||
      SelectCarefulPassage() ||
      ToggleFlag() ||
      ToggleEliminate() ||
      RevealPracticeAnswer() ||
      TogglePauseVeil() ||
      SubmitAttempt() => true,
      TickElapsed() || AudioControl() => false,
    };
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    ++_sessionEpoch;
    ++_audioFetchEpoch;
    _isFetchingAudio = false;
    _audioFetchPaperId = null;
    _tickerTimer?.cancel();
    _tickerTimer = null;
    _completeActiveFetch();
    unawaited(_audioStateSub?.cancel());
    _audioStateSub = null;
    unawaited(_audioFetchSub?.cancel());
    _audioFetchSub = null;
    unawaited(_examStateSub?.cancel());
    _examStateSub = null;
    unawaited(_examEventSub?.cancel());
    _examEventSub = null;
    _examController?.dispose();
    _examController = null;
    unawaited(audioEngine.dispose());
    super.dispose();
  }
}

final class GradingReport {
  const GradingReport({
    required this.fileName,
    required this.markdown,
    required this.result,
  });

  final String fileName;
  final String markdown;
  final GradingResult result;
}

/// One stored attempt as the history list and the prompt both render it.
final class AttemptView {
  const AttemptView({
    required this.report,
    required this.scope,
    required this.scorecard,
  });

  final GradingReport report;
  final ReportScope scope;
  final SectionScorecard scorecard;
}

final class _UserKeySplit {
  const _UserKeySplit({required this.listening, required this.reading});

  final Map<QuestionNum, String> listening;
  final Map<QuestionNum, String> reading;
}
