import 'package:cet_core/cet_core.dart';
import 'package:flutter/widgets.dart';

class AppStringsScope extends InheritedWidget {
  const AppStringsScope({
    super.key,
    required this.strings,
    required super.child,
  });

  final AppStrings strings;

  @override
  bool updateShouldNotify(AppStringsScope oldWidget) {
    return strings.language != oldWidget.strings.language;
  }
}

final class AppStrings {
  const AppStrings._({
    required this.language,
    required this.appTitle,
    required this.settingsTitle,
    required this.settingsTooltip,
    required this.closeTooltip,
    required this.doneLabel,
    required this.languageSectionTitle,
    required this.languageEnglish,
    required this.languageChinese,
    required this.appearanceSectionTitle,
    required this.darkModeLabel,
    required this.fontScaleLabel,
    required this.resetFontScaleLabel,
    required this.practiceAudioSectionTitle,
    required this.showTimerInPracticeTitle,
    required this.showTimerInPracticeSubtitle,
    required this.instantRevealTitle,
    required this.instantRevealSubtitle,
    required this.defaultPlaybackSpeedLabel,
    required this.decreaseFontTooltip,
    required this.increaseFontTooltip,
    required this.libraryLightModeTooltip,
    required this.libraryDarkModeTooltip,
    required this.discardLabel,
    required this.resumeLabel,
    required this.filterAll,
    required this.yearFieldLabel,
    required this.monthFieldLabel,
    required this.setNoFieldLabel,
    required this.selectYearPlaceholder,
    required this.monthPlaceholder,
    required this.setNoPlaceholder,
    required this.clearSelectionTooltip,
    required this.legacyBadge,
    required this.noListeningBadge,
    required this.standardAudioBadge,
    required this.noKeysBadge,
    required this.noListeningKeysBadge,
    required this.answerKeysBadge,
    required this.mistakeNotebookTitle,
    required this.unmasteredOnlyLabel,
    required this.noUnmasteredMistakesTitle,
    required this.noMistakesRecordedTitle,
    required this.mistakesEmptySubtitle,
    required this.masteredLabel,
    required this.activeMistakeLabel,
    required this.attemptHistoryTitle,
    required this.noAttemptsTitle,
    required this.noAttemptsSubtitle,
    required this.strictMockModeLabel,
    required this.practiceModeLabel,
    required this.copyMdLabel,
    required this.viewMarkdownReportTooltip,
    required this.markdownCopiedSnackbar,
    required this.copiedToClipboardSnackbar,
    required this.copyLabel,
    required this.startStrictMockLabel,
    required this.prefetchAudioHint,
    required this.downloadingAudio,
    required this.audioReadyLocally,
    required this.prefetchAudioLabel,
    required this.practiceBuilderTitle,
    required this.readingPartsLabel,
    required this.countUpTimerLabel,
    required this.instantAnswerRevealLabel,
    required this.startPracticeLabel,
    required this.backToLibraryTooltip,
    required this.backToLibraryLabel,
    required this.examLightModeTooltip,
    required this.examDarkModeTooltip,
    required this.resumeTooltip,
    required this.pauseExamTooltip,
    required this.submitLabel,
    required this.prevLabel,
    required this.previousQuestionTooltip,
    required this.flaggedLabel,
    required this.flagLabel,
    required this.unflagQuestionTooltip,
    required this.flagQuestionTooltip,
    required this.clearLabel,
    required this.clearAnswerTooltip,
    required this.nextLabel,
    required this.nextQuestionTooltip,
    required this.jumpToQuestionTitle,
    required this.partWritingTitle,
    required this.partTranslationTitle,
    required this.translationHint,
    required this.noPromptText,
    required this.yourCompositionLabel,
    required this.yourTranslationLabel,
    required this.noListeningQuestions,
    required this.loadLocalAudioTitle,
    required this.loadLocalAudioDesc,
    required this.audioFilePathLabel,
    required this.browseLabel,
    required this.audioFileTypeLabel,
    required this.cancelLabel,
    required this.loadLabel,
    required this.examPausedTitle,
    required this.examPausedSubtitle,
    required this.resumeExamLabel,
    required this.referenceBadge,
    required this.sampleAnswerLabel,
    required this.playLabel,
    required this.pauseLabel,
    required this.fetchBilibiliAudioLabel,
    required this.revealAnswerLabel,
    required this.noClozeSection,
    required this.clozeSectionTitle,
    required this.wordBankHeader,
    required this.clearAllLabel,
    required this.noMatchSection,
    required this.removeHighlightTooltip,
    required this.highlightParagraphTooltip,
    required this.paragraphOutlineNoteTooltip,
    required this.noCarefulSection,
    required this.noteDialogHint,
    required this.deleteLabel,
    required this.saveLabel,
    required this.previousStatementTooltip,
    required this.nextStatementTooltip,
    required this.noGradedResults,
    required this.exportMdLabel,
    required this.copyAiPromptLabel,
    required this.exportCancelled,
    required this.aiPromptCopied,
    required this.scoreBreakdownTitle,
    required this.practiceScoreTitle,
    required this.noTotal710Note,
    required this.notAttemptedLabel,
    required this.objectiveHitsLabel,
    required this.accuracyLabel,
    required this.totalTimeLabel,
    required this.noObjectiveKeysWarning,
    required this.userKeysHelperText,
    required this.noObjectiveQuestionsInPaper,
    required this.aiGradingTitle,
    required this.aiGradingIntro,
    required this.aiGradingAutoIntro,
    required this.aiReplyPlaceholder,
    required this.aiReplyOptionalPlaceholder,
    required this.applyAiGradeLabel,
    required this.applyReplyLabel,
    required this.gradeWithAiLabel,
    required this.gradingWithAiLabel,
    required this.aiProviderSectionTitle,
    required this.aiProviderConfiguredBadge,
    required this.aiProviderDesc,
    required this.aiBaseUrlLabel,
    required this.aiApiKeyLabel,
    required this.aiModelLabel,
    required this.aiModelPlaceholder,
    required this.aiProviderHint,
    required this.showSecretLabel,
    required this.hideSecretLabel,
    required this.testConnectionLabel,
    required this.testingConnectionLabel,
    required this.clearProviderLabel,
    required this.aiGradePending,
    required this.aiFeedbackTitle,
    required this.showAiReplyLabel,
    required this.hideAiReplyLabel,
    required this.aiPendingTotalNote,
    required this.showReferenceLabel,
    required this.hideReferenceLabel,
    required this.yourResponseLabel,
    required this.noResponsePlaceholder,
    required this.objectiveReviewTitle,
    required this.wrongOnlyFilter,
    required this.flaggedOnlyFilter,
    required this.readingClozeGroup,
    required this.readingMatchGroup,
    required this.readingCarefulGroup,
    required this.readingOtherGroup,
    required this.noQuestionsMatchFilter,
    required this.statusCorrect,
    required this.statusWrong,
    required this.statusNoKey,
    required this.carefulQuestionUnavailable,
    required this.matchingStatementUnavailable,
    required this.clozeDataUnavailable,
    required this.questionDetailsUnavailable,
    required this.noActiveExamToExport,
  });

