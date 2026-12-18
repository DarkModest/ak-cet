import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet4_controller.dart';

class ExamShortcuts extends StatelessWidget {
  const ExamShortcuts({
    super.key,
    required this.controller,
    required this.child,
  });

  final AkCetController controller;
  final Widget child;

  static const List<(LogicalKeyboardKey, String)> _letterKeys =
      <(LogicalKeyboardKey, String)>[
    (LogicalKeyboardKey.keyA, 'A'),
    (LogicalKeyboardKey.keyB, 'B'),
    (LogicalKeyboardKey.keyC, 'C'),
    (LogicalKeyboardKey.keyD, 'D'),
    (LogicalKeyboardKey.keyE, 'E'),
    (LogicalKeyboardKey.keyF, 'F'),
    (LogicalKeyboardKey.keyG, 'G'),
    (LogicalKeyboardKey.keyH, 'H'),
    (LogicalKeyboardKey.keyI, 'I'),
    (LogicalKeyboardKey.keyJ, 'J'),
    (LogicalKeyboardKey.keyK, 'K'),
    (LogicalKeyboardKey.keyL, 'L'),
    (LogicalKeyboardKey.keyN, 'N'),
    (LogicalKeyboardKey.keyO, 'O'),
    (LogicalKeyboardKey.keyQ, 'Q'),
  ];

  static const List<(LogicalKeyboardKey, String)> _digitOptionKeys =
      <(LogicalKeyboardKey, String)>[
    (LogicalKeyboardKey.digit1, 'A'),
    (LogicalKeyboardKey.digit2, 'B'),
    (LogicalKeyboardKey.digit3, 'C'),
    (LogicalKeyboardKey.digit4, 'D'),
  ];

  static const List<(LogicalKeyboardKey, String)> _eliminateLetterKeys =
      <(LogicalKeyboardKey, String)>[
    (LogicalKeyboardKey.keyA, 'A'),
    (LogicalKeyboardKey.keyB, 'B'),
    (LogicalKeyboardKey.keyC, 'C'),
    (LogicalKeyboardKey.keyD, 'D'),
  ];

