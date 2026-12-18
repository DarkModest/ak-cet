import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:cet_core/cet_core.dart';
import 'package:media_kit/media_kit.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// [AudioEnginePort] implementation backed by `media_kit`, `audio_session`,
/// and `wakelock_plus`.
final class MediaKitAudioEngine implements AudioEnginePort {
  MediaKitAudioEngine({
    Player? player,
    this.enableSystemIntegration = true,
  }) : _player = player {
    if (player != null) {
      _attachPlayerListeners(player);
    }
  }

  final bool enableSystemIntegration;
  final StreamController<AudioPlaybackState> _stateController =
      StreamController<AudioPlaybackState>.broadcast();

  Player? _player;
  AudioSession? _audioSession;
  Future<void>? _systemInitFuture;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<double>? _rateSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _becomingNoisySub;

  AudioPlaybackState _state = const AudioPlaybackState(
    status: AudioPlaybackStatus.idle,
  );
  String? _sourcePath;
  String? _lastError;
  Millis _position = const Millis(0);
  Millis _duration = const Millis(0);
  double _speed = 1.0;
  bool _playing = false;
  bool _completed = false;
  bool _buffering = false;
  bool _isLoadingFile = false;
  bool _wakelockEnabled = false;
  bool _pausedByInterruption = false;
  bool _disposed = false;

  @override
  Stream<AudioPlaybackState> get stateStream => _stateController.stream;

  @override
  AudioPlaybackState get currentState => _state;

  Player _ensurePlayer() {
    final Player? existing = _player;
    if (existing != null) {
      return existing;
    }
    final Player created = Player();
    _player = created;
    _attachPlayerListeners(created);
    return created;
  }

  void _attachPlayerListeners(Player player) {
    _playingSub = player.stream.playing.listen((bool playing) {
      _playing = playing;
      if (playing) {
        _isLoadingFile = false;
        _completed = false;
      }
      _syncWakelock(shouldKeepAwake: playing);
      _emitComputedState();
    });

    _completedSub = player.stream.completed.listen((bool completed) {
      _completed = completed;
      if (completed) {
        _isLoadingFile = false;
        _playing = false;
        _syncWakelock(shouldKeepAwake: false);
      }
      _emitComputedState();
    });

    _positionSub = player.stream.position.listen((Duration position) {
      final int ms = position.inMilliseconds;
      _position = Millis(ms < 0 ? 0 : ms);
      _emitComputedState();
    });

    _durationSub = player.stream.duration.listen((Duration duration) {
      final int ms = duration.inMilliseconds;
      _duration = Millis(ms < 0 ? 0 : ms);
      if (ms > 0) {
        _isLoadingFile = false;
      }
      _emitComputedState();
    });

    _rateSub = player.stream.rate.listen((double rate) {
      _speed = rate;
      _emitComputedState();
    });

    _bufferingSub = player.stream.buffering.listen((bool buffering) {
      _buffering = buffering;
      _emitComputedState();
    });

    _errorSub = player.stream.error.listen((String message) {
      if (message.isEmpty) {
        return;
      }
      _lastError = message;
      _isLoadingFile = false;
      _playing = false;
      _syncWakelock(shouldKeepAwake: false);
      _emitComputedState();
    });
  }

  Future<void> _ensureSystemIntegration() {
    if (!enableSystemIntegration || _disposed) {
      return Future<void>.value();
    }
    return _systemInitFuture ??= _initSystemIntegration();
  }

  Future<void> _initSystemIntegration() async {
    try {
      final AudioSession session = await AudioSession.instance;
      if (_disposed) {
        return;
      }
      _audioSession = session;
      await session.configure(const AudioSessionConfiguration.speech());
      if (_disposed) {
        return;
      }

      _interruptionSub = session.interruptionEventStream.listen(
        _handleInterruption,
      );
      _becomingNoisySub = session.becomingNoisyEventStream.listen(
        (_) {
          if (_state.status == AudioPlaybackStatus.playing) {
            _pausedByInterruption = false;
            unawaited(pause());
          }
        },
      );
    } catch (_) {
      // Ignore audio_session initialization failures on headless/unsupported hosts.
    }
  }

