import '../model/ai_grade.dart';
import '../model/exam_profile.dart';
import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';
import '../model/report_scope.dart';
import '../model/session.dart';
import 'rubrics/rubric.dart';
import 'rubrics/rubrics.dart';
import 'section_scorecard.dart';
import 'text_stats.dart';

enum _QuestionKind { listening, cloze, match, careful }

final class _QuestionInfo {
  const _QuestionInfo({
    required this.stem,
    required this.options,
    required this.type,
  });

  final String stem;
  final List<String> options;
  final _QuestionKind type;
}

/// Reading answers that carry a standard answer and are in scope.
final class _ReadingTally {
  const _ReadingTally({required this.correct, required this.graded});

  factory _ReadingTally.of(List<QuestionGradeDetail> details) {
    int correct = 0;
    int graded = 0;
    for (final QuestionGradeDetail detail in details) {
      if (detail.isCorrect == null) {
        continue;
      }
      graded++;
      if (detail.isCorrect!) {
        correct++;
      }
    }
    return _ReadingTally(correct: correct, graded: graded);
  }

  final int correct;
  final int graded;

  String get percentText =>
      graded > 0 ? '${(correct / graded * 100).round()}%' : '-';
}

abstract final class MarkdownReportBuilder {
  /// Bumped whenever the instruction text or the report layout changes, so a
  /// saved prompt names the instruction that produced it. Shown in the footer.
  static const String promptVersion = ExamProfile.defaultPromptVersion;