  @override
  Widget build(BuildContext context) {
    final Map<ShortcutActivator, Intent> shortcuts =
        <ShortcutActivator, Intent>{
      for (final (LogicalKeyboardKey key, String letter) in _letterKeys)
        SingleActivator(key): _PickOptionIntent(letter),
      const SingleActivator(LogicalKeyboardKey.keyM): const _MarkOrPickMIntent(),
      const SingleActivator(LogicalKeyboardKey.keyP): const _TogglePauseIntent(),
      const SingleActivator(LogicalKeyboardKey.keyP, shift: true):
          const _TogglePauseIntent(forcePause: true),
      for (final (LogicalKeyboardKey key, String letter) in _digitOptionKeys)
        SingleActivator(key): _PickOptionIntent(letter),
      for (final (LogicalKeyboardKey key, String letter)
          in _eliminateLetterKeys)
        SingleActivator(key, shift: true): _ToggleEliminateIntent(letter),
      for (final (LogicalKeyboardKey key, String letter) in _digitOptionKeys)
        SingleActivator(key, shift: true): _ToggleEliminateIntent(letter),
      const SingleActivator(LogicalKeyboardKey.backspace):
          const _ClearAnswerIntent(),
      const SingleActivator(LogicalKeyboardKey.delete):
          const _ClearAnswerIntent(),
      const SingleActivator(LogicalKeyboardKey.arrowLeft):
          const _StepQuestionIntent(-1),
      const SingleActivator(LogicalKeyboardKey.arrowUp):
          const _StepQuestionIntent(-1),
      const SingleActivator(LogicalKeyboardKey.arrowRight):
          const _StepQuestionIntent(1),
      const SingleActivator(LogicalKeyboardKey.arrowDown):
          const _StepQuestionIntent(1),
      const SingleActivator(LogicalKeyboardKey.enter):
          const _StepQuestionIntent(1),
      const SingleActivator(LogicalKeyboardKey.numpadEnter):
          const _StepQuestionIntent(1),
      const SingleActivator(LogicalKeyboardKey.keyF, shift: true):
          const _ToggleFlagIntent(),
      const SingleActivator(LogicalKeyboardKey.digit1, control: true):
          const _JumpToSectionIntent(SectionKind.writing),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true):
          const _JumpToSectionIntent(SectionKind.listening),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true):
          const _JumpToSectionIntent(SectionKind.reading),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true):
          const _JumpToSectionIntent(SectionKind.translation),
      const SingleActivator(LogicalKeyboardKey.enter, control: true):
          const _SubmitAttemptIntent(),
    };

    return Actions(
      actions: <Type, Action<Intent>>{
        _PickOptionIntent: _GuardedAction<_PickOptionIntent>(
          isEnabledCheck: (_PickOptionIntent intent) =>
              _canRunObjectiveOption(intent.letter),
          onInvoke: (_PickOptionIntent intent) {
            final QuestionNum? q = _activeQuestion();
            if (q != null) {
              controller.dispatch(PickOption(num: q, option: intent.letter));
            }
          },
        ),
        _MarkOrPickMIntent: _GuardedAction<_MarkOrPickMIntent>(
          isEnabledCheck: (_MarkOrPickMIntent _) => _canRunObjectiveCommand(),
          onInvoke: (_MarkOrPickMIntent _) {
            final QuestionNum? q = _activeQuestion();
            if (q == null) {
              return;
            }
            if (_isOptionValidForCurrentSection('M')) {
              controller.dispatch(PickOption(num: q, option: 'M'));
            } else {
              controller.dispatch(ToggleFlag(q));
            }
          },
        ),
        _ToggleEliminateIntent: _GuardedAction<_ToggleEliminateIntent>(
          isEnabledCheck: (_ToggleEliminateIntent _) =>
              _canRunObjectiveCommand(),
          onInvoke: (_ToggleEliminateIntent intent) {
            final QuestionNum? q = _activeQuestion();
            if (q != null) {
              controller.dispatch(
                ToggleEliminate(num: q, option: intent.letter),
              );
            }
          },
        ),
        _ClearAnswerIntent: _GuardedAction<_ClearAnswerIntent>(
          isEnabledCheck: (_ClearAnswerIntent _) => _canRunObjectiveCommand(),
          onInvoke: (_ClearAnswerIntent _) {
            final QuestionNum? q = _activeQuestion();
            if (q != null) {
              controller.dispatch(ClearQuestionAnswer(q));
            }
          },
        ),
        _StepQuestionIntent: _GuardedAction<_StepQuestionIntent>(
          isEnabledCheck: (_StepQuestionIntent _) =>
              _isRunningObjectiveSection() && !_isEditableFocused(),
          onInvoke: (_StepQuestionIntent intent) {
            controller.dispatch(StepQuestion(intent.delta));
          },
        ),
        _ToggleFlagIntent: _GuardedAction<_ToggleFlagIntent>(
          isEnabledCheck: (_ToggleFlagIntent _) => _canRunObjectiveCommand(),
          onInvoke: (_ToggleFlagIntent _) {
            final QuestionNum? q = _activeQuestion();
            if (q != null) {
              controller.dispatch(ToggleFlag(q));
            }
          },
        ),
        _TogglePauseIntent: _GuardedAction<_TogglePauseIntent>(
          isEnabledCheck: (_TogglePauseIntent _) {
            final ExamPhase? phase = controller.examState?.phase;
            if (phase is! RunningPhase && phase is! PausedVeilPhase) {
              return false;
            }
            return !_isEditableFocused();
          },
          onInvoke: (_TogglePauseIntent intent) {
            if (!intent.forcePause) {
              final ExamState? state = controller.examState;
              final ExamPhase? phase = state?.phase;
              if (phase is RunningPhase &&
                  phase.section == SectionKind.reading &&
                  state?.activeReadingSubType == ReadingSubType.match) {
                final List<MatchParagraph> paragraphs =
                    state?.paper?.match?.paragraphs ?? const <MatchParagraph>[];
                final bool hasP = paragraphs.any(
                  (MatchParagraph p) => p.letter.trim().toUpperCase() == 'P',
                );
                final QuestionNum? q = _activeQuestion();
                if (hasP && q != null) {
                  controller.dispatch(PickOption(num: q, option: 'P'));
                  return;
                }
              }
            }
            controller.dispatch(const TogglePauseVeil());
          },
        ),
        _JumpToSectionIntent: _GuardedAction<_JumpToSectionIntent>(
          isEnabledCheck: (_JumpToSectionIntent _) =>
              controller.examState?.phase is RunningPhase,
          onInvoke: (_JumpToSectionIntent intent) {
            controller.dispatch(JumpToSection(intent.section));
          },
        ),
        _SubmitAttemptIntent: _GuardedAction<_SubmitAttemptIntent>(
          isEnabledCheck: (_SubmitAttemptIntent _) =>
              controller.examState?.phase is RunningPhase,
          onInvoke: (_SubmitAttemptIntent _) {
            controller.dispatch(const SubmitAttempt());
          },
        ),
      },
      child: Shortcuts(
        debugLabel: 'ExamShortcuts',
        shortcuts: shortcuts,
        child: child,
      ),
    );
  }

  bool _isRunningObjectiveSection() {
    final ExamState? state = controller.examState;
    if (state == null) {
      return false;
    }
    final ExamPhase phase = state.phase;
    if (phase is! RunningPhase) {
      return false;
    }
    return phase.section == SectionKind.listening ||
        phase.section == SectionKind.reading;
  }

  bool _canRunObjectiveCommand() {
    if (!_isRunningObjectiveSection() || _isEditableFocused()) {
      return false;
    }
    return _activeQuestion() != null;
  }

  bool _canRunObjectiveOption(String letter) {
    if (!_canRunObjectiveCommand()) {
      return false;
    }
    return _isOptionValidForCurrentSection(letter);
  }

  bool _isOptionValidForCurrentSection(String letter) {
    final ExamState? state = controller.examState;
    if (state == null) {
      return false;
    }
    final ExamPhase phase = state.phase;
    if (phase is! RunningPhase) {
      return false;
    }
    final String upper = letter.toUpperCase();
    if (phase.section == SectionKind.listening) {
      return upper == 'A' || upper == 'B' || upper == 'C' || upper == 'D';
    }
    if (phase.section != SectionKind.reading) {
      return false;
    }
    switch (state.activeReadingSubType) {
      case ReadingSubType.careful:
        return upper == 'A' || upper == 'B' || upper == 'C' || upper == 'D';
      case ReadingSubType.cloze:
        final List<ClozeWordItem> bank =
            state.paper?.cloze?.wordBank ?? const <ClozeWordItem>[];
        if (bank.isNotEmpty) {
          return bank.any(
            (ClozeWordItem item) => item.letter.trim().toUpperCase() == upper,
          );
        }
        return upper.codeUnitAt(0) >= 65 && upper.codeUnitAt(0) <= 79;
      case ReadingSubType.match:
        final List<MatchParagraph> paragraphs =
            state.paper?.match?.paragraphs ?? const <MatchParagraph>[];
        if (paragraphs.isNotEmpty) {
          return paragraphs.any(
            (MatchParagraph p) => p.letter.trim().toUpperCase() == upper,
          );
        }
        return upper.codeUnitAt(0) >= 65 && upper.codeUnitAt(0) <= 81;
    }
  }

  QuestionNum? _activeQuestion() {
    final ExamState? state = controller.examState;
    if (state == null) {
      return null;
    }
    final ExamPhase phase = state.phase;
    if (phase is! RunningPhase) {
      return null;
    }
    if (phase.activeQuestion != null) {
      return phase.activeQuestion;
    }
    if (phase.section == SectionKind.reading) {
      if (state.activeReadingSubType == ReadingSubType.cloze) {
        return state.selectedClozeBlank;
      }
      if (state.activeReadingSubType == ReadingSubType.match) {
        return state.selectedMatchQuestion;
      }
    }
    return null;
  }

  static bool _isEditableFocused() {
    final BuildContext? focusContext =
        FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) {
      return false;
    }
    if (focusContext.widget is EditableText) {
      return true;
    }
    final EditableText? editable =
        focusContext.findAncestorWidgetOfExactType<EditableText>();
    if (editable != null && !editable.readOnly) {
      return true;
    }
    return focusContext.findAncestorWidgetOfExactType<TextField>() != null;
  }
}

