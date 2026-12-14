import 'package:test/test.dart';

import '../tool/ai_grade_eval/grading_metrics.dart';

EvalRow _row({
  required String item,
  required int reference,
  required String variant,
  required String judge,
  int? score,
  String band = 'mid',
  String section = 'writing',
  bool truncated = false,
  String outcome = 'accepted',
  List<String> tags = const <String>[],
}) =>
    EvalRow(
      itemId: item,
      section: section,
      band: band,
      reference: reference,
      variant: variant,
      judge: judge,
      outcome: score == null ? outcome : 'accepted',
      score15: score,
      truncated: truncated,
      latencyMs: 100,
      replyTags: tags,
      reply: 'reply for $item',
      promptTokens: 1000,
      completionTokens: 200,
    );

void main() {
  group('score error', () {
    test('MAE and signed bias use accepted calls only', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j1', score: 12),
        _row(item: 'b', reference: 5, variant: 'v2', judge: 'j1', score: 6),
        _row(
          item: 'c',
          reference: 8,
          variant: 'v2',
          judge: 'j1',
          outcome: 'block_missing',
        ),
      ];

      final Map<String, Object?> summary = GradingMetrics.summarize(rows);
      final Map<String, Object?> calls =
          summary['calls']! as Map<String, Object?>;
      final Map<String, Object?> variant = (summary['variants']!
          as Map<String, Object?>)['v2']! as Map<String, Object?>;

      expect(calls['n'], 3);
      expect(calls['accepted'], 2);
      expect(calls['acceptance_rate'] as double, closeTo(2 / 3, 1e-9));
      expect(
          calls['outcomes'], <String, int>{'accepted': 2, 'block_missing': 1});
      expect(variant['mae'] as double, closeTo(1.5, 1e-9));
      expect(variant['mean_signed_error'] as double, closeTo(1.5, 1e-9));
      expect(variant['max_abs_error'], 2);
    });

    test('a rejection with no score does not become a zero error', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(
          item: 'a',
          reference: 15,
          variant: 'v2',
          judge: 'j1',
          outcome: 'score_out_of_range',
        ),
      ];
      final Map<String, Object?> variant =
          (GradingMetrics.summarize(rows)['variants']!
              as Map<String, Object?>)['v2']! as Map<String, Object?>;

      expect(variant['mae'], isNull);
      expect(variant['accepted'], 0);
    });

    test('per-band rows carry their own MAE and count', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(
            item: 'a',
            reference: 2,
            variant: 'v2',
            judge: 'j1',
            score: 6,
            band: 'blank_short'),
        _row(
            item: 'b',
            reference: 3,
            variant: 'v2',
            judge: 'j1',
            score: 4,
            band: 'blank_short'),
        _row(
            item: 'c',
            reference: 14,
            variant: 'v2',
            judge: 'j1',
            score: 12,
            band: 'excellent'),
      ];
      final Map<String, Object?> variant =
          (GradingMetrics.summarize(rows)['variants']!
              as Map<String, Object?>)['v2']! as Map<String, Object?>;
      final Map<String, Object?> bands =
          variant['bands']! as Map<String, Object?>;
      final Map<String, Object?> blank =
          bands['blank_short']! as Map<String, Object?>;
      final Map<String, Object?> excellent =
          bands['excellent']! as Map<String, Object?>;

      expect(blank['accepted'], 2);
      expect(blank['mae'] as double, closeTo(2.5, 1e-9));
      expect(blank['mean_signed_error'] as double, closeTo(2.5, 1e-9));
      expect(excellent['mae'] as double, closeTo(2, 1e-9));
      expect(excellent['mean_signed_error'] as double, closeTo(-2, 1e-9));
    });

    test('section rows carry bands of their own', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(item: 'a', reference: 8, variant: 'v2', judge: 'j1', score: 7),
        _row(
            item: 'b',
            reference: 8,
            variant: 'v2',
            judge: 'j1',
            score: 9,
            section: 'translation'),
      ];
      final Map<String, Object?> variant =
          (GradingMetrics.summarize(rows)['variants']!
              as Map<String, Object?>)['v2']! as Map<String, Object?>;
      final Map<String, Object?> sections =
          variant['sections']! as Map<String, Object?>;

      expect(sections['writing'], containsPair('mae', 1));
      expect(sections['translation'], containsPair('mae', 1));
    });
  });

  group('inter-judge agreement', () {
    test('counts exact, within one, and the mean gap', () {
      final List<EvalRow> rows = <EvalRow>[
        for (final (String item, int a, int b) in <(String, int, int)>[
          ('a', 10, 10),
          ('b', 11, 12),
          ('c', 5, 9),
        ]) ...<EvalRow>[
          _row(item: item, reference: 10, variant: 'v2', judge: 'j1', score: a),
          _row(item: item, reference: 10, variant: 'v2', judge: 'j2', score: b),
        ],
        _row(
          item: 'd',
          reference: 10,
          variant: 'v2',
          judge: 'j1',
          score: 10,
        ),
      ];
      final Map<String, Object?> agreement =
          GradingMetrics.summarize(rows)['agreement']! as Map<String, Object?>;
      final Map<String, Object?> cell =
          agreement['v2/writing']! as Map<String, Object?>;

      expect(cell['pairs'], 3);
      expect(cell['exact'], 1);
      expect(cell['within_one'], 2);
      expect(cell['mean_abs_diff'] as double, closeTo((0 + 1 + 4) / 3, 1e-9));
    });
  });

  group('three judges', () {
    test('agreement compares every unordered judge pair', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j1', score: 10),
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j2', score: 12),
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j3', score: 15),
      ];
      final Map<String, Object?> agreement =
          GradingMetrics.summarize(rows)['agreement']! as Map<String, Object?>;
      final Map<String, Object?> cell =
          agreement['v2/writing']! as Map<String, Object?>;

      expect(cell['pairs'], 3);
      expect(cell['exact'], 0);
      expect(cell['within_one'], 0);
      expect(cell['mean_abs_diff'] as double, closeTo(10 / 3, 1e-9));
    });
  });

  group('variant against control', () {
    test('pairs each cell and reports the bootstrap interval around the mean',
        () {
      final List<EvalRow> rows = <EvalRow>[
        for (final (String item, int reference) in <(String, int)>[
          ('a', 10),
          ('b', 6),
          ('c', 8),
          ('d', 12),
        ]) ...<EvalRow>[
          _row(
              item: item,
              reference: reference,
              variant: 'v2',
              judge: 'j1',
              score: reference + 3),
          _row(
              item: item,
              reference: reference,
              variant: 'v2-anchors',
              judge: 'j1',
              score: reference),
        ],
      ];
      final Map<String, Object?> versus =
          GradingMetrics.summarize(rows)['versus_control']!
              as Map<String, Object?>;
      final Map<String, Object?> cell =
          versus['v2-anchors']! as Map<String, Object?>;

      expect(cell['pairs'], 4);
      expect(cell['mean_mae_improvement'] as double, closeTo(3, 1e-9));
      expect(cell['variant_better'], 4);
      expect(cell['control_better'], 0);
      expect(cell['ci95_low'] as double, closeTo(3, 1e-9));
      expect(cell['ci95_high'] as double, closeTo(3, 1e-9));
    });

    test('an item only one variant accepted is not a pair', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j1', score: 11),
        _row(
          item: 'a',
          reference: 10,
          variant: 'v2-anchors',
          judge: 'j1',
          outcome: 'invalid_json',
        ),
      ];
      final Map<String, Object?> cell =
          ((GradingMetrics.summarize(rows)['versus_control']!
              as Map<String, Object?>)['v2-anchors']!) as Map<String, Object?>;

      expect(cell['pairs'], 0);
      expect(cell['mean_mae_improvement'], isNull);
    });
  });

  group('truncation and reply shape', () {
    test('a truncated call is reported as truncated, not as its parser error',
        () {
      final List<EvalRow> rows = <EvalRow>[
        _row(
          item: 'a',
          reference: 10,
          variant: 'v2',
          judge: 'j1',
          truncated: true,
          outcome: 'block_missing',
        ),
      ];
      final Map<String, Object?> calls =
          GradingMetrics.summarize(rows)['calls']! as Map<String, Object?>;
      expect(calls['outcomes'], <String, int>{'truncated': 1});
      expect(calls['truncated'], 1);
      expect(calls['acceptance_rate_untruncated'], isNull);
    });

    test('an accepted truncated call is excluded from accuracy and the rate',
        () {
      final List<EvalRow> rows = <EvalRow>[
        _row(item: 'a', reference: 10, variant: 'v2', judge: 'j1', score: 10),
        _row(
          item: 'b',
          reference: 10,
          variant: 'v2',
          judge: 'j1',
          score: 15,
          truncated: true,
        ),
      ];
      final Map<String, Object?> summary = GradingMetrics.summarize(rows);
      final Map<String, Object?> calls =
          summary['calls']! as Map<String, Object?>;
      final Map<String, Object?> variant = (summary['variants']!
          as Map<String, Object?>)['v2']! as Map<String, Object?>;

      expect(calls['acceptance_rate_untruncated'] as double, closeTo(1, 1e-9));
      expect(variant['mae'] as double, closeTo(0, 1e-9));
      expect(variant['max_abs_error'] as int, 0);
    });

    test('reply tags are counted with their own acceptance rate', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(
            item: 'a',
            reference: 10,
            variant: 'v2',
            judge: 'j1',
            score: 10,
            tags: <String>['prose_after_block', 'score_integer']),
        _row(
            item: 'b',
            reference: 10,
            variant: 'v2',
            judge: 'j1',
            outcome: 'invalid_json',
            tags: <String>['prose_after_block']),
      ];
      final Map<String, Object?> shape =
          GradingMetrics.summarize(rows)['reply_shape']!
              as Map<String, Object?>;
      expect(shape['prose_after_block'], containsPair('n', 2));
      expect(shape['prose_after_block'], containsPair('accepted', 1));
    });

    test('one failure per reason survives into the summary', () {
      final List<EvalRow> rows = <EvalRow>[
        _row(
            item: 'a',
            reference: 10,
            variant: 'v2',
            judge: 'j1',
            outcome: 'invalid_json'),
        _row(
            item: 'b',
            reference: 10,
            variant: 'v2',
            judge: 'j1',
            outcome: 'score_out_of_range'),
        _row(item: 'c', reference: 10, variant: 'v2', judge: 'j1', score: 10),
      ];
      final List<Object?> failures =
          GradingMetrics.summarize(rows)['failures']! as List<Object?>;
      expect(
        <Object?>{
          for (final Object? f in failures)
            (f! as Map<String, Object?>)['outcome']
        },
        <Object?>{'invalid_json', 'score_out_of_range'},
      );
    });
  });
}