  static String build({
    required ExamPaper paper,
    required ExamState state,
    required GradingResult result,
    DateTime? reportDate,
  }) {
    final ReportScope scope = ReportScope.of(state.mode);
    final ExamProfile profile = paper.profile;
    final SectionScorecard scorecard = SectionScorecard.of(
      paper: paper,
      state: state,
      result: result,
      scope: scope,
    );
    final List<QuestionGradeDetail> scopedReading =
        SectionScorecard.inScopeReading(
      paper: paper,
      result: result,
      scope: scope,
    );
    final _ReadingTally readingTally = _ReadingTally.of(scopedReading);
    final bool isLegacy = paper.isLegacy;
    final String clozeNumPat = isLegacy ? '(3[6-9]|4[0-5])' : '(2[6-9]|3[0-5])';
    final Map<QuestionNum, _QuestionInfo> qMap = <QuestionNum, _QuestionInfo>{};

    for (final ListeningSection ls in paper.listeningSections) {
      for (final McqQuestion q in ls.questions) {
        qMap[q.num] = _QuestionInfo(
          stem: q.stem,
          options: q.options,
          type: _QuestionKind.listening,
        );
      }
    }

    final ClozeSection? cloze = paper.cloze;
    if (cloze != null) {
      final Map<QuestionNum, String> clozeCtx = _buildClozeContext(
        cloze.passage,
        clozeNumPat,
      );
      for (final QuestionNum num in cloze.blankNums) {
        qMap[num] = _QuestionInfo(
          stem: clozeCtx[num] ?? '第 ${num.value} 空',
          options: const <String>[],
          type: _QuestionKind.cloze,
        );
      }
    }

    final MatchSection? match = paper.match;
    if (match != null) {
      for (final MatchStatement st in match.statements) {
        qMap[st.num] = _QuestionInfo(
          stem: st.stem,
          options: const <String>[],
          type: _QuestionKind.match,
        );
      }
    }

    final CarefulSection? careful = paper.careful;
    if (careful != null) {
      for (final CarefulPassage passage in careful.passages) {
        for (final McqQuestion q in passage.questions) {
          qMap[q.num] = _QuestionInfo(
            stem: q.stem,
            options: q.options,
            type: _QuestionKind.careful,
          );
        }
      }
    }

    String fmtQ(QuestionGradeDetail d) {
      final _QuestionInfo? qi = qMap[d.num];
      final List<String> lines = <String>[];
      if (qi != null && qi.stem.isNotEmpty && qi.type == _QuestionKind.cloze) {
        final RegExp blankRe = RegExp(
          '(?<!\\d)(?:\\[${d.num.value}\\]|\\(${d.num.value}\\)|${d.num.value})(?!\\d)',
        );
        final String ctx = qi.stem.replaceAll(blankRe, '___');
        lines.add('Q${d.num.value}. $ctx');
      } else if (qi != null && qi.stem.isNotEmpty) {
        lines.add('Q${d.num.value}. ${qi.stem}');
      } else {
        lines.add('Q${d.num.value}.');
      }
      if (qi != null && qi.options.isNotEmpty) {
        final String opts = <String>[
          for (int i = 0; i < qi.options.length; i++)
            '${String.fromCharCode(65 + i)}) ${qi.options[i]}',
        ].join('  ');
        lines.add('    $opts');
      }
      final String status = d.isCorrect == true
          ? '✓'
          : d.isCorrect == false
              ? '✗'
              : '?';
      final String userStr = d.userAnswer.isNotEmpty ? d.userAnswer : '(空)';
      final String correctStr =
          d.correctAnswer.isNotEmpty ? d.correctAnswer : '无';
      lines.add('    学生: $userStr | 正确: $correctStr | $status');
      return lines.join('\n');
    }

    final StringBuffer readSecBuf = StringBuffer();
    if (scope.includesReading(ReadingSubType.cloze) && cloze != null) {
      readSecBuf
        ..write('\n### 选词填空 (Section A)\n')
        ..write('\n**原文（含空）:**\n${cloze.passage}\n');
      if (cloze.wordBank.isNotEmpty) {
        final String bankText = cloze.wordBank
            .map((ClozeWordItem b) => '${b.letter}) ${b.word}')
            .join('  ');
        readSecBuf.write('\n**备选词（15选10）:** $bankText\n');
      }
    }
    if (scope.includesReading(ReadingSubType.match) && match != null) {
      final String parasText = match.paragraphs
          .map((MatchParagraph p) => '${p.letter}) ${p.text}')
          .join('\n');
      final String stmtsText = match.statements
          .map((MatchStatement q) => 'Q${q.num.value}. ${q.stem}')
          .join('\n');
      readSecBuf
        ..write('\n### 段落匹配 (Section B)\n')
        ..write('\n**段落:**\n$parasText\n')
        ..write('\n**题干:**\n$stmtsText\n');
    }
    if (scope.includesReading(ReadingSubType.careful) && careful != null) {
      final String passageText = careful.passages
          .map((CarefulPassage p) => p.prose)
          .where((String s) => s.isNotEmpty)
          .join('\n\n');
      readSecBuf
        ..write('\n### 仔细阅读 (Section C)\n')
        ..write('\n**原文:**\n$passageText\n');
    }
    final String readSecMD = readSecBuf.toString();

    final StringBuffer readDetailBuf = StringBuffer();
    if (result.hasReadingKey && scopedReading.isNotEmpty) {
      readDetailBuf.write('\n### 答题详情\n');
      final List<QuestionGradeDetail> clozeQs = scopedReading
          .where(
            (QuestionGradeDetail d) =>
                paper.readingQuestionSubType(d.num) == ReadingSubType.cloze,
          )
          .toList();
      final List<QuestionGradeDetail> matchQs = scopedReading
          .where(
            (QuestionGradeDetail d) =>
                paper.readingQuestionSubType(d.num) == ReadingSubType.match,
          )
          .toList();
      final List<QuestionGradeDetail> carefulQs = scopedReading
          .where(
            (QuestionGradeDetail d) =>
                paper.readingQuestionSubType(d.num) == ReadingSubType.careful,
          )
          .toList();
      final List<QuestionGradeDetail> otherQs = scopedReading
          .where(
            (QuestionGradeDetail d) =>
                paper.readingQuestionSubType(d.num) == null,
          )
          .toList();
      if (clozeQs.isNotEmpty) {
        readDetailBuf.write(
          '\n**选词填空答题卡:**\n${clozeQs.map(fmtQ).join('\n')}\n',
        );
      }
      if (matchQs.isNotEmpty) {
        readDetailBuf.write(
          '\n**段落匹配答题卡:**\n${matchQs.map(fmtQ).join('\n')}\n',
        );
      }
      if (carefulQs.isNotEmpty) {
        readDetailBuf.write(
          '\n**仔细阅读答题卡:**\n${carefulQs.map(fmtQ).join('\n')}\n',
        );
      }
      if (otherQs.isNotEmpty) {
        readDetailBuf.write('\n**其他:**\n${otherQs.map(fmtQ).join('\n')}\n');
      }
      readDetailBuf.write(
        '\n### 阅读统计\n- 正确: ${readingTally.correct} / ${readingTally.graded}\n- 正确率: ${readingTally.percentText}\n',
      );
      final Map<ReadingSubType, List<QuestionGradeDetail>> bySubType =
          <ReadingSubType, List<QuestionGradeDetail>>{
        ReadingSubType.cloze: clozeQs,
        ReadingSubType.match: matchQs,
        ReadingSubType.careful: carefulQs,
      };
      for (final ReadingSubType subType in ReadingSubType.values) {
        final _ReadingTally tally = _ReadingTally.of(bySubType[subType]!);
        if (tally.graded == 0) {
          continue;
        }
        readDetailBuf.write(
          '- ${ReportScope.readingSubTypeLabel(subType)}: ${tally.correct} / ${tally.graded} (${tally.percentText})\n',
        );
      }
    } else if (scopedReading.isNotEmpty) {
      readDetailBuf.write(
        '\n### 答题详情（无标准答案，仅记录你的作答）\n${scopedReading.map(fmtQ).join('\n')}\n',
      );
    }
    final String readDetailMD = readDetailBuf.toString();

    final StringBuffer listenRawBuf = StringBuffer();
    if (result.hasAudio && paper.listeningSections.isNotEmpty) {
      listenRawBuf.write(
        '\n### 听力题目原文\n（注：以下为试卷上的听力题目文字，非音频逐字稿。实际听力音频的逐字稿不包含在 PDF 中。）\n',
      );
      for (final ListeningSection ls in paper.listeningSections) {
        listenRawBuf.write('\n**${ls.name}**\n${ls.rawText}\n');
      }
    }
    final String listenRawMD = listenRawBuf.toString();

    final StringBuffer listenBuf = StringBuffer();
    if (result.hasAudio && result.hasListeningKey) {
      final String lPct = result.lTotal > 0
          ? '${(result.lCorrect / result.lTotal * 100).round()}%'
          : '-';
      listenBuf.write(
        '\n### 答题详情\n${result.lDetails.map(fmtQ).join('\n')}\n\n### 听力统计\n- 正确: ${result.lCorrect} / ${result.lTotal}\n- 正确率: $lPct\n',
      );
    } else if (result.hasAudio) {
      listenBuf.write(
        '\n### 答题详情（无标准答案，仅记录你的作答）\n${result.lDetails.map(fmtQ).join('\n')}\n',
      );
    }
    final String listenMD = listenBuf.toString();

    final String wFence = _mdFence(state.writingDraft);
    final String tFence = _mdFence(state.translationDraft);

    final DateTime d = reportDate ?? DateTime.now();
    final String dateStr = '${d.year}/${d.month}/${d.day}';
    final String paperName = paper.summary.title.isNotEmpty
        ? _escapeMdCell(paper.summary.title)
        : 'PDF 导入';

    final StringBuffer out = StringBuffer()
      ..write(_systemInstruction(scope, profile))
      ..write('# 学生考试数据\n\n')
      ..write('## 基本概况\n')
      ..write(
        _overviewLines(
          scope: scope,
          result: result,
          state: state,
          dateStr: dateStr,
          paperName: paperName,
        ),
      )
      ..write(
        result.hasKey
            ? _scoreOverview(
                scope: scope,
                result: result,
                scorecard: scorecard,
                profile: profile,
              )
            : _scoreExplanation(scope: scope),
      );

    if (scope.hasWriting) {
      final String promptText =
          paper.writingPrompt.isNotEmpty ? paper.writingPrompt : '(未识别到写作题目)';
      final String writingBody =
          state.writingDraft.isNotEmpty ? state.writingDraft : '(未作答)';
      out
        ..write('## 写作 (Writing)\n\n')
        ..write('### 题目原文\n$promptText\n\n')
        ..write('### 学生作文全文\n$wFence\n$writingBody\n$wFence\n\n')
        ..write(
          '字数: ${TextStats.countWords(state.writingDraft)} 词（要求 ${profile.writingWordsMin}-${profile.writingWordsMax} 词）\n\n',
        );
    }

    if (scope.hasListening) {
      out
        ..write('## 听力 (Listening)\n')
        ..write(
          result.hasAudio ? '$listenRawMD\n$listenMD\n' : '听力部分已跳过（未上传音频文件）。\n',
        );
    }

    if (scope.hasReading) {
      out.write('\n## 阅读 (Reading)\n$readSecMD\n$readDetailMD\n\n');
    }

    if (scope.hasTranslation) {
      final String translationPrompt =
          paper.translationZh.isNotEmpty ? paper.translationZh : '(未识别到翻译原文)';
      final String translationBody =
          state.translationDraft.isNotEmpty ? state.translationDraft : '(未作答)';
      out
        ..write('## 翻译 (Translation)\n\n')
        ..write('### 中文原文\n$translationPrompt\n\n')
        ..write('### 学生译文全文\n$tFence\n$translationBody\n$tFence\n\n')
        ..write(
          '字数: ${TextStats.countWords(state.translationDraft)} 词\n\n',
        );
    }

    out
      ..write('---\n\n')
      ..write(
        scope.isStrictMock
            ? '> 以上数据由 ${profile.platformLabel} (v${profile.appVersion} · prompt v${profile.promptVersion}) 自动生成。请你根据 SYSTEM INSTRUCTION 中的要求，为学生输出一份完整的成绩分析报告。\n'
            : '> 以上数据由 ${profile.platformLabel} (v${profile.appVersion} · prompt v${profile.promptVersion}) 自动生成。请你根据 SYSTEM INSTRUCTION 中的要求，为这次专项练习（${scope.label}）输出一份只覆盖所选题型的分析报告。\n',
      )
      ..write(_gradingContractSection(scope, profile));

    return out.toString();
  }

