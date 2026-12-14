import 'dart:math';

/// One judge's answer to one corpus item under one prompt variant.
final class EvalRow {
  EvalRow({
    required this.itemId,
    required this.section,
    required this.band,
    required this.reference,
    required this.variant,
    required this.judge,
    required this.outcome,
    required this.score15,
    required this.truncated,
    required this.latencyMs,
    required this.replyTags,
    required this.reply,
    required this.promptTokens,
    required this.completionTokens,
    this.runFingerprint = '',
  });

  final String itemId;
  final String section;
  final String band;
  final int reference;
  final String variant;
  final String judge;

  /// `accepted`, or the parser's rejection key.
  final String outcome;

  /// The parsed in-scope score, null when the reply was rejected.
  final int? score15;

  /// The gateway stopped at the token cap, so the reply may be cut short.
  final bool truncated;

  final int latencyMs;

  /// Shape tags of the raw reply, see `reply_shape.dart`.
  final List<String> replyTags;

  /// The raw reply, kept so failures can be quoted in the report.
  final String reply;

  final int promptTokens;
  final int completionTokens;

  /// Identifies the eval configuration that produced this row.
  final String runFingerprint;

  bool get accepted => score15 != null;

  Map<String, Object?> toJson() => <String, Object?>{
        'item_id': itemId,
        'section': section,
        'band': band,
        'reference': reference,
        'variant': variant,
        'judge': judge,
        'outcome': outcome,
        'score15': score15,
        'truncated': truncated,
        'latency_ms': latencyMs,
        'reply_tags': replyTags,
        'reply': reply,
        'prompt_tokens': promptTokens,
        'completion_tokens': completionTokens,
        'run_fingerprint': runFingerprint,
      };

  static EvalRow fromJson(Map<String, Object?> raw) => EvalRow(
        itemId: raw['item_id']! as String,
        section: raw['section']! as String,
        band: raw['band']! as String,
        reference: raw['reference']! as int,
        variant: raw['variant']! as String,
        judge: raw['judge']! as String,
        outcome: raw['outcome']! as String,
        score15: raw['score15'] as int?,
        truncated: raw['truncated'] == true,
        latencyMs: raw['latency_ms'] as int? ?? 0,
        replyTags: <String>[
          for (final Object? tag
              in raw['reply_tags'] as List<Object?>? ?? const <Object?>[])
            tag! as String,
        ],
        reply: raw['reply'] as String? ?? '',
        promptTokens: raw['prompt_tokens'] as int? ?? 0,
        completionTokens: raw['completion_tokens'] as int? ?? 0,
        runFingerprint: raw['run_fingerprint'] as String? ?? '',
      );
}

/// Aggregates judge rows into the tables the report needs.
///
/// Accuracy is measured only on accepted rows, so a rejection cannot be hidden
/// as a zero error. The acceptance rate is reported next to every accuracy
/// figure, and every comparison of two variants is paired on the same
/// `(item, judge)` cell so it does not compare different item mixes.
abstract final class GradingMetrics {
  static Map<String, Object?> summarize(
    List<EvalRow> rows, {
    Map<String, Object?> context = const <String, Object?>{},
  }) {
    final List<String> variants = <String>[
      for (final String v in _distinct(rows.map((EvalRow r) => r.variant))) v,
    ];
    final List<String> judges = <String>[
      for (final String j in _distinct(rows.map((EvalRow r) => r.judge))) j,
    ];
    return <String, Object?>{
      'context': context,
      'calls': _overall(rows),
      'variants': <String, Object?>{
        for (final String variant in variants)
          variant: _slice(
            rows.where((EvalRow r) => r.variant == variant).toList(),
          ),
      },
      'judges': <String, Object?>{
        for (final String judge in judges)
          judge: _slice(rows.where((EvalRow r) => r.judge == judge).toList()),
      },
      'cells': <String, Object?>{
        for (final String variant in variants)
          for (final String judge in judges)
            '$variant/$judge': _slice(
              rows
                  .where(
                    (EvalRow r) => r.variant == variant && r.judge == judge,
                  )
                  .toList(),
            ),
      },
      'agreement': _agreement(rows, variants),
      'versus_control': _versusControl(rows, variants),
      'reply_shape': _replyShape(rows),
      'failures': _failures(rows),
    };
  }

  static Map<String, Object?> _overall(List<EvalRow> rows) => <String, Object?>{
        'n': rows.length,
        'accepted': rows.where((EvalRow r) => r.accepted).length,
        'acceptance_rate':
            _rate(rows.where((EvalRow r) => r.accepted).length, rows.length),
        'truncated': rows.where((EvalRow r) => r.truncated).length,
        'acceptance_rate_untruncated': _rate(
          rows.where((EvalRow r) => r.accepted && !r.truncated).length,
          rows.where((EvalRow r) => !r.truncated).length,
        ),
        'outcomes': _outcomes(rows),
      };

