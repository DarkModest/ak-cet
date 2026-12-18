import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ak_cet4/adapters/audio/bili_audio_fetcher.dart';
import 'package:ak_cet4/adapters/audio/media_kit_audio_engine.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';

final class _CliOptions {
  const _CliOptions({
    required this.bvid,
    required this.page,
    required this.libmpvPath,
    required this.keepAudio,
  });

  final String bvid;
  final int page;
  final String? libmpvPath;
  final bool keepAudio;
}

final class _FetchSummary {
  const _FetchSummary({
    required this.localPath,
    required this.fileBytes,
    required this.ftypBrand,
    required this.progressEventCount,
    required this.lastReceivedBytes,
    required this.lastTotalBytes,
  });

  final String localPath;
  final int fileBytes;
  final String ftypBrand;
  final int progressEventCount;
  final int lastReceivedBytes;
  final int? lastTotalBytes;
}

final class _SeekCheckpoint {
  const _SeekCheckpoint({
    required this.targetMs,
    required this.observedMs,
  });

  final int targetMs;
  final int observedMs;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'targetMs': targetMs,
      'observedMs': observedMs,
    };
  }
}

final class _SpeedCheckpoint {
  const _SpeedCheckpoint({
    required this.targetSpeed,
    required this.observedSpeed,
  });

  final double targetSpeed;
  final double observedSpeed;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'targetSpeed': targetSpeed,
      'observedSpeed': observedSpeed,
    };
  }
}

final class _PlaybackReceipt {
  const _PlaybackReceipt({
    required this.bvid,
    required this.page,
    required this.localPath,
    required this.fileBytes,
    required this.ftypBrand,
    required this.progressEventCount,
    required this.durationMs,
    required this.seekCheckpoints,
    required this.speedCheckpoints,
    required this.finalStatus,
  });

  final String bvid;
  final int page;
  final String localPath;
  final int fileBytes;
  final String ftypBrand;
  final int progressEventCount;
  final int durationMs;
  final List<_SeekCheckpoint> seekCheckpoints;
  final List<_SpeedCheckpoint> speedCheckpoints;
  final String finalStatus;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'bvid': bvid,
      'page': page,
      'localPath': localPath,
      'fileBytes': fileBytes,
      'ftypBrand': ftypBrand,
      'progressEventCount': progressEventCount,
      'durationMs': durationMs,
      'seekCheckpoints': seekCheckpoints
          .map((_SeekCheckpoint item) => item.toJson())
          .toList(growable: false),
      'speedCheckpoints': speedCheckpoints
          .map((_SpeedCheckpoint item) => item.toJson())
          .toList(growable: false),
      'finalStatus': finalStatus,
    };
  }
}

String? _nonEmpty(String? value) {
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}

_CliOptions _parseArgs(List<String> args) {
  String bvid = 'BV1oP411X7gX';
  int page = 2;
  String? libmpvPath = _nonEmpty(Platform.environment['LIBMPV_PATH']);
  bool keepAudio = false;

  for (final String arg in args) {
    if (arg == '--keep-audio') {
      keepAudio = true;
      continue;
    }
    if (arg.startsWith('--bvid=')) {
      final String value = arg.substring('--bvid='.length).trim();
      if (value.isEmpty) {
        throw const FormatException('--bvid must not be empty');
      }
      bvid = value;
      continue;
    }
    if (arg.startsWith('--page=')) {
      final String rawPage = arg.substring('--page='.length).trim();
      final int? parsedPage = int.tryParse(rawPage);
      if (parsedPage == null || parsedPage <= 0) {
        throw FormatException('Invalid --page value: "$rawPage"');
      }
      page = parsedPage;
      continue;
    }
    if (arg.startsWith('--libmpv=')) {
      libmpvPath = _nonEmpty(arg.substring('--libmpv='.length).trim());
      continue;
    }
    throw FormatException('Unsupported argument: "$arg"');
  }

  return _CliOptions(
    bvid: bvid,
    page: page,
    libmpvPath: libmpvPath,
    keepAudio: keepAudio,
  );
}

