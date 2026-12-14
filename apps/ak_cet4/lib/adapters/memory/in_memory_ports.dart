import 'dart:async';

import 'package:cet4_core/cet4_core.dart';

class InMemoryAppStoragePort implements AppStoragePort {
  InMemoryAppStoragePort({
    UserPreferences initialPreferences = const UserPreferences(),
  }) : _prefs = initialPreferences;

  final Map<PaperId, ActiveSessionSnapshot> _sessions =
      <PaperId, ActiveSessionSnapshot>{};
  final List<AttemptRecord> _attempts = <AttemptRecord>[];
  final Map<String, MistakeEntry> _mistakes = <String, MistakeEntry>{};
  UserPreferences _prefs;
  final Map<PaperId, Map<QuestionNum, String>> _userKeys =
      <PaperId, Map<QuestionNum, String>>{};

  @override
  Future<ActiveSessionSnapshot?> loadActiveSession(PaperId paperId) async {
    return _sessions[paperId];
  }

  @override
  Future<void> saveActiveSession(ActiveSessionSnapshot snapshot) async {
    _sessions[snapshot.paperId] = snapshot;
  }

  @override
  Future<void> clearActiveSession(PaperId paperId) async {
    _sessions.remove(paperId);
  }

  @override
  Future<List<AttemptRecord>> listAttempts({PaperId? paperId}) async {
    final Iterable<AttemptRecord> filtered = paperId == null
        ? _attempts
        : _attempts.where((AttemptRecord a) => a.paperId == paperId);
    final List<AttemptRecord> sorted = filtered.toList()
      ..sort(
        (AttemptRecord a, AttemptRecord b) =>
            b.submittedAt.compareTo(a.submittedAt),
      );
    return List<AttemptRecord>.unmodifiable(sorted);
  }

  @override
  Future<void> saveAttempt(AttemptRecord attempt) async {
    _attempts.removeWhere((AttemptRecord a) => a.id == attempt.id);
    _attempts.add(attempt);
  }

  @override
  Future<void> saveAttemptAndClearActiveSession(
    AttemptRecord attempt,
    PaperId paperId,
  ) async {
    await saveAttempt(attempt);
    await clearActiveSession(paperId);
  }

  @override
  Future<List<MistakeEntry>> listMistakes({PaperId? paperId}) async {
    final Iterable<MistakeEntry> filtered = paperId == null
        ? _mistakes.values
        : _mistakes.values.where((MistakeEntry m) => m.paperId == paperId);
    final List<MistakeEntry> sorted = filtered.toList()
      ..sort(
        (MistakeEntry a, MistakeEntry b) =>
            b.recordedAt.compareTo(a.recordedAt),
      );
    return List<MistakeEntry>.unmodifiable(sorted);
  }

  @override
  Future<void> upsertMistake(MistakeEntry entry) async {
    _mistakes[entry.id] = entry;
  }

  @override
  Future<void> setMistakeMastered(String mistakeId, bool mastered) async {
    final MistakeEntry? existing = _mistakes[mistakeId];
    if (existing == null) {
      return;
    }
    _mistakes[mistakeId] = MistakeEntry(
      id: existing.id,
      paperId: existing.paperId,
      section: existing.section,
      questionNum: existing.questionNum,
      userAnswer: existing.userAnswer,
      correctAnswer: existing.correctAnswer,
      recordedAt: existing.recordedAt,
      wrongCount: existing.wrongCount,
      mastered: mastered,
    );
  }

  @override
  Future<UserPreferences> loadPreferences() async => _prefs;

  @override
  Future<void> savePreferences(UserPreferences prefs) async {
    _prefs = prefs;
  }

  @override
  Future<Map<QuestionNum, String>> loadUserKeys(PaperId paperId) async {
    final Map<QuestionNum, String>? keys = _userKeys[paperId];
    if (keys == null) {
      return const <QuestionNum, String>{};
    }
    return Map<QuestionNum, String>.unmodifiable(keys);
  }

  @override
  Future<void> saveUserKeys(
    PaperId paperId,
    Map<QuestionNum, String> keys,
  ) async {
    _userKeys[paperId] = Map<QuestionNum, String>.unmodifiable(keys);
  }
}

