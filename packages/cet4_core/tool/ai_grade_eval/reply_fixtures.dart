import 'dart:convert';
import 'dart:io';

import 'package:cet4_core/cet4_core.dart';

import 'reply_shape.dart';

/// One malformed-or-not reply and what the parser must make of it.
///
/// The same loader drives the golden test and the eval harness, so the parser
/// fuzz table in the report cannot disagree with what the suite asserts.
final class ReplyFixture {
  const ReplyFixture({
    required this.id,
    required this.reply,
    required this.scope,
    required this.accept,
    required this.reason,
    required this.field,
    required this.writing15,
    required this.translation15,
    required this.tags,
    required this.note,
  });

  final String id;
  final String reply;
  final ReportScope scope;
  final bool accept;
  final String? reason;
  final String? field;
  final int? writing15;
  final int? translation15;
  final Set<String> tags;
  final String note;

  static List<ReplyFixture> load(String path) {
    final File file = File(path);
    if (!file.existsSync()) {
      throw StateError('reply fixtures not found: $path');
    }
    final List<ReplyFixture> out = <ReplyFixture>[];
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
        throw FormatException('$path:$lineNo: expected an object');
      }
      final String id = decoded['id']! as String;
      if (!ids.add(id)) {
        throw FormatException('$path:$lineNo: duplicate id "$id"');
      }
      final String section = decoded['section'] as String? ?? 'writing';
      out.add(
        ReplyFixture(
          id: id,
          reply: decoded['reply']! as String,
          scope: switch (section) {
            'both' => const ReportScope(
              isStrictMock: true,
              sections: ReportScope.allSections,
              readingSubTypes: ReportScope.allReadingSubTypes,
            ),
            'translation' => const ReportScope(
              isStrictMock: false,
              sections: <SectionKind>{SectionKind.translation},
              readingSubTypes: ReportScope.allReadingSubTypes,
            ),
            _ => const ReportScope(
              isStrictMock: false,
              sections: <SectionKind>{SectionKind.writing},
              readingSubTypes: ReportScope.allReadingSubTypes,
            ),
          },
          accept: decoded['accept'] == true,
          reason: decoded['reason'] as String?,
          field: decoded['field'] as String?,
          writing15: decoded['writing_15'] as int?,
          translation15: decoded['translation_15'] as int?,
          tags: <String>{
            for (final Object? tag
                in decoded['tags'] as List<Object?>? ?? const <Object?>[])
              tag! as String,
          },
          note: decoded['note'] as String? ?? '',
        ),
      );
    }
    return out;
  }

  /// Null when the parser and the shape tags match the fixture.
  String? check() {
    final AiGradeParseResult result = AiGradeParser.parse(reply, scope: scope);
    final Set<String> actualTags = ReplyShape.inspect(reply, scope: scope);
    final List<String> problems = <String>[];
    switch (result) {
      case AiGradeAccepted(:final AiGrade grade):
        if (!accept) {
          problems.add('expected a rejection, parser accepted $grade');
        } else {
          if (grade.writing15 != writing15) {
            problems.add('writing_15: expected $writing15, got ${grade.writing15}');
          }
          if (grade.translation15 != translation15) {
            problems.add(
              'translation_15: expected $translation15, got ${grade.translation15}',
            );
          }
        }
      case AiGradeRejected(:final AiGradeRejection reason, :final String field):
        if (accept) {
          problems.add('expected an accepted grade, parser rejected with ${reason.key}');
        } else {
          if (this.reason != reason.key) {
            problems.add('reason: expected $this.reason, got ${reason.key}');
          }
          if (field != (this.field ?? '')) {
            problems.add('field: expected ${this.field ?? ''}, got "$field"');
          }
        }
    }
    final Set<String> missing = tags.difference(actualTags);
    final Set<String> extra = actualTags.difference(tags);
    if (missing.isNotEmpty) {
      problems.add('missing tags: ${missing.join(',')}');
    }
    if (extra.isNotEmpty) {
      problems.add('unexpected tags: ${extra.join(',')}');
    }
    return problems.isEmpty ? null : problems.join('; ');
  }

  /// The parser outcome key, for the report table.
  String get outcome {
    final AiGradeParseResult result = AiGradeParser.parse(reply, scope: scope);
    return switch (result) {
      AiGradeAccepted() => 'accepted',
      AiGradeRejected(:final AiGradeRejection reason) => reason.key,
    };
  }
}