  static Map<String, Object?> _slice(List<EvalRow> rows) {
    final List<EvalRow> accepted =
        rows.where((EvalRow r) => r.accepted && !r.truncated).toList();
    return <String, Object?>{
      ..._overall(rows),
      'mae': _mae(accepted),
      'mean_signed_error': _bias(accepted),
      'max_abs_error': _maxAbsError(accepted),
      'latency_ms_mean': rows.isEmpty
          ? 0
          : (rows
                      .map((EvalRow r) => r.latencyMs)
                      .reduce((int a, int b) => a + b) /
                  rows.length)
              .round(),
      'bands': <String, Object?>{
        for (final String band in _bands(rows))
          band: _bandRow(
            rows.where((EvalRow r) => r.band == band).toList(),
          ),
      },
      'sections': <String, Object?>{
        for (final String section
            in _distinct(rows.map((EvalRow r) => r.section)))
          section: <String, Object?>{
            ..._bandRow(
              rows.where((EvalRow r) => r.section == section).toList(),
            ),
            'bands': <String, Object?>{
              for (final String band in _bands(
                rows.where((EvalRow r) => r.section == section).toList(),
              ))
                band: _bandRow(
                  rows
                      .where(
                        (EvalRow r) => r.section == section && r.band == band,
                      )
                      .toList(),
                ),
            },
          },
      },
    };
  }

  static Map<String, Object?> _bandRow(List<EvalRow> rows) {
    final List<EvalRow> accepted =
        rows.where((EvalRow r) => r.accepted && !r.truncated).toList();
    return <String, Object?>{
      'n': rows.length,
      'accepted': accepted.length,
      'mae': _mae(accepted),
      'mean_signed_error': _bias(accepted),
    };
  }

  /// How often two judges agree on the same item under the same variant.
  static Map<String, Object?> _agreement(
    List<EvalRow> rows,
    List<String> variants,
  ) {
    final Map<String, Object?> out = <String, Object?>{};
    for (final String variant in variants) {
      for (final String section in _distinct(
        rows.map((EvalRow r) => r.section),
      )) {
        final Map<String, List<EvalRow>> byItem = <String, List<EvalRow>>{};
        for (final EvalRow row in rows) {
          if (row.variant != variant ||
              row.section != section ||
              !row.accepted ||
              row.truncated) {
            continue;
          }
          byItem.putIfAbsent(row.itemId, () => <EvalRow>[]).add(row);
        }
        int pairs = 0;
        int exact = 0;
        int withinOne = 0;
        int diffSum = 0;
        for (final List<EvalRow> pair in byItem.values) {
          if (pair.length < 2) {
            continue;
          }
          for (int i = 0; i < pair.length; i++) {
            for (int j = i + 1; j < pair.length; j++) {
              pairs++;
              final int diff = (pair[i].score15! - pair[j].score15!).abs();
              diffSum += diff;
              if (diff == 0) {
                exact++;
              }
              if (diff <= 1) {
                withinOne++;
              }
            }
          }
        }
        out['$variant/$section'] = <String, Object?>{
          'pairs': pairs,
          'exact': exact,
          'exact_rate': _rate(exact, pairs),
          'within_one': withinOne,
          'within_one_rate': _rate(withinOne, pairs),
          'mean_abs_diff': pairs == 0 ? null : diffSum / pairs,
        };
      }
    }
    return out;
  }

  /// Each variant against the control, paired on `(item, judge)`.
  ///
  /// The difference is `control error - variant error`, so a positive number
  /// means the variant scored closer to the reference. The interval is a
  /// seeded bootstrap over the paired cells, which says whether the gap is
  /// bigger than the corpus and judge noise.
  static Map<String, Object?> _versusControl(
    List<EvalRow> rows,
    List<String> variants,
  ) {
    if (variants.isEmpty || !variants.contains('v2')) {
      return const <String, Object?>{};
    }
    final Map<String, EvalRow> control = <String, EvalRow>{
      for (final EvalRow row in rows)
        if (row.variant == 'v2' && row.accepted && !row.truncated)
          _cellKey(row): row,
    };
    final Map<String, Object?> out = <String, Object?>{};
    for (final String variant in variants) {
      if (variant == 'v2') {
        continue;
      }
      final List<double> deltas = <double>[];
      int variantBetter = 0;
      int controlBetter = 0;
      for (final EvalRow row in rows) {
        if (row.variant != variant || !row.accepted || row.truncated) {
          continue;
        }
        final EvalRow? base = control[_cellKey(row)];
        if (base == null) {
          continue;
        }
        final double delta = (base.score15! - base.reference).abs().toDouble() -
            (row.score15! - row.reference).abs().toDouble();
        deltas.add(delta);
        if (delta > 0) {
          variantBetter++;
        } else if (delta < 0) {
          controlBetter++;
        }
      }
      final (double, double) interval = _bootstrapMeanCi(deltas);
      out[variant] = <String, Object?>{
        'pairs': deltas.length,
        'mean_mae_improvement': deltas.isEmpty
            ? null
            : deltas.reduce((double a, double b) => a + b) / deltas.length,
        'ci95_low': deltas.isEmpty ? null : interval.$1,
        'ci95_high': deltas.isEmpty ? null : interval.$2,
        'variant_better': variantBetter,
        'control_better': controlBetter,
        'ties': deltas.length - variantBetter - controlBetter,
      };
    }
    return out;
  }

