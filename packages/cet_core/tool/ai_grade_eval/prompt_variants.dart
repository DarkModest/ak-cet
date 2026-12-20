import 'package:cet_core/cet_core.dart';

/// The grading-contract section of the prompt, as one of the variants the
/// calibration eval measures.
///
/// [control] is the prompt the app ships: [apply] returns the built prompt
/// untouched, so the control arm is literally the production text and cannot
/// drift from it. The other variants replace the `## 评分契约` tail of the built
/// prompt and leave the rest (system instruction, section data) identical, so a
/// difference between two variants comes only from the contract wording.
///
/// `v2-anchors` adds the band table a rater needs to land on a number the same
/// way twice, and keeps the block at the end as the app ships it.
/// `v2-first` moves the block to the top of the reply and bounds the report,
/// which is what a student actually needs when the assistant runs out of output
/// before reaching a block at the end.
abstract final class GradingPromptVariants {
  /// The production prompt's own contract section, unchanged.
  static const String control = 'v2';

  /// Control plus an explicit band table and the rate-then-adjust step.
  static const String anchors = 'v2-anchors';

  /// Anchors plus the block first and a bounded report.
  static const String first = 'v2-first';

  static const List<String> all = <String>[control, anchors, first];

  /// Heading the contract section starts with in the built prompt.
  static const String marker = '\n## 评分契约\n';

  /// The prompt one variant sends for [scope].
  static String apply(
    String productionPrompt, {
    required ReportScope scope,
    required String variant,
    ExamProfile profile = ExamProfile.cet4,
  }) {
    final int index = productionPrompt.indexOf(marker);
    if (index < 0) {
      throw StateError(
        'the built prompt has no "$marker" section, so no variant can replace it',
      );
    }
    switch (variant) {
      case control:
        return productionPrompt;
      case anchors:
        return _replaceTail(
          productionPrompt,
          index,
          _section(scope, profile: profile),
        );
      case first:
        return _replaceTail(
          productionPrompt,
          index,
          _section(scope, profile: profile, first: true),
        );
      default:
        throw ArgumentError.value(variant, 'variant', 'unknown prompt variant');
    }
  }

  static String _replaceTail(String prompt, int index, String section) =>
      '${prompt.substring(0, index)}\n$section';

  static String _section(
    ReportScope scope, {
    ExamProfile profile = ExamProfile.cet4,
    bool first = false,
  }) {
    final String schema = profile.aiSchema;
    final List<String> entries = <String>[
      '  "schema": "$schema"',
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
    final List<String> feedbackFields = <String>[
      if (scope.hasWriting) AiGradeContract.writingFeedbackField,
      if (scope.hasTranslation) AiGradeContract.translationFeedbackField,
    ];
    final String preamble = first
        ? '**先给分，再写正文。** App 不会自动给写作和翻译打分，它只读取下面这个代码块里的分数。'
              '请把代码块放在回复的最开头，第一行就是 ```$schema，然后才写报告正文。'
        : 'App 不会自动给写作和翻译打分。请先按下面的档位表定档，再在档内微调，'
              '最后按 15 分制整数分写进回复最后这个代码块。App 只读取代码块里的分数。';
    final List<String> rules = <String>[
      if (scope.hasWriting)
        '- `${AiGradeContract.writingScoreField}` / `${AiGradeContract.writingFeedbackField}`：写作的 0-15 整数分，和非空的扣分说明',
      if (scope.hasTranslation)
        '- `${AiGradeContract.translationScoreField}` / `${AiGradeContract.translationFeedbackField}`：翻译的 0-15 整数分，和非空的扣分说明',
      '- 分数按${profile.shortTitle} 15 分制整体评分，不要换算成 710 分制，不要写半分',
      '- `${AiGradeContract.confidenceField}` 可选，只能是 `high`、`medium`、`low`；`${AiGradeContract.notesField}` 可选字符串',
      '- 块内必须是合法 JSON：双引号、无注释、无尾逗号，上面列出的字段一个都不能少',
      '- 未作答的部分给 0 分，并在 feedback 里写明未作答',
      if (!first) '- 代码块之后不要再写任何内容',
      if (first) ...<String>[
        '- 代码块之后只写不超过 400 字的简短分析：一段总览，加上最多 3 条建议；忽略上文关于报告篇幅和四个部分的要求',
        '- 分数写成 JSON 数字，不要写成字符串，不要写成 `11/15` 或 `11 分`',
        '- 整个代码块里的 JSON 必须写成一行，不要换行，不要加注释',
        '- ${feedbackFields.map((String field) => '`$field`').join(' 与 ')} '
            '各写一句话，不超过 60 字，必须点出最严重的具体问题',
        '- `${AiGradeContract.confidenceField}` 必须给出，不要省略',
        '- 整个回复只能出现这一个代码块，不要把它重复一遍，也不要在它前面写任何标题或分数',
      ],
    ];
    return '## 评分契约\n\n'
        '$preamble\n\n'
        '| 档位 | 分数 | 判定标准 |\n'
        '|---|---|---|\n'
        '| 未作答/几乎不成篇 | 0-3 | 空卷、只有单词或一两句，或完全跑题，读不懂 |\n'
        '| 较差 | 4-6 | 内容单薄，结构缺失，时态、主谓一致、拼写错误密集，中文式表达明显 |\n'
        '| 中等 | 7-9 | 主题相关、能读懂，但结构不完整，句子以简单句为主，错误明显 |\n'
        '| 良好 | 10-12 | 结构清晰，意思准确，只有少量错误，词汇和句式比较常规 |\n'
        '| 优秀 | 13-15 | 结构完整，语言准确自然，句式有变化，最多一两处小瑕疵 |\n\n'
        '```$schema\n$sample\n```\n\n'
        '${rules.join('\n')}\n';
  }
}