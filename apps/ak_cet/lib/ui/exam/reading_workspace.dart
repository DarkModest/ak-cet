import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';
import 'option_badge.dart';

class ReadingWorkspace extends StatefulWidget {
  const ReadingWorkspace({
    super.key,
    required this.controller,
    required this.state,
    required this.running,
    required this.paper,
  });

  final AkCetController controller;
  final ExamState state;
  final RunningPhase running;
  final ExamPaper paper;

  @override
  State<ReadingWorkspace> createState() => _ReadingWorkspaceState();
}

class _ReadingWorkspaceState extends State<ReadingWorkspace> {
  static final RegExp _clozeBlankRe = RegExp(r'\[(\d{1,2})\]');
  static const List<String> _carefulLetters = <String>['A', 'B', 'C', 'D'];

  final Map<QuestionNum, GlobalKey> _matchStatementKeys =
      <QuestionNum, GlobalKey>{};

  GlobalKey _keyForMatchStatement(QuestionNum num) {
    return _matchStatementKeys.putIfAbsent(num, GlobalKey.new);
  }

  void _scrollToMatchStatement(QuestionNum num) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final BuildContext? targetContext = _matchStatementKeys[num]?.currentContext;
      if (targetContext != null) {
        unawaited(
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 220),
            alignment: 0.2,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AkCetTokens tokens = AkCetTokens.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth;
        final bool isNarrowSticky = maxWidth <= 900;

        final Widget passagePane;
        final Widget questionPane;

        switch (widget.state.activeReadingSubType) {
          case ReadingSubType.cloze:
            passagePane = _buildClozePassagePane(context, tokens);
            questionPane = _buildClozeBankPane(context, tokens);
          case ReadingSubType.match:
            passagePane = _buildMatchPassagePane(
              context,
              tokens,
              showStickyBanner: isNarrowSticky,
            );
            questionPane = _buildMatchStatementsPane(context, tokens);
          case ReadingSubType.careful:
            passagePane = _buildCarefulPassagePane(context, tokens);
            questionPane = _buildCarefulQuestionsPane(context, tokens);
        }

        if (maxWidth >= 1024) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 58, child: passagePane),
              VerticalDivider(width: 1, thickness: 1, color: tokens.borderHairline),
              Expanded(flex: 42, child: questionPane),
            ],
          );
        }
        if (maxWidth >= 768) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 52, child: passagePane),
              VerticalDivider(width: 1, thickness: 1, color: tokens.borderHairline),
              Expanded(flex: 48, child: questionPane),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(flex: 5, child: passagePane),
            Divider(height: 1, thickness: 1, color: tokens.borderHairline),
            Expanded(flex: 5, child: questionPane),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Cloze
  // ---------------------------------------------------------------------------

  QuestionNum? _activeClozeBlank(ClozeSection cloze) {
    final QuestionNum? selected = widget.state.selectedClozeBlank;
    if (selected != null && cloze.blankNums.contains(selected)) {
      return selected;
    }
    final QuestionNum? active = widget.running.activeQuestion;
    if (active != null && cloze.blankNums.contains(active)) {
      return active;
    }
    return cloze.blankNums.isEmpty ? null : cloze.blankNums.first;
  }

  String _wordForClozeToken(ClozeSection cloze, String? token) {
    if (token == null || token.trim().isEmpty) {
      return '';
    }
    final String upper = token.trim().toUpperCase();
    for (final ClozeWordItem item in cloze.wordBank) {
      if (item.letter.trim().toUpperCase() == upper ||
          item.word.trim().toUpperCase() == upper) {
        return item.word;
      }
    }
    return '';
  }

  String _letterForClozeToken(ClozeSection cloze, String? token) {
    if (token == null || token.trim().isEmpty) {
      return '';
    }
    final String upper = token.trim().toUpperCase();
    for (final ClozeWordItem item in cloze.wordBank) {
      if (item.letter.trim().toUpperCase() == upper ||
          item.word.trim().toUpperCase() == upper) {
        return item.letter.trim().toUpperCase();
      }
    }
    return upper;
  }

  Widget _buildClozePassagePane(BuildContext context, AkCetTokens tokens) {
    final AppStrings s = AppStrings.of(context);
    final ClozeSection? cloze = widget.paper.cloze;
    if (cloze == null) {
      return _emptyPane(context, tokens, s.noClozeSection);
    }

    final QuestionNum? activeBlank = _activeClozeBlank(cloze);
    final TextStyle baseStyle = AkCetTheme.passageStyle(
      tokens,
      scale: widget.controller.fontScale,
    );
    final List<InlineSpan> spans = <InlineSpan>[];
    final String passage = cloze.passage;
    int cursor = 0;

    for (final RegExpMatch match in _clozeBlankRe.allMatches(passage)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: passage.substring(cursor, match.start)));
      }
      final int? parsed = int.tryParse(match.group(1)!);
      final QuestionNum? blankNum = parsed == null ? null : QuestionNum(parsed);
      if (blankNum != null && cloze.blankNums.contains(blankNum)) {
        final String? rawAns = widget.state.readingAnswers[blankNum];
        final String letter = _letterForClozeToken(cloze, rawAns);
        final String word = _wordForClozeToken(cloze, rawAns);
        final bool isSelected = activeBlank == blankNum;
        final bool isFlagged = widget.state.flaggedQuestions.contains(blankNum);

        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              child: _ClozeBlankPill(
                num: blankNum,
                letter: letter,
                word: word,
                isSelected: isSelected,
                isFlagged: isFlagged,
                tokens: tokens,
                fontScale: widget.controller.fontScale,
                onTap: () => widget.controller.dispatch(SelectClozeBlank(blankNum)),
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: match.group(0)));
      }
      cursor = match.end;
    }
    if (cursor < passage.length) {
      spans.add(TextSpan(text: passage.substring(cursor)));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionPaneHeader(
            title: s.clozeSectionTitle,
            subtitle: s.clozeSubtitle(cloze.minNum, cloze.maxNum),
            tokens: tokens,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.borderHairline),
            ),
            child: Text.rich(
              TextSpan(style: baseStyle, children: spans),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClozeBankPane(BuildContext context, AkCetTokens tokens) {
    final AppStrings s = AppStrings.of(context);
    final ClozeSection? cloze = widget.paper.cloze;
    if (cloze == null) {
      return const SizedBox.shrink();
    }
    final QuestionNum? activeBlank = _activeClozeBlank(cloze);
    final String activeAnswer = activeBlank == null
        ? ''
        : _letterForClozeToken(cloze, widget.state.readingAnswers[activeBlank]);
    final Set<String> activeElims = activeBlank == null
        ? const <String>{}
        : (widget.state.eliminations[activeBlank] ?? const <String>{});

    final Map<String, QuestionNum> usedLetters = <String, QuestionNum>{};
    for (final QuestionNum blank in cloze.blankNums) {
      final String letter =
          _letterForClozeToken(cloze, widget.state.readingAnswers[blank]);
      if (letter.isNotEmpty) {
        usedLetters[letter] = blank;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            border: Border(bottom: BorderSide(color: tokens.borderHairline)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  activeBlank != null
                      ? s.clozeBlankHeader(activeBlank.value, activeAnswer)
                      : s.wordBankHeader,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (activeBlank != null && activeAnswer.isNotEmpty)
                TextButton(
                  onPressed: () => widget.controller.dispatch(
                    ClearQuestionAnswer(activeBlank),
                  ),
                  child: Text(s.clearLabel),
                ),
              TextButton(
                onPressed: () => widget.controller.dispatch(
                  const ClearAllReadingSubSection(ReadingSubType.cloze),
                ),
                child: Text(s.clearAllLabel),
              ),
            ],
          ),
        ),
        if (widget.state.status != null)
          _StatusBanner(
            message: s.practiceStatus(widget.state.status!),
            isWarning:
                widget.state.status!.code ==
                PracticeStatusCode.clozeWordAlreadyUsed,
            tokens: tokens,
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    final int cols = box.maxWidth >= 460 ? 3 : 2;
                    const double spacing = 8;
                    final double tileWidth =
                        (box.maxWidth - spacing * (cols - 1)) / cols;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: <Widget>[
                        for (final ClozeWordItem item in cloze.wordBank)
                          SizedBox(
                            width: tileWidth,
                            child: _ClozeWordTile(
                              item: item,
                              usedByBlank: usedLetters[item.letter.trim().toUpperCase()],
                              isPickedForActive: activeAnswer ==
                                  item.letter.trim().toUpperCase(),
                              isEliminated: activeElims.contains(
                                item.letter.trim().toUpperCase(),
                              ),
                              tokens: tokens,
                              onTap: activeBlank == null
                                  ? null
                                  : () => widget.controller.dispatch(
                                        PickOption(
                                          num: activeBlank,
                                          option: item.letter,
                                        ),
                                      ),
                              onEliminate: activeBlank == null
                                  ? null
                                  : () => widget.controller.dispatch(
                                        ToggleEliminate(
                                          num: activeBlank,
                                          option: item.letter,
                                        ),
                                      ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (activeBlank != null) ...<Widget>[
                  const SizedBox(height: 12),
                  _PracticeRevealBlock(
                    controller: widget.controller,
                    state: widget.state,
                    paper: widget.paper,
                    questionNum: activeBlank,
                    isListening: false,
                    userAnswer: activeAnswer,
                    extraDisplay: _wordForClozeToken(
                      cloze,
                      _expectedKey(activeBlank, isListening: false),
                    ),
                    tokens: tokens,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Match (Long Reading)
  // ---------------------------------------------------------------------------

  QuestionNum? _activeMatchQuestion(MatchSection match) {
    final QuestionNum? selected = widget.state.selectedMatchQuestion;
    if (selected != null &&
        match.statements.any((MatchStatement s) => s.num == selected)) {
      return selected;
    }
    final QuestionNum? active = widget.running.activeQuestion;
    if (active != null &&
        match.statements.any((MatchStatement s) => s.num == active)) {
      return active;
    }
    return match.statements.isEmpty ? null : match.statements.first.num;
  }

  Widget _buildMatchPassagePane(
    BuildContext context,
    AkCetTokens tokens, {
    required bool showStickyBanner,
  }) {
    final AppStrings s = AppStrings.of(context);
    final MatchSection? match = widget.paper.match;
    if (match == null) {
      return _emptyPane(context, tokens, s.noMatchSection);
    }

    final Map<String, List<QuestionNum>> paraToQuestions =
        <String, List<QuestionNum>>{};
    for (final MatchStatement stmt in match.statements) {
      final String ans =
          (widget.state.readingAnswers[stmt.num] ?? '').trim().toUpperCase();
      if (ans.isNotEmpty) {
        paraToQuestions.putIfAbsent(ans, () => <QuestionNum>[]).add(stmt.num);
      }
    }

    final QuestionNum? activeQ = _activeMatchQuestion(match);
    MatchStatement? activeStmt;
    if (activeQ != null) {
      for (final MatchStatement s in match.statements) {
        if (s.num == activeQ) {
          activeStmt = s;
          break;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showStickyBanner && activeStmt != null)
          _StickyMatchBanner(
            statement: activeStmt,
            assignedLetter:
                (widget.state.readingAnswers[activeStmt.num] ?? '').trim().toUpperCase(),
            tokens: tokens,
            onPrev: () => widget.controller.dispatch(const StepQuestion(-1)),
            onNext: () => widget.controller.dispatch(const StepQuestion(1)),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: match.paragraphs.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final MatchParagraph para = match.paragraphs[index];
              final String letter = para.letter.trim().toUpperCase();
              final List<QuestionNum> mappedQs =
                  paraToQuestions[letter] ?? const <QuestionNum>[];
              final bool isEliminated = activeQ != null &&
                  (widget.state.eliminations[activeQ]?.contains(letter) ?? false);
              final bool isAssignedToActive = activeQ != null &&
                  (widget.state.readingAnswers[activeQ] ?? '').trim().toUpperCase() ==
                      letter;

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isAssignedToActive
                        ? tokens.accent
                        : tokens.borderHairline,
                    width: isAssignedToActive ? 1.5 : 1,
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    style: AkCetTheme.passageStyle(
                      tokens,
                      scale: widget.controller.fontScale,
                    ).copyWith(
                      decoration: isEliminated
                          ? TextDecoration.lineThrough
                          : null,
                      color: isEliminated ? tokens.textMuted : null,
                    ),
                    children: <InlineSpan>[
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _ParagraphAssignChip(
                            letter: letter,
                            isAssigned: isAssignedToActive,
                            isEliminated: isEliminated,
                            tokens: tokens,
                            onTap: activeQ == null
                                ? null
                                : () => widget.controller.dispatch(
                                      PickOption(num: activeQ, option: letter),
                                    ),
                            onLongPress: activeQ == null
                                ? null
                                : () => widget.controller.dispatch(
                                      ToggleEliminate(
                                        num: activeQ,
                                        option: letter,
                                      ),
                                    ),
                          ),
                        ),
                      ),
                      for (final QuestionNum qNum in mappedQs)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _ReverseQuestionBadge(
                              num: qNum,
                              isActive: qNum == activeQ,
                              tokens: tokens,
                              onTap: () {
                                widget.controller.dispatch(
                                  SelectQuestion(qNum),
                                );
                                _scrollToMatchStatement(qNum);
                              },
                            ),
                          ),
                        ),
                      TextSpan(text: para.text),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMatchStatementsPane(BuildContext context, AkCetTokens tokens) {
    final AppStrings s = AppStrings.of(context);
    final MatchSection? match = widget.paper.match;
    if (match == null) {
      return const SizedBox.shrink();
    }
    final QuestionNum? activeQ = _activeMatchQuestion(match);
    final List<String> letters = <String>[
      for (final MatchParagraph p in match.paragraphs) p.letter.trim().toUpperCase(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            border: Border(bottom: BorderSide(color: tokens.borderHairline)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  s.matchStatementsHeader(match.statements.length),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              TextButton(
                onPressed: () => widget.controller.dispatch(
                  const ClearAllReadingSubSection(ReadingSubType.match),
                ),
                child: Text(s.clearAllLabel),
              ),
            ],
          ),
        ),
        if (widget.state.status != null)
          _StatusBanner(
            message: s.practiceStatus(widget.state.status!),
            isWarning:
                widget.state.status!.code ==
                PracticeStatusCode.clozeWordAlreadyUsed,
            tokens: tokens,
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: match.statements.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final MatchStatement stmt = match.statements[index];
              final bool isActive = stmt.num == activeQ;
              final String picked =
                  (widget.state.readingAnswers[stmt.num] ?? '').trim().toUpperCase();
              final Set<String> elims =
                  widget.state.eliminations[stmt.num] ?? const <String>{};
              final bool isFlagged =
                  widget.state.flaggedQuestions.contains(stmt.num);

              return Container(
                key: _keyForMatchStatement(stmt.num),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isActive ? tokens.accentTint.withValues(alpha: 0.45) : tokens.bgSurface,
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
                      onTap: () => widget.controller.dispatch(
                        SelectQuestion(stmt.num),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isActive ? tokens.accent : tokens.bgSubtle,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${stmt.num.value}',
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
                          Expanded(
                            child: Text(
                              stmt.stem,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: tokens.textPrimary,
                                    fontSize: 14 * widget.controller.fontScale,
                                    height: 1.45,
                                  ),
                            ),
                          ),
                          if (isFlagged)
                            Icon(Icons.flag, size: 16, color: tokens.statusFlag),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final String letter in letters)
                          _LetterChoiceChip(
                            letter: letter,
                            isSelected: picked == letter,
                            isEliminated: elims.contains(letter),
                            tokens: tokens,
                            onTap: () => widget.controller.dispatch(
                              PickOption(num: stmt.num, option: letter),
                            ),
                            onEliminate: () => widget.controller.dispatch(
                              ToggleEliminate(num: stmt.num, option: letter),
                            ),
                          ),
                        if (picked.isNotEmpty)
                          TextButton(
                            onPressed: () => widget.controller.dispatch(
                              ClearQuestionAnswer(stmt.num),
                            ),
                            child: Text(s.clearLabel),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _PracticeRevealBlock(
                      controller: widget.controller,
                      state: widget.state,
                      paper: widget.paper,
                      questionNum: stmt.num,
                      isListening: false,
                      userAnswer: picked,
                      tokens: tokens,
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

  // ---------------------------------------------------------------------------
  // Careful Reading (Passages 1 & 2)
  // ---------------------------------------------------------------------------

  Widget _buildCarefulPassagePane(BuildContext context, AkCetTokens tokens) {
    final AppStrings s = AppStrings.of(context);
    final CarefulSection? careful = widget.paper.careful;
    if (careful == null || careful.passages.isEmpty) {
      return _emptyPane(context, tokens, s.noCarefulSection);
    }
    final int passageIdx =
        widget.state.activeCarefulPassage.clamp(0, careful.passages.length - 1);
    final CarefulPassage passage = careful.passages[passageIdx];
    final List<String> paragraphs = passage.prose
        .split('\n')
        .map((String line) => line.trim())
        .where((String line) => line.isNotEmpty)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            border: Border(bottom: BorderSide(color: tokens.borderHairline)),
          ),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < careful.passages.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                _PassageTabButton(
                  label: s.passageTabLabel(i + 1),
                  selected: i == passageIdx,
                  tokens: tokens,
                  onTap: () => widget.controller.dispatch(SelectCarefulPassage(i)),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: paragraphs.length + (passage.title.isNotEmpty ? 1 : 0),
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 12),
            itemBuilder: (BuildContext context, int index) {
              if (passage.title.isNotEmpty && index == 0) {
                return Text(
                  passage.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                );
              }
              final int paraIdx = passage.title.isNotEmpty ? index - 1 : index;
              final String paraText = paragraphs[paraIdx];
              final String paraKey =
                  '${widget.paper.summary.id.value}:careful:${passage.index}:$paraIdx';
              final bool isHighlighted =
                  widget.controller.highlights.contains(paraKey);
              final String? note = widget.controller.paragraphNotes[paraKey];

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isHighlighted ? tokens.statusFlagBg : tokens.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        isHighlighted ? tokens.statusFlag : tokens.borderHairline,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          '¶${paraIdx + 1}',
                          style: AkCetTheme.tabularStyle(
                            (Theme.of(context).textTheme.labelSmall ??
                                    const TextStyle(fontSize: 12))
                                .copyWith(
                              color: tokens.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isHighlighted
                              ? s.removeHighlightTooltip
                              : s.highlightParagraphTooltip,
                          onPressed: () =>
                              widget.controller.toggleHighlight(paraKey),
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            isHighlighted
                                ? Icons.highlight
                                : Icons.highlight_outlined,
                            size: 18,
                            color: isHighlighted
                                ? tokens.statusFlag
                                : tokens.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: s.paragraphOutlineNoteTooltip,
                          onPressed: () => _openNoteDialog(
                            context,
                            tokens,
                            title: s.carefulParagraphNoteTitle(
                              passageIdx + 1,
                              paraIdx + 1,
                            ),
                            paraKey: paraKey,
                            initialText: note ?? '',
                          ),
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            note != null && note.isNotEmpty
                                ? Icons.sticky_note_2
                                : Icons.sticky_note_2_outlined,
                            size: 18,
                            color: note != null && note.isNotEmpty
                                ? tokens.accent
                                : tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (note != null && note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      _InlineNoteChip(note: note, tokens: tokens),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      paraText,
                      style: AkCetTheme.passageStyle(
                        tokens,
                        scale: widget.controller.fontScale,
                      ),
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

  Widget _buildCarefulQuestionsPane(BuildContext context, AkCetTokens tokens) {
    final AppStrings s = AppStrings.of(context);
    final CarefulSection? careful = widget.paper.careful;
    if (careful == null || careful.passages.isEmpty) {
      return const SizedBox.shrink();
    }
    final int passageIdx =
        widget.state.activeCarefulPassage.clamp(0, careful.passages.length - 1);
    final CarefulPassage passage = careful.passages[passageIdx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            border: Border(bottom: BorderSide(color: tokens.borderHairline)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  s.passageQuestionsHeader(
                    passageIdx + 1,
                    passage.questions.length,
                  ),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              TextButton(
                onPressed: () => widget.controller.dispatch(
                  const ClearAllReadingSubSection(ReadingSubType.careful),
                ),
                child: Text(s.clearAllLabel),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: passage.questions.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 12),
            itemBuilder: (BuildContext context, int index) {
              final McqQuestion q = passage.questions[index];
              final bool isActive = widget.running.activeQuestion == q.num;
              final String picked =
                  (widget.state.readingAnswers[q.num] ?? '').trim().toUpperCase();
              final Set<String> elims =
                  widget.state.eliminations[q.num] ?? const <String>{};
              final bool isFlagged =
                  widget.state.flaggedQuestions.contains(q.num);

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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${q.num.value}. ',
                            style: AkCetTheme.tabularStyle(
                              (Theme.of(context).textTheme.titleSmall ??
                                      const TextStyle(fontSize: 15))
                                  .copyWith(
                                color: isActive ? tokens.accent : tokens.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              q.stem,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: tokens.textPrimary,
                                    fontSize: 15 * widget.controller.fontScale,
                                    fontWeight: FontWeight.w600,
                                    height: 1.45,
                                  ),
                            ),
                          ),
                          if (isFlagged)
                            Icon(Icons.flag, size: 16, color: tokens.statusFlag),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (int i = 0;
                        i < q.options.length && i < _carefulLetters.length;
                        i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 6),
                      McqOptionRow(
                        letter: _carefulLetters[i],
                        text: q.options[i],
                        isSelected: picked == _carefulLetters[i],
                        isEliminated: elims.contains(_carefulLetters[i]),
                        fontScale: widget.controller.fontScale,
                        tokens: tokens,
                        textHeight: 1.4,
                        onTap: () => widget.controller.dispatch(
                          PickOption(num: q.num, option: _carefulLetters[i]),
                        ),
                        onEliminate: () => widget.controller.dispatch(
                          ToggleEliminate(
                            num: q.num,
                            option: _carefulLetters[i],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _PracticeRevealBlock(
                      controller: widget.controller,
                      state: widget.state,
                      paper: widget.paper,
                      questionNum: q.num,
                      isListening: false,
                      userAnswer: picked,
                      tokens: tokens,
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

  String _expectedKey(QuestionNum num, {required bool isListening}) {
    final String? userKey = widget.controller.activeUserKeys[num];
    if (userKey != null && userKey.trim().isNotEmpty) {
      return userKey.trim().toUpperCase();
    }
    final Map<QuestionNum, String> paperKeys =
        isListening ? widget.paper.listeningKeys : widget.paper.readingKeys;
    return (paperKeys[num] ?? '').trim().toUpperCase();
  }

  Widget _emptyPane(
    BuildContext context,
    AkCetTokens tokens,
    String message,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
              ),
        ),
      ),
    );
  }

  void _openNoteDialog(
    BuildContext context,
    AkCetTokens tokens, {
    required String title,
    required String paraKey,
    required String initialText,
  }) {
    final TextEditingController noteCtrl =
        TextEditingController(text: initialText);
    unawaited(
      showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          final AppStrings s = AppStrings.of(dialogContext);
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: noteCtrl,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: s.noteDialogHint,
              ),
            ),
            actions: <Widget>[
              if (initialText.isNotEmpty)
                TextButton(
                  onPressed: () {
                    widget.controller.setParagraphNote(paraKey, '');
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(s.deleteLabel),
                ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.cancelLabel),
              ),
              FilledButton(
                onPressed: () {
                  widget.controller.setParagraphNote(
                    paraKey,
                    noteCtrl.text.trim(),
                  );
                  Navigator.of(dialogContext).pop();
                },
                child: Text(s.saveLabel),
              ),
            ],
          );
        },
      ).whenComplete(noteCtrl.dispose),
    );
  }
}

class _ClozeBlankPill extends StatelessWidget {
  const _ClozeBlankPill({
    required this.num,
    required this.letter,
    required this.word,
    required this.isSelected,
    required this.isFlagged,
    required this.tokens,
    required this.fontScale,
    required this.onTap,
  });

  final QuestionNum num;
  final String letter;
  final String word;
  final bool isSelected;
  final bool isFlagged;
  final AkCetTokens tokens;
  final double fontScale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasAnswer = letter.isNotEmpty;
    final Color bg = isSelected
        ? tokens.accent
        : (hasAnswer ? tokens.accentTint : tokens.bgSubtle);
    final Color fg = isSelected
        ? Theme.of(context).colorScheme.onPrimary
        : (hasAnswer ? tokens.accent : tokens.textPrimary);
    final Color border = isSelected
        ? tokens.accent
        : (isFlagged ? tokens.statusFlag : tokens.borderHairline);

    final String label = hasAnswer
        ? (word.isNotEmpty
            ? '[${num.value}: $letter $word]'
            : '[${num.value}: $letter]')
        : '[${num.value}]';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: border, width: isSelected ? 1.5 : 1),
        ),
        child: Text(
          label,
          style: AkCetTheme.tabularStyle(
            TextStyle(
              fontFamily: AkCetTheme.uiFontFamily,
              fontFamilyFallback: AkCetTheme.cjkFontFallback,
              fontSize: 14 * fontScale,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _ClozeWordTile extends StatelessWidget {
  const _ClozeWordTile({
    required this.item,
    required this.usedByBlank,
    required this.isPickedForActive,
    required this.isEliminated,
    required this.tokens,
    required this.onTap,
    required this.onEliminate,
  });

  final ClozeWordItem item;
  final QuestionNum? usedByBlank;
  final bool isPickedForActive;
  final bool isEliminated;
  final AkCetTokens tokens;
  final VoidCallback? onTap;
  final VoidCallback? onEliminate;

  @override
  Widget build(BuildContext context) {
    final bool usedElsewhere = usedByBlank != null && !isPickedForActive;
    final Color bg = isPickedForActive
        ? tokens.accentTint
        : (usedElsewhere || isEliminated ? tokens.bgPage : tokens.bgSurface);
    final Color border =
        isPickedForActive ? tokens.accent : tokens.borderHairline;
    final Color fg = isPickedForActive
        ? tokens.accent
        : (usedElsewhere || isEliminated
            ? tokens.textMuted
            : tokens.textPrimary);

    return Listener(
      onPointerDown: (PointerDownEvent event) {
        if (event.buttons == kSecondaryMouseButton && onEliminate != null) {
          onEliminate!();
        }
      },
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: border, width: isPickedForActive ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          onLongPress: onEliminate,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: <Widget>[
                OptionLetterBadge(
                  letter: item.letter,
                  isSelected: isPickedForActive,
                  isEliminated: isEliminated,
                  tokens: tokens,
                  size: 22,
                  fontSize: 12,
                  idleBackgroundColor:
                      usedElsewhere ? tokens.bgPage : tokens.bgSubtle,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: fg,
                          decoration: usedElsewhere || isEliminated
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                  ),
                ),
                if (usedByBlank != null)
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isPickedForActive ? tokens.accent : tokens.bgSubtle,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${usedByBlank!.value}',
                      style: AkCetTheme.tabularStyle(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isPickedForActive
                              ? Theme.of(context).colorScheme.onPrimary
                              : tokens.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StickyMatchBanner extends StatelessWidget {
  const _StickyMatchBanner({
    required this.statement,
    required this.assignedLetter,
    required this.tokens,
    required this.onPrev,
    required this.onNext,
  });

  final MatchStatement statement;
  final String assignedLetter;
  final AkCetTokens tokens;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.accentTint,
        border: Border(bottom: BorderSide(color: tokens.accent, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: s.previousStatementTooltip,
            onPressed: onPrev,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(Icons.chevron_left, color: tokens.accent, size: 20),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'Q${statement.num.value}${assignedLetter.isNotEmpty ? ' [$assignedLetter]' : ''}: ${statement.stem}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: s.nextStatementTooltip,
            onPressed: onNext,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(Icons.chevron_right, color: tokens.accent, size: 20),
          ),
        ],
      ),
    );
  }
}

class _ParagraphAssignChip extends StatelessWidget {
  const _ParagraphAssignChip({
    required this.letter,
    required this.isAssigned,
    required this.isEliminated,
    required this.tokens,
    required this.onTap,
    required this.onLongPress,
  });

  final String letter;
  final bool isAssigned;
  final bool isEliminated;
  final AkCetTokens tokens;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: AppStrings.of(context).assignParagraphTooltip(letter),
      child: Material(
        color: isAssigned ? tokens.accent : tokens.bgSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isAssigned ? tokens.accent : tokens.borderHairline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              letter,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: isAssigned
                        ? Theme.of(context).colorScheme.onPrimary
                        : (isEliminated ? tokens.textMuted : tokens.textPrimary),
                    fontWeight: FontWeight.w700,
                    decoration: isEliminated ? TextDecoration.lineThrough : null,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReverseQuestionBadge extends StatelessWidget {
  const _ReverseQuestionBadge({
    required this.num,
    required this.isActive,
    required this.tokens,
    required this.onTap,
  });

  final QuestionNum num;
  final bool isActive;
  final AkCetTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? tokens.accent : tokens.accentTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: tokens.accent),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Text(
            '[Q${num.value}]',
            style: AkCetTheme.tabularStyle(
              TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isActive
                    ? Theme.of(context).colorScheme.onPrimary
                    : tokens.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LetterChoiceChip extends StatelessWidget {
  const _LetterChoiceChip({
    required this.letter,
    required this.isSelected,
    required this.isEliminated,
    required this.tokens,
    required this.onTap,
    required this.onEliminate,
  });

  final String letter;
  final bool isSelected;
  final bool isEliminated;
  final AkCetTokens tokens;
  final VoidCallback onTap;
  final VoidCallback onEliminate;

  @override
  Widget build(BuildContext context) {
    final Color bg = isSelected
        ? tokens.accent
        : (isEliminated ? tokens.bgPage : tokens.bgSubtle);
    final Color fg = isSelected
        ? Theme.of(context).colorScheme.onPrimary
        : (isEliminated ? tokens.textMuted : tokens.textPrimary);

    return Listener(
      onPointerDown: (PointerDownEvent event) {
        if (event.buttons == kSecondaryMouseButton) {
          onEliminate();
        }
      },
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: isSelected ? tokens.accent : tokens.borderHairline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          onLongPress: onEliminate,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 42),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  letter,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                        decoration:
                            isEliminated ? TextDecoration.lineThrough : null,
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

class _PassageTabButton extends StatelessWidget {
  const _PassageTabButton({
    required this.label,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AkCetTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? tokens.accentTint : tokens.bgSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: selected ? tokens.accent : tokens.borderHairline,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? tokens.accent : tokens.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _PracticeRevealBlock extends StatelessWidget {
  const _PracticeRevealBlock({
    required this.controller,
    required this.state,
    required this.paper,
    required this.questionNum,
    required this.isListening,
    required this.userAnswer,
    required this.tokens,
    this.extraDisplay = '',
  });

  final AkCetController controller;
  final ExamState state;
  final ExamPaper paper;
  final QuestionNum questionNum;
  final bool isListening;
  final String userAnswer;
  final String extraDisplay;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final SessionMode mode = state.mode;
    if (mode is! PracticeMode) {
      return const SizedBox.shrink();
    }

    final bool isRevealed = state.revealedQuestions.contains(questionNum) ||
        (mode.instantReveal && userAnswer.trim().isNotEmpty);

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
            (isListening
                ? paper.listeningKeys[questionNum]
                : paper.readingKeys[questionNum]) ??
            '')
        .trim()
        .toUpperCase();

    if (expected.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: tokens.bgSubtle,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: tokens.borderHairline),
        ),
        child: Text(
          s.noAnswerKeyForQuestion(questionNum.value),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
        ),
      );
    }

    final bool hasUser = userAnswer.trim().isNotEmpty;
    final bool isCorrect = hasUser && userAnswer.trim().toUpperCase() == expected;
    final Color bg = !hasUser
        ? tokens.bgSubtle
        : (isCorrect ? tokens.statusPassBg : tokens.statusErrorBg);
    final Color fg = !hasUser
        ? tokens.textPrimary
        : (isCorrect ? tokens.statusPass : tokens.statusError);
    final String suffix = extraDisplay.isNotEmpty ? ' ($extraDisplay)' : '';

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
          extra: suffix,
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

class _SectionPaneHeader extends StatelessWidget {
  const _SectionPaneHeader({
    required this.title,
    required this.subtitle,
    required this.tokens,
  });

  final String title;
  final String subtitle;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.isWarning,
    required this.tokens,
  });

  final String message;
  final bool isWarning;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    final Color bg = isWarning ? tokens.statusFlagBg : tokens.accentTint;
    final Color fg = isWarning ? tokens.statusFlag : tokens.accent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: bg,
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _InlineNoteChip extends StatelessWidget {
  const _InlineNoteChip({
    required this.note,
    required this.tokens,
  });

  final String note;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tokens.accentTint,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        AppStrings.of(context).noteInlinePrefix(note),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.accent,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}