  void _handleInterruption(AudioInterruptionEvent event) {
    if (_disposed) {
      return;
    }
    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.pause:
        case AudioInterruptionType.unknown:
          if (_state.status == AudioPlaybackStatus.playing) {
            _pausedByInterruption = true;
            unawaited(_pauseInternal(resetInterruptionFlag: false));
          }
        case AudioInterruptionType.duck:
          break;
      }
      return;
    }

    if (_pausedByInterruption && event.type == AudioInterruptionType.pause) {
      _pausedByInterruption = false;
      unawaited(play());
    } else {
      _pausedByInterruption = false;
    }
  }

  void _syncWakelock({required bool shouldKeepAwake}) {
    if (!enableSystemIntegration || _disposed) {
      return;
    }
    if (_wakelockEnabled == shouldKeepAwake) {
      return;
    }
    _wakelockEnabled = shouldKeepAwake;
    unawaited(_applyWakelock(shouldKeepAwake));
  }

  Future<void> _applyWakelock(bool enable) async {
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore wakelock platform errors in headless or unsupported environments.
    }
  }

  AudioPlaybackStatus _computeStatus() {
    if (_lastError != null) {
      return AudioPlaybackStatus.error;
    }
    if (_completed && !_playing) {
      return AudioPlaybackStatus.completed;
    }
    if (_isLoadingFile || (_buffering && _sourcePath != null && !_playing)) {
      return AudioPlaybackStatus.loading;
    }
    if (_playing && _sourcePath != null) {
      return AudioPlaybackStatus.playing;
    }
    if (_sourcePath != null) {
      return AudioPlaybackStatus.paused;
    }
    return AudioPlaybackStatus.idle;
  }

  void _emitComputedState() {
    if (_disposed) {
      return;
    }
    final AudioPlaybackState next = AudioPlaybackState(
      status: _computeStatus(),
      position: _position,
      duration: _duration,
      speed: _speed,
      sourcePath: _sourcePath,
      errorMessage: _lastError,
    );
    _state = next;
    _stateController.add(next);
  }

  @override
  Future<void> loadFile(String filePath) async {
    if (_disposed) {
      return;
    }
    await _ensureSystemIntegration();
    if (_disposed) {
      return;
    }

    _sourcePath = filePath;
    _lastError = null;
    _completed = false;
    _playing = false;
    _isLoadingFile = true;
    _position = const Millis(0);
    _duration = const Millis(0);
    _pausedByInterruption = false;
    _syncWakelock(shouldKeepAwake: false);
    _emitComputedState();

    final Player player = _ensurePlayer();
    try {
      await player.open(Media(filePath), play: false);
      if (_disposed) {
        return;
      }
      if (_speed != 1.0) {
        await player.setRate(_speed);
      }
      _isLoadingFile = false;
      _emitComputedState();
    } catch (error) {
      if (_disposed) {
        return;
      }
      _isLoadingFile = false;
      _lastError = error.toString();
      _syncWakelock(shouldKeepAwake: false);
      _emitComputedState();
    }
  }

  @override
  Future<void> play() async {
    if (_disposed || _sourcePath == null) {
      return;
    }
    _pausedByInterruption = false;
    await _ensureSystemIntegration();
    if (_disposed || _sourcePath == null) {
      return;
    }
    if (enableSystemIntegration) {
      try {
        await _audioSession?.setActive(true);
      } catch (_) {
        // Ignore audio_session activation errors on unsupported hosts.
      }
    }
    _lastError = null;
    _pausedByInterruption = false;
    final Player player = _ensurePlayer();
    try {
      await player.play();
    } catch (error) {
      if (_disposed) {
        return;
      }
      _playing = false;
      _lastError = error.toString();
      _syncWakelock(shouldKeepAwake: false);
      _emitComputedState();
    }
  }

  @override
  Future<void> pause() => _pauseInternal(resetInterruptionFlag: true);

  Future<void> _pauseInternal({required bool resetInterruptionFlag}) async {
    if (_disposed) {
      return;
    }
    if (resetInterruptionFlag) {
      _pausedByInterruption = false;
    }
    _syncWakelock(shouldKeepAwake: false);
    final Player? player = _player;
    if (player != null) {
      await player.pause();
    }
  }

  @override
  Future<void> seek(Millis position) async {
    if (_disposed) {
      return;
    }
    final int clampedMs = position.value < 0 ? 0 : position.value;
    final Player player = _ensurePlayer();
    await player.seek(Duration(milliseconds: clampedMs));
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (_disposed) {
      return;
    }
    _speed = speed;
    final Player? player = _player;
    if (player != null) {
      await player.setRate(speed);
    } else {
      _emitComputedState();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;

    await _playingSub?.cancel();
    await _completedSub?.cancel();
    await _positionSub?.cancel();
    await _durationSub?.cancel();
    await _rateSub?.cancel();
    await _bufferingSub?.cancel();
    await _errorSub?.cancel();
    await _interruptionSub?.cancel();
    await _becomingNoisySub?.cancel();

    if (enableSystemIntegration && _wakelockEnabled) {
      _wakelockEnabled = false;
      await _applyWakelock(false);
    }
    if (enableSystemIntegration) {
      try {
        await _audioSession?.setActive(false);
      } catch (_) {
        // Ignore audio_session deactivation errors.
      }
    }

    await _player?.dispose();
    await _stateController.close();
  }
}