  static String _overviewLines({
    required ReportScope scope,
    required GradingResult result,
    required ExamState state,
    required String dateStr,
    required String paperName,
  }) {
    final List<String> lines = <String>[
      '- 考试日期: $dateStr',
      '- 试卷来源: $paperName',
      if (!scope.isStrictMock) '- 练习范围: ${scope.label}',
      '- 是否提供标准答案: ${_keyAvailability(scope, result)}',
      if (scope.hasListening) '- 是否包含听力: ${result.hasAudio ? '是' : '否（跳过）'}',
      '- 各 Section 实际用时: ${_elapsedSummary(scope, state, result)}',
    ];
    return '${lines.join('\n')}\n';
  }

  static String _keyAvailability(ReportScope scope, GradingResult result) {
    final List<String> autoGraded = scope.autoGradedNames;
    final List<String> subjective = scope.subjectiveNames;
    if (autoGraded.isEmpty) {
      return '无（本次练习只有${subjective.join('和')}，由 AI 评分）';
    }
    final List<String> keyed = <String>[
      if (scope.hasListening && result.hasListeningKey) '听力',
      if (scope.hasReading && result.hasReadingKey) '阅读',
    ];
    final String subjectivePart =
        subjective.isEmpty ? '' : '，${subjective.join('/')}由 AI 评分';
    if (keyed.isEmpty) {
      return '否（${autoGraded.join('/')}无法自动判分$subjectivePart）';
    }
    final String autoState = '${keyed.join('/')}可自动判分';
    if (keyed.length < autoGraded.length) {
      final List<String> unkeyed =
          autoGraded.where((String name) => !keyed.contains(name)).toList();
      return '是（$autoState，${unkeyed.join('/')}无标准答案$subjectivePart）';
    }
    return '是（$autoState$subjectivePart）';
  }

