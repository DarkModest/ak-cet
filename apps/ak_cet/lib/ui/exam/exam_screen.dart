import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';
import 'exam_bottom_bar.dart';
import 'exam_top_bar.dart';
import 'option_badge.dart';
import 'reading_workspace.dart';

class ExamScreen extends StatefulWidget {
  const ExamScreen({
    super.key,
    required this.controller,
  });

  final AkCetController controller;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  static const List<String> _mcqLetters = <String>['A', 'B', 'C', 'D'];
  static const List<double> _speedOptions = <double>[0.8, 1.0, 1.2, 1.5];
  static final RegExp _wordRe = RegExp(r'\S+');

  late final TextEditingController _writingController;
  late final TextEditingController _translationController;
  late final FocusNode _writingFocus;
  late final FocusNode _translationFocus;
  bool _showWritingRef = false;
  bool _showTranslationRef = false;

  @override
  void initState() {
    super.initState();
    final ExamState? initial = widget.controller.examState;
    _writingController = TextEditingController(text: initial?.writingDraft ?? '');
    _translationController =
        TextEditingController(text: initial?.translationDraft ?? '');
    _writingFocus = FocusNode();
    _translationFocus = FocusNode();
    if (initial?.mode case PracticeMode(:final bool instantReveal)) {
      _showWritingRef = instantReveal;
      _showTranslationRef = instantReveal;
    }
  }

  @override
  void didUpdateWidget(covariant ExamScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDraftControllers();
  }

  void _syncDraftControllers() {
    final ExamState? state = widget.controller.examState;
    if (state == null) {
      return;
    }
    _syncControllerText(_writingController, state.writingDraft);
    _syncControllerText(_translationController, state.translationDraft);
  }

  static void _syncControllerText(
    TextEditingController controller,
    String nextText,
  ) {
    final TextRange composing = controller.value.composing;
    if (composing.isValid && !composing.isCollapsed) {
      return;
    }
    if (controller.text == nextText) {
      return;
    }
    final TextSelection prev = controller.selection;
    final int maxOffset = nextText.length;
    final TextSelection nextSelection;
    if (prev.isValid) {
      nextSelection = TextSelection(
        baseOffset: prev.baseOffset.clamp(0, maxOffset),
        extentOffset: prev.extentOffset.clamp(0, maxOffset),
      );
    } else {
      nextSelection = TextSelection.collapsed(offset: maxOffset);
    }
    controller.value = TextEditingValue(
      text: nextText,
      selection: nextSelection,
    );
  }

