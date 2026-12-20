import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../tool/ai_grade_eval/corpus.dart';

/// The CET-6 calibration drafts are synthetic examples written for tests; they
/// are not official model answers and carry no official scores.
const List<String> _bands = <String>['blank', 'weak', 'fair', 'good'];

List<Map<String, Object?>> _load() {
  for (final String path in <String>[
    'test/fixtures/ai_grade_corpus_cet6.jsonl',
    'packages/cet_core/test/fixtures/ai_grade_corpus_cet6.jsonl',
  ]) {
    final File file = File(path);
    if (!file.existsSync()) {
      continue;
    }
    return <Map<String, Object?>>[
      for (final String line in file.readAsLinesSync())
        if (line.trim().isNotEmpty)
          jsonDecode(line) as Map<String, Object?>,
    ];
  }
  throw StateError('ai_grade_corpus_cet6.jsonl not found');
}

void main() {
  final List<Map<String, Object?>> items = _load();

  test('every CET-6 calibration item is an explicitly synthetic fixture', () {
    expect(items, isNotEmpty);
    for (final Map<String, Object?> item in items) {
      expect(item['level'], 'cet6');
      expect(item['source'], 'synthetic', reason: '${item['id']} must not claim official data');
      expect(<String>['writing', 'translation'], contains(item['section']));
      expect(_bands, contains(item['band']));
      expect(item['reference'], isA<int>());
      expect(item['draft'], isA<String>());
      expect(item['rationale'], isA<String>());
    }
  });

  test('reference scores rise with the band and stay inside 0-15', () {
    for (final String section in <String>['writing', 'translation']) {
      final List<int> refs = <int>[
        for (final Map<String, Object?> item in items)
          if (item['section'] == section) item['reference']! as int,
      ];
      expect(refs, isNotEmpty);
      for (final int ref in refs) {
        expect(ref, inInclusiveRange(0, 15));
      }
      expect(refs, orderedEquals(<int>[...refs]..sort()));
      expect(refs.first, 0);
      expect(refs.last, greaterThanOrEqualTo(8));
    }
  });

  test('CalibrationCorpus.load parses CET-6 fixture with extra fields and bands',
      () {
    final String path = <String>[
      'test/fixtures/ai_grade_corpus_cet6.jsonl',
      'packages/cet_core/test/fixtures/ai_grade_corpus_cet6.jsonl',
    ].firstWhere((String p) => File(p).existsSync());

    final List<CalibrationItem> parsed = CalibrationCorpus.load(path);
    expect(parsed, hasLength(items.length));
    expect(parsed.every((CalibrationItem i) => i.level == 'cet6'), isTrue);
    expect(parsed.every((CalibrationItem i) => i.source == 'synthetic'), isTrue);
  });
}