  static String _elapsedSummary(
    ReportScope scope,
    ExamState state,
    GradingResult result,
  ) {
    final bool anyRecorded = scope.orderedSections.any(
      (SectionKind section) => state.sectionElapsed.containsKey(section),
    );
    if (!anyRecorded) {
      return '未记录各 Section 用时';
    }
    final List<String> parts = <String>[
      if (scope.hasWriting)
        '写作 ${_durationText(_elapsedSec(state, SectionKind.writing))}',
      if (scope.hasListening)
        '听力 ${result.hasAudio ? _durationText(_elapsedSec(state, SectionKind.listening)) : '跳过'}',
      if (scope.hasReading)
        '阅读 ${_durationText(_elapsedSec(state, SectionKind.reading))}',
      if (scope.hasTranslation)
        '翻译 ${_durationText(_elapsedSec(state, SectionKind.translation))}',
    ];
    return parts.join(' / ');
  }

  static String _durationText(int sec) => '${sec ~/ 60} 分 ${sec % 60} 秒';

  /// The score block the AI reads.
  ///
  /// A strict mock keeps the 710 line, but its total cannot be known yet: the
  /// prompt is what the student sends to the AI, so the subjective sections are
  /// still unscored and the line says so. A practice run reports the sections it
  /// covered, each with its own points, and never a total.
  static String _scoreOverview({
    required ReportScope scope,
    required GradingResult result,
    required SectionScorecard scorecard,
    required ExamProfile profile,
  }) {
    final StringBuffer buf = StringBuffer(
      scope.showsTotal710 ? '\n## 得分总览\n' : '\n## 分项得分\n',
    );
    if (scope.showsTotal710) {
      final String? total = scorecard.total710Text;
      if (total == null) {
        buf.write('- 总分: 待 AI 评分后由 App 计算（写作与翻译按文末评分契约给分）\n');
      } else {
        final String tier = _tierLabel(scorecard.total710!, profile);
        final String noAudioNote = result.hasAudio
            ? ''
            : '（无听力实得 ${scorecard.rawSubtotalText} / ${profile.noListeningMax710Text}）';
        buf.write(
          '- 总分: $total / ${profile.max710Text} '
          '($tier，${profile.passLineLabel})$noAudioNote\n',
        );
      }
      if (scorecard.usesPartialAnswerKeys) {
        final int listeningGraded =
            scorecard.forSection(SectionKind.listening)?.graded ?? 0;
        final int readingGraded =
            scorecard.forSection(SectionKind.reading)?.graded ?? 0;
        buf.write(
          '- 估算：本卷仅提供部分答案（听力已判 $listeningGraded/25 · '
          '阅读已判 $readingGraded/30），总分按已判题目折算，仅供参考。\n',
        );
      }
    } else {
      buf.write(
        '- 本次为专项练习（${scope.label}），不计 710 总分，也不判定是否通过；以下只列出已练习 Section 的得分\n',
      );
    }
    for (final SectionScore score in scorecard.scores) {
      buf.write('- ${_sectionScoreLine(score)}\n');
    }
    buf.write('\n');
    return buf.toString();
  }