  const AppStrings.en()
      : this._(
          language: AppLanguage.en,
          appTitle: 'AK CET',
          settingsTitle: 'Settings',
          settingsTooltip: 'Settings',
          closeTooltip: 'Close',
          doneLabel: 'Done',
          languageSectionTitle: 'Language',
          languageEnglish: 'English',
          languageChinese: '中文',
          appearanceSectionTitle: 'Appearance',
          darkModeLabel: 'Dark Mode',
          fontScaleLabel: 'Font Scale',
          resetFontScaleLabel: 'Reset 100%',
          practiceAudioSectionTitle: 'Practice & Audio',
          showTimerInPracticeTitle: 'Show Timer in Practice',
          showTimerInPracticeSubtitle:
              'Display section timer while practicing',
          instantRevealTitle: 'Instant Answer Reveal',
          instantRevealSubtitle:
              'Reveal answer key immediately after picking an option',
          defaultPlaybackSpeedLabel: 'Default Playback Speed',
          decreaseFontTooltip: 'Decrease font size',
          increaseFontTooltip: 'Increase font size',
          libraryLightModeTooltip: 'Light mode',
          libraryDarkModeTooltip: 'Dark mode',
          discardLabel: 'Discard',
          resumeLabel: 'Resume',
          filterAll: 'All',
          yearFieldLabel: 'YEAR',
          monthFieldLabel: 'MONTH',
          setNoFieldLabel: 'NO.',
          selectYearPlaceholder: 'Select year',
          monthPlaceholder: 'Month',
          setNoPlaceholder: 'Set NO.',
          clearSelectionTooltip: 'Clear selection',
          legacyBadge: 'Legacy',
          noListeningBadge: 'No Listening',
          standardAudioBadge: 'Standard Audio',
          noKeysBadge: 'No Keys',
          noListeningKeysBadge: 'No Listening Keys',
          answerKeysBadge: 'Answer Keys',
          mistakeNotebookTitle: 'Mistake Notebook',
          unmasteredOnlyLabel: 'Unmastered only',
          noUnmasteredMistakesTitle: 'No unmastered mistakes',
          noMistakesRecordedTitle: 'No mistakes recorded yet',
          mistakesEmptySubtitle:
              'Mistakes from graded exams and instant-reveal practice sessions appear here.',
          masteredLabel: 'Mastered',
          activeMistakeLabel: 'Active',
          attemptHistoryTitle: 'Attempt History',
          noAttemptsTitle: 'No completed attempts yet',
          noAttemptsSubtitle:
              'Submitted mock and practice attempts appear here.',
          strictMockModeLabel: 'Strict Mock',
          practiceModeLabel: 'Practice',
          copyMdLabel: 'Copy MD',
          viewMarkdownReportTooltip: 'View Markdown Report',
          markdownCopiedSnackbar: 'Markdown report copied to clipboard.',
          copiedToClipboardSnackbar: 'Copied to clipboard.',
          copyLabel: 'Copy',
          startStrictMockLabel: 'Start Strict Mock',
          prefetchAudioHint: 'Pre-fetch listening audio for offline playback',
          downloadingAudio: 'Downloading audio...',
          audioReadyLocally: 'Audio ready locally',
          prefetchAudioLabel: 'Pre-fetch Audio',
          practiceBuilderTitle: 'Practice Builder',
          readingPartsLabel: 'Reading Parts',
          countUpTimerLabel: 'Count-up Timer',
          instantAnswerRevealLabel: 'Instant Answer Reveal',
          startPracticeLabel: 'Start Practice',
          backToLibraryTooltip: 'Back to Library',
          backToLibraryLabel: 'Back to Library',
          examLightModeTooltip: 'Switch to Light Mode',
          examDarkModeTooltip: 'Switch to Dark Mode',
          resumeTooltip: 'Resume',
          pauseExamTooltip: 'Pause Exam',
          submitLabel: 'Submit',
          prevLabel: 'Prev',
          previousQuestionTooltip: 'Previous question',
          flaggedLabel: 'Flagged',
          flagLabel: 'Flag',
          unflagQuestionTooltip: 'Unflag question',
          flagQuestionTooltip: 'Flag question',
          clearLabel: 'Clear',
          clearAnswerTooltip: 'Clear answer',
          nextLabel: 'Next',
          nextQuestionTooltip: 'Next question',
          jumpToQuestionTitle: 'Jump to Question',
          partWritingTitle: 'Part I · Writing',
          partTranslationTitle: 'Part IV · Translation',
          translationHint: 'Translate the Chinese passage into English...',
          noPromptText: 'No prompt text in this paper.',
          yourCompositionLabel: 'Your Composition',
          yourTranslationLabel: 'Your Translation',
          noListeningQuestions: 'No listening questions in this paper.',
          loadLocalAudioTitle: 'Load Local Audio File',
          loadLocalAudioDesc:
              'Select or enter a local audio file path (.mp3, .m4a, .aac, .wav).',
          audioFilePathLabel: 'Audio file path',
          browseLabel: 'Browse...',
          audioFileTypeLabel: 'Audio',
          cancelLabel: 'Cancel',
          loadLabel: 'Load',
          examPausedTitle: 'Exam Paused',
          examPausedSubtitle:
              'Passages, questions, and timer are hidden while paused.',
          resumeExamLabel: 'Resume Exam',
          referenceBadge: '[REFERENCE]',
          sampleAnswerLabel: 'Sample Answer',
          playLabel: 'Play',
          pauseLabel: 'Pause',
          fetchBilibiliAudioLabel: 'Fetch Bilibili Audio',
          revealAnswerLabel: 'Reveal Answer',
          noClozeSection: 'No Banked Cloze section in this paper.',
          clozeSectionTitle: 'Section A · Banked Cloze',
          wordBankHeader: 'Word Bank (A–O)',
          clearAllLabel: 'Clear All',
          noMatchSection: 'No Long Reading section in this paper.',
          removeHighlightTooltip: 'Remove highlight',
          highlightParagraphTooltip: 'Highlight paragraph',
          paragraphOutlineNoteTooltip: 'Paragraph outline note',
          noCarefulSection: 'No Careful Reading section in this paper.',
          noteDialogHint: 'Write a quick outline or keyword note...',
          deleteLabel: 'Delete',
          saveLabel: 'Save',
          previousStatementTooltip: 'Previous statement',
          nextStatementTooltip: 'Next statement',
          noGradedResults: 'No graded exam results available.',
          exportMdLabel: 'Export .md',
          copyAiPromptLabel: 'Copy AI Prompt',
          exportCancelled: 'Export cancelled.',
          aiPromptCopied: 'AI grading prompt copied to clipboard.',
          scoreBreakdownTitle: 'Score Breakdown',
          practiceScoreTitle: 'Section Results',
          noTotal710Note:
              'Practice run: no 710 total and no pass/fail verdict. Each practised section is shown on its own.',
          notAttemptedLabel: 'Not attempted',
          objectiveHitsLabel: 'Objective Hits',
          accuracyLabel: 'Accuracy',
          totalTimeLabel: 'Total Time',
          noObjectiveKeysWarning:
              'No objective answer keys found for this paper. Enter user keys below to score Listening and Reading immediately.',
          userKeysHelperText:
              'Enter or update answer keys (e.g. A–Q). Changes save immediately and update the score above.',
          noObjectiveQuestionsInPaper:
              'No objective questions found in this paper.',
          aiGradingTitle: 'AI Grading',
          aiGradingIntro:
              'Writing and translation are not scored by the app. Copy the prompt, send it to an AI assistant, then paste the reply back here.',
          aiGradingAutoIntro:
              'Auto-send posts the grading prompt directly to your configured provider and fills the score automatically. Or copy and paste manually below.',
          aiReplyPlaceholder: 'Paste the AI reply here...',
          aiReplyOptionalPlaceholder:
              'Optional: paste an external AI reply here if you used Copy AI Prompt...',
          applyAiGradeLabel: 'Apply AI Grade',
          applyReplyLabel: 'Apply Reply',
          gradeWithAiLabel: 'Grade with AI',
          gradingWithAiLabel: 'Grading...',
          aiProviderSectionTitle: 'Custom AI Grading Provider',
          aiProviderConfiguredBadge: 'Configured',
          aiProviderDesc:
              'Optional OpenAI-compatible endpoint. Leave blank to keep copy/paste only.',
          aiBaseUrlLabel: 'API Base URL',
          aiApiKeyLabel: 'API Key',
          aiModelLabel: 'Model ID',
          aiModelPlaceholder: 'Enter model ID',
          aiProviderHint:
              'When set, Results shows Grade with AI first, then Copy AI Prompt.',
          showSecretLabel: 'Show',
          hideSecretLabel: 'Hide',
          testConnectionLabel: 'Test Connection',
          testingConnectionLabel: 'Testing...',
          clearProviderLabel: 'Clear',
          aiGradePending: 'Awaiting AI grading',
          aiFeedbackTitle: 'AI feedback',
          showAiReplyLabel: 'Show AI reply',
          hideAiReplyLabel: 'Hide AI reply',
          aiPendingTotalNote:
              'The 710 total is calculated once the AI scores are applied.',
          showReferenceLabel: 'Show [REFERENCE]',
          hideReferenceLabel: 'Hide [REFERENCE]',
          yourResponseLabel: 'Your Response',
          noResponsePlaceholder: '(No response)',
          objectiveReviewTitle: 'Objective Question Review',
          wrongOnlyFilter: 'Wrong only',
          flaggedOnlyFilter: 'Flagged only',
          readingClozeGroup: 'Reading — Cloze',
          readingMatchGroup: 'Reading — Matching',
          readingCarefulGroup: 'Reading — Careful Reading',
          readingOtherGroup: 'Reading — Other',
          noQuestionsMatchFilter: 'No questions match the current filter.',
          statusCorrect: 'Correct',
          statusWrong: 'Wrong',
          statusNoKey: 'No Key',
          carefulQuestionUnavailable: 'Careful reading question unavailable.',
          matchingStatementUnavailable: 'Matching statement unavailable.',
          clozeDataUnavailable: 'Cloze data unavailable.',
          questionDetailsUnavailable: 'Question details unavailable.',
          noActiveExamToExport: 'No active or graded exam to export.',
        );

