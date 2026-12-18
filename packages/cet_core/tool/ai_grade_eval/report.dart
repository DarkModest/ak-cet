import 'grading_metrics.dart';

/// Renders the eval summary as the Markdown tables the report pastes in.
///
/// Every number comes from `grading_metrics.dart`; this file only lays the
/// numbers out, so the doc and the JSON summary cannot disagree.
abstract final class EvalReport {
  static String render(
    Map<String, Object?> summary,
    List<EvalRow> rows,
  ) =>
      <String>[
        _acceptance(summary),
        _accuracy(summary),
        _bands(summary),
        _agreement(summary),
        _versusControl(summary),
        _replyShape(summary),
        _failures(summary),
      ].join('\n');

  static String _acceptance(Map<String, Object?> summary) {
    final Map<String, Object?> cells = _map(summary['cells']);
    final StringBuffer out = StringBuffer(
      '### Contract acceptance (every call)\n\n'
      '| variant | judge | calls | accepted | rate | truncated | rejections |\n'
      '|---|---|---|---|---|---|---|\n',
    );
    for (final MapEntry<String, Object?> entry in cells.entries) {
      final Map<String, Object?> cell = _map(entry.value);
      final Map<String, int> outcomes = _counts(cell['outcomes']);
      final int calls = _i(cell['n']);
      final int accepted = _i(cell['accepted']);
      final Map<String, int> rejections = <String, int>{
        for (final MapEntry<String, int> outcome in outcomes.entries)
          if (outcome.key != 'accepted') outcome.key: outcome.value,
      };
      final String reasons = rejections.isEmpty
          ? '-'
          : _sortedEntries(
              rejections,
            )
              .map((MapEntry<String, int> e) => '${e.key} ${e.value}')
              .join(', ');
      final (String variant, String judge) = _cellKey(entry.key);
      out.writeln(
        '| $variant | $judge | $calls | $accepted | ${_pct(accepted, calls)} | '
        '${_i(cell['truncated'])} | $reasons |',
      );
    }
    return out.toString();
  }

  static String _accuracy(Map<String, Object?> summary) {
    final StringBuffer out = StringBuffer(
      '### Score error against the reference band\n\n'
      '| variant | accepted | MAE | mean signed error | max abs error | writing MAE | translation MAE |\n'
      '|---|---|---|---|---|---|---|\n',
    );
    final Map<String, Object?> variants = _map(summary['variants']);
    for (final MapEntry<String, Object?> entry in variants.entries) {
      final Map<String, Object?> slice = _map(entry.value);
      final Map<String, Object?> sections = _map(slice['sections']);
      out.writeln(
        '| ${entry.key} | ${_i(slice['accepted'])} | ${_n(slice['mae'])} | '
        '${_n(slice['mean_signed_error'])} | ${_n(slice['max_abs_error'])} | '
        '${_n(_map(sections['writing'])['mae'])} | '
        '${_n(_map(sections['translation'])['mae'])} |',
      );
    }
    out
      ..writeln()
      ..writeln(
          '| judge | accepted | MAE | mean signed error | max abs error |')
      ..writeln('|---|---|---|---|---|');
    for (final MapEntry<String, Object?> entry
        in _map(summary['judges']).entries) {
      final Map<String, Object?> slice = _map(entry.value);
      out.writeln(
        '| ${entry.key} | ${_i(slice['accepted'])} | ${_n(slice['mae'])} | '
        '${_n(slice['mean_signed_error'])} | ${_n(slice['max_abs_error'])} |',
      );
    }
    return out.toString();
  }

  static String _bands(Map<String, Object?> summary) {
    final Map<String, Object?> variants = _map(summary['variants']);
    final Map<String, Object?> context = _map(summary['context']);
    final List<String> bands = _strings(context['band_order']);
    final List<String> sections = _strings(context['sections']);
    final Map<String, Object?> ranges = _map(context['bands']);
    final StringBuffer out = StringBuffer();
    for (final String section in sections) {
      out
        ..write(
            '### MAE by band, $section (accepted calls, both judges pooled)\n\n')
        ..write('| band | reference | ')
        ..write(variants.keys.map((String v) => '$v MAE (n)').join(' | '))
        ..writeln(' |')
        ..write('|---|---|')
        ..write(List<String>.filled(variants.length, '---').join('|'))
        ..writeln('|');
      for (final String band in bands) {
        final Object? range = ranges[band];
        out.write('| $band | ${range is String ? range : band} |');
        for (final MapEntry<String, Object?> variantEntry in variants.entries) {
          final Map<String, Object?> cell = _map(
            _map(_map(_map(variantEntry.value)['sections'])[section])['bands'],
          );
          final Map<String, Object?> bandRow = _map(cell[band]);
          out.write(
            ' ${_n(bandRow['mae'])} (${_i(bandRow['accepted'])}) |',
          );
        }
        out.writeln();
      }
      out.writeln();
    }
    return out.toString();
  }