Future<({int fileBytes, String ftypBrand})> _inspectIsoBmffFtyp(
  String filePath,
) async {
  final File file = File(filePath);
  if (!await file.exists()) {
    throw StateError('Fetched audio file does not exist: $filePath');
  }
  final int fileBytes = await file.length();
  if (fileBytes <= 0) {
    throw StateError('Fetched audio file is empty: $filePath');
  }

  final RandomAccessFile raf = await file.open(mode: FileMode.read);
  final Uint8List header;
  try {
    header = await raf.read(16);
  } finally {
    await raf.close();
  }

  if (header.length < 16) {
    throw StateError(
      'Audio file is shorter than 16 bytes (${header.length} bytes): '
      '$filePath',
    );
  }

  final String boxType = ascii.decode(
    header.sublist(4, 8),
    allowInvalid: true,
  );
  if (boxType != 'ftyp') {
    throw StateError(
      'Expected ISO BMFF "ftyp" signature at bytes 4..8, got "$boxType"',
    );
  }

  final String ftypBrand = ascii.decode(
    header.sublist(8, 12),
    allowInvalid: true,
  );
  return (fileBytes: fileBytes, ftypBrand: ftypBrand);
}

Future<_FetchSummary> _fetchAndVerifyAudio({
  required String bvid,
  required int page,
  required Directory tempDir,
}) async {
  final BiliAudioFetcher fetcher = BiliAudioFetcher(
    cacheDirectoryProvider: () async => tempDir,
  );

  int progressEventCount = 0;
  int lastReceivedBytes = 0;
  int? lastTotalBytes;
  String? completedPath;

  await for (final AudioFetchEvent event in fetcher.fetchAudio(bvid, page)) {
    switch (event) {
      case AudioFetchProgress():
        progressEventCount += 1;
        lastReceivedBytes = event.receivedBytes;
        lastTotalBytes = event.totalBytes;
      case AudioFetchCompleted():
        completedPath = event.localPath;
      case AudioFetchFailed():
        throw StateError('Audio fetch failed: ${event.message}');
    }
  }

  if (completedPath == null) {
    throw StateError('Audio fetch ended without AudioFetchCompleted');
  }

  final ({int fileBytes, String ftypBrand}) inspected =
      await _inspectIsoBmffFtyp(completedPath);

  if (progressEventCount <= 0 || lastReceivedBytes <= 0) {
    throw StateError(
      'Expected progress events with received bytes > 0, got '
      'count=$progressEventCount lastReceivedBytes=$lastReceivedBytes',
    );
  }

  return _FetchSummary(
    localPath: completedPath,
    fileBytes: inspected.fileBytes,
    ftypBrand: inspected.ftypBrand,
    progressEventCount: progressEventCount,
    lastReceivedBytes: lastReceivedBytes,
    lastTotalBytes: lastTotalBytes,
  );
}

Future<AudioPlaybackState> _waitForState(
  AudioEnginePort engine,
  bool Function(AudioPlaybackState state) predicate, {
  required String label,
  Duration timeout = const Duration(seconds: 15),
}) async {
  final AudioPlaybackState initial = engine.currentState;
  if (initial.status == AudioPlaybackStatus.error) {
    throw StateError(
      'Audio engine error while waiting for $label: '
      '${initial.errorMessage ?? 'unknown error'}',
    );
  }
  if (predicate(initial)) {
    return initial;
  }

  final Completer<AudioPlaybackState> completer =
      Completer<AudioPlaybackState>();
  late final StreamSubscription<AudioPlaybackState> subscription;
  subscription = engine.stateStream.listen(
    (AudioPlaybackState state) {
      if (completer.isCompleted) {
        return;
      }
      if (state.status == AudioPlaybackStatus.error) {
        completer.completeError(
          StateError(
            'Audio engine error while waiting for $label: '
            '${state.errorMessage ?? 'unknown error'}',
          ),
        );
        return;
      }
      if (predicate(state)) {
        completer.complete(state);
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    },
    onDone: () {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('Audio engine state stream closed before $label'),
        );
      }
    },
  );

  try {
    return await completer.future.timeout(
      timeout,
      onTimeout: () => throw TimeoutException(
        'Timed out after ${timeout.inSeconds}s waiting for $label '
        '(status=${engine.currentState.status.name}, '
        'positionMs=${engine.currentState.position.value}, '
        'durationMs=${engine.currentState.duration.value}, '
        'speed=${engine.currentState.speed})',
        timeout,
      ),
    );
  } finally {
    await subscription.cancel();
  }
}