  static String _tierLabel(int total710, ExamProfile profile) =>
      total710 >= profile.strongLine710
          ? '良好'
          : total710 >= profile.passLine710
              ? '通过'
              : '未通过';

  /// One section line: its own points, or why it earned none.
  static String _sectionScoreLine(SectionScore score) {
    final String name = ReportScope.sectionLabel(score.section);
    switch (score.state) {
      case SectionScoreState.awaitingAi:
        return '$name: 等待 AI 评分';
      case SectionScoreState.skipped:
        return '$name: 跳过';
      case SectionScoreState.blank:
        return '$name: 未作答';
      case SectionScoreState.noKey:
        return '$name: 无标准答案，不计分';
      case SectionScoreState.scored:
        final String points = score.points710Ratio!;
        return '$name: $points (正确 ${score.correct} / ${score.graded})';
    }
  }

  /// The no-key score note.
  ///
  /// Without keys the app cannot score the objective sections at all, and it
  /// never scores the subjective ones by itself: those come from the AI reply.
  static String _scoreExplanation({required ReportScope scope}) {
    final List<String> autoGraded = scope.autoGradedNames;
    final List<String> subjective = scope.subjectiveNames;
    final StringBuffer buf = StringBuffer('\n## 得分说明\n')..write('未提供标准答案');
    if (autoGraded.isNotEmpty) {
      buf.write('，${autoGraded.join('/')}无法自动判分');
    }
    if (subjective.isNotEmpty) {
      buf.write('；${subjective.join('/')}由你按文末评分契约评分');
    }
    buf.write('。\n\n');
    return buf.toString();
  }