  static String _agreement(Map<String, Object?> summary) {
    final Map<String, Object?> agreement = _map(summary['agreement']);
    final StringBuffer out = StringBuffer(
      '### Inter-judge agreement on the same item and variant\n\n'
      '| variant / section | pairs | exact | exact rate | within 1 | within-1 rate | mean abs diff |\n'
      '|---|---|---|---|---|---|---|\n',
    );
    for (final String key in agreement.keys.toList()..sort()) {
      final Map<String, Object?> row = _map(agreement[key]);
      final int pairs = _i(row['pairs']);
      out.writeln(
        '| $key | $pairs | ${_i(row['exact'])} | ${_pct(_i(row['exact']), pairs)} | '
        '${_i(row['within_one'])} | ${_pct(_i(row['within_one']), pairs)} | '
        '${_n(row['mean_abs_diff'])} |',
      );
    }
    return out.toString();
  }

  static String _versusControl(Map<String, Object?> summary) {
    final Map<String, Object?> versus = _map(summary['versus_control']);
    if (versus.isEmpty) {
      return '';
    }
    final StringBuffer out = StringBuffer(
      '### Variant against the control, paired on (item, judge)\n\n'
      'A positive improvement means the variant landed closer to the reference '
      'than the production prompt on that same answer. The interval is a seeded '
      'percentile bootstrap over the paired cells.\n\n'
      '| variant | pairs | mean MAE improvement | 95% CI | variant closer | control closer | ties |\n'
      '|---|---|---|---|---|---|---|\n',
    );
    for (final MapEntry<String, Object?> entry in versus.entries) {
      final Map<String, Object?> row = _map(entry.value);
      out.writeln(
        '| ${entry.key} | ${_i(row['pairs'])} | ${_n(row['mean_mae_improvement'])} | '
        '[${_n(row['ci95_low'])}, ${_n(row['ci95_high'])}] | '
        '${_i(row['variant_better'])} | ${_i(row['control_better'])} | ${_i(row['ties'])} |',
      );
    }
    return out.toString();
  }

  static String _replyShape(Map<String, Object?> summary) {
    final Map<String, Object?> shape = _map(summary['reply_shape']);
    if (shape.isEmpty) {
      return '';
    }
    final StringBuffer out = StringBuffer(
      '### Reply shape across every judge call\n\n'
      '| tag | calls | accepted | acceptance rate |\n'
      '|---|---|---|---|\n',
    );
    for (final String tag in shape.keys.toList()..sort()) {
      final Map<String, Object?> row = _map(shape[tag]);
      out.writeln(
        '| $tag | ${_i(row['n'])} | ${_i(row['accepted'])} | '
        '${_pct(_i(row['accepted']), _i(row['n']))} |',
      );
    }
    return out.toString();
  }

  static String _failures(Map<String, Object?> summary) {
    final List<Object?> failures =
        summary['failures'] as List<Object?>? ?? const <Object?>[];
    if (failures.isEmpty) {
      return '';
    }
    final StringBuffer out = StringBuffer(
      '### One shortest failure per rejection reason\n\n'
      '| outcome | item | variant | judge | tags | excerpt |\n'
      '|---|---|---|---|---|---|\n',
    );
    for (final Object? entry in failures) {
      final Map<String, Object?> row = _map(entry);
      out.writeln(
        '| ${row['outcome']} | ${row['item_id']} | ${row['variant']} | '
        '${row['judge']} | ${_strings(row['tags']).join(', ')} | '
        '${_escapeCell(row['excerpt'])} |',
      );
    }
    return out.toString();
  }

  static (String, String) _cellKey(String key) {
    final int slash = key.indexOf('/');
    return (key.substring(0, slash), key.substring(slash + 1));
  }

  static List<MapEntry<String, int>> _sortedEntries(Map<String, int> counts) {
    final List<MapEntry<String, int>> entries = counts.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int byValue = b.value.compareTo(a.value);
        return byValue != 0 ? byValue : a.key.compareTo(b.key);
      });
    return entries;
  }

  static Map<String, int> _counts(Object? raw) => <String, int>{
        for (final MapEntry<String, Object?> entry in _map(raw).entries)
          entry.key: _i(entry.value),
      };

  static List<String> _strings(Object? raw) => raw is List<Object?>
      ? <String>[for (final Object? value in raw) value! as String]
      : const <String>[];

  static Map<String, Object?> _map(Object? raw) =>
      raw is Map<String, Object?> ? raw : const <String, Object?>{};

  static int _i(Object? raw) => raw is num ? raw.toInt() : 0;

  static String _n(Object? raw, {int digits = 2}) =>
      raw is num ? raw.toDouble().toStringAsFixed(digits) : '-';

  static String _pct(int part, int whole) =>
      whole == 0 ? '-' : '${(part / whole * 100).toStringAsFixed(1)}%';

  static String _escapeCell(Object? raw) =>
      (raw is String ? raw : '').replaceAll('|', r'\|');
}