Future<void> runVerifyBiliPlayback(List<String> args) async {
  Directory? tempDir;
  MediaKitAudioEngine? engine;
  bool keepAudio = false;

  try {
    final _CliOptions options = _parseArgs(args);
    keepAudio = options.keepAudio;
    tempDir = await Directory.systemTemp.createTemp('ak_cet4_verify_bili_');

    final _FetchSummary fetchSummary = await _fetchAndVerifyAudio(
      bvid: options.bvid,
      page: options.page,
      tempDir: tempDir,
    );

    MediaKit.ensureInitialized(libmpv: options.libmpvPath);
    final MediaKitAudioEngine activeEngine = MediaKitAudioEngine(
      enableSystemIntegration: false,
    );
    engine = activeEngine;

    await activeEngine.loadFile(fetchSummary.localPath);
    final AudioPlaybackState loadedState = await _waitForState(
      activeEngine,
      (AudioPlaybackState s) => s.duration.value > 0,
      label: 'duration > 0',
      timeout: const Duration(seconds: 15),
    );

    await activeEngine.play();
    await _waitForState(
      activeEngine,
      (AudioPlaybackState s) =>
          s.status == AudioPlaybackStatus.playing || s.position.value > 0,
      label: 'playing or position > 0',
    );

    final List<_SeekCheckpoint> seekCheckpoints = <_SeekCheckpoint>[];

    await activeEngine.seek(const Millis(30000));
    final AudioPlaybackState seek30 = await _waitForState(
      activeEngine,
      (AudioPlaybackState s) => s.position.value >= 25000,
      label: 'seek 30000ms -> >=25000ms',
    );
    seekCheckpoints.add(
      _SeekCheckpoint(
        targetMs: 30000,
        observedMs: seek30.position.value,
      ),
    );

    await activeEngine.seek(const Millis(120000));
    final AudioPlaybackState seek120 = await _waitForState(
      activeEngine,
      (AudioPlaybackState s) => s.position.value >= 115000,
      label: 'seek 120000ms -> >=115000ms',
    );
    seekCheckpoints.add(
      _SeekCheckpoint(
        targetMs: 120000,
        observedMs: seek120.position.value,
      ),
    );

    await activeEngine.seek(const Millis(115000));
    final AudioPlaybackState seek115 = await _waitForState(
      activeEngine,
      (AudioPlaybackState s) =>
          s.position.value >= 110000 && s.position.value <= 118500,
      label: 'seek 115000ms -> [110000, 118500]',
    );
    seekCheckpoints.add(
      _SeekCheckpoint(
        targetMs: 115000,
        observedMs: seek115.position.value,
      ),
    );

    final List<_SpeedCheckpoint> speedCheckpoints = <_SpeedCheckpoint>[];
    for (final double targetSpeed in <double>[0.8, 1.2, 1.0]) {
      await activeEngine.setSpeed(targetSpeed);
      final AudioPlaybackState speedState = await _waitForState(
        activeEngine,
        (AudioPlaybackState s) => (s.speed - targetSpeed).abs() <= 0.05,
        label: 'speed $targetSpeed',
      );
      speedCheckpoints.add(
        _SpeedCheckpoint(
          targetSpeed: targetSpeed,
          observedSpeed: speedState.speed,
        ),
      );
    }

    await activeEngine.pause();
    final AudioPlaybackState pausedState = await _waitForState(
      activeEngine,
      (AudioPlaybackState s) => s.status == AudioPlaybackStatus.paused,
      label: 'paused status',
    );

    final _PlaybackReceipt receipt = _PlaybackReceipt(
      bvid: options.bvid,
      page: options.page,
      localPath: fetchSummary.localPath,
      fileBytes: fetchSummary.fileBytes,
      ftypBrand: fetchSummary.ftypBrand,
      progressEventCount: fetchSummary.progressEventCount,
      durationMs: loadedState.duration.value,
      seekCheckpoints: seekCheckpoints,
      speedCheckpoints: speedCheckpoints,
      finalStatus: pausedState.status.name,
    );

    // ignore: avoid_print
    print(
      const JsonEncoder.withIndent('  ').convert(receipt.toJson()),
    );
  } finally {
    if (engine != null) {
      await engine.dispose();
    }
    if (!keepAudio && tempDir != null && await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  }
}

void main() {
  test('live BV1oP411X7gX P2 fetch and MediaKitAudioEngine seek/speed',
      () async {
    HttpOverrides.global = null;
    final List<String> args = <String>[
      if (_nonEmpty(Platform.environment['BILI_BVID']) case final String bvid)
        '--bvid=$bvid',
      if (_nonEmpty(Platform.environment['BILI_PAGE']) case final String page)
        '--page=$page',
      if (_nonEmpty(Platform.environment['LIBMPV_PATH'])
          case final String libmpv)
        '--libmpv=$libmpv',
      if (Platform.environment['KEEP_AUDIO'] == '1') '--keep-audio',
    ];
    await runVerifyBiliPlayback(args);
  });
}
