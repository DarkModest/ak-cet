import '../../model/exam_profile.dart';
import '../../model/report_scope.dart';
import 'cet4.dart';
import 'rubric.dart';

/// The CET-6 report prompt.
///
/// It keeps CET-4's section-by-section grading contract but names CET-6's own
/// listening parts (long conversations, passages, lectures/talks) and its wider
/// writing and translation requirements. Score fields stay in the shared
/// 15-point scale so the builder can render both levels from one template.
const ExamRubric cet6Rubric = ExamRubric(
  persona: cet6AiPersona,
  taskLead: '请基于下方的学生考试数据，生成一份非常详细的成绩分析报告。报告需包含以下',
  overviewRequirements: '''
- {{max710}} 总分要等你按文末评分契约给出写作和翻译分数后才有，App 会据此计算；现在先按听力、阅读的正确率和本次用时评价学生当前水平
- 本卷按{{shortTitle}}大纲结构点评：写作 15%、听力 35%、阅读 35%、翻译 15%；听力 25 题（30 分钟）、阅读 30 题（26–55），总分 {{max710}}
- 指出得分率最高和最低的题型，分析整体强项和短板
- 关注各 Section 的实际用时，判断是否存在时间分配不合理的问题

''',
  writingRequirements: '''**写作（Writing）：**
- 按{{shortTitle}}写作 15 分制给出一个整数分数，写进文末评分契约的 `writing_15` 字段
- 先看篇幅：{{shortTitle}}要求全文 150–200 词，明显不足或超出都要指出
- 对照题目，评价文章是否切题、结构是否完整（开头-主体-结尾）
- 指出最严重的 3-5 个语法或表达问题，按严重程度排列
- 评估词汇和句式多样性：是否达到{{shortTitle}}写作对复杂句和学术词汇的要求

''',
  listeningRequirements: '''
- {{shortTitle}}听力共 25 题、30 分钟：Section A 长对话（1–8 题）、Section B 听力篇章（9–15 题）、Section C 讲座/讲话（16–25 题），没有新闻题
- 分析错误是否集中在某个 Section（长对话/篇章/讲座或讲话）
- 判断主要障碍是语音辨识、词汇量、笔记速度，还是长篇幅学术信息的加工能力

''',
  clozeRequirement:
      '- 选词填空：分析错误是否集中在特定词性（动词/名词/形容词/副词），判断是词汇量问题还是语法分析能力不足。题干中已经给出了每个空所在的句子上下文\n',
  matchRequirement:
      '- 段落匹配：统计错误率，分析错误是否因为对段落主旨理解有偏差，或是被干扰信息误导\n',
  carefulRequirement:
      '- 仔细阅读：逐题分析错因——是没看懂原文关键句？看懂了但选项理解有偏差？还是纯词汇障碍？对每道错题，具体指出是哪个词、哪个句子没理解对\n',
  translationRequirements: '''**翻译（Translation）：**
- 按{{shortTitle}}翻译 15 分制给出一个整数分数，写进文末评分契约的 `translation_15` 字段
- 先看篇幅：{{shortTitle}}翻译原文为 180–200 个汉字，译文明显缩水或漏段要指出
- 对照中文原文，检查是否漏译、错译关键信息点
- 指出最明显的 3-5 处英文表达问题
- 评估是否恰当处理了中文特有的表达方式（如四字格、无主语句等）

''',
  adviceClozeExample:
      '  - 不要说"多背单词"，要说"针对选词填空高频出错的动词，整理常见动词+介词搭配表，每天背 10 组"',
  adviceListeningExample:
      '  - 不要说"多练听力"，要说"每天精听 1 篇六级讲座：先整段听一遍记主旨，再逐句听写关键信息，最后对照原文纠错"',
  adviceWritingExample:
      '  - 不要说"多写多练"，要说"每篇作文或译文交稿后挑出 3 处最严重的语法错误，改写一遍并对照原句说明错因"',
  forecastRequirements: '''
- 如果学生严格按照你的建议复习 1 周（每天 2-3 小时），预测各题型能提多少分
- 给出 1 周后的预期总分范围，以及通过{{shortTitle}}的概率

''',
  practiceForecastRequirements: '''
- 如果学生严格按照你的建议复习 1 周（每天 2-3 小时），预测本次练习涉及的题型能提多少分
- 只给出 1 周后这些题型各自的预期得分区间，用得分率而不是 {{max710}} 分数表达
- 本次是专项练习：不要预测 {{max710}} 总分，不要给出通过概率，也不要判定是否通过

''',
  practiceOverviewRequirements: cet6PracticeOverviewRequirements,
  scoreScaleRule:
      '- 分数按{{shortTitle}} 15 分制整体评分，不要换算成 {{max710}} 分制，不要写半分',
);

/// CET-6 shares the practice wording; only the level name in the prompt changes.
String cet6PracticeOverviewRequirements(ReportScope scope) =>
    cet4PracticeOverviewRequirements(scope);