  const AppStrings.zh()
      : this._(
          language: AppLanguage.zh,
          appTitle: 'AK CET',
          settingsTitle: '设置',
          settingsTooltip: '设置',
          closeTooltip: '关闭',
          doneLabel: '完成',
          languageSectionTitle: '界面语言',
          languageEnglish: 'English',
          languageChinese: '中文',
          appearanceSectionTitle: '外观与排版',
          darkModeLabel: '深色模式',
          fontScaleLabel: '字体缩放',
          resetFontScaleLabel: '重置 100%',
          practiceAudioSectionTitle: '练习与音频',
          showTimerInPracticeTitle: '练习模式显示计时器',
          showTimerInPracticeSubtitle: '在自由练习时显示分项计时器',
          instantRevealTitle: '即时显示答案',
          instantRevealSubtitle: '选择选项后立即显示参考答案与对错',
          defaultPlaybackSpeedLabel: '默认听力倍速',
          decreaseFontTooltip: '缩小字号',
          increaseFontTooltip: '增大字号',
          libraryLightModeTooltip: '切换浅色模式',
          libraryDarkModeTooltip: '切换深色模式',
          discardLabel: '丢弃',
          resumeLabel: '继续',
          filterAll: '全部',
          yearFieldLabel: '年份',
          monthFieldLabel: '月份',
          setNoFieldLabel: '套卷',
          selectYearPlaceholder: '选择年份',
          monthPlaceholder: '月份',
          setNoPlaceholder: '套卷号',
          clearSelectionTooltip: '清除选择',
          legacyBadge: '旧题型',
          noListeningBadge: '无听力',
          standardAudioBadge: '标准听力',
          noKeysBadge: '无答案',
          noListeningKeysBadge: '缺听力答案',
          answerKeysBadge: '含参考答案',
          mistakeNotebookTitle: '错题本',
          unmasteredOnlyLabel: '仅看未掌握',
          noUnmasteredMistakesTitle: '暂无未掌握错题',
          noMistakesRecordedTitle: '暂无错题记录',
          mistakesEmptySubtitle:
              '交卷评分或即时显示答案练习中的错题会自动收录于此。',
          masteredLabel: '已掌握',
          activeMistakeLabel: '待复习',
          attemptHistoryTitle: '作答历史',
          noAttemptsTitle: '暂无已完成记录',
          noAttemptsSubtitle: '提交模考或练习后，成绩记录将显示在这里。',
          strictMockModeLabel: '严格模考',
          practiceModeLabel: '自由练习',
          copyMdLabel: '复制 MD',
          viewMarkdownReportTooltip: '查看 Markdown 报告',
          markdownCopiedSnackbar: 'Markdown 报告已复制到剪贴板。',
          copiedToClipboardSnackbar: '已复制到剪贴板。',
          copyLabel: '复制',
          startStrictMockLabel: '开始严格模考',
          prefetchAudioHint: '预下载听力音频以便离线播放',
          downloadingAudio: '正在下载音频...',
          audioReadyLocally: '音频已就绪',
          prefetchAudioLabel: '预下载音频',
          practiceBuilderTitle: '自定义练习',
          readingPartsLabel: '阅读题型',
          countUpTimerLabel: '正计时显示',
          instantAnswerRevealLabel: '即时显示答案',
          startPracticeLabel: '开始练习',
          backToLibraryTooltip: '返回题库',
          backToLibraryLabel: '返回题库',
          examLightModeTooltip: '切换浅色模式',
          examDarkModeTooltip: '切换深色模式',
          resumeTooltip: '继续',
          pauseExamTooltip: '暂停考试',
          submitLabel: '交卷',
          prevLabel: '上一题',
          previousQuestionTooltip: '上一题',
          flaggedLabel: '已标记',
          flagLabel: '标记',
          unflagQuestionTooltip: '取消标记',
          flagQuestionTooltip: '标记题目',
          clearLabel: '清除',
          clearAnswerTooltip: '清除作答',
          nextLabel: '下一题',
          nextQuestionTooltip: '下一题',
          jumpToQuestionTitle: '跳转题号',
          partWritingTitle: '第一部分 · 写作',
          partTranslationTitle: '第四部分 · 翻译',
          translationHint: '请将左侧中文段落翻译成英文...',
          noPromptText: '本卷暂无题目提示文本。',
          yourCompositionLabel: '你的作文',
          yourTranslationLabel: '你的译文',
          noListeningQuestions: '本卷暂无听力题目。',
          loadLocalAudioTitle: '加载本地音频文件',
          loadLocalAudioDesc:
              '选择或输入本地音频文件路径（支持 .mp3、.m4a、.aac、.wav）。',
          audioFilePathLabel: '音频文件路径',
          browseLabel: '浏览...',
          audioFileTypeLabel: '音频',
          cancelLabel: '取消',
          loadLabel: '加载',
          examPausedTitle: '考试已暂停',
          examPausedSubtitle: '暂停期间已隐藏文章、题目与计时器。',
          resumeExamLabel: '继续考试',
          referenceBadge: '[参考范文]',
          sampleAnswerLabel: '参考范例',
          playLabel: '播放',
          pauseLabel: '暂停',
          fetchBilibiliAudioLabel: '获取 B站 音频',
          revealAnswerLabel: '显示答案',
          noClozeSection: '本卷暂无选词填空部分。',
          clozeSectionTitle: 'Section A · 选词填空',
          wordBankHeader: '备选词库 (A–O)',
          clearAllLabel: '清空本部分',
          noMatchSection: '本卷暂无长篇阅读部分。',
          removeHighlightTooltip: '取消高亮',
          highlightParagraphTooltip: '高亮段落',
          paragraphOutlineNoteTooltip: '段落大意批注',
          noCarefulSection: '本卷暂无仔细阅读部分。',
          noteDialogHint: '记下段落大意或关键词...',
          deleteLabel: '删除',
          saveLabel: '保存',
          previousStatementTooltip: '上一题',
          nextStatementTooltip: '下一题',
          noGradedResults: '暂无已评分的考试结果。',
          exportMdLabel: '导出 .md',
          copyAiPromptLabel: '复制 AI 批改提示词',
          exportCancelled: '已取消导出。',
          aiPromptCopied: 'AI 批改提示词已复制到剪贴板。',
          scoreBreakdownTitle: '成绩总览',
          practiceScoreTitle: '分项得分',
          noTotal710Note: '本次为专项练习，不显示 710 总分，也不判定是否通过；以下只列出已练习部分的得分。',
          notAttemptedLabel: '未作答',
          objectiveHitsLabel: '客观题命中',
          accuracyLabel: '正确率',
          totalTimeLabel: '总用时',
          noObjectiveKeysWarning:
              '本卷暂无客观题标准答案，可在下方补录自定义答案以立即计算听力与阅读得分。',
          userKeysHelperText:
              '输入或修改参考答案（如 A–Q），修改后将自动保存并实时刷新上方的分项得分。',
          noObjectiveQuestionsInPaper: '本卷暂无客观题。',
          aiGradingTitle: 'AI 评分',
          aiGradingIntro:
              '写作和翻译不再由 App 自动给分。复制提示词发给 AI 助手，再把它的回复粘贴回这里。',
          aiGradingAutoIntro:
              '点击「AI 自动批改」将直接把评分提示词发送给你配置的模型并自动填入分数；也可以手动复制提示词并粘贴回复。',
          aiReplyPlaceholder: '在这里粘贴 AI 的回复...',
          aiReplyOptionalPlaceholder: '可选：如果你使用了手动复制提示词，可在这里粘贴外部 AI 的回复...',
          applyAiGradeLabel: '解析并应用',
          applyReplyLabel: '应用回复',
          gradeWithAiLabel: 'AI 自动批改',
          gradingWithAiLabel: '批改中...',
          aiProviderSectionTitle: '自定义 AI 批改服务',
          aiProviderConfiguredBadge: '已配置',
          aiProviderDesc: '可选的 OpenAI 兼容接口；留空则仅保留复制/粘贴模式。',
          aiBaseUrlLabel: 'API 地址',
          aiApiKeyLabel: 'API Key',
          aiModelLabel: '模型 ID',
          aiModelPlaceholder: '输入模型 ID',
          aiProviderHint: '配置后，成绩页会优先显示「AI 自动批改」，其次才是「复制 AI 批改提示词」。',
          showSecretLabel: '显示',
          hideSecretLabel: '隐藏',
          testConnectionLabel: '测试连接',
          testingConnectionLabel: '测试中...',
          clearProviderLabel: '清除',
          aiGradePending: '等待 AI 评分',
          aiFeedbackTitle: 'AI 点评',
          showAiReplyLabel: '查看 AI 回复原文',
          hideAiReplyLabel: '收起 AI 回复原文',
          aiPendingTotalNote: '导入 AI 评分后才会计算 710 总分。',
          showReferenceLabel: '显示 [参考范文]',
          hideReferenceLabel: '隐藏 [参考范文]',
          yourResponseLabel: '你的作答',
          noResponsePlaceholder: '（未作答）',
          objectiveReviewTitle: '客观题逐题解析',
          wrongOnlyFilter: '仅看错题',
          flaggedOnlyFilter: '仅看标记',
          readingClozeGroup: '阅读 — 选词填空',
          readingMatchGroup: '阅读 — 长篇匹配',
          readingCarefulGroup: '阅读 — 仔细阅读',
          readingOtherGroup: '阅读 — 其他',
          noQuestionsMatchFilter: '当前筛选条件下无题目。',
          statusCorrect: '正确',
          statusWrong: '错误',
          statusNoKey: '无答案',
          carefulQuestionUnavailable: '仔细阅读题目暂不可用。',
          matchingStatementUnavailable: '长篇匹配陈述句暂不可用。',
          clozeDataUnavailable: '选词填空数据暂不可用。',
          questionDetailsUnavailable: '题目详情暂不可用。',
          noActiveExamToExport: '当前没有可导出的进行中或已评分试卷。',
        );

