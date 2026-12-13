import 'dart:io';

import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

import '../tool/ai_grade_eval/corpus.dart';
import '../tool/ai_grade_eval/reply_fixtures.dart';

String _resolve(List<String> candidates) {
  for (final String candidate in candidates) {
    if (File(candidate).existsSync()) {
      return candidate;
    }
  }
  throw StateError(
    'none of these exist from ${Directory.current.path}: ${candidates.join(', ')}',
  );
}

void main() {
  group('the calibration corpus covers the whole 15-point scale', () {
    final List<CalibrationItem> items = CalibrationCorpus.load(
      _resolve(<String>[
        'test/fixtures/ai_grade_corpus.jsonl',
        'packages/cet4_core/test/fixtures/ai_grade_corpus.jsonl',
      ]),
    );

    test('240 answers, 24 per band in each section', () {
      expect(items.length, 240);
      final Map<String, Map<String, int>> counts = CalibrationCorpus.counts(
        items,
      );
      expect(counts.keys.toSet(), <String>{'writing', 'translation'});
      for (final MapEntry<String, Map<String, int>> section
          in counts.entries) {
        expect(section.value.keys.toSet(), <String>{
          for (final CalibrationBand band in CalibrationBand.values) band.key,
        });
        for (final MapEntry<String, int> band in section.value.entries) {
          expect(
            band.value,
            24,
            reason: '${section.key} / ${band.key} needs 24 answers',
          );
        }
      }
    });

    test('every reference score sits inside its own band', () {
      for (final CalibrationItem item in items) {
        expect(
          item.band.allows(item.reference),
          isTrue,
          reason:
              '${item.id} has reference ${item.reference}, outside '
              '${item.band.key}',
        );
      }
    });

    test('every band uses several reference scores, not one', () {
      for (final CalibrationBand band in CalibrationBand.values) {
        for (final bool writing in <bool>[true, false]) {
          final Set<int> used = <int>{
            for (final CalibrationItem item in items)
              if (item.band == band && item.isWriting == writing)
                item.reference,
          };
          expect(
            used.length,
            greaterThanOrEqualTo(3),
            reason:
                '${band.key} ${writing ? 'writing' : 'translation'} must '
                'spread over the band, saw $used',
          );
        }
      }
    });

    test('each answer carries a rationale and a non-empty draft unless blank', () {
      for (final CalibrationItem item in items) {
        expect(item.rationale.trim(), isNotEmpty, reason: item.id);
        if (item.draft.trim().isEmpty) {
          expect(
            item.reference,
            lessThanOrEqualTo(2),
            reason: '${item.id} is blank, so it cannot earn more than 2',
          );
        }
      }
    });

    test('ids are unique and name their own section and band', () {
      expect(items.map((CalibrationItem i) => i.id).toSet().length, items.length);
      for (final CalibrationItem item in items) {
        final String prefix = item.isWriting ? 'w-' : 't-';
        expect(item.id, startsWith(prefix));
        expect(item.id, contains(item.band.key));
      }
    });

    test('the corpus file stays small enough to live in the repository', () {
      final File file = File(
        _resolve(<String>[
          'test/fixtures/ai_grade_corpus.jsonl',
          'packages/cet4_core/test/fixtures/ai_grade_corpus.jsonl',
        ]),
      );
      expect(file.lengthSync(), lessThan(512 * 1024));
    });
  });

  group('the messy-reply fixtures pin the parser contract', () {
    final List<ReplyFixture> fixtures = ReplyFixture.load(
      _resolve(<String>[
        'test/fixtures/ai_grade_replies.jsonl',
        'packages/cet4_core/test/fixtures/ai_grade_replies.jsonl',
      ]),
    );

    test('every fixture parses the way it says it does', () {
      for (final ReplyFixture fixture in fixtures) {
        expect(
          fixture.check(),
          isNull,
          reason: '${fixture.id}: ${fixture.note}',
        );
      }
    });

    test('the fixtures cover every rejection the parser can report', () {
      final Set<String> covered = <String>{
        for (final ReplyFixture fixture in fixtures)
          if (!fixture.accept) fixture.reason!,
      };
      final Set<String> all = <String>{
        for (final AiGradeRejection rejection in AiGradeRejection.values)
          rejection.key,
      };
      expect(all.difference(covered), isEmpty);
    });
  });
}