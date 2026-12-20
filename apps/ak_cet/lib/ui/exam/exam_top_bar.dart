import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';
import '../settings/settings_dialog.dart';

class ExamTopBar extends StatelessWidget {
  const ExamTopBar({
    super.key,
    required this.controller,
    required this.state,
  });

  final AkCetController controller;
  final ExamState state;

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    final AppStrings s = AppStrings.of(context);
    final RunningPhase? running = switch (state.phase) {
      final RunningPhase r => r,
      PausedVeilPhase(:final RunningPhase resumeTo) => resumeTo,
      LibraryPhase() || GradedPhase() => null,
    };
    final bool isPaused = state.phase is PausedVeilPhase;

    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          bottom: BorderSide(color: tokens.borderHairline, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isCompact = constraints.maxWidth <= 900;
            if (isCompact) {
              return _buildCompactBar(context, tokens, s, running, isPaused);
            }
            return _buildWideBar(context, tokens, s, running, isPaused);
          },
        ),
      ),
    );
  }

  Widget _buildWideBar(
    BuildContext context,
    AkCetTokens tokens,
    AppStrings s,
    RunningPhase? running,
    bool isPaused,
  ) {
    final String paperTitle = state.paper != null
        ? s.paperTitle(state.paper!.summary)
        : s.examTitle(ExamLevel.cet4);
    final bool showReadingSubs = running?.section == SectionKind.reading;
    final String? timerText = _formatTimer(running);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                _ExitButton(onPressed: _onExit, tooltip: s.backToLibraryTooltip),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Text(
                    paperTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  flex: 3,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _buildSectionChips(tokens, s, running),
                        if (showReadingSubs) ...<Widget>[
                          const SizedBox(width: 10),
                          Container(
                            width: 1,
                            height: 22,
                            color: tokens.borderHairline,
                          ),
                          const SizedBox(width: 10),
                          _buildReadingSubChips(tokens, s),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (timerText != null) ...<Widget>[
            _TimerBadge(
              text: timerText,
              isPaused: isPaused,
              tokens: tokens,
            ),
            const SizedBox(width: 8),
          ],
          _FontScaleButtons(
            controller: controller,
            tokens: tokens,
            s: s,
          ),
          const SizedBox(width: 4),
          _DarkModeButton(controller: controller, tokens: tokens, s: s),
          const SizedBox(width: 2),
          _SettingsButton(controller: controller, tokens: tokens, s: s),
          const SizedBox(width: 4),
          _PauseButton(
            isPaused: isPaused,
            tokens: tokens,
            s: s,
            onPressed: _onTogglePause,
          ),
          const SizedBox(width: 8),
          _SubmitButton(
            label: s.submitLabel,
            onPressed: isPaused ? null : _onSubmit,
            compact: false,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBar(
    BuildContext context,
    AkCetTokens tokens,
    AppStrings s,
    RunningPhase? running,
    bool isPaused,
  ) {
    final bool showReadingSubs = running?.section == SectionKind.reading;
    final String? timerText = _formatTimer(running);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              _ExitButton(
                onPressed: _onExit,
                tooltip: s.backToLibraryTooltip,
                compact: true,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _buildSectionChips(tokens, s, running, compact: true),
                ),
              ),
              const SizedBox(width: 6),
              if (timerText != null) ...<Widget>[
                _TimerBadge(
                  text: timerText,
                  isPaused: isPaused,
                  tokens: tokens,
                  compact: true,
                ),
                const SizedBox(width: 4),
              ],
              _PauseButton(
                isPaused: isPaused,
                tokens: tokens,
                s: s,
                onPressed: _onTogglePause,
                compact: true,
              ),
              const SizedBox(width: 4),
              _SubmitButton(
                label: s.submitLabel,
                onPressed: isPaused ? null : _onSubmit,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: showReadingSubs
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _buildReadingSubChips(tokens, s, compact: true),
                      )
                    : Text(
                        state.paper != null
                            ? s.paperTitle(state.paper!.summary)
                            : '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                      ),
              ),
              const SizedBox(width: 6),
              _FontScaleButtons(
                controller: controller,
                tokens: tokens,
                s: s,
                compact: true,
              ),
              const SizedBox(width: 2),
              _DarkModeButton(
                controller: controller,
                tokens: tokens,
                s: s,
                compact: true,
              ),
              const SizedBox(width: 2),
              _SettingsButton(
                controller: controller,
                tokens: tokens,
                s: s,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionChips(
    AkCetTokens tokens,
    AppStrings s,
    RunningPhase? running, {
    bool compact = false,
  }) {
    final bool strict = state.mode is StrictMockMode;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < state.sectionOrder.length; i++) ...<Widget>[
          if (i > 0) SizedBox(width: compact ? 4 : 6),
          _TopPill(
            label: s.sectionName(state.sectionOrder[i], compact: compact),
            selected: running?.section == state.sectionOrder[i],
            submitted: state.sectionSubmitted[state.sectionOrder[i]] ?? false,
            disabled: strict &&
                (state.sectionSubmitted[state.sectionOrder[i]] ?? false),
            compact: compact,
            tokens: tokens,
            onTap: () => controller.dispatch(
              JumpToSection(state.sectionOrder[i]),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReadingSubChips(
    AkCetTokens tokens,
    AppStrings s, {
    bool compact = false,
  }) {
    final List<ReadingSubType> subTypes = _visibleReadingSubTypes();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < subTypes.length; i++) ...<Widget>[
          if (i > 0) SizedBox(width: compact ? 4 : 6),
          _TopPill(
            label: s.readingSubTypeName(subTypes[i]),
            selected: state.activeReadingSubType == subTypes[i],
            compact: compact,
            tokens: tokens,
            onTap: () => controller.dispatch(
              SwitchReadingSubType(subTypes[i]),
            ),
          ),
        ],
      ],
    );
  }

  List<ReadingSubType> _visibleReadingSubTypes() {
    final ExamPaper? paper = state.paper;
    final SessionMode mode = state.mode;
    final Set<ReadingSubType>? allowed =
        mode is PracticeMode ? mode.readingSubTypes : null;

    return <ReadingSubType>[
      for (final ReadingSubType sub in ReadingSubType.values)
        if ((allowed == null || allowed.contains(sub)) &&
            _paperHasReadingSubType(paper, sub))
          sub,
    ];
  }

  bool _paperHasReadingSubType(ExamPaper? paper, ReadingSubType subType) {
    if (paper == null) {
      return true;
    }
    return switch (subType) {
      ReadingSubType.cloze =>
        paper.cloze != null && paper.cloze!.blankNums.isNotEmpty,
      ReadingSubType.match =>
        paper.match != null && paper.match!.statements.isNotEmpty,
      ReadingSubType.careful =>
        paper.careful != null && paper.careful!.passages.isNotEmpty,
    };
  }

  String? _formatTimer(RunningPhase? running) {
    if (running == null) {
      return null;
    }
    final SessionMode mode = state.mode;
    if (mode is PracticeMode && !controller.prefs.showTimerInPractice) {
      return null;
    }

    final Millis elapsed = ExamReducer.timerPoolElapsed(state, running.section);
    final Millis? limit = ExamReducer.timerPoolLimit(state, running.section);

    final int displayMs;
    if (mode is StrictMockMode) {
      final int limitMs = limit?.value ?? 0;
      displayMs = (limitMs - elapsed.value).clamp(0, limitMs);
    } else if (mode is PracticeMode && !mode.countUpTimer && limit != null) {
      displayMs = (limit.value - elapsed.value).clamp(0, limit.value);
    } else {
      displayMs = elapsed.value;
    }

    final int totalSeconds = displayMs ~/ 1000;
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    final String mm = minutes.toString().padLeft(2, '0');
    final String ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  void _onExit() {
    unawaited(controller.exitToLibrary());
  }

  void _onTogglePause() {
    controller.dispatch(const TogglePauseVeil());
  }

  void _onSubmit() {
    controller.dispatch(const SubmitAttempt());
  }
}

class _ExitButton extends StatelessWidget {
  const _ExitButton({
    required this.onPressed,
    required this.tooltip,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.all(8),
      constraints: BoxConstraints(
        minWidth: compact ? 44 : 40,
        minHeight: compact ? 44 : 40,
      ),
      icon: Icon(Icons.arrow_back, size: compact ? 18 : 20),
    );
  }
}

class _TopPill extends StatelessWidget {
  const _TopPill({
    required this.label,
    required this.selected,
    required this.tokens,
    required this.onTap,
    this.submitted = false,
    this.disabled = false,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final bool submitted;
  final bool disabled;
  final bool compact;
  final AkCetTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bgColor = selected
        ? tokens.accentTint
        : (submitted ? tokens.statusPassBg : tokens.bgSubtle);
    final Color borderColor = selected
        ? tokens.accent
        : (submitted ? tokens.statusPass : tokens.borderHairline);
    final Color fgColor = selected
        ? tokens.accent
        : (disabled
            ? tokens.textMuted
            : (submitted ? tokens.statusPass : tokens.textPrimary));

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: borderColor, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 5 : 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (submitted) ...<Widget>[
                Icon(
                  Icons.check_circle_outline,
                  size: compact ? 12 : 14,
                  color: fgColor,
                ),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: fgColor,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerBadge extends StatelessWidget {
  const _TimerBadge({
    required this.text,
    required this.isPaused,
    required this.tokens,
    this.compact = false,
  });

  final String text;
  final bool isPaused;
  final AkCetTokens tokens;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final TextStyle base = (compact
            ? Theme.of(context).textTheme.labelMedium
            : Theme.of(context).textTheme.titleSmall) ??
        const TextStyle(fontSize: 14);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: isPaused ? tokens.statusFlagBg : tokens.bgSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isPaused ? tokens.statusFlag : tokens.borderHairline,
        ),
      ),
      child: Text(
        text,
        style: AkCetTheme.tabularStyle(
          base.copyWith(
            color: isPaused ? tokens.statusFlag : tokens.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _FontScaleButtons extends StatelessWidget {
  const _FontScaleButtons({
    required this.controller,
    required this.tokens,
    required this.s,
    this.compact = false,
  });

  final AkCetController controller;
  final AkCetTokens tokens;
  final AppStrings s;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _ScaleStepButton(
          label: 'A-',
          tooltip: s.decreaseFontTooltip,
          compact: compact,
          tokens: tokens,
          onTap: () => unawaited(
            controller.setFontScale(controller.fontScale - 0.1),
          ),
        ),
        const SizedBox(width: 4),
        _ScaleStepButton(
          label: 'A+',
          tooltip: s.increaseFontTooltip,
          compact: compact,
          tokens: tokens,
          onTap: () => unawaited(
            controller.setFontScale(controller.fontScale + 0.1),
          ),
        ),
      ],
    );
  }
}

class _ScaleStepButton extends StatelessWidget {
  const _ScaleStepButton({
    required this.label,
    required this.tooltip,
    required this.compact,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final bool compact;
  final AkCetTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.bgSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: tokens.borderHairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 7 : 9,
              vertical: compact ? 4 : 6,
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DarkModeButton extends StatelessWidget {
  const _DarkModeButton({
    required this.controller,
    required this.tokens,
    required this.s,
    this.compact = false,
  });

  final AkCetController controller;
  final AkCetTokens tokens;
  final AppStrings s;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool dark = controller.isDarkMode;
    return IconButton(
      tooltip: dark ? s.examLightModeTooltip : s.examDarkModeTooltip,
      onPressed: () => unawaited(controller.toggleDarkMode()),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.all(8),
      constraints: BoxConstraints(
        minWidth: compact ? 38 : 38,
        minHeight: compact ? 38 : 38,
      ),
      icon: Icon(
        dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        size: compact ? 18 : 20,
        color: tokens.textSecondary,
      ),
    );
  }
}

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({
    required this.controller,
    required this.tokens,
    required this.s,
    this.compact = false,
  });

  final AkCetController controller;
  final AkCetTokens tokens;
  final AppStrings s;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: s.settingsTooltip,
      onPressed: () => unawaited(showSettingsDialog(context, controller)),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.all(8),
      constraints: BoxConstraints(
        minWidth: compact ? 38 : 38,
        minHeight: compact ? 38 : 38,
      ),
      icon: Icon(
        Icons.settings_outlined,
        size: compact ? 18 : 20,
        color: tokens.textSecondary,
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({
    required this.isPaused,
    required this.tokens,
    required this.s,
    required this.onPressed,
    this.compact = false,
  });

  final bool isPaused;
  final AkCetTokens tokens;
  final AppStrings s;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: isPaused ? s.resumeTooltip : s.pauseExamTooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.all(8),
      constraints: BoxConstraints(
        minWidth: compact ? 44 : 38,
        minHeight: compact ? 44 : 38,
      ),
      icon: Icon(
        isPaused ? Icons.play_arrow : Icons.pause,
        size: compact ? 18 : 20,
        color: isPaused ? tokens.statusFlag : tokens.textPrimary,
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.label,
    required this.onPressed,
    required this.compact,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 6 : 10,
        ),
        minimumSize: Size(compact ? 56 : 72, compact ? 44 : 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: compact ? 12 : 13),
      ),
    );
  }
}
