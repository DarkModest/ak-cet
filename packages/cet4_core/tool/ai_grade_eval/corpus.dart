import 'dart:convert';
import 'dart:io';

import 'package:cet4_core/cet4_core.dart';

/// One reference band of the 15-point scale.
enum CalibrationBand {
  blankShort('blank_short', 0, 3),
  weak('weak', 4, 6),
  mid('mid', 7, 9),
  good('good', 10, 12),
  excellent('excellent', 13, 15);

  const CalibrationBand(this.key, this.minReference, this.maxReference);

  final String key;
  final int minReference;
  final int maxReference;

  bool allows(int reference) =>
      reference >= minReference && reference <= maxReference;

  static CalibrationBand? fromKey(String key) {
    for (final CalibrationBand band in CalibrationBand.values) {
      if (band.key == key) {
        return band;
      }
    }
    return null;
  }
}

/// One student answer with the score a human rater says it deserves.
final class CalibrationItem {
  const CalibrationItem({
    required this.id,
    required this.section,
    required this.band,
    required this.reference,
    required this.rationale,
    required this.draft,
  });

  final String id;
  final SectionKind section;
  final CalibrationBand band;
  final int reference;
  final String rationale;
  final String draft;

  bool get isWriting => section == SectionKind.writing;

  /// The attempt scope this answer belongs to: a one-section practice run.
  ReportScope get scope => ReportScope(
    isStrictMock: false,
    sections: <SectionKind>{section},
    readingSubTypes: ReportScope.allReadingSubTypes,
  );

  static CalibrationItem fromJson(Map<String, Object?> raw, {required String where}) {
    String str(String key) {
      final Object? value = raw[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('$where: "$key" must be a non-empty string');
      }
      return value;
    }

    final Object? reference = raw['reference'];
    if (reference is! int) {
      throw FormatException('$where: "reference" must be an integer');
    }
    final String bandKey = str('band');
    final CalibrationBand? band = CalibrationBand.fromKey(bandKey);
    if (band == null) {
      throw FormatException('$where: unknown band "$bandKey"');
    }
    if (!band.allows(reference)) {
      throw FormatException(
        '$where: reference $reference is outside band ${band.key} '
        '(${band.minReference}-${band.maxReference})',
      );
    }
    final SectionKind section = switch (str('section')) {
      'writing' => SectionKind.writing,
      'translation' => SectionKind.translation,
      final String other => throw FormatException(
        '$where: unsupported section "$other"',
      ),
    };
    final Object? draft = raw['draft'];
    if (draft is! String) {
      throw FormatException('$where: "draft" must be a string, empty is allowed');
    }
    return CalibrationItem(
      id: str('id'),
      section: section,
      band: band,
      reference: reference,
      rationale: str('rationale'),
      draft: draft,
    );
  }
}

/// Reads and checks the calibration corpus.
abstract final class CalibrationCorpus {
  static List<CalibrationItem> load(String path) {
    final File file = File(path);
    if (!file.existsSync()) {
      throw StateError('corpus not found: $path');
    }
    final List<CalibrationItem> items = <CalibrationItem>[];
    final Set<String> ids = <String>{};
    int lineNo = 0;
    for (final String line in file.readAsLinesSync()) {
      lineNo++;
      if (line.trim().isEmpty) {
        continue;
      }
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException catch (error) {
        throw FormatException('$path:$lineNo: invalid JSON: ${error.message}');
      }
      if (decoded is! Map<String, Object?>) {
        throw FormatException('$path:$lineNo: expected a JSON object');
      }
      final CalibrationItem item = CalibrationItem.fromJson(
        decoded,
        where: '$path:$lineNo',
      );
      if (!ids.add(item.id)) {
        throw FormatException('$path:$lineNo: duplicate id "${item.id}"');
      }
      items.add(item);
    }
    return items;
  }

  /// Counts items per section and band, for the corpus description in the doc.
  static Map<String, Map<String, int>> counts(List<CalibrationItem> items) {
    final Map<String, Map<String, int>> out = <String, Map<String, int>>{};
    for (final CalibrationItem item in items) {
      final String section = item.isWriting ? 'writing' : 'translation';
      final Map<String, int> row = out.putIfAbsent(
        section,
        () => <String, int>{for (final CalibrationBand b in CalibrationBand.values) b.key: 0},
      );
      row[item.band.key] = row[item.band.key]! + 1;
    }
    return out;
  }
}