import 'dart:async';

import '../model/models.dart';
import 'exam_reducer.dart';

final class ExamController {
  ExamController({
    ExamState initialState = const ExamState(),
    this.hasAudio = true,
    this.userListeningKeys = const <QuestionNum, String>{},
    this.userReadingKeys = const <QuestionNum, String>{},
  }) : _state = initialState;

  final bool hasAudio;
  final Map<QuestionNum, String> userListeningKeys;
  final Map<QuestionNum, String> userReadingKeys;

  ExamState _state;
  final StreamController<ExamState> _stateController =
      StreamController<ExamState>.broadcast();
  final StreamController<ExamEvent> _eventController =
      StreamController<ExamEvent>.broadcast();
  bool _disposed = false;

  ExamState get state => _state;

  ExamPhase get phase => _state.phase;

  Stream<ExamState> get stateStream => _stateController.stream;

  Stream<ExamEvent> get events => _eventController.stream;

  void dispatch(ExamCommand cmd) {
    if (_disposed) {
      return;
    }
    final ReduceOutput output = ExamReducer.reduce(
      _state,
      cmd,
      hasAudio: hasAudio,
      userListeningKeys: userListeningKeys,
      userReadingKeys: userReadingKeys,
    );
    final bool stateChanged = !identical(output.state, _state);
    _state = output.state;
    if (stateChanged) {
      _stateController.add(_state);
    }
    for (final ExamEvent event in output.events) {
      _eventController.add(event);
    }
  }

  void restore(ExamState restored) {
    if (_disposed) {
      return;
    }
    ExamState nextState = restored;
    final RunningPhase? running = switch (restored.phase) {
      final RunningPhase r => r,
      PausedVeilPhase(:final RunningPhase resumeTo) => resumeTo,
      _ => null,
    };
    if (running != null) {
      final int existingMs =
          restored.sectionElapsed[running.section]?.value ?? 0;
      if (running.elapsed.value > existingMs) {
        final Map<SectionKind, Millis> reconciled =
            Map<SectionKind, Millis>.of(restored.sectionElapsed)
              ..[running.section] = running.elapsed;
        nextState = restored.copyWith(
          sectionElapsed: Map<SectionKind, Millis>.unmodifiable(reconciled),
        );
      }
    }
    _state = nextState;
    _stateController.add(_state);
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    unawaited(_stateController.close());
    unawaited(_eventController.close());
  }
}
