import 'dart:io';

import 'package:cet4_core/src/model/models.dart';
import 'package:cet4_core/src/parser/parser.dart';
import 'package:test/test.dart';

Directory _locatePapersDir() {
  final Directory fromPackage = Directory('../../papers');
  if (fromPackage.existsSync()) {
    return fromPackage;
  }
  final Directory fromRoot = Directory('papers');
  if (fromRoot.existsSync()) {
    return fromRoot;
  }
  throw StateError(
    'Unable to locate papers directory from ${Directory.current.path}',
  );
}

void main() {
  final Directory papersDir = _locatePapersDir();
  final List<PaperSummary> indexEntries = PaperCorpusParser.parseIndex(
    File('${papersDir.path}/papers_index.json').readAsStringSync(),
  );
  final List<PaperSummary> cet6Entries = indexEntries
      .where((PaperSummary e) => e.examLevel == ExamLevel.cet6)
      .toList(growable: false);

  group('CET-6 answer keys and index metadata', () {
    test('index reports real keys and concrete answer sources', () {
      expect(cet6Entries, hasLength(68));

      final PaperSummary full = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2019_12_1'),
      );
      expect(full.hasListeningKeys, isTrue);
      expect(full.hasReadingKeys, isTrue);
      expect(full.answerSource, 'exam_db+repo_pdf');

      final PaperSummary partial = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2019_12_2'),
      );
      expect(partial.hasListeningKeys, isTrue);
      expect(partial.hasReadingKeys, isFalse);
      expect(partial.answerSource, 'exam_db+repo_pdf');

      final PaperSummary missing = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2015_06_1'),
      );
      expect(missing.hasListeningKeys, isFalse);
      expect(missing.hasReadingKeys, isFalse);
      expect(missing.answerSource, 'missing');
    });

    test('parser reads concrete CET-6 listening and reading keys', () {
      final ExamPaper full = PaperCorpusParser.parsePaper(
        File('${papersDir.path}/cet6/2019_12/cet6_2019_12_1.txt')
            .readAsStringSync(),
      );
      expect(full.listeningKeys, hasLength(25));
      expect(full.readingKeys, hasLength(30));
      expect(full.listeningKeys[const QuestionNum(1)], isNotNull);
      expect(full.readingKeys[const QuestionNum(55)], isNotNull);

      final ExamPaper partial = PaperCorpusParser.parsePaper(
        File('${papersDir.path}/cet6/2019_12/cet6_2019_12_2.txt')
            .readAsStringSync(),
      );
      expect(partial.listeningKeys, hasLength(25));
      expect(partial.readingKeys, hasLength(27));
      expect(partial.readingKeys[const QuestionNum(26)], isNotNull);
      expect(partial.readingKeys[const QuestionNum(29)], isNull);
    });

    test('every full-key CET-6 entry cites at least two source families', () {
      for (final PaperSummary entry in cet6Entries) {
        if (!entry.hasListeningKeys || !entry.hasReadingKeys) {
          continue;
        }
        expect(
          entry.answerSource.split('+').where((String s) => s.isNotEmpty),
          hasLength(greaterThanOrEqualTo(2)),
          reason: entry.id.value,
        );
      }
    });
  });
}
