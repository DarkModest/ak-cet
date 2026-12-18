import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet4_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet4_theme.dart';

class ExamBottomBar extends StatelessWidget {
  const ExamBottomBar({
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
      PausedVeilPhase() || LibraryPhase() || GradedPhase() => null,
    };
    if (running == null) {
      return const SizedBox.shrink();
    }

    final List<QuestionNum> sectionNums = _activeSubSectionQuestionNums(running);
    final QuestionNum? activeQ = _resolveActiveQuestion(running, sectionNums);
    final int activeIdx = activeQ == null ? -1 : sectionNums.indexOf(activeQ);
    final bool isFlagged =
        activeQ != null && state.flaggedQuestions.contains(activeQ);
    final bool hasAnswer = activeQ != null && _hasAnswer(running.section, activeQ);
    final bool canStepPrev = sectionNums.isNotEmpty && activeIdx > 0;
    final bool canStepNext =
        sectionNums.isNotEmpty && (activeIdx < 0 || activeIdx < sectionNums.length - 1);

    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          top: BorderSide(color: tokens.borderHairline, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool showInlineStrip = constraints.maxWidth >= 720;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: <Widget>[
                  _BarActionButton(
                    icon: Icons.chevron_left,
                    label: showInlineStrip ? s.prevLabel : null,
                    tooltip: s.previousQuestionTooltip,
                    tokens: tokens,
                    onPressed: canStepPrev ? _onPrev : null,
                  ),
                  const SizedBox(width: 6),
                  if (showInlineStrip) ...<Widget>[
                    _QuestionBadgeButton(
                      activeQ: activeQ,
                      activeIndex: activeIdx,
                      total: sectionNums.length,
                      tokens: tokens,
                      onPressed: sectionNums.isEmpty
                          ? null
                          : () => _openJumpSheet(
                                context,
                                tokens,
                                s,
                                running.section,
                                sectionNums,
                                activeQ,
                              ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (int i = 0; i < sectionNums.length; i++) ...<Widget>[
                              if (i > 0) const SizedBox(width: 4),
                              _QuestionJumpPill(
                                num: sectionNums[i],
                                isActive: sectionNums[i] == activeQ,
                                isAnswered: _hasAnswer(
                                  running.section,
                                  sectionNums[i],
                                ),
                                isFlagged: state.flaggedQuestions.contains(
                                  sectionNums[i],
                                ),
                                tokens: tokens,
                                onPressed: () => controller.dispatch(
                                  SelectQuestion(sectionNums[i]),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ] else
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _QuestionBadgeButton(
                          activeQ: activeQ,
                          activeIndex: activeIdx,
                          total: sectionNums.length,
                          tokens: tokens,
                          onPressed: sectionNums.isEmpty
                              ? null
                              : () => _openJumpSheet(
                                    context,
                                    tokens,
                                    s,
                                    running.section,
                                    sectionNums,
                                    activeQ,
                                  ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  _BarActionButton(
                    icon: isFlagged ? Icons.flag : Icons.outlined_flag,
                    label: showInlineStrip
                        ? (isFlagged ? s.flaggedLabel : s.flagLabel)
                        : null,
                    tooltip: isFlagged
                        ? s.unflagQuestionTooltip
                        : s.flagQuestionTooltip,
                    tokens: tokens,
                    activeColor: isFlagged ? tokens.statusFlag : null,
                    activeBg: isFlagged ? tokens.statusFlagBg : null,
                    onPressed: activeQ == null
                        ? null
                        : () => controller.dispatch(ToggleFlag(activeQ)),
                  ),
                  const SizedBox(width: 6),
                  _BarActionButton(
                    icon: Icons.backspace_outlined,
                    label: showInlineStrip ? s.clearLabel : null,
                    tooltip: s.clearAnswerTooltip,
                    tokens: tokens,
                    onPressed: activeQ != null && hasAnswer
                        ? () => controller.dispatch(ClearQuestionAnswer(activeQ))
                        : null,
                  ),
                  const SizedBox(width: 6),
                  _BarActionButton(
                    icon: Icons.chevron_right,
                    label: showInlineStrip ? s.nextLabel : null,
                    iconTrailing: true,
                    tooltip: s.nextQuestionTooltip,
                    tokens: tokens,
                    onPressed: canStepNext ? _onNext : null,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _onPrev() {
    controller.dispatch(const StepQuestion(-1));
  }

  void _onNext() {
    controller.dispatch(const StepQuestion(1));
  }

  QuestionNum? _resolveActiveQuestion(
    RunningPhase running,
    List<QuestionNum> sectionNums,
  ) {
    if (running.activeQuestion != null) {
      return running.activeQuestion;
    }
    if (running.section == SectionKind.reading) {
      if (state.activeReadingSubType == ReadingSubType.cloze &&
          state.selectedClozeBlank != null) {
        return state.selectedClozeBlank;
      }
      if (state.activeReadingSubType == ReadingSubType.match &&
          state.selectedMatchQuestion != null) {
        return state.selectedMatchQuestion;
      }
    }
    return sectionNums.isEmpty ? null : sectionNums.first;
  }

  List<QuestionNum> _activeSubSectionQuestionNums(RunningPhase running) {
    final ExamPaper? paper = state.paper;
    if (paper == null) {
      return const <QuestionNum>[];
    }
    switch (running.section) {
      case SectionKind.writing || SectionKind.translation:
        return const <QuestionNum>[];
      case SectionKind.listening:
        return <QuestionNum>[
          for (final McqQuestion q in paper.listeningQuestions) q.num,
        ];
      case SectionKind.reading:
        switch (state.activeReadingSubType) {
          case ReadingSubType.cloze:
            return paper.cloze?.blankNums ?? const <QuestionNum>[];
          case ReadingSubType.match:
            final List<QuestionNum> nums = <QuestionNum>[
              if (paper.match != null)
                for (final MatchStatement s in paper.match!.statements) s.num,
            ];
            nums.sort(
              (QuestionNum a, QuestionNum b) => a.value.compareTo(b.value),
            );
            return nums;
          case ReadingSubType.careful:
            final CarefulSection? careful = paper.careful;
            if (careful == null) {
              return const <QuestionNum>[];
            }
            return <QuestionNum>[
              for (final CarefulPassage p in careful.passages)
                for (final McqQuestion q in p.questions) q.num,
            ];
        }
    }
  }

  bool _hasAnswer(SectionKind section, QuestionNum num) {
    final Map<QuestionNum, String> answers = section == SectionKind.listening
        ? state.listeningAnswers
        : state.readingAnswers;
    final String? val = answers[num];
    return val != null && val.trim().isNotEmpty;
  }

  void _openJumpSheet(
    BuildContext context,
    AkCetTokens tokens,
    AppStrings s,
    SectionKind section,
    List<QuestionNum> nums,
    QuestionNum? activeQ,
  ) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: tokens.bgSurface,
        builder: (BuildContext sheetContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    s.jumpToQuestionTitle,
                    style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final QuestionNum num in nums)
                        _QuestionJumpPill(
                          num: num,
                          isActive: num == activeQ,
                          isAnswered: _hasAnswer(section, num),
                          isFlagged: state.flaggedQuestions.contains(num),
                          tokens: tokens,
                          onPressed: () {
                            controller.dispatch(SelectQuestion(num));
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BarActionButton extends StatelessWidget {
  const _BarActionButton({
    required this.icon,
    required this.tooltip,
    required this.tokens,
    required this.onPressed,
    this.label,
    this.iconTrailing = false,
    this.activeColor,
    this.activeBg,
  });

  final IconData icon;
  final String? label;
  final String tooltip;
  final AkCetTokens tokens;
  final VoidCallback? onPressed;
  final bool iconTrailing;
  final Color? activeColor;
  final Color? activeBg;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    final Color fg = enabled
        ? (activeColor ?? tokens.textPrimary)
        : tokens.textMuted.withValues(alpha: 0.5);
    final Color bg = activeBg ?? tokens.bgSubtle;

    return Tooltip(
      message: tooltip,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Material(
          color: enabled ? bg : tokens.bgPage,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: activeColor ?? tokens.borderHairline,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: label == null ? 10 : 12,
                vertical: 10,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (!iconTrailing) Icon(icon, size: 18, color: fg),
                  if (label != null) ...<Widget>[
                    if (!iconTrailing) const SizedBox(width: 4),
                    Text(
                      label!,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (iconTrailing) const SizedBox(width: 4),
                  ],
                  if (iconTrailing) Icon(icon, size: 18, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionBadgeButton extends StatelessWidget {
  const _QuestionBadgeButton({
    required this.activeQ,
    required this.activeIndex,
    required this.total,
    required this.tokens,
    required this.onPressed,
  });

  final QuestionNum? activeQ;
  final int activeIndex;
  final int total;
  final AkCetTokens tokens;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final String qText = activeQ != null ? 'Q${activeQ!.value}' : 'Q-';
    final String posText =
        activeIndex >= 0 && total > 0 ? ' (${activeIndex + 1}/$total)' : '';

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Material(
        color: tokens.accentTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: tokens.accent),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$qText$posText',
                  style: AkCetTheme.tabularStyle(
                    (Theme.of(context).textTheme.labelMedium ??
                            const TextStyle(fontSize: 13))
                        .copyWith(
                      color: tokens.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.grid_view, size: 15, color: tokens.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionJumpPill extends StatelessWidget {
  const _QuestionJumpPill({
    required this.num,
    required this.isActive,
    required this.isAnswered,
    required this.isFlagged,
    required this.tokens,
    required this.onPressed,
  });

  final QuestionNum num;
  final bool isActive;
  final bool isAnswered;
  final bool isFlagged;
  final AkCetTokens tokens;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final Color bg = isActive
        ? tokens.accent
        : (isFlagged
            ? tokens.statusFlagBg
            : (isAnswered ? tokens.accentTint : tokens.bgSubtle));
    final Color fg = isActive
        ? (Theme.of(context).colorScheme.onPrimary)
        : (isFlagged
            ? tokens.statusFlag
            : (isAnswered ? tokens.accent : tokens.textPrimary));
    final Color border = isActive
        ? tokens.accent
        : (isFlagged ? tokens.statusFlag : tokens.borderHairline);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Center(
              child: Text(
                '${num.value}',
                style: AkCetTheme.tabularStyle(
                  (Theme.of(context).textTheme.labelMedium ??
                          const TextStyle(fontSize: 13))
                      .copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
