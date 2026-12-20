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
  int _loadGeneration = 0;
  int _playGeneration = 0;
  Future<void> _wakelockQueue = Future<void>.value();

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
      if (_disposed) {
        return;
      }
      _playing = playing;
      if (playing) {
        _isLoadingFile = false;
        _completed = false;
      }
      _syncWakelock(shouldKeepAwake: playing);
      _emitComputedState();
    });

    _completedSub = player.stream.completed.listen((bool completed) {
      if (_disposed) {
        return;
      }
      _completed = completed;
      if (completed) {
        _isLoadingFile = false;
        _playing = false;
        _syncWakelock(shouldKeepAwake: false);
      }
      _emitComputedState();
    });

    _positionSub = player.stream.position.listen((Duration position) {
      if (_disposed) {
        return;
      }
      final int ms = position.inMilliseconds;
      _position = Millis(ms < 0 ? 0 : ms);
      _emitComputedState();
    });

    _durationSub = player.stream.duration.listen((Duration duration) {
      if (_disposed) {
        return;
      }
      final int ms = duration.inMilliseconds;
      _duration = Millis(ms < 0 ? 0 : ms);
      if (ms > 0) {
        _isLoadingFile = false;
      }
      _emitComputedState();
    });

    _rateSub = player.stream.rate.listen((double rate) {
      if (_disposed) {
        return;
      }
      _speed = rate;
      _emitComputedState();
    });

    _bufferingSub = player.stream.buffering.listen((bool buffering) {
      if (_disposed) {
        return;
      }
      _buffering = buffering;
      _emitComputedState();
    });

    _errorSub = player.stream.error.listen((String message) {
      if (_disposed || message.isEmpty) {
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
          if (!_disposed && _state.status == AudioPlaybackStatus.playing) {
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
    _wakelockQueue = _wakelockQueue.then((_) async {
      if (_disposed || _wakelockEnabled == shouldKeepAwake) {
        return;
      }
      final bool ok = await _applyWakelock(shouldKeepAwake);
      if (ok && !_disposed) {
        _wakelockEnabled = shouldKeepAwake;
      }
    });
    unawaited(_wakelockQueue);
  }

  Future<bool> _applyWakelock(bool enable) async {
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
      return true;
    } catch (_) {
      // Ignore wakelock platform errors in headless or unsupported environments.
      return false;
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
    final int loadGen = ++_loadGeneration;
    ++_playGeneration;
    await _ensureSystemIntegration();
    if (_disposed || loadGen != _loadGeneration) {
      return;
    }

    _sourcePath = filePath;
    _lastError = null;
    _completed = false;
    _playing = false;
    _buffering = false;
    _isLoadingFile = true;
    _position = const Millis(0);
    _duration = const Millis(0);
    _pausedByInterruption = false;
    _syncWakelock(shouldKeepAwake: false);
    _emitComputedState();

    final Player player = _ensurePlayer();
    try {
      await player.open(Media(filePath), play: false);
      if (_disposed || loadGen != _loadGeneration) {
        return;
      }
      if (_speed != 1.0) {
        await player.setRate(_speed);
        if (_disposed || loadGen != _loadGeneration) {
          return;
        }
      }
      _isLoadingFile = false;
      _emitComputedState();
    } catch (error) {
      if (_disposed || loadGen != _loadGeneration) {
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
    final int playGen = ++_playGeneration;
    _pausedByInterruption = false;
    await _ensureSystemIntegration();
    if (_disposed || playGen != _playGeneration || _sourcePath == null) {
      return;
    }
    if (enableSystemIntegration) {
      try {
        await _audioSession?.setActive(true);
      } catch (_) {
        // Ignore audio_session activation errors on unsupported hosts.
      }
      if (_disposed || playGen != _playGeneration || _sourcePath == null) {
        return;
      }
    }
    _lastError = null;
    _pausedByInterruption = false;
    final Player player = _ensurePlayer();
    try {
      await player.play();
    } catch (error) {
      if (_disposed || playGen != _playGeneration) {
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
    ++_playGeneration;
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
    if (_disposed || _sourcePath == null || _isLoadingFile) {
      return;
    }
    final int clampedMs = position.value < 0 ? 0 : position.value;
    final Player player = _ensurePlayer();
    try {
      await player.seek(Duration(milliseconds: clampedMs));
    } catch (error) {
      if (!_disposed) {
        _lastError = error.toString();
        _emitComputedState();
      }
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (_disposed) {
      return;
    }
    final Player? player = _player;
    if (player != null) {
      try {
        await player.setRate(speed);
        if (!_disposed) {
          _speed = speed;
          _emitComputedState();
        }
      } catch (error) {
        if (!_disposed) {
          _lastError = error.toString();
          _emitComputedState();
        }
      }
    } else {
      _speed = speed;
      _emitComputedState();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    ++_loadGeneration;
    ++_playGeneration;

    await _playingSub?.cancel();
    await _completedSub?.cancel();
    await _positionSub?.cancel();
    await _durationSub?.cancel();
    await _rateSub?.cancel();
    await _bufferingSub?.cancel();
    await _errorSub?.cancel();
    await _interruptionSub?.cancel();
    await _becomingNoisySub?.cancel();

    if (enableSystemIntegration) {
      await _wakelockQueue;
      if (_wakelockEnabled) {
        final bool disabled = await _applyWakelock(false);
        if (disabled) {
          _wakelockEnabled = false;
        }
      }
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