  static String _systemInstruction(ReportScope scope, ExamProfile profile) {
    final ExamRubric rubric = _requireRubric(profile);
    String render(String template) => _renderRubric(template, profile);
    int partIndex = 0;
    String heading(String title) => '### ${++partIndex}. $title\n';

    final StringBuffer buf = StringBuffer(_instructionHeader)
      ..write(render(rubric.persona))
      ..write(_instructionTaskHeader)
      ..write(render(rubric.taskLead))
      ..write('四个部分：\n\n')
      ..write(heading('总览分析'))
      ..write(
        scope.isStrictMock
            ? render(rubric.overviewRequirements)
            : render(rubric.practiceOverviewRequirements(scope)),
      )
      ..write(heading('逐题型深度分析'))
      ..write('\n');
    if (scope.hasWriting) {
      buf.write(render(rubric.writingRequirements));
    }
    if (scope.hasListening) {
      buf
        ..write(
          scope.isStrictMock
              ? '**听力（Listening）（如有）：**\n'
              : '**听力（Listening）：**\n',
        )
        ..write(render(rubric.listeningRequirements));
    }
    if (scope.hasReading) {
      buf
        ..write('**阅读（Reading）：**\n')
        ..write(
          scope.includesReading(ReadingSubType.cloze)
              ? render(rubric.clozeRequirement)
              : '',
        )
        ..write(
          scope.includesReading(ReadingSubType.match)
              ? render(rubric.matchRequirement)
              : '',
        )
        ..write(
          scope.includesReading(ReadingSubType.careful)
              ? render(rubric.carefulRequirement)
              : '',
        )
        ..write('\n');
    }
    if (scope.hasTranslation) {
      buf.write(render(rubric.translationRequirements));
    }
    buf
      ..write(heading('备考建议'))
      ..write(_adviceRequirements(scope, profile))
      ..write(heading(scope.isStrictMock ? '提分预测' : '专项提分预测'))
      ..write(
        scope.isStrictMock
            ? render(rubric.forecastRequirements)
            : render(rubric.practiceForecastRequirements),
      )
      ..write('## 输出格式要求\n')
      ..write(_formatRequirements)
      ..write(_formatTailRequirements)
      ..write(_contractRequirement)
      ..write('## 禁止事项\n')
      ..write(_prohibitionRequirements)
      ..write('\n');
    if (!scope.isStrictMock) {
      buf.write('- 本次练习只包含${scope.label}，不要分析、评分或推测未练习的题型\n');
    }
    buf.write('\n---\n\n');
    return buf.toString();
  }

  static ExamRubric _requireRubric(ExamProfile profile) {
    final ExamRubric? rubric = rubricFor(profile.level);
    if (rubric == null) {
      throw UnsupportedError(
        'No report rubric for exam level ${profile.level.key}.',
      );
    }
    return rubric;
  }

  /// Fills the profile-owned numbers a rubric template names.
  static String _renderRubric(String template, ExamProfile profile) =>
      template
          .replaceAll('{{max710}}', profile.max710Text)
          .replaceAll('{{passLine}}', '${profile.passLine710}')
          .replaceAll('{{passLineNote}}', profile.passLineNote)
          .replaceAll('{{shortTitle}}', profile.shortTitle);

  static String _adviceRequirements(ReportScope scope, ExamProfile profile) {
    final ExamRubric rubric = _requireRubric(profile);
    String render(String template) => _renderRubric(template, profile);
    final List<String> examples = <String>[
      if (scope.hasReading && scope.includesReading(ReadingSubType.cloze))
        render(rubric.adviceClozeExample),
      if (scope.hasListening) render(rubric.adviceListeningExample),
    ];
    if (examples.isEmpty) {
      examples.add(render(rubric.adviceWritingExample));
    }
    return '- 精确到题型和方法的建议，不要泛泛而谈。范例：\n'
        '${examples.join('\n')}\n'
        '- 按优先级排列，最多 5 条。每条标注每天预估时间和预计见效周期\n'
        '\n';
  }

  static Map<QuestionNum, String> _buildClozeContext(
    String passage,
    String clozeNumPat,
  ) {
    final Map<QuestionNum, String> ctx = <QuestionNum, String>{};
    if (passage.isEmpty) {
      return ctx;
    }
    final List<String> sents = passage.split(RegExp(r'(?<=[.!?])\s+'));
    final RegExp delimitedRe = RegExp(
      '(?<!\\d)(?:\\[$clozeNumPat\\]|\\($clozeNumPat\\))(?!\\d)',
    );
    for (final String s in sents) {
      for (final RegExpMatch m in delimitedRe.allMatches(s)) {
        final String? numStr = m.group(1) ?? m.group(2);
        final int? n = numStr == null ? null : int.tryParse(numStr);
        if (n != null) {
          ctx.putIfAbsent(QuestionNum(n), s.trim);
        }
      }
    }
    final RegExp bareRe = RegExp(
      '(^|[^\\d])$clozeNumPat(?!\\d|(?:st|nd|rd|th|s)\\b)',
      caseSensitive: false,
    );
    for (final String s in sents) {
      for (final RegExpMatch m in bareRe.allMatches(s)) {
        final int? n = int.tryParse(m.group(2)!);
        if (n != null) {
          ctx.putIfAbsent(QuestionNum(n), s.trim);
        }
      }
    }
    return ctx;
  }