final class InMemoryBiliAudioFetcherPort implements BiliAudioFetcherPort {
  InMemoryBiliAudioFetcherPort({
    Map<String, String> cachedPaths = const <String, String>{},
    this.failureMessage,
  }) : _cachedPaths = Map<String, String>.of(cachedPaths);

  final Map<String, String> _cachedPaths;
  final String? failureMessage;

  static String _cacheKey(String bvid, int page) => '$bvid:$page';

  @override
  Future<String?> cachedAudioPath(String bvid, int page) async {
    return _cachedPaths[_cacheKey(bvid, page)];
  }

  @override
  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  }) async* {
    final String? error = failureMessage;
    if (error != null) {
      yield AudioFetchFailed(message: error);
      return;
    }
    yield const AudioFetchProgress(receivedBytes: 512, totalBytes: 1024);
    yield const AudioFetchProgress(receivedBytes: 1024, totalBytes: 1024);
    final String path =
        _cachedPaths[_cacheKey(bvid, page)] ??
        'memory://audio/$bvid/p$page.m4a';
    _cachedPaths[_cacheKey(bvid, page)] = path;
    yield AudioFetchCompleted(localPath: path);
  }
}

final class InMemoryAudioEnginePort implements AudioEnginePort {
  InMemoryAudioEnginePort({this.defaultDuration = const Millis(1500000)});

  final Millis defaultDuration;
  final StreamController<AudioPlaybackState> _stateController =
      StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _state = const AudioPlaybackState(
    status: AudioPlaybackStatus.idle,
  );
  bool _disposed = false;

  @override
  Stream<AudioPlaybackState> get stateStream => _stateController.stream;

  @override
  AudioPlaybackState get currentState => _state;

  void emitState(AudioPlaybackState next) {
    if (_disposed) {
      return;
    }
    _state = next;
    _stateController.add(next);
  }

  @override
  Future<void> loadFile(String filePath) async {
    emitState(
      AudioPlaybackState(
        status: AudioPlaybackStatus.paused,
        position: const Millis(0),
        duration: defaultDuration,
        speed: _state.speed,
        sourcePath: filePath,
      ),
    );
  }

  @override
  Future<void> play() async {
    emitState(
      AudioPlaybackState(
        status: AudioPlaybackStatus.playing,
        position: _state.position,
        duration: _state.duration,
        speed: _state.speed,
        sourcePath: _state.sourcePath,
      ),
    );
  }

  @override
  Future<void> pause() async {
    emitState(
      AudioPlaybackState(
        status: AudioPlaybackStatus.paused,
        position: _state.position,
        duration: _state.duration,
        speed: _state.speed,
        sourcePath: _state.sourcePath,
      ),
    );
  }

  @override
  Future<void> seek(Millis position) async {
    final int maxMs = _state.duration.value;
    final int clamped = maxMs > 0
        ? position.value.clamp(0, maxMs)
        : position.value.clamp(0, 0);
    emitState(
      AudioPlaybackState(
        status: _state.status,
        position: Millis(clamped),
        duration: _state.duration,
        speed: _state.speed,
        sourcePath: _state.sourcePath,
      ),
    );
  }

  @override
  Future<void> setSpeed(double speed) async {
    emitState(
      AudioPlaybackState(
        status: _state.status,
        position: _state.position,
        duration: _state.duration,
        speed: speed,
        sourcePath: _state.sourcePath,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _stateController.close();
  }
}

final class InMemoryExportPort implements ExportPort {
  String? lastMarkdownFileName;
  String? lastMarkdownContent;
  String? lastJsonFileName;
  String? lastJsonContent;
  String? lastCopiedText;
  ExportOutcome? nextOutcome;

  @override
  Future<ExportOutcome> exportMarkdown({
    required String suggestedFileName,
    required String content,
  }) async {
    lastMarkdownFileName = suggestedFileName;
    lastMarkdownContent = content;
    return nextOutcome ?? ExportSaved(location: 'memory://$suggestedFileName');
  }

  @override
  Future<ExportOutcome> exportJson({
    required String suggestedFileName,
    required String content,
  }) async {
    lastJsonFileName = suggestedFileName;
    lastJsonContent = content;
    return nextOutcome ?? ExportSaved(location: 'memory://$suggestedFileName');
  }

  @override
  Future<void> copyToClipboard(String text) async {
    lastCopiedText = text;
  }
}