  Widget _buildErrorBanner(
    AkCetTokens tokens,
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
            onPressed: widget.controller.clearError,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _writingController.dispose();
    _translationController.dispose();
    _writingFocus.dispose();
    _translationFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    final ExamState? state = widget.controller.examState;
    final ExamPaper? paper = state?.paper;
    if (state == null || paper == null) {
      return Scaffold(
        backgroundColor: tokens.bgPage,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    _syncDraftControllers();

    final AppStrings s = AppStrings.of(context);
    final ExamPhase phase = state.phase;
    final bool isPaused = phase is PausedVeilPhase;
    if (!isPaused && phase is! RunningPhase) {
      return Scaffold(
        backgroundColor: tokens.bgPage,
        body: const SizedBox.shrink(),
      );
    }

    final bool showBottomBar = !isPaused &&
        ((phase as RunningPhase).section == SectionKind.listening ||
            phase.section == SectionKind.reading);
    final String bodyKey = isPaused
        ? 'exam-paused-${phase.resumeTo.section.name}'
        : 'exam-${(phase as RunningPhase).section.name}-'
            '${phase.section == SectionKind.reading ? state.activeReadingSubType.name : 'all'}';

    return Scaffold(
      backgroundColor: tokens.bgPage,
      body: Column(
        children: <Widget>[
          ExamTopBar(controller: widget.controller, state: state),
          if (widget.controller.errorMessage != null)
            _buildErrorBanner(tokens, widget.controller.errorMessage!, s),
          Expanded(
            child: AnimatedSwitcher(
              duration: AkCetMotion.of(context, AkCetMotion.normal),
              switchInCurve: AkCetMotion.curve,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return AkCetMotion.fadeSlideTransition(
                  child,
                  animation,
                  beginOffset: const Offset(0, 0.018),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<String>(bodyKey),
                child: isPaused
                    ? _PausedVeilOverlay(
                        paperTitle: s.paperTitle(paper.summary),
                        section: phase.resumeTo.section,
                        tokens: tokens,
                        onResume: _onResumeFromPause,
                      )
                    : _buildSectionBody(
                        context,
                        tokens,
                        state,
                        phase as RunningPhase,
                        paper,
                      ),
              ),
            ),
          ),
          if (showBottomBar)
            ExamBottomBar(controller: widget.controller, state: state),
        ],
      ),
    );
  }

  void _onResumeFromPause() {
    widget.controller.dispatch(const TogglePauseVeil());
  }

  Widget _buildSectionBody(
    BuildContext context,
    AkCetTokens tokens,
    ExamState state,
    RunningPhase running,
    ExamPaper paper,
  ) {
    final AppStrings s = AppStrings.of(context);
    switch (running.section) {
      case SectionKind.writing:
        return _buildDraftWorkspace(
          context,
          tokens,
          s,
          state: state,
          paper: paper,
          section: SectionKind.writing,
          title: s.partWritingTitle,
          prompt: paper.writingPrompt,
          hint: s.writingHint(paper.profile),
          referenceText: paper.references.writing,
          textController: _writingController,
          focusNode: _writingFocus,
          showReference: _showWritingRef,
          onToggleReference: () {
            setState(() {
              _showWritingRef = !_showWritingRef;
            });
          },
        );
      case SectionKind.translation:
        return _buildDraftWorkspace(
          context,
          tokens,
          s,
          state: state,
          paper: paper,
          section: SectionKind.translation,
          title: s.partTranslationTitle,
          prompt: paper.translationZh,
          hint: s.translationHint,
          referenceText: paper.references.translation,
          textController: _translationController,
          focusNode: _translationFocus,
          showReference: _showTranslationRef,
          onToggleReference: () {
            setState(() {
              _showTranslationRef = !_showTranslationRef;
            });
          },
        );
      case SectionKind.listening:
        return _buildListeningWorkspace(context, tokens, state, running, paper);
      case SectionKind.reading:
        return ReadingWorkspace(
          controller: widget.controller,
          state: state,
          running: running,
          paper: paper,
        );
    }
  }

  Widget _buildDraftWorkspace(
    BuildContext context,
    AkCetTokens tokens,
    AppStrings s, {
    required ExamState state,
    required ExamPaper paper,
    required SectionKind section,
    required String title,
    required String prompt,
    required String hint,
    required String? referenceText,
    required TextEditingController textController,
    required FocusNode focusNode,
    required bool showReference,
    required VoidCallback onToggleReference,
  }) {
    final bool strict = state.mode is StrictMockMode;
    final int wordCount = _wordRe.allMatches(textController.text).length;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool sideBySide = constraints.maxWidth >= 900;
        final Widget promptPane = SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: tokens.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: tokens.borderHairline),
                ),
                child: Text(
                  prompt.isEmpty ? s.noPromptText : prompt,
                  style: AkCetTheme.passageStyle(
                    tokens,
                    scale: widget.controller.fontScale,
                  ),
                ),
              ),
              if (!strict && referenceText != null && referenceText.isNotEmpty)
                ...<Widget>[
                  const SizedBox(height: 12),
                  _ReferenceSampleCard(
                    referenceText: referenceText,
                    expanded: showReference,
                    fontScale: widget.controller.fontScale,
                    tokens: tokens,
                    onToggle: onToggleReference,
                  ),
                ],
            ],
          ),
        );

        final Widget editorPane = Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    section == SectionKind.writing
                        ? s.yourCompositionLabel
                        : s.yourTranslationLabel,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.bgSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: tokens.borderHairline),
                    ),
                    child: Text(
                      s.wordCountLabel(wordCount),
                      style: AkCetTheme.tabularStyle(
                        (Theme.of(context).textTheme.labelMedium ??
                                const TextStyle(fontSize: 13))
                            .copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TextField(
                  controller: textController,
                  focusNode: focusNode,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  autocorrect: !strict,
                  enableSuggestions: !strict,
                  spellCheckConfiguration: strict
                      ? const SpellCheckConfiguration.disabled()
                      : null,
                  style: TextStyle(
                    fontFamily: AkCetTheme.uiFontFamily,
                    fontFamilyFallback: AkCetTheme.cjkFontFallback,
                    fontSize: 15 * widget.controller.fontScale,
                    height: 1.6,
                    color: tokens.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    contentPadding: const EdgeInsets.all(14),
                  ),
                  onChanged: (String text) => widget.controller.dispatch(
                    UpdateDraftText(section: section, text: text),
                  ),
                ),
              ),
            ],
          ),
        );

        if (sideBySide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 44, child: promptPane),
              VerticalDivider(width: 1, thickness: 1, color: tokens.borderHairline),
              Expanded(flex: 56, child: editorPane),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(flex: 4, child: promptPane),
            Divider(height: 1, thickness: 1, color: tokens.borderHairline),
            Expanded(flex: 6, child: editorPane),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Listening
  // ---------------------------------------------------------------------------

  Widget _buildListeningWorkspace(
    BuildContext context,
    AkCetTokens tokens,
    ExamState state,
    RunningPhase running,
    ExamPaper paper,
  ) {
    final bool hasQuestions = paper.listeningQuestions.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ListeningAudioBar(
          controller: widget.controller,
          summary: paper.summary,
          tokens: tokens,
          onLoadLocalFile: () => _promptLocalAudioFile(context, tokens),
        ),
        Expanded(
          child: !hasQuestions && paper.listeningSections.isEmpty
              ? Center(
                  child: Text(
                    AppStrings.of(context).noListeningQuestions,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: paper.listeningSections.length,
                  itemBuilder: (BuildContext context, int secIndex) {
                    final ListeningSection sec =
                        paper.listeningSections[secIndex];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            sec.name,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: tokens.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 10),
                          if (sec.questions.isEmpty &&
                              sec.rawText.trim().isNotEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: tokens.bgSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: tokens.borderHairline),
                              ),
                              child: Text(
                                sec.rawText,
                                style: AkCetTheme.passageStyle(
                                  tokens,
                                  scale: widget.controller.fontScale,
                                ),
                              ),
                            )
                          else if (sec.questions.isNotEmpty)
                            LayoutBuilder(
                              builder: (
                                BuildContext context,
                                BoxConstraints constraints,
                              ) {
                                final bool twoColumns =
                                    constraints.maxWidth >= 900;
                                if (!twoColumns) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      for (final McqQuestion q in sec.questions)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: _buildListeningQuestionCard(
                                            context,
                                            tokens,
                                            state,
                                            running,
                                            paper,
                                            q,
                                          ),
                                        ),
                                    ],
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    for (int i = 0;
                                        i < sec.questions.length;
                                        i += 2)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: <Widget>[
                                              Expanded(
                                                child:
                                                    _buildListeningQuestionCard(
                                                  context,
                                                  tokens,
                                                  state,
                                                  running,
                                                  paper,
                                                  sec.questions[i],
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: i + 1 <
                                                        sec.questions.length
                                                    ? _buildListeningQuestionCard(
                                                        context,
                                                        tokens,
                                                        state,
                                                        running,
                                                        paper,
                                                        sec.questions[i + 1],
                                                      )
                                                    : const SizedBox.shrink(),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildListeningQuestionCard(
    BuildContext context,
    AkCetTokens tokens,
    ExamState state,
    RunningPhase running,
    ExamPaper paper,
    McqQuestion q,
  ) {
    final bool isActive = running.activeQuestion == q.num;
    final String picked =
        (state.listeningAnswers[q.num] ?? '').trim().toUpperCase();
    final Set<String> elims = state.eliminations[q.num] ?? const <String>{};
    final bool isFlagged = state.flaggedQuestions.contains(q.num);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive ? tokens.accent : tokens.borderHairline,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            onTap: () => widget.controller.dispatch(SelectQuestion(q.num)),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isActive ? tokens.accent : tokens.bgSubtle,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Q${q.num.value}',
                    style: AkCetTheme.tabularStyle(
                      (Theme.of(context).textTheme.labelMedium ??
                              const TextStyle(fontSize: 13))
                          .copyWith(
                        color: isActive
                            ? Theme.of(context).colorScheme.onPrimary
                            : tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (q.stem.isNotEmpty)
                  Expanded(
                    child: Text(
                      q.stem,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: tokens.textPrimary,
                            fontSize: 14 * widget.controller.fontScale,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  )
                else
                  const Spacer(),
                if (isFlagged)
                  Icon(Icons.flag, size: 16, color: tokens.statusFlag),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0;
              i < q.options.length && i < _mcqLetters.length;
              i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            McqOptionRow(
              letter: _mcqLetters[i],
              text: q.options[i],
              isSelected: picked == _mcqLetters[i],
              isEliminated: elims.contains(_mcqLetters[i]),
              fontScale: widget.controller.fontScale,
              tokens: tokens,
              onTap: () => widget.controller.dispatch(
                PickOption(num: q.num, option: _mcqLetters[i]),
              ),
              onEliminate: () => widget.controller.dispatch(
                ToggleEliminate(num: q.num, option: _mcqLetters[i]),
              ),
            ),
          ],
          if (state.mode case final PracticeMode practiceMode) ...<Widget>[
            const SizedBox(height: 8),
            _ListeningRevealRow(
              controller: widget.controller,
              state: state,
              practiceMode: practiceMode,
              paper: paper,
              questionNum: q.num,
              userAnswer: picked,
              tokens: tokens,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _promptLocalAudioFile(
    BuildContext context,
    AkCetTokens tokens,
  ) async {
    final TextEditingController pathCtrl = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          final AppStrings s = AppStrings.of(dialogContext);
          return AlertDialog(
            title: Text(s.loadLocalAudioTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  s.loadLocalAudioDesc,
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pathCtrl,
                  decoration: InputDecoration(
                    labelText: s.audioFilePathLabel,
                    hintText: 'C:/path/to/listening.m4a',
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () async {
                  try {
                    final XFile? file = await openFile(
                      acceptedTypeGroups: <XTypeGroup>[
                        XTypeGroup(
                          label: s.audioFileTypeLabel,
                          extensions: const <String>[
                            'mp3',
                            'm4a',
                            'aac',
                            'wav',
                            'ogg',
                            'flac',
                          ],
                        ),
                      ],
                    );
                    if (file != null) {
                      pathCtrl.text = file.path;
                    }
                  } on MissingPluginException {
                    // Fallback to manual text entry when file_selector plugin is absent.
                  }
                },
                child: Text(s.browseLabel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.cancelLabel),
              ),
              FilledButton(
                onPressed: () {
                  final String path = pathCtrl.text.trim();
                  if (path.isNotEmpty) {
                    unawaited(
                      widget.controller.loadLocalAudioFile(path).catchError((
                        Object error,
                      ) {
                        if (!mounted) {
                          return;
                        }
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppStrings.of(this.context)
                                  .audioFetchFailed('$error'),
                            ),
                          ),
                        );
                      }),
                    );
                    Navigator.of(dialogContext).pop();
                  }
                },
                child: Text(s.loadLabel),
              ),
            ],
          );
        },
      );
    } finally {
      pathCtrl.dispose();
    }
  }
}

class _PausedVeilOverlay extends StatelessWidget {
  const _PausedVeilOverlay({
    required this.paperTitle,
    required this.section,
    required this.tokens,
    required this.onResume,
  });

  final String paperTitle;
  final SectionKind section;
  final AkCetTokens tokens;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    return Container(
      width: double.infinity,
      color: tokens.bgPage,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.pause_circle_outline,
                    size: 48,
                    color: tokens.accent,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.examPausedTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$paperTitle · ${s.sectionName(section)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.examPausedSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(s.resumeExamLabel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReferenceSampleCard extends StatelessWidget {
  const _ReferenceSampleCard({
    required this.referenceText,
    required this.expanded,
    required this.fontScale,
    required this.tokens,
    required this.onToggle,
  });

  final String referenceText;
  final bool expanded;
  final double fontScale;
  final AkCetTokens tokens;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.accentTint,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s.referenceBadge,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: tokens.accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.sampleAnswerLabel,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: tokens.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...<Widget>[
            Divider(height: 1, thickness: 1, color: tokens.borderHairline),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                referenceText,
                style: AkCetTheme.passageStyle(tokens, scale: fontScale),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ListeningAudioBar extends StatelessWidget {
  const _ListeningAudioBar({
    required this.controller,
    required this.summary,
    required this.tokens,
    required this.onLoadLocalFile,
  });

  final AkCetController controller;
  final PaperSummary summary;
  final AkCetTokens tokens;
  final VoidCallback onLoadLocalFile;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final AudioPlaybackState audio = controller.audioState;
    final AudioFetchEvent? fetchEvent = controller.audioFetchEvent;
    final bool isPlaying = audio.status == AudioPlaybackStatus.playing;
    final int durationMs = audio.duration.value;
    final int posMs =
        durationMs > 0 ? audio.position.value.clamp(0, durationMs) : 0;
    final bool canFetchBili = _hasBiliPage(summary);
    final bool isFetchingBili =
        controller.isFetchingAudio || fetchEvent is AudioFetchProgress;
    final bool missingBiliPage =
        summary.listeningSource is StandardListening && !canFetchBili;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => controller.dispatch(
                  const AudioControl(action: AudioControlAction.togglePlayPause),
                ),
                icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow, size: 18),
                label: Text(isPlaying ? s.pauseLabel : s.playLabel),
              ),
              Text(
                '${_formatMs(posMs)} / ${_formatMs(durationMs)}',
                style: AkCetTheme.tabularStyle(
                  (Theme.of(context).textTheme.labelMedium ??
                          const TextStyle(fontSize: 13))
                      .copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final double speed in _ExamScreenState._speedOptions)
                _SpeedChip(
                  speed: speed,
                  selected: (audio.speed - speed).abs() < 0.05,
                  tokens: tokens,
                  onTap: () => controller.dispatch(
                    AudioControl(
                      action: AudioControlAction.setSpeed,
                      speed: speed,
                    ),
                  ),
                ),
              if (canFetchBili)
                OutlinedButton.icon(
                  onPressed: isFetchingBili
                      ? null
                      : () => unawaited(
                            controller.fetchBiliAudioForPaper(summary),
                          ),
                  icon: const Icon(Icons.cloud_download_outlined, size: 17),
                  label: Text(s.fetchBilibiliAudioLabel),
                ),
              if (missingBiliPage)
                FilledButton.tonalIcon(
                  onPressed: onLoadLocalFile,
                  icon: const Icon(Icons.folder_open, size: 17),
                  label: Text(s.loadLocalAudioTitle),
                )
              else
                OutlinedButton.icon(
                  onPressed: onLoadLocalFile,
                  icon: const Icon(Icons.folder_open, size: 17),
                  label: Text(s.loadLocalAudioTitle),
                ),
            ],
          ),
          Slider(
            value: posMs.toDouble(),
            max: durationMs > 0 ? durationMs.toDouble() : 1.0,
            onChanged: durationMs > 0
                ? (double value) => controller.dispatch(
                      AudioControl(
                        action: AudioControlAction.seek,
                        position: Millis(value.round()),
                      ),
                    )
                : null,
          ),
          if (fetchEvent != null) _buildFetchStatus(context, fetchEvent, s),
          if (audio.errorMessage != null &&
              audio.errorMessage!.isNotEmpty)
            Text(
              audio.errorMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.statusError,
                  ),
            ),
        ],
      ),
    );
  }

  Widget _buildFetchStatus(
    BuildContext context,
    AudioFetchEvent event,
    AppStrings s,
  ) {
    switch (event) {
      case AudioFetchProgress():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LinearProgressIndicator(value: event.fraction),
            const SizedBox(height: 4),
            Text(
              s.downloadingBytes(event.receivedBytes),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
            ),
          ],
        );
      case AudioFetchCompleted(:final String localPath):
        return Text(
          s.audioReadyPath(localPath),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.statusPass,
              ),
        );
      case AudioFetchFailed(:final String message):
        return Text(
          s.audioFetchFailed(message),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.statusError,
              ),
        );
    }
  }

  bool _hasBiliPage(PaperSummary summary) {
    return switch (summary.listeningSource) {
      StandardListening(:final int? biliPage) => biliPage != null,
      NoListening() => false,
    };
  }

  static String _formatMs(int ms) {
    final int totalSeconds = ms ~/ 1000;
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({
    required this.speed,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final double speed;
  final bool selected;
  final AkCetTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AkCetMotion.of(context, AkCetMotion.fast),
      curve: AkCetMotion.curve,
      decoration: BoxDecoration(
        color: selected ? tokens.accentTint : tokens.bgSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? tokens.accent : tokens.borderHairline,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Text(
              '${speed.toStringAsFixed(1)}x',
              style: AkCetTheme.tabularStyle(
                (Theme.of(context).textTheme.labelMedium ??
                        const TextStyle(fontSize: 12))
                    .copyWith(
                  color: selected ? tokens.accent : tokens.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ListeningRevealRow extends StatelessWidget {
  const _ListeningRevealRow({
    required this.controller,
    required this.state,
    required this.practiceMode,
    required this.paper,
    required this.questionNum,
    required this.userAnswer,
    required this.tokens,
  });

  final AkCetController controller;
  final ExamState state;
  final PracticeMode practiceMode;
  final ExamPaper paper;
  final QuestionNum questionNum;
  final String userAnswer;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final bool isRevealed = state.revealedQuestions.contains(questionNum) ||
        (practiceMode.instantReveal && userAnswer.isNotEmpty);
    if (!isRevealed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () =>
              controller.dispatch(RevealPracticeAnswer(questionNum)),
          icon: const Icon(Icons.visibility_outlined, size: 16),
          label: Text(s.revealAnswerLabel),
        ),
      );
    }

    final String expected = (controller.activeUserKeys[questionNum] ??
            paper.listeningKeys[questionNum] ??
            '')
        .trim()
        .toUpperCase();
    if (expected.isEmpty) {
      return Text(
        s.noAnswerKeyForQuestion(questionNum.value),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
            ),
      );
    }

    final bool hasUser = userAnswer.isNotEmpty;
    final bool isCorrect = hasUser && userAnswer == expected;
    final Color bg = !hasUser
        ? tokens.bgSubtle
        : (isCorrect ? tokens.statusPassBg : tokens.statusErrorBg);
    final Color fg = !hasUser
        ? tokens.textPrimary
        : (isCorrect ? tokens.statusPass : tokens.statusError);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Text(
        s.answerKeyBanner(
          expected: expected,
          hasUser: hasUser,
          isCorrect: isCorrect,
          userAnswer: userAnswer,
        ),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