  static AppStrings forLanguage(AppLanguage lang) {
    return switch (lang) {
      AppLanguage.en => const AppStrings.en(),
      AppLanguage.zh => const AppStrings.zh(),
    };
  }

  static AppStrings of(BuildContext context) {
    final AppStringsScope? scope =
        context.dependOnInheritedWidgetOfExactType<AppStringsScope>();
    return scope?.strings ?? const AppStrings.en();
  }

  final AppLanguage language;
  final String appTitle;
  final String settingsTitle;
  final String settingsTooltip;
  final String closeTooltip;
  final String doneLabel;
  final String languageSectionTitle;
  final String languageEnglish;
  final String languageChinese;
  final String appearanceSectionTitle;
  final String darkModeLabel;
  final String fontScaleLabel;
  final String resetFontScaleLabel;
  final String practiceAudioSectionTitle;
  final String showTimerInPracticeTitle;
  final String showTimerInPracticeSubtitle;
  final String instantRevealTitle;
  final String instantRevealSubtitle;
  final String defaultPlaybackSpeedLabel;
  final String decreaseFontTooltip;
  final String increaseFontTooltip;
  final String libraryLightModeTooltip;
  final String libraryDarkModeTooltip;
  final String discardLabel;
  final String resumeLabel;
  final String filterAll;
  final String yearFieldLabel;
  final String monthFieldLabel;
  final String setNoFieldLabel;
  final String selectYearPlaceholder;
  final String monthPlaceholder;
  final String setNoPlaceholder;
  final String clearSelectionTooltip;
  final String legacyBadge;
  final String noListeningBadge;
  final String standardAudioBadge;
  final String noKeysBadge;
  final String noListeningKeysBadge;
  final String answerKeysBadge;
  final String mistakeNotebookTitle;
  final String unmasteredOnlyLabel;
  final String noUnmasteredMistakesTitle;
  final String noMistakesRecordedTitle;
  final String mistakesEmptySubtitle;
  final String masteredLabel;
  final String activeMistakeLabel;
  final String attemptHistoryTitle;
  final String noAttemptsTitle;
  final String noAttemptsSubtitle;
  final String strictMockModeLabel;
  final String practiceModeLabel;
  final String copyMdLabel;
  final String viewMarkdownReportTooltip;
  final String markdownCopiedSnackbar;
  final String copiedToClipboardSnackbar;
  final String copyLabel;
  final String startStrictMockLabel;
  final String prefetchAudioHint;
  final String downloadingAudio;
  final String audioReadyLocally;
  final String prefetchAudioLabel;
  final String practiceBuilderTitle;
  final String readingPartsLabel;
  final String countUpTimerLabel;
  final String instantAnswerRevealLabel;
  final String startPracticeLabel;
  final String backToLibraryTooltip;
  final String backToLibraryLabel;
  final String examLightModeTooltip;
  final String examDarkModeTooltip;
  final String resumeTooltip;
  final String pauseExamTooltip;
  final String submitLabel;
  final String prevLabel;
  final String previousQuestionTooltip;
  final String flaggedLabel;
  final String flagLabel;
  final String unflagQuestionTooltip;
  final String flagQuestionTooltip;
  final String clearLabel;
  final String clearAnswerTooltip;
  final String nextLabel;
  final String nextQuestionTooltip;
  final String jumpToQuestionTitle;
  final String partWritingTitle;
  final String partTranslationTitle;
  final String translationHint;
  final String noPromptText;
  final String yourCompositionLabel;
  final String yourTranslationLabel;
  final String noListeningQuestions;
  final String loadLocalAudioTitle;
  final String loadLocalAudioDesc;
  final String audioFilePathLabel;
  final String browseLabel;
  final String audioFileTypeLabel;
  final String cancelLabel;
  final String loadLabel;
  final String examPausedTitle;
  final String examPausedSubtitle;
  final String resumeExamLabel;
  final String referenceBadge;
  final String sampleAnswerLabel;
  final String playLabel;
  final String pauseLabel;
  final String fetchBilibiliAudioLabel;
  final String revealAnswerLabel;
  final String noClozeSection;
  final String clozeSectionTitle;
  final String wordBankHeader;
  final String clearAllLabel;
  final String noMatchSection;
  final String removeHighlightTooltip;
  final String highlightParagraphTooltip;
  final String paragraphOutlineNoteTooltip;
  final String noCarefulSection;
  final String noteDialogHint;
  final String deleteLabel;
  final String saveLabel;
  final String previousStatementTooltip;
  final String nextStatementTooltip;
  final String noGradedResults;
  final String exportMdLabel;
  final String copyAiPromptLabel;
  final String exportCancelled;
  final String aiPromptCopied;
  final String scoreBreakdownTitle;
  final String practiceScoreTitle;
  final String noTotal710Note;
  final String notAttemptedLabel;
  final String objectiveHitsLabel;
  final String accuracyLabel;
  final String totalTimeLabel;
  final String noObjectiveKeysWarning;
  final String userKeysHelperText;
  final String noObjectiveQuestionsInPaper;
  final String aiGradingTitle;
  final String aiGradingIntro;
  final String aiGradingAutoIntro;
  final String aiReplyPlaceholder;
  final String aiReplyOptionalPlaceholder;
  final String applyAiGradeLabel;
  final String applyReplyLabel;
  final String gradeWithAiLabel;
  final String gradingWithAiLabel;
  final String aiProviderSectionTitle;
  final String aiProviderConfiguredBadge;
  final String aiProviderDesc;
  final String aiBaseUrlLabel;
  final String aiApiKeyLabel;
  final String aiModelLabel;
  final String aiModelPlaceholder;
  final String aiProviderHint;
  final String showSecretLabel;
  final String hideSecretLabel;
  final String testConnectionLabel;
  final String testingConnectionLabel;
  final String clearProviderLabel;
  final String aiGradePending;
  final String aiFeedbackTitle;
  final String showAiReplyLabel;
  final String hideAiReplyLabel;
  final String aiPendingTotalNote;
  final String showReferenceLabel;
  final String hideReferenceLabel;
  final String yourResponseLabel;
  final String noResponsePlaceholder;
  final String objectiveReviewTitle;
  final String wrongOnlyFilter;
  final String flaggedOnlyFilter;
  final String readingClozeGroup;
  final String readingMatchGroup;
  final String readingCarefulGroup;
  final String readingOtherGroup;
  final String noQuestionsMatchFilter;
  final String statusCorrect;
  final String statusWrong;
  final String statusNoKey;
  final String carefulQuestionUnavailable;
  final String matchingStatementUnavailable;
  final String clozeDataUnavailable;
  final String questionDetailsUnavailable;
  final String noActiveExamToExport;