final class _GuardedAction<T extends Intent> extends Action<T> {
  _GuardedAction({
    required this.isEnabledCheck,
    required this.onInvoke,
  });

  final bool Function(T intent) isEnabledCheck;
  final void Function(T intent) onInvoke;

  @override
  bool isEnabled(T intent) => isEnabledCheck(intent);

  @override
  Object? invoke(T intent) {
    onInvoke(intent);
    return null;
  }
}

final class _PickOptionIntent extends Intent {
  const _PickOptionIntent(this.letter);

  final String letter;
}

final class _MarkOrPickMIntent extends Intent {
  const _MarkOrPickMIntent();
}

final class _ToggleEliminateIntent extends Intent {
  const _ToggleEliminateIntent(this.letter);

  final String letter;
}

final class _ClearAnswerIntent extends Intent {
  const _ClearAnswerIntent();
}

final class _StepQuestionIntent extends Intent {
  const _StepQuestionIntent(this.delta);

  final int delta;
}

final class _ToggleFlagIntent extends Intent {
  const _ToggleFlagIntent();
}

final class _TogglePauseIntent extends Intent {
  const _TogglePauseIntent({this.forcePause = false});

  final bool forcePause;
}

final class _JumpToSectionIntent extends Intent {
  const _JumpToSectionIntent(this.section);

  final SectionKind section;
}

final class _SubmitAttemptIntent extends Intent {
  const _SubmitAttemptIntent();
}
