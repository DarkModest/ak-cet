import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';
import '../exam/option_badge.dart';

enum _ReviewFilter { all, wrongOnly, flaggedOnly }

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.controller});

  final AkCetController controller;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final Map<int, TextEditingController> _keyControllers =
      <int, TextEditingController>{};
  final Map<int, FocusNode> _keyFocusNodes = <int, FocusNode>{};
  final Set<int> _expandedQuestions = <int>{};
  final TextEditingController _aiReplyController = TextEditingController();
  int _lastKeysRevision = -1;
  _ReviewFilter _reviewFilter = _ReviewFilter.all;
  bool? _showUserKeysOverride;
  bool _defaultShowUserKeys = false;
  bool _showWritingRef = false;
  bool _showTranslationRef = false;
  bool _showAiReply = false;
  bool _applyingAiGrade = false;
  bool _autoGrading = false;
  String? _aiGradeError;

  @override
  void initState() {
    super.initState();
    final AkCetController controller = widget.controller;
    _lastKeysRevision = controller.keysRevision;
    controller.addListener(_onControllerChanged);
    final ExamPaper? paper = controller.currentPaper;
    final AttemptView? view = controller.currentAttemptView();
    if (paper != null && view != null) {
      _defaultShowUserKeys = _collectMissingKeyTargets(
        paper,
        view.report.result.hasAudio,
        AppStrings.forLanguage(controller.language),
        controller.activeUserKeys,
      ).isNotEmpty;
    }
  }

  @override
  void didUpdateWidget(covariant ResultsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _lastKeysRevision = widget.controller.keysRevision;
      _syncKeyControllers();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    for (final TextEditingController c in _keyControllers.values) {
      c.dispose();
    }
    _keyControllers.clear();
    for (final FocusNode node in _keyFocusNodes.values) {
      node.dispose();
    }
    _keyFocusNodes.clear();
    _aiReplyController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final AkCetController controller = widget.controller;
    if (controller.keysRevision == _lastKeysRevision) {
      return;
    }
    _lastKeysRevision = controller.keysRevision;
    _syncKeyControllers();
  }

  void _syncKeyControllers() {
    final AkCetController controller = widget.controller;
    final ExamPaper? paper = controller.currentPaper;
    if (paper == null) {
      return;
    }
    for (final MapEntry<int, TextEditingController> entry
        in _keyControllers.entries) {
      _syncSingleKeyController(entry.key, paper, entry.value);
    }
  }

  void _syncSingleKeyController(
    int questionNum,
    ExamPaper paper,
    TextEditingController textController,
  ) {
    final FocusNode? focusNode = _keyFocusNodes[questionNum];
    if (focusNode != null && focusNode.hasFocus) {
      return;
    }
    final QuestionNum num = QuestionNum(questionNum);
    final String expected =
        widget.controller.activeUserKeys[num] ?? _builtInKeyFor(paper, num);
    if (textController.text != expected) {
      textController.value = TextEditingValue(
        text: expected,
        selection: TextSelection.collapsed(offset: expected.length),
      );
    }
  }

  FocusNode _focusNodeForKey(QuestionNum num) {
    return _keyFocusNodes.putIfAbsent(num.value, () {
      final FocusNode node = FocusNode();
      node.addListener(() {
        if (!mounted || node.hasFocus) {
          return;
        }
        final ExamPaper? paper = widget.controller.currentPaper;
        final TextEditingController? textController =
            _keyControllers[num.value];
        if (paper != null && textController != null) {
          _syncSingleKeyController(num.value, paper, textController);
        }
      });
      return node;
    });
  }

  TextEditingController _controllerForKey(QuestionNum num, String initialText) {
    final TextEditingController? existing = _keyControllers[num.value];
    if (existing != null) {
      return existing;
    }
    final TextEditingController created = TextEditingController(
      text: initialText,
    );
    _keyControllers[num.value] = created;
    return created;
  }

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AkCetController controller = widget.controller;
        final AppStrings s = AppStrings.of(context);
        final ExamState? state = controller.examState;
        final ExamPaper? paper = controller.currentPaper;
        final ExamPhase? phase = state?.phase;

        final AttemptView? view = state == null || paper == null || phase is! GradedPhase
            ? null
            : controller.currentAttemptView();

        if (state == null || paper == null || phase is! GradedPhase || view == null) {
          return _buildEmptyResultsScaffold(tokens, controller, s);
        }

        final GradingResult result = view.report.result;
        final ReportScope scope = view.scope;
        final SectionScorecard scorecard = view.scorecard;

        final List<_EditableKeyTarget> missingKeyTargets =
            _collectMissingKeyTargets(
              paper,
              result.hasAudio,
              s,
              controller.activeUserKeys,
            );
        final bool showUserKeys =
            _showUserKeysOverride ?? _defaultShowUserKeys;

        return Scaffold(
          backgroundColor: tokens.bgPage,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildTopBar(context, tokens, controller, paper, s),
                if (controller.errorMessage != null)
                  _buildErrorBanner(
                    tokens,
                    controller,
                    controller.errorMessage!,
                    s,
                  ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: <Widget>[
                          _buildScoreBreakdownCard(
                            tokens,
                            state,
                            result,
                            scope,
                            scorecard,
                            s,
                          ),
                          if (scope.hasSubjective) ...<Widget>[
                            const SizedBox(height: 16),
                            _buildAiGradingCard(tokens, controller, s),
                          ],
                          const SizedBox(height: 16),
                          _buildUserKeysCard(
                            tokens,
                            controller,
                            paper,
                            missingKeyTargets,
                            showUserKeys,
                            s,
                          ),
                          if (scope.hasWriting) ...<Widget>[
                            const SizedBox(height: 16),
                            _buildSubjectiveCard(
                              tokens: tokens,
                              s: s,
                              section: SectionKind.writing,
                              grade: controller.activeAiGrade?.writing,
                              draft: state.writingDraft,
                              referenceText: paper.references.writing,
                              showReference: _showWritingRef,
                              onToggleReference: () => setState(
                                () => _showWritingRef = !_showWritingRef,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          _buildObjectiveReviewSection(
                            tokens,
                            paper,
                            state,
                            result,
                            s,
                          ),
                          if (scope.hasTranslation) ...<Widget>[
                            const SizedBox(height: 16),
                            _buildSubjectiveCard(
                              tokens: tokens,
                              s: s,
                              section: SectionKind.translation,
                              grade: controller.activeAiGrade?.translation,
                              draft: state.translationDraft,
                              referenceText: paper.references.translation,
                              showReference: _showTranslationRef,
                              onToggleReference: () => setState(
                                () =>
                                    _showTranslationRef = !_showTranslationRef,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyResultsScaffold(
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    return Scaffold(
      backgroundColor: tokens.bgPage,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.noGradedResults,
                style: TextStyle(fontSize: 16, color: tokens.textPrimary),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => unawaited(controller.exitToLibrary()),
                child: Text(s.backToLibraryLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(
    AkCetTokens tokens,
    AkCetController controller,
    String message,
    AppStrings s,
  ) {
    return Container(
      color: tokens.statusErrorBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: tokens.statusError),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: tokens.statusError),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            color: tokens.statusError,
            tooltip: s.closeTooltip,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: controller.clearError,
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    ExamPaper paper,
    AppStrings s,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => unawaited(controller.exitToLibrary()),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: Text(s.backToLibraryLabel),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Text(
                  s.paperTitle(paper.summary),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(_handleExport(context, controller, s)),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(s.exportMdLabel),
              ),
              if (controller.prefs.hasCustomAiProvider &&
                  (controller.currentAttemptView()?.scope.hasSubjective ??
                      false)) ...<Widget>[
                FilledButton.icon(
                  key: const Key('topGradeWithAiButton'),
                  onPressed: _autoGrading || _applyingAiGrade
                      ? null
                      : () => unawaited(
                            _handleAutoGrade(context, controller, s),
                          ),
                  icon: _autoGrading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: Text(
                    _autoGrading ? s.gradingWithAiLabel : s.gradeWithAiLabel,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      unawaited(_handleCopyPrompt(context, controller, s)),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(s.copyAiPromptLabel),
                ),
              ] else
                FilledButton.icon(
                  onPressed: () =>
                      unawaited(_handleCopyPrompt(context, controller, s)),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(s.copyAiPromptLabel),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleExport(
    BuildContext context,
    AkCetController controller,
    AppStrings s,
  ) async {
    final ExportOutcome outcome = await controller.exportCurrentReport();
    if (!context.mounted) {
      return;
    }
    final String message = switch (outcome) {
      ExportSaved(:final String location) => s.reportExported(location),
      ExportCancelled() => s.exportCancelled,
      ExportFailed(:final String message) => s.exportFailed(message),
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCopyPrompt(
    BuildContext context,
    AkCetController controller,
    AppStrings s,
  ) async {
    await controller.copyCurrentReport();
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.aiPromptCopied)));
  }

  /// The score card.
  ///
  /// A strict mock shows the 710 total, its tier, and a pass/fail colour. A
  /// practice run shows only the sections it covered, each on its own, with no
  /// total, no tier, and no pass/fail colour: it did not sit the exam, so a
  /// verdict would be a claim it never earned.
  Widget _buildScoreBreakdownCard(
    AkCetTokens tokens,
    ExamState state,
    GradingResult result,
    ReportScope scope,
    SectionScorecard scorecard,
    AppStrings s,
  ) {
    final String accuracyStr = scorecard.objectiveGraded > 0
        ? '${(scorecard.objectiveCorrect / scorecard.objectiveGraded * 100).round()}%'
        : '—';
    final int totalMs = state.sectionElapsed.values.fold<int>(
      0,
      (int acc, Millis m) => acc + m.value,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              scope.showsTotal710
                  ? _buildTotal710Headline(tokens, scorecard, s)
                  : _buildPracticeHeadline(tokens, scope, s),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: <Widget>[
                  _buildMetricPill(
                    tokens,
                    label: s.objectiveHitsLabel,
                    value:
                        '${scorecard.objectiveCorrect} / ${scorecard.objectiveGraded}',
                  ),
                  _buildMetricPill(
                    tokens,
                    label: s.accuracyLabel,
                    value: accuracyStr,
                  ),
                  _buildMetricPill(
                    tokens,
                    label: s.totalTimeLabel,
                    value: _formatDuration(Millis(totalMs)),
                  ),
                ],
              ),
            ],
          ),
          if (scope.showsTotal710 &&
              scorecard.total710Text == null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusFlagBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.aiPendingTotalNote,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.statusFlag,
                ),
              ),
            ),
          ],
          if (scope.showsTotal710 &&
              !result.hasAudio &&
              scorecard.total710Text != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusFlagBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.noAudioScaleNote(
                  scorecard.rawSubtotalText,
                  scorecard.total710Text!,
                  scorecard.profile.noListeningMax710,
                ),
                style: AkCetTheme.tabularStyle(
                  TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.statusFlag,
                  ),
                ),
              ),
            ),
          ],
          if (scorecard.usesPartialAnswerKeys) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusFlagBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.partialKeysEstimateNote(
                  scorecard.forSection(SectionKind.listening)?.graded ?? 0,
                  scorecard.forSection(SectionKind.reading)?.graded ?? 0,
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.statusFlag,
                ),
              ),
            ),
          ],
          if (!scope.showsTotal710) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.bgPage,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: tokens.borderHairline),
              ),
              child: Text(
                s.noTotal710Note,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ),
          ],
          if (!result.hasKey) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusErrorBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.noObjectiveKeysWarning,
                style: TextStyle(fontSize: 12, color: tokens.statusError),
              ),
            ),
          ],
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double spacing = 10;
              final double width = constraints.maxWidth;
              final int cols = width >= 720
                  ? 4
                  : width >= 420
                  ? 2
                  : 1;
              final double itemWidth = (width - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: <Widget>[
                  for (final SectionScore score in scorecard.scores)
                    SizedBox(
                      key: Key('sectionTile-${score.section.name}'),
                      width: itemWidth,
                      child: _buildSectionScoreTile(tokens, score, s),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// The 710 headline a strict mock earns once the AI scores are in, or the
  /// awaiting state that replaces it before then.
  ///
  /// No total is shown before the AI grading exists: the app cannot prove the
  /// writing and translation points, so a number there would be invented.
  Widget _buildTotal710Headline(
    AkCetTokens tokens,
    SectionScorecard scorecard,
    AppStrings s,
  ) {
    final String? totalText = scorecard.total710Text;
    final int total = scorecard.total710 ?? 0;
    final ExamProfile profile = scorecard.profile;
    final Color totalColor = total >= profile.passLine710
        ? tokens.statusPass
        : tokens.statusError;
    final String tierLabel = total >= profile.strongLine710
        ? s.tierStrongLabel(profile.strongLine710)
        : total >= profile.passLine710
        ? s.tierPassingLabel(profile.passLine710)
        : s.tierBelowLabel(profile.passLine710);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          s.scoreBreakdownTitle,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        if (totalText == null)
          Text(
            s.aiGradePending,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: tokens.textSecondary,
            ),
          )
        else
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: total.toDouble()),
            duration: AkCetMotion.of(context, AkCetMotion.emphasis),
            curve: AkCetMotion.curve,
            builder: (BuildContext context, double animatedTotal, Widget? _) {
              final double progress = (animatedTotal / 710.0).clamp(0.0, 1.0);
              final double passMarker =
                  (profile.passLine710 / 710.0).clamp(0.0, 1.0);
              final String displayTotal =
                  animatedTotal >= total ? totalText : animatedTotal.round().toString();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        displayTotal,
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: totalColor,
                          ),
                        ),
                      ),
                      Text(
                        '/ 710',
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                      if (scorecard.usesPartialAnswerKeys)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.statusFlagBg,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            s.estimatedScoreLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tokens.statusFlag,
                            ),
                          ),
                        ),
                      _buildTag(
                        label: tierLabel,
                        fg: totalColor,
                        bg: total >= profile.passLine710
                            ? tokens.statusPassBg
                            : tokens.statusErrorBg,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: LayoutBuilder(
                      builder: (
                        BuildContext context,
                        BoxConstraints constraints,
                      ) {
                        final double barWidth = constraints.maxWidth;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Container(
                              height: 7,
                              decoration: BoxDecoration(
                                color: tokens.bgSubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            Container(
                              height: 7,
                              width: barWidth * progress,
                              decoration: BoxDecoration(
                                color: totalColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            Positioned(
                              left: (barWidth * passMarker) - 1,
                              top: -2,
                              bottom: -2,
                              child: Container(
                                width: 2,
                                decoration: BoxDecoration(
                                  color: tokens.textSecondary,
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  /// The practice headline: the practised scope, and no 710 anywhere.
  Widget _buildPracticeHeadline(
    AkCetTokens tokens,
    ReportScope scope,
    AppStrings s,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          s.practiceScoreTitle,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        _buildTag(label: scope.label, fg: tokens.accent, bg: tokens.accentTint),
      ],
    );
  }

  /// One practised section's own result, or why it earned none.
  Widget _buildSectionScoreTile(
    AkCetTokens tokens,
    SectionScore score,
    AppStrings s,
  ) {
    final String title = s.sectionName(score.section);
    final String value;
    final String detail;
    switch (score.state) {
      case SectionScoreState.awaitingAi:
        value = s.aiGradePending;
        detail = '';
      case SectionScoreState.skipped:
        value = '—';
        detail = score.section == SectionKind.listening
            ? s.skippedListeningDetailLabel(
                (widget.controller.examState?.paper?.profile ??
                        ExamProfile.cet4)
                    .noListeningMax710,
              )
            : s.notAttemptedLabel;
      case SectionScoreState.blank:
        value = s.notAttemptedLabel;
        detail = '0 / ${score.max710Text}';
      case SectionScoreState.noKey:
        value = '—';
        detail = s.noObjectiveKeysWarning;
      case SectionScoreState.scored:
        value = score.points710Ratio!;
        // A subjective tile names no hit count: its points came from the AI's
        // 15-point score, which its own card shows in full.
        detail =
            score.section == SectionKind.writing ||
                score.section == SectionKind.translation
            ? ''
            : s.correctCountDetail(score.correct, score.graded);
    }
    return _buildSubScoreTile(
      tokens,
      title: title,
      score: value,
      detail: detail,
    );
  }

  Widget _buildMetricPill(
    AkCetTokens tokens, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 11, color: tokens.textMuted)),
          Text(
            value,
            style: AkCetTheme.tabularStyle(
              TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubScoreTile(
    AkCetTokens tokens, {
    required String title,
    required String score,
    required String detail,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            score,
            style: AkCetTheme.tabularStyle(
              TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: AkCetTheme.tabularStyle(
              TextStyle(fontSize: 11, color: tokens.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserKeysCard(
    AkCetTokens tokens,
    AkCetController controller,
    ExamPaper paper,
    List<_EditableKeyTarget> missingTargets,
    bool expanded,
    AppStrings s,
  ) {
    final List<_EditableKeyTarget> allTargets = _collectAllKeyTargets(paper, s);
    final List<_EditableKeyTarget> displayTargets = missingTargets.isNotEmpty
        ? missingTargets
        : allTargets;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(() => _showUserKeysOverride = !expanded),
            child: Row(
              children: <Widget>[
                Icon(Icons.vpn_key_outlined, size: 18, color: tokens.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    missingTargets.isNotEmpty
                        ? s.missingAnswerKeysHeader(missingTargets.length)
                        : s.userKeyOverridesHeader(
                            controller.activeUserKeys.length,
                          ),
                    style: AkCetTheme.tabularStyle(
                      TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: tokens.textSecondary,
                ),
              ],
            ),
          ),
          if (expanded) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              s.userKeysHelperText,
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
            const SizedBox(height: 12),
            if (displayTargets.isEmpty)
              Text(
                s.noObjectiveQuestionsInPaper,
                style: TextStyle(fontSize: 13, color: tokens.textMuted),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final _EditableKeyTarget target in displayTargets)
                    _buildSingleKeyEditor(tokens, controller, target),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSingleKeyEditor(
    AkCetTokens tokens,
    AkCetController controller,
    _EditableKeyTarget target,
  ) {
    final String currentVal =
        controller.activeUserKeys[target.num] ?? target.builtInKey;
    final TextEditingController textController = _controllerForKey(
      target.num,
      currentVal,
    );
    final FocusNode focusNode = _focusNodeForKey(target.num);

    return Container(
      width: 136,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Q${target.num.value}',
                  style: AkCetTheme.tabularStyle(
                    TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Text(
                  target.sectionLabel,
                  style: TextStyle(fontSize: 10, color: tokens.textMuted),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 48,
            child: TextField(
              key: Key('userKeyField-${target.num.value}'),
              controller: textController,
              focusNode: focusNode,
              textAlign: TextAlign.center,
              maxLength: 1,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(target.allowedPattern),
                LengthLimitingTextInputFormatter(1),
                TextInputFormatter.withFunction(
                  (TextEditingValue oldValue, TextEditingValue newValue) =>
                      newValue.copyWith(text: newValue.text.toUpperCase()),
                ),
              ],
              decoration: const InputDecoration(
                counterText: '',
                hintText: '?',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
              ),
              onChanged: (String value) {
                unawaited(controller.saveUserKey(target.num, value));
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Copy the prompt, paste the AI reply, apply its scores.
  ///
  /// The app never scores writing or translation itself, so this card is the
  /// only way those sections earn points. A reply that does not carry a usable
  /// contract block leaves the attempt exactly as it was and shows why.
  Widget _buildAiGradingCard(
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final AiGrade? grade = controller.activeAiGrade;
    final String? rawReply = controller.activeAiReply;
    final bool hasCustomProvider = controller.prefs.hasCustomAiProvider;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 18,
                        color: tokens.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        s.aiGradingTitle,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  if (hasCustomProvider)
                    _buildTag(
                      label: s.aiModelReady(controller.prefs.aiModel.trim()),
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (hasCustomProvider) ...<Widget>[
                    FilledButton.icon(
                      key: const Key('cardGradeWithAiButton'),
                      onPressed: _autoGrading || _applyingAiGrade
                          ? null
                          : () => unawaited(
                                _handleAutoGrade(context, controller, s),
                              ),
                      icon: _autoGrading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 16),
                      label: Text(
                        _autoGrading
                            ? s.gradingWithAiLabel
                            : s.gradeWithAiLabel,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(_handleCopyPrompt(context, controller, s)),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(s.copyAiPromptLabel),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _applyingAiGrade || _autoGrading
                          ? null
                          : () => unawaited(_applyAiGrade(controller, s)),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(s.applyReplyLabel),
                    ),
                  ] else ...<Widget>[
                    OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(_handleCopyPrompt(context, controller, s)),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(s.copyAiPromptLabel),
                    ),
                    FilledButton.icon(
                      onPressed: _applyingAiGrade
                          ? null
                          : () => unawaited(_applyAiGrade(controller, s)),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(s.applyAiGradeLabel),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasCustomProvider ? s.aiGradingAutoIntro : s.aiGradingIntro,
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('aiGradeReplyField'),
            controller: _aiReplyController,
            minLines: 4,
            maxLines: 10,
            decoration: InputDecoration(
              hintText: hasCustomProvider
                  ? s.aiReplyOptionalPlaceholder
                  : s.aiReplyPlaceholder,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (_aiGradeError != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusErrorBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _aiGradeError!,
                style: TextStyle(fontSize: 12, color: tokens.statusError),
              ),
            ),
          ],
          if (grade != null) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (grade.writing case final SubjectiveGrade writing)
                  _buildTag(
                    label:
                        '${s.sectionName(SectionKind.writing)} · ${s.aiScore15(writing.score15)}',
                    fg: tokens.statusPass,
                    bg: tokens.statusPassBg,
                  ),
                if (grade.translation case final SubjectiveGrade translation)
                  _buildTag(
                    label:
                        '${s.sectionName(SectionKind.translation)} · ${s.aiScore15(translation.score15)}',
                    fg: tokens.statusPass,
                    bg: tokens.statusPassBg,
                  ),
                if (grade.confidence case final AiConfidence confidence)
                  _buildTag(
                    label: s.aiConfidence(confidence.key),
                    fg: tokens.textSecondary,
                    bg: tokens.bgSubtle,
                  ),
              ],
            ),
            if (grade.notes case final String notes) ...<Widget>[
              const SizedBox(height: 8),
              SelectableText(
                notes,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ],
            if (rawReply != null && rawReply.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showAiReply = !_showAiReply),
                  icon: Icon(
                    _showAiReply
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                  ),
                  label: Text(
                    _showAiReply ? s.hideAiReplyLabel : s.showAiReplyLabel,
                  ),
                ),
              ),
              AnimatedSize(
                duration: AkCetMotion.of(context, AkCetMotion.normal),
                curve: AkCetMotion.curve,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: AkCetMotion.of(context, AkCetMotion.fast),
                  child: _showAiReply
                      ? KeyedSubtree(
                          key: const ValueKey<String>('ai-reply-open'),
                          child: _buildComparisonPane(
                            tokens,
                            label: s.aiGradingTitle,
                            text: rawReply,
                          ),
                        )
                      : const SizedBox.shrink(
                          key: ValueKey<String>('ai-reply-closed'),
                        ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _handleAutoGrade(
    BuildContext context,
    AkCetController controller,
    AppStrings s,
  ) async {
    setState(() {
      _autoGrading = true;
      _aiGradeError = null;
    });
    final AiAutoGradeOutcome outcome =
        await controller.gradeCurrentAttemptWithAi();
    if (!mounted) {
      return;
    }
    setState(() {
      _autoGrading = false;
      switch (outcome) {
        case AiAutoGradeAccepted():
          _aiGradeError = null;
        case AiAutoGradeRejected(
          :final String reply,
          :final AiGradeRejected rejection,
        ):
          _aiReplyController.text = reply;
          _aiGradeError = s.aiGradeRejected(
            rejection.reason,
            rejection.field,
            rejection.detail,
            schema:
                widget.controller.currentPaper?.profile.aiSchema ??
                ExamProfile.cet4.aiSchema,
          );
        case AiAutoGradeFailed(:final String message):
          _aiGradeError = message;
      }
    });
    if (outcome is AiAutoGradeAccepted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.aiAutoGradeSuccess(outcome.elapsedMs))),
      );
    }
  }

  Future<void> _applyAiGrade(AkCetController controller, AppStrings s) async {
    setState(() {
      _applyingAiGrade = true;
      _aiGradeError = null;
    });
    final AiGradeParseResult result = await controller.applyAiGrade(
      _aiReplyController.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _applyingAiGrade = false;
      _aiGradeError = switch (result) {
        AiGradeRejected(
          :final AiGradeRejection reason,
          :final String field,
          :final String detail,
        ) =>
          s.aiGradeRejected(
            reason,
            field,
            detail,
            schema:
                widget.controller.currentPaper?.profile.aiSchema ??
                ExamProfile.cet4.aiSchema,
          ),
        AiGradeAccepted() => null,
      };
    });
  }

  /// One writing or translation section: its draft, its reference, and the AI
  /// score and feedback once they exist.
  Widget _buildSubjectiveCard({
    required AkCetTokens tokens,
    required AppStrings s,
    required SectionKind section,
    required SubjectiveGrade? grade,
    required String draft,
    required String? referenceText,
    required bool showReference,
    required VoidCallback onToggleReference,
  }) {
    final int wordCount = TextStats.countWords(draft);
    return Container(
      key: Key('subjectiveCard-${section.name}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                s.sectionName(section),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildTag(
                    label: s.wordCountLabel(wordCount),
                    fg: tokens.textSecondary,
                    bg: tokens.bgSubtle,
                  ),
                  const SizedBox(width: 8),
                  if (referenceText != null && referenceText.trim().isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: onToggleReference,
                      icon: Icon(
                        showReference
                            ? Icons.visibility_off_outlined
                            : Icons.compare_arrows_rounded,
                        size: 16,
                      ),
                      label: Text(
                        showReference
                            ? s.hideReferenceLabel
                            : s.showReferenceLabel,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (grade == null)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.bgPage,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: tokens.borderHairline),
              ),
              child: Text(
                s.aiGradePending,
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            )
          else ...<Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: _buildTag(
                label: s.aiScore15(grade.score15),
                fg: tokens.accent,
                bg: tokens.accentTint,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              s.aiFeedbackTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              grade.feedback,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: tokens.textPrimary,
              ),
            ),
          ],
          AnimatedSize(
            duration: AkCetMotion.of(context, AkCetMotion.normal),
            curve: AkCetMotion.curve,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: AkCetMotion.of(context, AkCetMotion.fast),
              transitionBuilder: AkCetMotion.fadeSlideTransition,
              child: showReference &&
                      referenceText != null &&
                      referenceText.trim().isNotEmpty
                  ? Padding(
                      key: ValueKey<String>('ref-open-${section.name}'),
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Divider(),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (
                              BuildContext context,
                              BoxConstraints constraints,
                            ) {
                              final bool sideBySide =
                                  constraints.maxWidth >= 740;
                              final Widget draftBox = _buildComparisonPane(
                                tokens,
                                label: s.yourResponseLabel,
                                text: draft.trim().isEmpty
                                    ? s.noResponsePlaceholder
                                    : draft,
                              );
                              final Widget refBox = _buildComparisonPane(
                                tokens,
                                label: s.referenceBadge,
                                text: referenceText,
                                highlightAccent: true,
                              );
                              if (sideBySide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(child: draftBox),
                                    const SizedBox(width: 12),
                                    Expanded(child: refBox),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  draftBox,
                                  const SizedBox(height: 10),
                                  refBox,
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    )
                  : SizedBox.shrink(
                      key: ValueKey<String>('ref-closed-${section.name}'),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonPane(
    AkCetTokens tokens, {
    required String label,
    required String text,
    bool highlightAccent = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlightAccent ? tokens.accentTint : tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlightAccent ? tokens.accent : tokens.borderHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: highlightAccent ? tokens.accent : tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            text,
            style: AkCetTheme.passageStyle(tokens, scale: 0.9),
          ),
        ],
      ),
    );
  }

  Widget _buildObjectiveReviewSection(
    AkCetTokens tokens,
    ExamPaper paper,
    ExamState state,
    GradingResult result,
    AppStrings s,
  ) {
    final List<QuestionGradeDetail> clozeDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> matchDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> carefulDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> otherReading = <QuestionGradeDetail>[];

    for (final QuestionGradeDetail detail in result.rDetails) {
      switch (paper.readingQuestionSubType(detail.num)) {
        case ReadingSubType.cloze:
          clozeDetails.add(detail);
        case ReadingSubType.match:
          matchDetails.add(detail);
        case ReadingSubType.careful:
          carefulDetails.add(detail);
        case null:
          otherReading.add(detail);
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                s.objectiveReviewTitle,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  FilterChip(
                    label: Text(s.filterAll),
                    selected: _reviewFilter == _ReviewFilter.all,
                    onSelected: (bool _) =>
                        setState(() => _reviewFilter = _ReviewFilter.all),
                  ),
                  FilterChip(
                    label: Text(s.wrongOnlyFilter),
                    selected: _reviewFilter == _ReviewFilter.wrongOnly,
                    onSelected: (bool _) =>
                        setState(() => _reviewFilter = _ReviewFilter.wrongOnly),
                  ),
                  FilterChip(
                    label: Text(s.flaggedOnlyFilter),
                    selected: _reviewFilter == _ReviewFilter.flaggedOnly,
                    onSelected: (bool _) => setState(
                      () => _reviewFilter = _ReviewFilter.flaggedOnly,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (result.hasAudio && result.lDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.sectionName(SectionKind.listening),
              details: result.lDetails,
              isListening: true,
              s: s,
            ),
          ],
          if (clozeDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingClozeGroup,
              details: clozeDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (matchDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingMatchGroup,
              details: matchDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (carefulDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingCarefulGroup,
              details: carefulDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (otherReading.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingOtherGroup,
              details: otherReading,
              isListening: false,
              s: s,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReviewGroup({
    required AkCetTokens tokens,
    required ExamPaper paper,
    required ExamState state,
    required String groupTitle,
    required List<QuestionGradeDetail> details,
    required bool isListening,
    required AppStrings s,
  }) {
    final List<QuestionGradeDetail> filtered = details.where((
      QuestionGradeDetail d,
    ) {
      return switch (_reviewFilter) {
        _ReviewFilter.all => true,
        _ReviewFilter.wrongOnly => d.isCorrect == false,
        _ReviewFilter.flaggedOnly => state.flaggedQuestions.contains(d.num),
      };
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          groupTitle,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Text(
            s.noQuestionsMatchFilter,
            style: TextStyle(fontSize: 12, color: tokens.textMuted),
          )
        else
          for (final QuestionGradeDetail d in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildQuestionReviewTile(
                tokens,
                paper: paper,
                state: state,
                detail: d,
                isListening: isListening,
                s: s,
              ),
            ),
      ],
    );
  }

  Widget _buildQuestionReviewTile(
    AkCetTokens tokens, {
    required ExamPaper paper,
    required ExamState state,
    required QuestionGradeDetail detail,
    required bool isListening,
    required AppStrings s,
  }) {
    final bool flagged = state.flaggedQuestions.contains(detail.num);
    final bool expanded = _expandedQuestions.contains(detail.num.value);
    final Color statusFg = detail.isCorrect == true
        ? tokens.statusPass
        : detail.isCorrect == false
        ? tokens.statusError
        : tokens.textSecondary;
    final Color statusBg = detail.isCorrect == true
        ? tokens.statusPassBg
        : detail.isCorrect == false
        ? tokens.statusErrorBg
        : tokens.bgSubtle;
    final String statusText = detail.isCorrect == true
        ? s.statusCorrect
        : detail.isCorrect == false
        ? s.statusWrong
        : s.statusNoKey;
    final String userStr = detail.userAnswer.isEmpty ? '—' : detail.userAnswer;
    final String keyStr = detail.correctAnswer.isEmpty
        ? '?'
        : detail.correctAnswer;

    return Container(
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: detail.isCorrect == false
              ? tokens.statusError
              : tokens.borderHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              setState(() {
                if (!_expandedQuestions.remove(detail.num.value)) {
                  _expandedQuestions.add(detail.num.value);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        'Q${detail.num.value}',
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      _buildTag(label: statusText, fg: statusFg, bg: statusBg),
                      if (flagged)
                        _buildTag(
                          label: s.flaggedLabel,
                          fg: tokens.statusFlag,
                          bg: tokens.statusFlagBg,
                        ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        s.youLabel(userStr),
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: statusFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        s.keyLabel(keyStr),
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tokens.statusPass,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: tokens.textSecondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...<Widget>[
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(12),
              child: _buildQuestionStemPreview(
                tokens: tokens,
                paper: paper,
                detail: detail,
                isListening: isListening,
                s: s,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionStemPreview({
    required AkCetTokens tokens,
    required ExamPaper paper,
    required QuestionGradeDetail detail,
    required bool isListening,
    required AppStrings s,
  }) {
    if (isListening) {
      final McqQuestion? q = _findListeningQuestion(paper, detail.num);
      if (q == null) {
        return Text(
          s.listeningStemUnavailable(detail.num.value),
          style: TextStyle(fontSize: 13, color: tokens.textSecondary),
        );
      }
      return _buildMcqPreview(tokens, q);
    }

    final ReadingSubType? subType = paper.readingQuestionSubType(detail.num);
    switch (subType) {
      case ReadingSubType.careful:
        final McqQuestion? q = paper.findCarefulQuestion(detail.num);
        return q != null
            ? _buildMcqPreview(tokens, q)
            : Text(
                s.carefulQuestionUnavailable,
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              );
      case ReadingSubType.match:
        final MatchStatement? stmt = _findMatchStatement(paper, detail.num);
        return Text(
          stmt != null && stmt.stem.isNotEmpty
              ? stmt.stem
              : s.matchingStatementUnavailable,
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: tokens.textPrimary,
          ),
        );
      case ReadingSubType.cloze:
        final ClozeSection? cloze = paper.cloze;
        if (cloze == null) {
          return Text(
            s.clozeDataUnavailable,
            style: TextStyle(fontSize: 13, color: tokens.textSecondary),
          );
        }
        final String keyWord = _lookupClozeWord(cloze, detail.correctAnswer);
        final String userWord = _lookupClozeWord(cloze, detail.userAnswer);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (userWord.isNotEmpty || keyWord.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  s.clozeWordComparison(
                    userWord.isEmpty ? '—' : userWord,
                    keyWord.isEmpty ? '?' : keyWord,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            Text(
              s.clozeBlankLabel(detail.num.value),
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
          ],
        );
      case null:
        return Text(
          s.questionDetailsUnavailable,
          style: TextStyle(fontSize: 13, color: tokens.textSecondary),
        );
    }
  }

  Widget _buildMcqPreview(AkCetTokens tokens, McqQuestion q) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (q.stem.isNotEmpty) ...<Widget>[
          Text(
            q.stem,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.5,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        for (int i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                OptionLetterBadge(
                  letter: String.fromCharCode(65 + i),
                  isSelected: false,
                  isEliminated: false,
                  tokens: tokens,
                  size: 20,
                  fontSize: 11,
                  idleBackgroundColor: tokens.bgSubtle,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    q.options[i],
                    style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTag({
    required String label,
    required Color fg,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  List<_EditableKeyTarget> _collectMissingKeyTargets(
    ExamPaper paper,
    bool hasAudio,
    AppStrings s,
    Map<QuestionNum, String> userKeys,
  ) {
    return _collectAllKeyTargets(paper, s, includeListening: hasAudio)
        .where(
          (_EditableKeyTarget t) =>
              t.builtInKey.trim().isEmpty &&
              (userKeys[t.num] ?? '').trim().isEmpty,
        )
        .toList();
  }

  List<_EditableKeyTarget> _collectAllKeyTargets(
    ExamPaper paper,
    AppStrings s, {
    bool includeListening = true,
  }) {
    final List<_EditableKeyTarget> targets = <_EditableKeyTarget>[];
    if (includeListening) {
      for (final McqQuestion q in paper.listeningQuestions) {
        targets.add(
          _EditableKeyTarget(
            num: q.num,
            sectionLabel: s.sectionName(SectionKind.listening),
            builtInKey: paper.listeningKeys[q.num] ?? '',
            allowedPattern: _mcqAllowedPattern(q.options.length),
          ),
        );
      }
    }
    final ClozeSection? cloze = paper.cloze;
    if (cloze != null) {
      final RegExp clozePattern = _letterSetPattern(
        cloze.wordBank.map((ClozeWordItem item) => item.letter),
        fallback: 'A-O',
      );
      for (final QuestionNum q in cloze.blankNums) {
        targets.add(
          _EditableKeyTarget(
            num: q,
            sectionLabel: s.readingSubTypeName(ReadingSubType.cloze),
            builtInKey: paper.readingKeys[q] ?? '',
            allowedPattern: clozePattern,
          ),
        );
      }
    }
    final MatchSection? match = paper.match;
    if (match != null) {
      final RegExp matchPattern = _letterSetPattern(
        match.paragraphs.map((MatchParagraph p) => p.letter),
        fallback: 'A-Q',
      );
      for (final MatchStatement st in match.statements) {
        targets.add(
          _EditableKeyTarget(
            num: st.num,
            sectionLabel: s.readingSubTypeName(ReadingSubType.match),
            builtInKey: paper.readingKeys[st.num] ?? '',
            allowedPattern: matchPattern,
          ),
        );
      }
    }
    final CarefulSection? careful = paper.careful;
    if (careful != null) {
      for (final CarefulPassage p in careful.passages) {
        for (final McqQuestion q in p.questions) {
          targets.add(
            _EditableKeyTarget(
              num: q.num,
              sectionLabel: s.readingSubTypeName(ReadingSubType.careful),
              builtInKey: paper.readingKeys[q.num] ?? '',
              allowedPattern: _mcqAllowedPattern(q.options.length),
            ),
          );
        }
      }
    }
    targets.sort(
      (_EditableKeyTarget a, _EditableKeyTarget b) =>
          a.num.value.compareTo(b.num.value),
    );
    return targets;
  }

  static String _builtInKeyFor(ExamPaper paper, QuestionNum num) {
    if (paper.listeningQuestions.any((McqQuestion q) => q.num == num)) {
      return paper.listeningKeys[num] ?? '';
    }
    return paper.readingKeys[num] ?? '';
  }

  static RegExp _mcqAllowedPattern(int optionCount) {
    final int count = optionCount > 0 ? optionCount.clamp(1, 26) : 4;
    final String lastUpper = String.fromCharCode(64 + count);
    final String lastLower = String.fromCharCode(96 + count);
    return RegExp('[A-${lastUpper}a-$lastLower]');
  }

  static RegExp _letterSetPattern(
    Iterable<String> rawLetters, {
    required String fallback,
  }) {
    final StringBuffer buf = StringBuffer();
    final Set<String> seen = <String>{};
    final RegExp singleLetter = RegExp(r'^[A-Z]$');
    for (final String raw in rawLetters) {
      final String upper = raw.trim().toUpperCase();
      if (singleLetter.hasMatch(upper) && seen.add(upper)) {
        buf.write(upper);
        buf.write(upper.toLowerCase());
      }
    }
    if (buf.isEmpty) {
      return RegExp('[$fallback${fallback.toLowerCase()}]');
    }
    return RegExp('[${buf.toString()}]');
  }

  static McqQuestion? _findListeningQuestion(ExamPaper paper, QuestionNum num) {
    for (final McqQuestion q in paper.listeningQuestions) {
      if (q.num == num) {
        return q;
      }
    }
    return null;
  }

  static MatchStatement? _findMatchStatement(ExamPaper paper, QuestionNum num) {
    final MatchSection? match = paper.match;
    if (match == null) {
      return null;
    }
    for (final MatchStatement s in match.statements) {
      if (s.num == num) {
        return s;
      }
    }
    return null;
  }

  static String _lookupClozeWord(ClozeSection cloze, String letter) {
    final String upper = letter.trim().toUpperCase();
    if (upper.isEmpty) {
      return '';
    }
    for (final ClozeWordItem item in cloze.wordBank) {
      if (item.letter.trim().toUpperCase() == upper) {
        return '${item.letter} ${item.word}';
      }
    }
    return '';
  }

  static String _formatDuration(Millis ms) {
    final int totalSec = ms.value ~/ 1000;
    final int mins = totalSec ~/ 60;
    final int secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

final class _EditableKeyTarget {
  const _EditableKeyTarget({
    required this.num,
    required this.sectionLabel,
    required this.builtInKey,
    required this.allowedPattern,
  });

  final QuestionNum num;
  final String sectionLabel;
  final String builtInKey;
  final RegExp allowedPattern;
}