  bool get isZh => language == AppLanguage.zh;

  String versionText(String version) =>
      isZh ? '版本 $version' : 'Version $version';

  String papersTabLabel(int count) => isZh ? '试卷 ($count)' : 'Papers ($count)';

  String mistakesTabLabel(int count) =>
      isZh ? '错题 ($count)' : 'Mistakes ($count)';

  String historyTabLabel(int count) =>
      isZh ? '记录 ($count)' : 'History ($count)';

  String sectionName(SectionKind section, {bool compact = false}) {
    if (isZh) {
      return switch (section) {
        SectionKind.writing => '写作',
        SectionKind.listening => '听力',
        SectionKind.reading => '阅读',
        SectionKind.translation => '翻译',
      };
    }
    return switch (section) {
      SectionKind.writing => compact ? 'Write' : 'Writing',
      SectionKind.listening => compact ? 'Listen' : 'Listening',
      SectionKind.reading => compact ? 'Read' : 'Reading',
      SectionKind.translation => compact ? 'Trans' : 'Translation',
    };
  }

  String readingSubTypeName(ReadingSubType subType) {
    if (isZh) {
      return switch (subType) {
        ReadingSubType.cloze => '选词填空',
        ReadingSubType.match => '长篇匹配',
        ReadingSubType.careful => '仔细阅读',
      };
    }
    return switch (subType) {
      ReadingSubType.cloze => 'Cloze',
      ReadingSubType.match => 'Match',
      ReadingSubType.careful => 'Careful',
    };
  }

