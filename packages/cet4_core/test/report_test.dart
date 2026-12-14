import 'package:test/test.dart';

import '../tool/ai_grade_eval/grading_metrics.dart';
import '../tool/ai_grade_eval/report.dart';

EvalRow _rejectedRow() => EvalRow(
      itemId: 'a',
      section: 'writing',
      band: 'mid',
      reference: 10,
      variant: 'v2',
      judge: 'j1',
      outcome: 'invalid_json',
      score15: null,
      truncated: false,
      latencyMs: 100,
      replyTags: const <String>[],
      reply: '{}',
      promptTokens: 100,
      completionTokens: 0,
    );

void main() {
  test('an all-rejected arm renders max_abs_error as a dash', () {
    final List<EvalRow> rows = <EvalRow>[_rejectedRow()];
    final String markdown = EvalReport.render(
      GradingMetrics.summarize(rows),
      rows,
    );

    expect(
      markdown,
      contains('| v2 | 0 | - | - | - | - |'),
    );
  });
}
