import '../model/models.dart';
import 'port_models.dart';

export 'port_models.dart';

abstract interface class PaperAssetSource {
  Future<String> loadIndexJson();

  Future<String> loadPaperText(String relativePath);
}

abstract interface class AppStoragePort {
  Future<ActiveSessionSnapshot?> loadActiveSession(PaperId paperId);

  Future<void> saveActiveSession(ActiveSessionSnapshot snapshot);

  Future<void> clearActiveSession(PaperId paperId);

  Future<List<AttemptRecord>> listAttempts({PaperId? paperId});

  Future<void> saveAttempt(AttemptRecord attempt);

  /// Commits the attempt and clears its live snapshot atomically.
  Future<void> saveAttemptAndClearActiveSession(
    AttemptRecord attempt,
    PaperId paperId,
  );

  Future<List<MistakeEntry>> listMistakes({PaperId? paperId});

  Future<void> upsertMistake(MistakeEntry entry);

  Future<void> setMistakeMastered(String mistakeId, bool mastered);

  Future<UserPreferences> loadPreferences();

  Future<void> savePreferences(UserPreferences prefs);

  Future<Map<QuestionNum, String>> loadUserKeys(PaperId paperId);

  Future<void> saveUserKeys(PaperId paperId, Map<QuestionNum, String> keys);
}

abstract interface class BiliAudioFetcherPort {
  Future<String?> cachedAudioPath(String bvid, int page);

  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  });
}

abstract interface class AudioEnginePort {
  Stream<AudioPlaybackState> get stateStream;

  AudioPlaybackState get currentState;

  Future<void> loadFile(String filePath);

  Future<void> play();

  Future<void> pause();

  Future<void> seek(Millis position);

  Future<void> setSpeed(double speed);

  Future<void> dispose();
}

abstract interface class ExportPort {
  Future<ExportOutcome> exportMarkdown({
    required String suggestedFileName,
    required String content,
  });

  Future<ExportOutcome> exportJson({
    required String suggestedFileName,
    required String content,
  });

  Future<void> copyToClipboard(String text);
}