  String inProgressSession(String paperTitle) =>
      isZh ? '未完成练习：$paperTitle' : 'In-progress session: $paperTitle';

  String sessionMeta(String sectionLabel, String savedLabel) => isZh
      ? '当前部分：$sectionLabel  •  保存于 $savedLabel'
      : 'Section: $sectionLabel  •  Saved $savedLabel';

  static const List<String> _englishMonths = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static final RegExp _sessionPattern = RegExp(r'^(\d{4})[.\-](\d{1,2})$');

  String paperTitle(PaperSummary summary) {
    final RegExpMatch? match =
        _sessionPattern.firstMatch(summary.session.trim());
    if (match == null) {
      return summary.title;
    }
    final String year = match.group(1)!;
    final int? monthNum = int.tryParse(match.group(2)!);
    if (monthNum == null || monthNum < 1 || monthNum > 12) {
      return summary.title;
    }
    if (isZh) {
      final String levelZh =
          summary.examLevel == ExamLevel.cet6 ? '六级' : '四级';
      final String monthPadded = monthNum.toString().padLeft(2, '0');
      return '$levelZh · $year-$monthPadded · 第${summary.setNumber}套';
    }
    return '${_englishMonths[monthNum - 1]} $year · Paper ${summary.setNumber}';
  }

  String monthOptionLabel(String month) {
    if (isZh) {
      final int? parsed = int.tryParse(month);
      return '${parsed ?? month}月';
    }
    return month;
  }

  String setOptionLabel(int setNumber) =>
      isZh ? '第$setNumber套' : 'Set $setNumber';

  String warningCountBadge(int count) => isZh
      ? '$count 条提示'
      : count == 1
          ? '1 warning'
          : '$count warnings';

  String partialKeysBadge(int listening, int reading) => isZh
      ? '部分答案（L $listening/25 · R $reading/30）'
      : 'Partial keys (L $listening/25 · R $reading/30)';

  String get estimatedScoreLabel => isZh ? '估算' : 'Estimated';

  String partialKeysEstimateNote(int listeningGraded, int readingGraded) => isZh
      ? '估算：本卷仅提供部分答案（听力已判 $listeningGraded/25 · 阅读已判 $readingGraded/30），总分按已判题目折算，仅供参考。'
      : 'Estimated: this paper only has partial answer keys (listening graded $listeningGraded/25 · reading graded $readingGraded/30). The total is pro-rated from graded questions and is for reference only.';