  static String _cellKey(EvalRow row) => '${row.itemId}\u0000${row.judge}';

  /// Percentile bootstrap of the mean, seeded so a rerun repeats it.
  static (double, double) _bootstrapMeanCi(
    List<double> values, {
    int resamples = 2000,
    int seed = 20260615,
  }) {
    if (values.isEmpty) {
      return (0, 0);
    }
    final Random random = Random(seed);
    final List<double> means = <double>[];
    for (int i = 0; i < resamples; i++) {
      double sum = 0;
      for (int j = 0; j < values.length; j++) {
        sum += values[random.nextInt(values.length)];
      }
      means.add(sum / values.length);
    }
    means.sort();
    return (
      means[(resamples * 0.025).floor()],
      means[min(resamples - 1, (resamples * 0.975).ceil())],
    );
  }

  static Map<String, Object?> _replyShape(List<EvalRow> rows) {
    final Map<String, List<EvalRow>> byTag = <String, List<EvalRow>>{};
    for (final EvalRow row in rows) {
      for (final String tag in row.replyTags) {
        byTag.putIfAbsent(tag, () => <EvalRow>[]).add(row);
      }
    }
    final List<String> tags = byTag.keys.toList()..sort();
    return <String, Object?>{
      for (final String tag in tags)
        tag: <String, Object?>{
          'n': byTag[tag]!.length,
          'accepted': byTag[tag]!.where((EvalRow r) => r.accepted).length,
          'acceptance_rate': _rate(
            byTag[tag]!.where((EvalRow r) => r.accepted).length,
            byTag[tag]!.length,
          ),
        },
    };
  }

  /// One quotable failure per distinct reason, with the shortest reply.
  static List<Map<String, Object?>> _failures(List<EvalRow> rows) {
    final Map<String, EvalRow> shortest = <String, EvalRow>{};
    for (final EvalRow row in rows) {
      if (row.accepted) {
        continue;
      }
      final EvalRow? current = shortest[row.outcome];
      if (current == null || row.reply.length < current.reply.length) {
        shortest[row.outcome] = row;
      }
    }
    return <Map<String, Object?>>[
      for (final MapEntry<String, EvalRow> entry in shortest.entries)
        <String, Object?>{
          'outcome': entry.key,
          'item_id': entry.value.itemId,
          'variant': entry.value.variant,
          'judge': entry.value.judge,
          'truncated': entry.value.truncated,
          'tags': entry.value.replyTags,
          'excerpt': _excerpt(entry.value.reply),
        },
    ]..sort(
        (Map<String, Object?> a, Map<String, Object?> b) =>
            (a['outcome']! as String).compareTo(b['outcome']! as String),
      );
  }

  static String _excerpt(String reply) {
    final String flat = reply.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 320 ? flat : '${flat.substring(0, 320)}…';
  }

  static Map<String, int> _outcomes(List<EvalRow> rows) {
    final Map<String, int> out = <String, int>{};
    for (final EvalRow row in rows) {
      final String key =
          row.truncated && !row.accepted ? 'truncated' : row.outcome;
      out[key] = (out[key] ?? 0) + 1;
    }
    return out;
  }

  static Iterable<String> _distinct(Iterable<String> values) {
    final List<String> out = <String>[];
    for (final String value in values) {
      if (!out.contains(value)) {
        out.add(value);
      }
    }
    return out;
  }

  static List<String> _bands(List<EvalRow> rows) =>
      _distinct(rows.map((EvalRow r) => r.band)).toList();

  static double? _rate(int part, int whole) => whole == 0 ? null : part / whole;

  static double? _mae(List<EvalRow> accepted) {
    if (accepted.isEmpty) {
      return null;
    }
    double sum = 0;
    for (final EvalRow row in accepted) {
      sum += (row.score15! - row.reference).abs();
    }
    return sum / accepted.length;
  }

  static double? _bias(List<EvalRow> accepted) {
    if (accepted.isEmpty) {
      return null;
    }
    double sum = 0;
    for (final EvalRow row in accepted) {
      sum += row.score15! - row.reference;
    }
    return sum / accepted.length;
  }

  static int? _maxAbsError(List<EvalRow> accepted) {
    if (accepted.isEmpty) {
      return null;
    }
    return accepted
        .map((EvalRow r) => (r.score15! - r.reference).abs())
        .reduce(max);
  }
}
