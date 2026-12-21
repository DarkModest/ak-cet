import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet_controller.dart';
import '../../app/app_version.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';
import '../settings/settings_dialog.dart';

enum _LibraryTab { papers, mistakes, history }

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.controller});

  final AkCetController controller;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  _LibraryTab _activeTab = _LibraryTab.papers;
  String? _selectedYear;
  String? _selectedMonth;
  int? _selectedSetNumber;
  bool _unmasteredOnly = true;

  /// Null until the student picks a level, so the stored default keeps acting
  /// as the default when it changes in settings.
  ExamLevel? _selectedLevelOverride;

  /// The level whose newest paper was already pre-selected, so clearing the
  /// cascade does not immediately refill it on the next rebuild.
  ExamLevel? _defaultsAppliedFor;

  ExamLevel get _level =>
      _selectedLevelOverride ?? widget.controller.prefs.defaultExamLevel;

  List<PaperSummary> _levelPapers(AkCetController controller) {
    return <PaperSummary>[
      for (final PaperSummary summary in controller.papers)
        if (summary.examLevel == _level) summary,
    ];
  }

  void _setLevel(ExamLevel level) {
    if (level == _level) {
      return;
    }
    setState(() {
      _selectedLevelOverride = level;
      _selectedYear = null;
      _selectedMonth = null;
      _selectedSetNumber = null;
      _defaultsAppliedFor = null;
    });
    unawaited(widget.controller.setDefaultExamLevel(level));
  }

  /// Picks the newest year, its newest month, and that month's first set once
  /// per level, so a level with papers never lands on an empty cascade.
  void _applyDefaultSelection(_PaperCascadeIndex index) {
    if (_defaultsAppliedFor == _level) {
      return;
    }
    _defaultsAppliedFor = _level;
    final List<String> years = index.years;
    if (years.isEmpty) {
      return;
    }
    final String year = years.first;
    _selectedYear = year;
    final List<String> months = index.monthsFor(year);
    if (months.isEmpty) {
      return;
    }
    final String month = months.first;
    _selectedMonth = month;
    final List<PaperSummary> papers = index.papersFor(year, month);
    _selectedSetNumber = papers.isEmpty ? null : papers.first.setNumber;
  }

  /// Live views of the stored attempts, keyed by attempt id.
  ///
  /// The stored grade is frozen at submit, so the row would disagree with the
  /// copied prompt after an answer-key edit. Each attempt is regraded once here
  /// and the row renders that view.
  Map<String, AttemptView> _attemptViews = <String, AttemptView>{};
  String _attemptViewsKey = '';

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AkCetController controller = widget.controller;
        final AppStrings s = AppStrings.of(context);
        _scheduleAttemptViews(controller);
        return Scaffold(
          backgroundColor: tokens.bgPage,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildHeader(context, tokens, controller, s),
                if (controller.errorMessage != null)
                  _buildErrorBanner(
                    tokens,
                    controller,
                    controller.errorMessage!,
                    s,
                  ),
                AnimatedSize(
                  duration: AkCetMotion.of(context, AkCetMotion.normal),
                  curve: AkCetMotion.curve,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: AkCetMotion.of(context, AkCetMotion.fast),
                    transitionBuilder: AkCetMotion.fadeSlideTransition,
                    child: controller.pendingResume != null
                        ? KeyedSubtree(
                            key: ValueKey<String>(
                              'resume-${controller.pendingResume!.paperId}',
                            ),
                            child: _buildResumeBanner(
                              context,
                              tokens,
                              controller,
                              controller.pendingResume!,
                              s,
                            ),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey<String>('resume-empty'),
                          ),
                  ),
                ),
                if (controller.isLoading)
                  LinearProgressIndicator(
                    minHeight: 2,
                    color: tokens.accent,
                    backgroundColor: tokens.bgSubtle,
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AkCetMotion.of(context, AkCetMotion.normal),
                    switchInCurve: AkCetMotion.curve,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (
                      Widget child,
                      Animation<double> animation,
                    ) {
                      return AkCetMotion.fadeSlideTransition(
                        child,
                        animation,
                        beginOffset: const Offset(0, 0.02),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<String>(
                        'tab-${_activeTab.name}-${_level.name}',
                      ),
                      child: switch (_activeTab) {
                        _LibraryTab.papers => _buildPapersTab(
                          context,
                          tokens,
                          controller,
                          s,
                        ),
                        _LibraryTab.mistakes => _buildMistakesTab(
                          context,
                          tokens,
                          controller,
                          s,
                        ),
                        _LibraryTab.history => _buildHistoryTab(
                          context,
                          tokens,
                          controller,
                          s,
                        ),
                      },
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

  Widget _buildHeader(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 780;
          final Widget title = Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.menu_book_rounded, color: tokens.accent, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      s.appTitle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.bgSubtle,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: tokens.borderHairline),
                ),
                child: Text(
                  AppVersion.label,
                  style: AkCetTheme.tabularStyle(
                    TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          );

          final Widget controls = _buildHeaderControls(
            context,
            tokens,
            controller,
            s,
          );
          final Widget tabs = _buildTabSwitcher(tokens, controller, s);

          final Widget levelSwitcher = _buildLevelSwitcher(tokens, s);

          if (wide) {
            return Row(
              children: <Widget>[
                title,
                const SizedBox(width: 16),
                levelSwitcher,
                const SizedBox(width: 12),
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: tabs),
                ),
                const SizedBox(width: 12),
                controls,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: title),
                  controls,
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  levelSwitcher,
                  const SizedBox(width: 10),
                  Expanded(child: tabs),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderControls(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final int scalePct = (controller.fontScale * 100).round();
    final ButtonStyle iconBtnStyle = IconButton.styleFrom(
      backgroundColor: tokens.bgPage,
      side: BorderSide(color: tokens.borderHairline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.all(8),
      minimumSize: const Size(34, 34),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            color: tokens.bgPage,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: tokens.borderHairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Tooltip(
                message: s.decreaseFontTooltip,
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(7),
                  ),
                  onTap: controller.fontScale <= 0.76
                      ? null
                      : () => unawaited(
                          controller.setFontScale(controller.fontScale - 0.1),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      'A-',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: controller.fontScale <= 0.76
                            ? tokens.textMuted
                            : tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              Container(width: 1, height: 18, color: tokens.borderHairline),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$scalePct%',
                  style: AkCetTheme.tabularStyle(
                    TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ),
              Container(width: 1, height: 18, color: tokens.borderHairline),
              Tooltip(
                message: s.increaseFontTooltip,
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(7),
                  ),
                  onTap: controller.fontScale >= 1.99
                      ? null
                      : () => unawaited(
                          controller.setFontScale(controller.fontScale + 0.1),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      'A+',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: controller.fontScale >= 1.99
                            ? tokens.textMuted
                            : tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: controller.isDarkMode
              ? s.libraryLightModeTooltip
              : s.libraryDarkModeTooltip,
          onPressed: () => unawaited(controller.toggleDarkMode()),
          style: iconBtnStyle,
          icon: Icon(
            controller.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            size: 18,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: s.settingsTooltip,
          onPressed: () => unawaited(showSettingsDialog(context, controller)),
          style: iconBtnStyle,
          icon: Icon(
            Icons.settings_outlined,
            size: 18,
            color: tokens.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildLevelSwitcher(AkCetTokens tokens, AppStrings s) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final ExamLevel level in ExamLevel.values)
            _buildLevelButton(tokens, s, level),
        ],
      ),
    );
  }

  Widget _buildLevelButton(
    AkCetTokens tokens,
    AppStrings s,
    ExamLevel level,
  ) {
    final bool active = _level == level;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: active ? null : () => _setLevel(level),
      child: AnimatedContainer(
        duration: AkCetMotion.of(context, AkCetMotion.fast),
        curve: AkCetMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? tokens.bgSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? tokens.borderHairline : Colors.transparent,
          ),
        ),
        child: Text(
          s.levelLabel(level),
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? tokens.accent : tokens.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher(
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final int unmasteredCount = controller.mistakes
        .where((MistakeEntry m) => !m.mastered && m.examLevel == _level)
        .length;
    final int attemptCount = controller.attempts
        .where((AttemptRecord a) => a.examLevel == _level)
        .length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: tokens.bgPage,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: tokens.borderHairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.papers,
              label: s.papersTabLabel(_levelPapers(controller).length),
              icon: Icons.description_outlined,
            ),
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.mistakes,
              label: s.mistakesTabLabel(unmasteredCount),
              icon: Icons.bookmark_border_rounded,
            ),
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.history,
              label: s.historyTabLabel(attemptCount),
              icon: Icons.history_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required AkCetTokens tokens,
    required _LibraryTab tab,
    required String label,
    required IconData icon,
  }) {
    final bool active = _activeTab == tab;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => setState(() => _activeTab = tab),
      child: AnimatedContainer(
        duration: AkCetMotion.of(context, AkCetMotion.fast),
        curve: AkCetMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? tokens.bgSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? tokens.borderHairline : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 15,
              color: active ? tokens.accent : tokens.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AkCetTheme.tabularStyle(
                TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? tokens.textPrimary : tokens.textSecondary,
                ),
              ),
            ),
          ],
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

  Widget _buildResumeBanner(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    ActiveSessionSnapshot snap,
    AppStrings s,
  ) {
    final PaperSummary? matchedPaper = _findPaper(controller, snap.paperId);
    final String paperTitle = matchedPaper != null
        ? s.paperTitle(matchedPaper)
        : snap.paperId.value;
    final String savedLabel = _formatTimestamp(snap.savedAt);
    final String sectionLabel = s.sectionName(snap.currentSection);

    return Container(
      decoration: BoxDecoration(
        color: tokens.accentTint,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.play_circle_outline, color: tokens.accent, size: 22),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        s.inProgressSession(paperTitle),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.sessionMeta(sectionLabel, savedLabel),
                        style: AkCetTheme.tabularStyle(
                          TextStyle(fontSize: 12, color: tokens.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              OutlinedButton(
                onPressed: () => unawaited(controller.discardPendingSession()),
                child: Text(s.discardLabel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => unawaited(controller.resumePendingSession()),
                child: Text(s.resumeLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPapersTab(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final List<PaperSummary> levelPapers = _levelPapers(controller);
    if (levelPapers.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _buildEmptyState(
              tokens,
              icon: Icons.inbox_outlined,
              title: s.noPapersForLevel(_level),
              subtitle: s.papersEmptySubtitle,
            ),
          ),
        ),
      );
    }
    final _PaperCascadeIndex index = _PaperCascadeIndex(levelPapers);
    _applyDefaultSelection(index);
    final PaperSummary? selectedPaper = index.resolve(
      _selectedYear,
      _selectedMonth,
      _selectedSetNumber,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isHorizontal = constraints.maxWidth >= 520;
        final double minBodyHeight = (constraints.maxHeight - 32).clamp(
          0.0,
          double.infinity,
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minBodyHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildCascadeSelectorBar(
                      tokens,
                      index,
                      s,
                      isHorizontal: isHorizontal,
                    ),
                    AnimatedSize(
                      duration: AkCetMotion.of(context, AkCetMotion.normal),
                      curve: AkCetMotion.curve,
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: AkCetMotion.of(context, AkCetMotion.normal),
                        transitionBuilder: (
                          Widget child,
                          Animation<double> animation,
                        ) {
                          return AkCetMotion.fadeSlideTransition(
                            child,
                            animation,
                            beginOffset: const Offset(0, 0.03),
                          );
                        },
                        child: selectedPaper != null
                            ? Padding(
                                key: ValueKey<String>(
                                  'paper-panel-${selectedPaper.id.value}',
                                ),
                                padding: const EdgeInsets.only(top: 16),
                                child: _SelectedPaperPanel(
                                  key: ValueKey<String>(selectedPaper.id.value),
                                  controller: controller,
                                  summary: selectedPaper,
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey<String>('paper-panel-empty'),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCascadeSelectorBar(
    AkCetTokens tokens,
    _PaperCascadeIndex index,
    AppStrings s, {
    required bool isHorizontal,
  }) {
    final List<String> years = index.years;
    final List<String> months = index.monthsFor(_selectedYear);
    final List<int> setNumbers = index
        .papersFor(_selectedYear, _selectedMonth)
        .map((PaperSummary summary) => summary.setNumber)
        .toSet()
        .toList();
    final bool hasSelection =
        _selectedYear != null ||
        _selectedMonth != null ||
        _selectedSetNumber != null;

    final Widget yearField = _AkDropdownField<String>(
      label: s.yearFieldLabel,
      placeholder: s.selectYearPlaceholder,
      value: _selectedYear,
      items: years,
      itemLabel: (String year) => year,
      borderRadius: isHorizontal
          ? const BorderRadius.horizontal(left: Radius.circular(9))
          : const BorderRadius.vertical(top: Radius.circular(9)),
      onSelected: (String year) {
        setState(() {
          _selectedYear = year;
          _selectedMonth = null;
          _selectedSetNumber = null;
        });
      },
    );

    final Widget monthField = _AkDropdownField<String>(
      label: s.monthFieldLabel,
      placeholder: s.monthPlaceholder,
      value: _selectedMonth,
      items: months,
      enabled: _selectedYear != null,
      itemLabel: s.monthOptionLabel,
      onSelected: (String month) {
        setState(() {
          _selectedMonth = month;
          _selectedSetNumber = null;
        });
      },
    );

    final Widget setField = _AkDropdownField<int>(
      label: s.setNoFieldLabel,
      placeholder: s.setNoPlaceholder,
      value: _selectedSetNumber,
      items: setNumbers,
      enabled: _selectedYear != null && _selectedMonth != null,
      itemLabel: s.setOptionLabel,
      onSelected: (int setNumber) {
        setState(() {
          _selectedSetNumber = setNumber;
        });
      },
    );

    final Widget clearButton = IconButton(
      tooltip: s.clearSelectionTooltip,
      onPressed: hasSelection
          ? () {
              setState(() {
                _selectedYear = null;
                _selectedMonth = null;
                _selectedSetNumber = null;
              });
            }
          : null,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Icon(
        Icons.close,
        size: 18,
        color: hasSelection ? tokens.textSecondary : tokens.textMuted,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: isHorizontal
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(flex: 3, child: yearField),
                  Container(width: 1, color: tokens.borderHairline),
                  Expanded(flex: 3, child: monthField),
                  Container(width: 1, color: tokens.borderHairline),
                  Expanded(flex: 5, child: setField),
                  Container(width: 1, color: tokens.borderHairline),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: clearButton,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                yearField,
                Container(height: 1, color: tokens.borderHairline),
                monthField,
                Container(height: 1, color: tokens.borderHairline),
                setField,
                Container(height: 1, color: tokens.borderHairline),
                SizedBox(height: 44, child: Center(child: clearButton)),
              ],
            ),
    );
  }

  Widget _buildMistakesTab(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final Iterable<MistakeEntry> levelMistakes = controller.mistakes.where(
      (MistakeEntry m) => m.examLevel == _level,
    );
    final List<MistakeEntry> items = _unmasteredOnly
        ? levelMistakes.where((MistakeEntry m) => !m.mastered).toList()
        : levelMistakes.toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  s.mistakeNotebookTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                FilterChip(
                  label: Text(s.unmasteredOnlyLabel),
                  selected: _unmasteredOnly,
                  onSelected: (bool value) =>
                      setState(() => _unmasteredOnly = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              _buildEmptyState(
                tokens,
                icon: Icons.check_circle_outline,
                title: _unmasteredOnly
                    ? s.noUnmasteredMistakesTitle
                    : s.noMistakesRecordedTitle,
                subtitle: s.mistakesEmptySubtitle,
              )
            else
              for (final MistakeEntry entry in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildMistakeCard(tokens, controller, entry, s),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildLevelBadge(
    AkCetTokens tokens,
    AppStrings s,
    ExamLevel level,
  ) {
    return _buildAkMetaBadge(
      label: s.levelLabel(level),
      fg: tokens.textSecondary,
      bg: tokens.bgSubtle,
    );
  }

  Widget _buildMistakeCard(
    AkCetTokens tokens,
    AkCetController controller,
    MistakeEntry entry,
    AppStrings s,
  ) {
    final PaperSummary? paper = _findPaper(controller, entry.paperId);
    final String paperLabel =
        paper != null ? s.paperTitle(paper) : entry.paperId.value;
    final String userStr = entry.userAnswer.isEmpty ? '—' : entry.userAnswer;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'Q${entry.questionNum.value}',
                      style: AkCetTheme.tabularStyle(
                        TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    _buildAkMetaBadge(
                      label: s.sectionName(entry.section),
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                    _buildLevelBadge(tokens, s, entry.examLevel),
                    _buildAkMetaBadge(
                      label: '×${entry.wrongCount}',
                      fg: tokens.statusError,
                      bg: tokens.statusErrorBg,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  paperLabel,
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      s.yourAnswerLabel(userStr),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.statusError,
                      ),
                    ),
                    Text(
                      s.correctAnswerLabel(entry.correctAnswer),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.statusPass,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Switch(
                value: entry.mastered,
                onChanged: (bool value) => unawaited(
                  controller.toggleMistakeMastered(entry.id, value),
                ),
              ),
              Text(
                entry.mastered ? s.masteredLabel : s.activeMistakeLabel,
                style: TextStyle(
                  fontSize: 11,
                  color: entry.mastered
                      ? tokens.statusPass
                      : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AppStrings s,
  ) {
    final List<AttemptRecord> attempts = <AttemptRecord>[
      for (final AttemptRecord record in controller.attempts)
        if (record.examLevel == _level) record,
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              s.attemptHistoryTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (attempts.isEmpty)
              _buildEmptyState(
                tokens,
                icon: Icons.history_toggle_off_rounded,
                title: s.noAttemptsTitle,
                subtitle: s.noAttemptsSubtitle,
              )
            else
              for (final AttemptRecord record in attempts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildAttemptCard(
                    context,
                    tokens,
                    controller,
                    record,
                    _attemptViews[record.id],
                    s,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptCard(
    BuildContext context,
    AkCetTokens tokens,
    AkCetController controller,
    AttemptRecord record,
    AttemptView? view,
    AppStrings s,
  ) {
    final String modeLabel = record.mode is StrictMockMode
        ? s.strictMockModeLabel
        : s.practiceModeLabel;
    final String dateLabel = _formatTimestamp(record.submittedAt);
    final String durationLabel = _formatDuration(record.totalElapsed);
    final GradingResult result = view?.report.result ?? record.result;
    final bool isMock =
        view?.scope.showsTotal710 ?? record.mode is StrictMockMode;
    final String? totalText = view?.scorecard.total710Text;
    final int score = view?.scorecard.total710 ?? 0;
    final int passLine =
        (view?.scorecard.profile ?? ExamProfile.of(record.examLevel)).passLine710;
    final Color scoreColor = score >= passLine
        ? tokens.statusPass
        : tokens.statusError;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _attemptPaperTitle(controller, record, s),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _buildAkMetaBadge(
                      label: modeLabel,
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                    _buildLevelBadge(tokens, s, record.examLevel),
                    Text(
                      '$dateLabel  •  $durationLabel',
                      style: AkCetTheme.tabularStyle(
                        TextStyle(fontSize: 12, color: tokens.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  // Only a strict mock earns the 710 total; a practice run
                  // composes one internally but reports its sections instead.
                  if (isMock && totalText != null)
                    Text(
                      '$totalText / 710',
                      style: AkCetTheme.tabularStyle(
                        TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: scoreColor,
                        ),
                      ),
                    )
                  else if (isMock)
                    // A strict mock without its AI grade has no 710 total to
                    // show, and no tier either: the writing and translation
                    // points are still missing.
                    Text(
                      s.aiGradePending,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        _attemptPracticeSummary(record, view, s),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  if (isMock &&
                      totalText != null &&
                      (view?.scorecard.usesPartialAnswerKeys ?? false))
                    Text(
                      s.estimatedScoreLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tokens.statusFlag,
                      ),
                    ),
                  if (isMock && totalText != null && !result.hasAudio)
                    Text(
                      s.noAudioRawSubtotal(view!.scorecard.rawSubtotalText),
                      style: AkCetTheme.tabularStyle(
                        TextStyle(fontSize: 11, color: tokens.textMuted),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => unawaited(
                  _copyAttemptMarkdown(context, controller, record, s),
                ),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: Text(s.copyMdLabel),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: s.viewMarkdownReportTooltip,
                onPressed: () => unawaited(
                  _viewAttemptMarkdown(context, controller, record, s),
                ),
                icon: Icon(
                  Icons.article_outlined,
                  size: 18,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The practice row's own results, with no 710 total.
  ///
  /// It names each practised section and that section's own points, or its
  /// unattempted state, so the row never implies a full-paper score.
  String _attemptPracticeSummary(
    AttemptRecord record,
    AttemptView? view,
    AppStrings s,
  ) {
    final SectionScorecard? scorecard = view?.scorecard;
    if (scorecard == null) {
      return s.practiceModeLabel;
    }
    return <String>[
      for (final SectionScore score in scorecard.scores)
        switch (score.state) {
          SectionScoreState.scored =>
            '${s.sectionName(score.section)} ${score.points710Ratio!}',
          SectionScoreState.blank =>
            '${s.sectionName(score.section)} ${s.notAttemptedLabel}',
          SectionScoreState.skipped =>
            '${s.sectionName(score.section)} '
                '${s.skippedListeningDetailLabel(scorecard.profile.noListeningMax710)}',
          SectionScoreState.noKey => s.sectionName(score.section),
          SectionScoreState.awaitingAi =>
            '${s.sectionName(score.section)} ${s.aiGradePending}',
        },
    ].join(' · ');
  }

  /// Regrades the stored attempts into live views, once per stored set.
  void _scheduleAttemptViews(AkCetController controller) {
    final List<AttemptRecord> attempts = controller.attempts;
    final String key = <String>[
      'rev:${controller.keysRevision}',
      for (final AttemptRecord record in attempts)
        '${record.id}:'
            '${record.aiGrade?.writing15 ?? ''}:'
            '${record.aiGrade?.translation15 ?? ''}:'
            '${record.aiGrade?.confidence?.key ?? ''}:'
            '${record.aiGrade?.notes ?? ''}:'
            '${record.aiGrade?.writing?.feedback ?? ''}:'
            '${record.aiGrade?.translation?.feedback ?? ''}',
    ].join('|');
    if (key == _attemptViewsKey) {
      return;
    }
    _attemptViewsKey = key;
    final String capturedKey = key;
    unawaited(
      controller.attemptViews(attempts).then((Map<String, AttemptView> views) {
        if (!mounted || capturedKey != _attemptViewsKey) {
          return;
        }
        setState(() => _attemptViews = views);
      }),
    );
  }

  Future<String> _buildAttemptMarkdown(
    AkCetController controller,
    AttemptRecord record,
  ) async {
    final GradingReport report = await controller.reportForAttempt(record);
    return report.markdown;
  }

  Future<void> _copyAttemptMarkdown(
    BuildContext context,
    AkCetController controller,
    AttemptRecord record,
    AppStrings s,
  ) async {
    try {
      final String markdown = await _buildAttemptMarkdown(controller, record);
      await controller.exporter.copyToClipboard(markdown);
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.markdownCopiedSnackbar)));
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.failedToBuildReport(error))));
    }
  }

  Future<void> _viewAttemptMarkdown(
    BuildContext context,
    AkCetController controller,
    AttemptRecord record,
    AppStrings s,
  ) async {
    try {
      final String markdown = await _buildAttemptMarkdown(controller, record);
      if (!context.mounted) {
        return;
      }
      final AkCetTokens tokens = AkCetTokens.of(context);
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          final AppStrings dialogStrings = AppStrings.of(dialogContext);
          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _attemptPaperTitle(controller, record, dialogStrings),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            unawaited(
                              controller.exporter.copyToClipboard(markdown),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  dialogStrings.copiedToClipboardSnackbar,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(dialogStrings.copyLabel),
                        ),
                        IconButton(
                          tooltip: dialogStrings.closeTooltip,
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          markdown,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.failedToLoadReport(error))));
    }
  }

  Widget _buildEmptyState(
    AkCetTokens tokens, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 32, color: tokens.textMuted),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }

  PaperSummary? _findPaper(AkCetController controller, PaperId id) {
    for (final PaperSummary summary in controller.papers) {
      if (summary.id == id) {
        return summary;
      }
    }
    return null;
  }

  String _attemptPaperTitle(
    AkCetController controller,
    AttemptRecord record,
    AppStrings s,
  ) {
    final PaperSummary? matched = _findPaper(controller, record.paperId);
    return matched != null ? s.paperTitle(matched) : record.paperTitle;
  }

  static String _formatTimestamp(DateTime dt) {
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    final String hh = dt.hour.toString().padLeft(2, '0');
    final String mm = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  static String _formatDuration(Millis ms) {
    final int totalSec = ms.value ~/ 1000;
    final int mins = totalSec ~/ 60;
    final int secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

Widget _buildAkMetaBadge({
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

final class _PaperCascadeIndex {
  factory _PaperCascadeIndex(List<PaperSummary> papers) {
    final Set<String> yearSet = <String>{};
    final Map<String, Set<String>> monthSets = <String, Set<String>>{};
    final Map<(String, String), List<PaperSummary>> buckets =
        <(String, String), List<PaperSummary>>{};

    for (final PaperSummary summary in papers) {
      final (String year, String month) = _parseSession(summary.session);
      yearSet.add(year);
      monthSets.putIfAbsent(year, () => <String>{}).add(month);
      buckets.putIfAbsent((year, month), () => <PaperSummary>[]).add(summary);
    }

    final List<String> years = yearSet.toList()
      ..sort((String a, String b) => b.compareTo(a));

    final Map<String, List<String>> monthsByYear = <String, List<String>>{
      for (final MapEntry<String, Set<String>> entry in monthSets.entries)
        entry.key: List<String>.unmodifiable(
          entry.value.toList()..sort((String a, String b) => b.compareTo(a)),
        ),
    };

    final Map<(String, String), List<PaperSummary>> papersByYearMonth =
        <(String, String), List<PaperSummary>>{
          for (final MapEntry<(String, String), List<PaperSummary>> entry
              in buckets.entries)
            entry.key: List<PaperSummary>.unmodifiable(
              List<PaperSummary>.of(entry.value)
                ..sort((PaperSummary a, PaperSummary b) {
                  final int bySet = a.setNumber.compareTo(b.setNumber);
                  return bySet != 0 ? bySet : a.id.value.compareTo(b.id.value);
                }),
            ),
        };

    return _PaperCascadeIndex._(
      List<String>.unmodifiable(years),
      Map<String, List<String>>.unmodifiable(monthsByYear),
      Map<(String, String), List<PaperSummary>>.unmodifiable(papersByYearMonth),
    );
  }

  const _PaperCascadeIndex._(
    this._years,
    this._monthsByYear,
    this._papersByYearMonth,
  );

  final List<String> _years;
  final Map<String, List<String>> _monthsByYear;
  final Map<(String, String), List<PaperSummary>> _papersByYearMonth;

  List<String> get years => _years;

  List<String> monthsFor(String? year) {
    if (year == null) {
      return const <String>[];
    }
    return _monthsByYear[year] ?? const <String>[];
  }

  List<PaperSummary> papersFor(String? year, String? month) {
    if (year == null || month == null) {
      return const <PaperSummary>[];
    }
    return _papersByYearMonth[(year, month)] ?? const <PaperSummary>[];
  }

  PaperSummary? resolve(String? year, String? month, int? setNumber) {
    if (year == null || month == null || setNumber == null) {
      return null;
    }
    for (final PaperSummary summary in papersFor(year, month)) {
      if (summary.setNumber == setNumber) {
        return summary;
      }
    }
    return null;
  }

  static (String, String) _parseSession(String session) {
    final String trimmed = session.trim();
    final RegExpMatch? fullMatch = RegExp(r'^(\d{4})[.\-_/\s]+(\d{1,2})$')
        .firstMatch(trimmed);
    if (fullMatch != null) {
      return (fullMatch.group(1)!, fullMatch.group(2)!.padLeft(2, '0'));
    }
    final RegExpMatch? yearMatch = RegExp(r'\b(20\d{2})\b').firstMatch(trimmed);
    if (yearMatch != null) {
      return (yearMatch.group(1)!, '00');
    }
    return (trimmed.isEmpty ? 'Other' : trimmed, '00');
  }
}

class _AkDropdownField<T> extends StatefulWidget {
  const _AkDropdownField({
    required this.label,
    required this.placeholder,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onSelected,
    this.enabled = true,
    this.borderRadius = BorderRadius.zero,
  });

  final String label;
  final String placeholder;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onSelected;
  final bool enabled;
  final BorderRadius borderRadius;

  @override
  State<_AkDropdownField<T>> createState() => _AkDropdownFieldState<T>();
}

class _AkDropdownFieldState<T> extends State<_AkDropdownField<T>> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    final bool isEnabled = widget.enabled && widget.items.isNotEmpty;
    final T? current = widget.value;
    final bool hasValue = current != null;
    final String displayText = hasValue
        ? widget.itemLabel(current)
        : widget.placeholder;

    return PopupMenuButton<T>(
      enabled: isEnabled,
      tooltip: '',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      constraints: const BoxConstraints(minWidth: 160, maxHeight: 460),
      onOpened: () => setState(() => _isOpen = true),
      onCanceled: () => setState(() => _isOpen = false),
      onSelected: (T selected) {
        setState(() => _isOpen = false);
        widget.onSelected(selected);
      },
      itemBuilder: (BuildContext context) {
        return <PopupMenuEntry<T>>[
          for (final T item in widget.items)
            PopupMenuItem<T>(
              value: item,
              height: 40,
              padding: EdgeInsets.zero,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                color: item == widget.value
                    ? tokens.accentTint
                    : Colors.transparent,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.itemLabel(item),
                        style: AkCetTheme.tabularStyle(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: item == widget.value
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: item == widget.value
                                ? tokens.accent
                                : tokens.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (item == widget.value) ...<Widget>[
                      const SizedBox(width: 8),
                      Icon(Icons.check_rounded, size: 16, color: tokens.accent),
                    ],
                  ],
                ),
              ),
            ),
        ];
      },
      child: Opacity(
        opacity: isEnabled ? 1.0 : 0.45,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _isOpen ? tokens.bgPage : tokens.bgSurface,
            borderRadius: widget.borderRadius,
            border: Border.all(
              color: _isOpen ? tokens.accent : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: _isOpen ? tokens.accent : tokens.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      displayText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AkCetTheme.tabularStyle(
                        TextStyle(
                          fontSize: 13,
                          fontWeight: hasValue
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: hasValue
                              ? tokens.textPrimary
                              : tokens.textMuted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _isOpen ? tokens.accent : tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedPaperPanel extends StatefulWidget {
  const _SelectedPaperPanel({
    super.key,
    required this.controller,
    required this.summary,
  });

  final AkCetController controller;
  final PaperSummary summary;

  @override
  State<_SelectedPaperPanel> createState() => _SelectedPaperPanelState();
}

class _SelectedPaperPanelState extends State<_SelectedPaperPanel> {
  late final Set<SectionKind> _sections;
  final Set<ReadingSubType> _readingSubTypes = <ReadingSubType>{
    ReadingSubType.cloze,
    ReadingSubType.match,
    ReadingSubType.careful,
  };
  bool? _countUpTimerOverride;
  bool? _instantRevealOverride;

  bool get _countUpTimer =>
      _countUpTimerOverride ?? widget.controller.prefs.showTimerInPractice;
  bool get _instantReveal =>
      _instantRevealOverride ?? widget.controller.prefs.instantRevealInPractice;

  bool get _hasListening => widget.summary.listeningSource is! NoListening;

  @override
  void initState() {
    super.initState();
    _sections = <SectionKind>{
      SectionKind.writing,
      if (_hasListening) SectionKind.listening,
      SectionKind.reading,
      SectionKind.translation,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    final PaperSummary summary = widget.summary;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AppStrings s = AppStrings.of(context);
        final bool canStartPractice =
            _sections.isNotEmpty &&
            (!_sections.contains(SectionKind.reading) ||
                _readingSubTypes.isNotEmpty);

        return Material(
          color: tokens.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: tokens.borderHairline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  s.paperTitle(summary),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                _buildMetadataBadges(tokens, summary, s),
                if (summary.warnings.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tokens.statusFlagBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final String w in summary.warnings)
                          Text(
                            '• $w',
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.statusFlag,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => unawaited(
                    widget.controller.startExam(
                      summary,
                      const StrictMockMode(),
                      withAudio: _hasListening,
                    ),
                  ),
                  icon: const Icon(Icons.timer_outlined, size: 18),
                  label: Text(s.startStrictMockLabel),
                ),
                if (_hasListening) ...<Widget>[
                  const SizedBox(height: 10),
                  _buildAudioPrefetchRow(tokens, summary, s),
                ],
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                Text(
                  s.practiceBuilderTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    _buildSectionCheckbox(
                      tokens,
                      SectionKind.writing,
                      s.sectionName(SectionKind.writing),
                      s,
                    ),
                    _buildSectionCheckbox(
                      tokens,
                      SectionKind.listening,
                      s.sectionName(SectionKind.listening),
                      s,
                      disabled: !_hasListening,
                    ),
                    _buildSectionCheckbox(
                      tokens,
                      SectionKind.reading,
                      s.sectionName(SectionKind.reading),
                      s,
                    ),
                    _buildSectionCheckbox(
                      tokens,
                      SectionKind.translation,
                      s.sectionName(SectionKind.translation),
                      s,
                    ),
                  ],
                ),
                if (_sections.contains(SectionKind.reading)) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    s.readingPartsLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      _buildReadingSubCheckbox(
                        tokens,
                        ReadingSubType.cloze,
                        s.readingSubTypeName(ReadingSubType.cloze),
                      ),
                      _buildReadingSubCheckbox(
                        tokens,
                        ReadingSubType.match,
                        s.readingSubTypeName(ReadingSubType.match),
                      ),
                      _buildReadingSubCheckbox(
                        tokens,
                        ReadingSubType.careful,
                        s.readingSubTypeName(ReadingSubType.careful),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.countUpTimerLabel),
                  value: _countUpTimer,
                  onChanged: (bool value) =>
                      setState(() => _countUpTimerOverride = value),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.instantAnswerRevealLabel),
                  value: _instantReveal,
                  onChanged: (bool value) =>
                      setState(() => _instantRevealOverride = value),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: canStartPractice
                      ? () => unawaited(
                          widget.controller.startExam(
                            summary,
                            PracticeMode(
                              sections: Set<SectionKind>.of(_sections),
                              readingSubTypes: Set<ReadingSubType>.of(
                                _readingSubTypes,
                              ),
                              countUpTimer: _countUpTimer,
                              instantReveal: _instantReveal,
                            ),
                            withAudio:
                                _sections.contains(SectionKind.listening) &&
                                _hasListening,
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(s.startPracticeLabel),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  (String, Color, Color) _keysBadge(
    AkCetTokens tokens,
    PaperSummary summary,
    AppStrings s,
  ) {
    switch (summary.keysState) {
      case KeysState.full:
        return (s.answerKeysBadge, tokens.statusPass, tokens.statusPassBg);
      case KeysState.partial:
        return (
          s.partialKeysBadge(summary.listeningKeysCount, summary.readingKeysCount),
          tokens.statusFlag,
          tokens.statusFlagBg,
        );
      case KeysState.none:
        return (s.noKeysBadge, tokens.statusError, tokens.statusErrorBg);
      case KeysState.unknown:
        // Legacy index entries without keys-state metadata (CET-4) keep the
        // original objective-key badge logic unchanged.
        if (!widget.controller.paperHasObjectiveKeys(summary)) {
          return (s.noKeysBadge, tokens.statusError, tokens.statusErrorBg);
        }
        if (summary.listeningSource is! NoListening &&
            !summary.hasListeningKeys) {
          return (s.noListeningKeysBadge, tokens.statusFlag, tokens.statusFlagBg);
        }
        return (s.answerKeysBadge, tokens.statusPass, tokens.statusPassBg);
    }
  }

  Widget _buildMetadataBadges(
    AkCetTokens tokens,
    PaperSummary summary,
    AppStrings s,
  ) {
    final (
      String listeningLabel,
      Color listeningFg,
      Color listeningBg,
    ) = switch (summary.listeningSource) {
      NoListening() => (
        s.noListeningBadge,
        tokens.textSecondary,
        tokens.bgSubtle,
      ),
      StandardListening() => (
        s.standardAudioBadge,
        tokens.statusPass,
        tokens.statusPassBg,
      ),
    };

    final (
      String keysLabel,
      Color keysFg,
      Color keysBg,
    ) = _keysBadge(tokens, summary, s);

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        if (summary.format == PaperFormat.legacy)
          _buildAkMetaBadge(
            label: s.legacyBadge,
            fg: tokens.statusFlag,
            bg: tokens.statusFlagBg,
          ),
        _buildAkMetaBadge(
          label: listeningLabel,
          fg: listeningFg,
          bg: listeningBg,
        ),
        _buildAkMetaBadge(label: keysLabel, fg: keysFg, bg: keysBg),
        if (summary.warnings.isNotEmpty)
          _buildAkMetaBadge(
            label: s.warningCountBadge(summary.warnings.length),
            fg: tokens.statusFlag,
            bg: tokens.statusFlagBg,
          ),
      ],
    );
  }

  Widget _buildAudioPrefetchRow(
    AkCetTokens tokens,
    PaperSummary summary,
    AppStrings s,
  ) {
    final AudioFetchEvent? event =
        widget.controller.audioFetchPaperId == summary.id
            ? widget.controller.audioFetchEvent
            : null;
    String statusText = s.prefetchAudioHint;
    bool isFetching = false;
    if (event is AudioFetchProgress) {
      isFetching = true;
      final double? pct = event.fraction;
      statusText = pct != null
          ? s.downloadingAudioPct((pct * 100).round())
          : s.downloadingAudio;
    } else if (event is AudioFetchCompleted) {
      statusText = s.audioReadyLocally;
    } else if (event is AudioFetchFailed) {
      statusText = s.audioFetchFailed(event.message);
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            statusText,
            style: TextStyle(
              fontSize: 12,
              color: event is AudioFetchFailed
                  ? tokens.statusError
                  : tokens.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: isFetching
              ? null
              : () => unawaited(
                  widget.controller.fetchBiliAudioForPaper(summary),
                ),
          icon: const Icon(Icons.download_rounded, size: 16),
          label: Text(s.prefetchAudioLabel),
        ),
      ],
    );
  }

  Widget _buildSectionCheckbox(
    AkCetTokens tokens,
    SectionKind section,
    String label,
    AppStrings s, {
    bool disabled = false,
  }) {
    final bool checked = !disabled && _sections.contains(section);
    return _buildCheckboxChip(
      tokens: tokens,
      label: disabled ? s.sectionDisabledNa(label) : label,
      checked: checked,
      disabled: disabled,
      onToggle: (bool selected) {
        setState(() {
          if (selected) {
            _sections.add(section);
          } else {
            _sections.remove(section);
          }
        });
      },
    );
  }

  Widget _buildReadingSubCheckbox(
    AkCetTokens tokens,
    ReadingSubType subType,
    String label,
  ) {
    final bool checked = _readingSubTypes.contains(subType);
    return _buildCheckboxChip(
      tokens: tokens,
      label: label,
      checked: checked,
      onToggle: (bool selected) {
        setState(() {
          if (selected) {
            _readingSubTypes.add(subType);
          } else {
            _readingSubTypes.remove(subType);
          }
        });
      },
    );
  }

  Widget _buildCheckboxChip({
    required AkCetTokens tokens,
    required String label,
    required bool checked,
    required ValueChanged<bool> onToggle,
    bool disabled = false,
  }) {
    void handleTap(bool? selected) {
      if (disabled || selected == null) {
        return;
      }
      onToggle(selected);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: disabled ? null : () => handleTap(!checked),
      child: Container(
        padding: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: tokens.bgPage,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: checked ? tokens.accent : tokens.borderHairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Checkbox(
              value: checked,
              onChanged: disabled ? null : handleTap,
              visualDensity: VisualDensity.compact,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: disabled ? tokens.textMuted : tokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