  /// Maps a core [PracticeStatus] to a localised message instead of letting the
  /// core emit Chinese prose into English builds.
  String practiceStatus(PracticeStatus status) {
    switch (status.code) {
      case PracticeStatusCode.clozeWordAlreadyUsed:
        return isZh
            ? '词「${status.word}」已用于第 ${status.blank} 空，请先清除或换一个词。'
            : 'The word "${status.word}" is already used in blank ${status.blank}. Clear it or pick another word.';
      case PracticeStatusCode.matchSelectedNext:
        return isZh
            ? '${status.from} → ${status.letter}，已选中 ${status.next}'
            : '${status.from} → ${status.letter}, next up ${status.next}';
      case PracticeStatusCode.matchAllMatched:
        return isZh
            ? '${status.from} → ${status.letter}，全部题目已匹配'
            : '${status.from} → ${status.letter}, all statements matched';
    }
  }

  String yourAnswerLabel(String answer) =>
      isZh ? '你的作答：$answer' : 'Your answer: $answer';

  String correctAnswerLabel(String answer) =>
      isZh ? '正确答案：$answer' : 'Correct: $answer';

  String noAudioRawSubtotal(String rawSubtotal) =>
      isZh ? '无听力（原始分 $rawSubtotal）' : 'No audio (raw $rawSubtotal)';

  String failedToBuildReport(Object error) =>
      isZh ? '生成报告失败：$error' : 'Failed to build report: $error';

  String failedToLoadReport(Object error) =>
      isZh ? '加载报告失败：$error' : 'Failed to load report: $error';

  String downloadingAudioPct(int pct) =>
      isZh ? '正在下载音频 $pct%' : 'Downloading audio $pct%';

  String audioFetchFailed(String message) =>
      isZh ? '音频下载失败：$message' : 'Audio fetch failed: $message';

  String sectionDisabledNa(String label) =>
      isZh ? '$label（无）' : '$label (N/A)';

  String wordCountLabel(int count) => isZh ? '$count 词' : '$count words';

  String downloadingBytes(int bytes) =>
      isZh ? '正在下载音频（$bytes 字节）...' : 'Downloading audio ($bytes bytes)...';

  String audioReadyPath(String path) =>
      isZh ? '音频已就绪：$path' : 'Audio ready: $path';

  String noAnswerKeyForQuestion(int num) =>
      isZh ? '第 $num 题暂无参考答案。' : 'No answer key available for Q$num.';

  String answerKeyBanner({
    required String expected,
    String extra = '',
    required bool hasUser,
    required bool isCorrect,
    required String userAnswer,
  }) {
    if (isZh) {
      final String tail = hasUser
          ? (isCorrect ? ' · 正确' : ' · 你的作答：$userAnswer')
          : '';
      return '参考答案：$expected$extra$tail';
    }
    final String tail = hasUser
        ? (isCorrect ? ' · Correct' : ' · Your answer: $userAnswer')
        : '';
    return 'Answer Key: $expected$extra$tail';
  }

  String clozeSubtitle(int min, int max) => isZh
      ? '点击空格 [$min]–[$max]，再从词库中选择单词。'
      : 'Tap a blank [$min]–[$max], then pick from the word bank.';

  String clozeBlankHeader(int num, String picked) {
    if (isZh) {
      return '空格 $num${picked.isNotEmpty ? ' · 已选 $picked' : ''}';
    }
    return 'Blank $num${picked.isNotEmpty ? ' · Picked $picked' : ''}';
  }

  String matchStatementsHeader(int count) =>
      isZh ? 'Section B · 信息匹配 ($count)' : 'Section B · Statements ($count)';

  String passageTabLabel(int index) => isZh ? '短文 $index' : 'Passage $index';

  String carefulParagraphNoteTitle(int passageIdx, int paraIdx) => isZh
      ? '短文 $passageIdx · 第 $paraIdx 段批注'
      : 'Passage $passageIdx · ¶$paraIdx Note';

  String passageQuestionsHeader(int passageIdx, int count) => isZh
      ? '短文 $passageIdx 题目 ($count)'
      : 'Passage $passageIdx Questions ($count)';

  String assignParagraphTooltip(String letter) => isZh
      ? '点按将 $letter 匹配到当前题目 · 长按排除'
      : 'Tap to assign $letter to active statement · Long-press to eliminate';

  String noteInlinePrefix(String note) => isZh ? '批注：$note' : 'Note: $note';

  String reportExported(String location) =>
      isZh ? '报告已导出至 $location' : 'Report exported to $location';

  String exportFailed(String message) =>
      isZh ? '导出失败：$message' : 'Export failed: $message';

  String noAudioScaleNote(
    String rawSubtotal,
    String total710,
    double base,
  ) => isZh
      ? '换算说明：本次未启用听力——写作、阅读、翻译三项原始分 $rawSubtotal / $base 已按比例折算为 $total710 / 710。'
      : 'Scale note: Listening was skipped/inactive — raw subtotal $rawSubtotal / $base (Writing + Reading + Translation) is pro-rated to $total710 / 710.';

  String aiScore15(int score15) =>
      isZh ? 'AI 评分 $score15 / 15' : 'AI score $score15 / 15';

  String aiConfidence(String level) {
    if (isZh) {
      final String label = switch (level) {
        'high' => '高',
        'medium' => '中',
        'low' => '低',
        _ => level,
      };
      return 'AI 自评置信度：$label';
    }
    return 'AI confidence: $level';
  }

  String aiRequestError(String kind, String fallback) {
    if (!isZh) {
      return fallback;
    }
    return switch (kind) {
      'invalidBaseUrl' => 'API 地址无效；远程地址请使用 https://（本机 localhost 可用 http://）。',
      'missingApiKey' => '请先填写 API Key。',
      'missingModel' => '请先填写模型 ID。',
      'emptyResponse' => '响应中没有包含助手回复内容。',
      'timeout' => '请求超时，请稍后重试。',
      'connectionError' => '网络连接失败，请检查地址或网络。',
      _ => fallback,
    };
  }

  String get aiSessionClosedMessage => isZh ? '当前会话已关闭。' : 'Session is closed.';

  String get aiProviderNotConfiguredMessage =>
      isZh ? '尚未配置自定义 AI 批改服务。' : 'Custom AI provider is not configured.';

  String get aiNoGradedExamMessage =>
      isZh ? '当前没有可批改的已交卷试卷。' : 'No graded exam available.';