  static int _elapsedSec(ExamState state, SectionKind kind) =>
      (state.sectionElapsed[kind]?.value ?? 0) ~/ 1000;

  static String _mdFence(String text) {
    String fence = '```';
    while (text.contains(fence)) {
      fence += '`';
    }
    return fence;
  }

  static String _escapeMdCell(String s) =>
      s.replaceAll('|', r'\|').replaceAll(RegExp(r'\r?\n'), ' ');

  static const String _instructionHeader =
      '# SYSTEM INSTRUCTION — 请先阅读\n\n## 你的身份\n\n';

  static const String _instructionTaskHeader = '\n\n## 你的任务\n\n';

  static const String _formatRequirements = '''
- 全部用中文输出，关键术语保留英文（如 S-V agreement、Chinglish 等）
- 先总览后分题型，使用清晰的标题层级
''';

  static const String _contractRequirement =
      '- 回复必须以文末"评分契约"要求的代码块结尾，App 只从这个代码块读取分数，块外照常写完整报告\n';

  /// The machine-readable block the AI must end its reply with.
  ///
  /// The app parses this block instead of scoring the drafts itself, so the
  /// field names come from [AiGradeContract] and cannot drift from the parser.
  static String _gradingContractSection(
    ReportScope scope,
    ExamProfile profile,
  ) {
    final ExamRubric rubric = _requireRubric(profile);
    final List<String> entries = <String>[
      '  "schema": "${profile.aiSchema}"',
      '  "version": ${AiGradeContract.version}',
      if (scope.hasWriting) ...<String>[
        '  "${AiGradeContract.writingScoreField}": 0',
        '  "${AiGradeContract.writingFeedbackField}": "扣分理由，一句话"',
      ],
      if (scope.hasTranslation) ...<String>[
        '  "${AiGradeContract.translationScoreField}": 0',
        '  "${AiGradeContract.translationFeedbackField}": "扣分理由，一句话"',
      ],
      '  "${AiGradeContract.confidenceField}": "medium"',
      '  "${AiGradeContract.notesField}": "可选：评分依据或不确定之处"',
    ];
    final String sample = '{\n${entries.join(',\n')}\n}';
    final List<String> rules = <String>[
      if (scope.hasWriting)
        '- `${AiGradeContract.writingScoreField}` / `${AiGradeContract.writingFeedbackField}`：写作的 0-15 整数分，和非空的扣分说明',
      if (scope.hasTranslation)
        '- `${AiGradeContract.translationScoreField}` / `${AiGradeContract.translationFeedbackField}`：翻译的 0-15 整数分，和非空的扣分说明',
      _renderRubric(rubric.scoreScaleRule, profile),
      '- `${AiGradeContract.confidenceField}` 可选，只能是 `high`、`medium`、`low`；`${AiGradeContract.notesField}` 可选字符串',
      '- 块内必须是合法 JSON：双引号、无注释、无尾逗号，上面列出的字段一个都不能少',
      '- 未作答的部分给 0 分，并在 feedback 里写明未作答',
      '- 代码块之后不要再写任何内容',
    ];
    return '\n## 评分契约\n\n'
        'App 不会自动给写作和翻译打分。请在回复最后输出下面这个代码块，App 只读取代码块里的分数。\n\n'
        '```${profile.aiSchema}\n$sample\n```\n\n'
        '${rules.join('\n')}\n';
  }

  static const String _formatTailRequirements = '''
- 建议按优先级从高到低排列
- 语气：直接、专业、像老师对学生的谈话。不要虚假鼓励，不要回避问题

''';

  static const String _prohibitionRequirements = '''
- 不要编造数据中没有的信息
- 不要给出"多听多读多写"这类无法执行的空话
- 不要只批评不给方案——每条批评后面必须跟具体的改进方法
- 不要在分析错题时说"可能是粗心"——永远假设是能力不足导致的错误
- 不要说"你可以的""加油"等没有信息量的鼓励
- 说的语言可以不委婉，但必须专业且有建设性''';
}