  /// Why a pasted reply could not be used.
  ///
  /// [field] is the contract key at fault and [detail] the offending value;
  /// both come from the parser, so the message names exactly what to fix.
  String aiGradeRejected(
    AiGradeRejection reason,
    String field,
    String detail, {
    required String schema,
  }) {
    final String at = field.isEmpty ? '' : ' ($field)';
    if (reason == AiGradeRejection.invalidJson && field == 'schema') {
      final String received =
          detail.isEmpty ? (isZh ? '未知' : 'unknown') : detail;
      return isZh
          ? '评分契约 schema 不匹配：需要 $schema，收到的是 $received。'
          : 'Grading-contract schema mismatch: expected $schema, got $received.';
    }
    if (isZh) {
      return switch (reason) {
        AiGradeRejection.blockMissing =>
          '没有找到评分契约代码块。请把 AI 回复的完整内容（包含末尾的 $schema 代码块）粘贴进来。',
        AiGradeRejection.invalidJson =>
          '评分契约代码块里的 JSON 无法解析。请检查双引号、逗号和多余的字符。',
        AiGradeRejection.unsupportedVersion =>
          '评分契约版本不受支持$at：$detail。请使用提示词里的版本 1。',
        AiGradeRejection.scoreMissing =>
          '缺少分数$at。本次涉及的部分都必须给出 0-15 的整数分。',
        AiGradeRejection.scoreNotInteger =>
          '分数$at 不是整数：$detail。请填 0-15 的整数，不要写半分。',
        AiGradeRejection.scoreOutOfRange =>
          '分数$at 超出 0-15：$detail。',
        AiGradeRejection.feedbackMissing => '缺少点评文字$at。请写出扣分理由。',
        AiGradeRejection.confidenceInvalid =>
          'confidence 只能是 high、medium、low，收到的是 $detail。',
      };
    }
    return switch (reason) {
      AiGradeRejection.blockMissing =>
        'No grading-contract block was found. Paste the whole AI reply, including its final $schema block.',
      AiGradeRejection.invalidJson =>
        'The grading-contract block is not valid JSON. Check the quotes, commas, and stray characters.',
      AiGradeRejection.unsupportedVersion =>
        'The grading-contract version is not supported$at: $detail. Use version 1 from the prompt.',
      AiGradeRejection.scoreMissing =>
        'A score is missing$at. Every section in this attempt needs a whole number from 0 to 15.',
      AiGradeRejection.scoreNotInteger =>
        'The score$at is not a whole number: $detail. Use a whole number from 0 to 15.',
      AiGradeRejection.scoreOutOfRange =>
        'The score$at is outside 0-15: $detail.',
      AiGradeRejection.feedbackMissing =>
        'The feedback text is missing$at. Write why points were deducted.',
      AiGradeRejection.confidenceInvalid =>
        'confidence must be high, medium, or low; got $detail.',
    };
  }

  String writingHint(ExamProfile profile) => isZh
      ? '在此输入作文（建议 ${profile.writingWordsMin}–${profile.writingWordsMax} 词）...'
      : 'Write your essay here (recommended '
            '${profile.writingWordsMin}–${profile.writingWordsMax} words)...';

  String examTitle(ExamLevel level) => isZh
      ? (level == ExamLevel.cet6 ? '六级模拟考试' : '四级模拟考试')
      : (level == ExamLevel.cet6 ? 'CET-6 Exam' : 'CET-4 Exam');

  String get papersEmptySubtitle => isZh
      ? '切换级别或稍后再来看看。'
      : 'Switch level or check back later.';

  String levelLabel(ExamLevel level) =>
      level == ExamLevel.cet6 ? 'CET-6' : 'CET-4';

  String tierStrongLabel(int strongLine) =>
      isZh ? '优秀 ($strongLine+)' : 'Strong ($strongLine+)';

  String tierPassingLabel(int passLine) =>
      isZh ? '及格 ($passLine+)' : 'Passing ($passLine+)';

  String tierBelowLabel(int passLine) =>
      isZh ? '未达 $passLine' : 'Below $passLine';

  String skippedListeningDetailLabel(double base) =>
      isZh ? '已跳过（按 $base 折算）' : 'Skipped ($base base)';

  String aiModelReady(String model) =>
      isZh ? '$model 已就绪' : '$model ready';

  String aiConnectionOk(int statusCode, int elapsedMs) =>
      'OK · $statusCode (${elapsedMs}ms)';

  String aiAutoGradeSuccess(int elapsedMs) => isZh
      ? 'AI 批改完成（${elapsedMs}ms）'
      : 'AI grading applied (${elapsedMs}ms).';

  String get levelFieldLabel => isZh ? '考试级别' : 'Exam level';

  String noPapersForLevel(ExamLevel level) => isZh
      ? '暂无 ${levelLabel(level)} 语料，敬请期待。'
      : 'No ${levelLabel(level)} papers yet — stay tuned.';

  String correctCountDetail(int correct, int total) =>
      isZh ? '答对 $correct / $total' : '$correct / $total correct';

  String missingAnswerKeysHeader(int count) => isZh
      ? '缺失参考答案 ($count) — 自定义答案编辑'
      : 'Missing Answer Keys ($count) — User Key Editor';

  String userKeyOverridesHeader(int count) => isZh
      ? '自定义答案覆盖 ($count)'
      : 'User Answer Key Overrides ($count)';

  String youLabel(String ans) => isZh ? '你选：$ans' : 'You: $ans';

  String keyLabel(String key) => isZh ? '答案：$key' : 'Key: $key';

  String listeningStemUnavailable(int num) =>
      isZh ? '听力第 $num 题（题干暂不可用）。' : 'Listening Q$num (stem unavailable).';

  String clozeWordComparison(String userWord, String keyWord) => isZh
      ? '所选词：$userWord  •  参考词：$keyWord'
      : 'Selected word: $userWord  •  Key word: $keyWord';

  String clozeBlankLabel(int num) =>
      isZh ? '选词填空第 $num 空' : 'Banked Cloze blank $num';

  String failedToSaveUserKeys(Object error) =>
      isZh ? '保存自定义答案失败：$error' : 'Failed to save user keys: $error';

  String failedToSaveAttempt(Object error) =>
      isZh ? '保存作答记录失败：$error' : 'Failed to save attempt: $error';
}
