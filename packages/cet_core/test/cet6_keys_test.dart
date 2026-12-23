import 'dart:convert';
import 'dart:io';

import 'package:cet_core/src/model/models.dart';
import 'package:cet_core/src/parser/parser.dart';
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

      // Multi-source paper: still reported as a complete key set.
      final PaperSummary full = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2019_12_1'),
      );
      expect(full.hasListeningKeys, isTrue);
      expect(full.hasReadingKeys, isTrue);
      expect(full.answerSource, 'exam_db+repo_pdf');

      // Audited 2026-12-21: cet6_2019_12_2 reading keys were completed to 30,
      // so it is now a full-key paper rather than a reading-partial one.
      final PaperSummary second = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2019_12_2'),
      );
      expect(second.hasListeningKeys, isTrue);
      expect(second.hasReadingKeys, isTrue);
      expect(second.answerSource, 'exam_db+repo_pdf');

      // Audited 2026-12-21: cet6_2015_06_1 was completed from the repo_pdf
      // answer book, so it now carries a full key set. Assert coverage from
      // the actual data (and that the index agrees with the parsed paper)
      // instead of pinning the old 'missing' snapshot, so this cannot drift.
      final PaperSummary completed = cet6Entries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('cet6_2015_06_1'),
      );
      expect(completed.hasListeningKeys, isTrue);
      expect(completed.hasReadingKeys, isTrue);
      expect(completed.answerSource, isNot('missing'));

      final ExamPaper completedPaper = PaperCorpusParser.parsePaper(
        File('${papersDir.path}/cet6/2015_06/cet6_2015_06_1.txt')
            .readAsStringSync(),
      );
      expect(completedPaper.listeningKeys, hasLength(25));
      expect(completedPaper.readingKeys, hasLength(30));
      expect(
          completedPaper.summary.hasListeningKeys, completed.hasListeningKeys);
      expect(completedPaper.summary.hasReadingKeys, completed.hasReadingKeys);
      expect(completedPaper.summary.answerSource, completed.answerSource);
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

      final ExamPaper second = PaperCorpusParser.parsePaper(
        File('${papersDir.path}/cet6/2019_12/cet6_2019_12_2.txt')
            .readAsStringSync(),
      );
      expect(second.listeningKeys, hasLength(25));
      // Audited 2026-12-21: reading keys for 2019_12_2 were completed to 30.
      expect(second.readingKeys, hasLength(30));
      expect(second.readingKeys[const QuestionNum(26)], isNotNull);
      expect(second.readingKeys[const QuestionNum(55)], isNotNull);
    });

    test('single-source CET-6 entries carry full per-question provenance', () {
      // Audited 2026-12-21: mirrors tools/paper-pipeline/test_cet6_keys.py.
      // A single source family is allowed only for an auditable family
      // (repo_pdf OCR, aron0525_repo machine-readable answers, guojiya_web
      // scraped answer pages), and only when per-question provenance covers
      // every written key in that paper; anything else must cite at least two
      // source families. Several tags of the SAME family (e.g. two
      // guojiya_web: URLs for one paper) count as one family, so a same-site
      // multi-page source cannot masquerade as a multi-family consensus.
      final Map<String, dynamic> provenance = <String, dynamic>{};
      final File provenanceFile =
          File('${papersDir.path}/cet6/_meta/answer_provenance.json');
      if (provenanceFile.existsSync()) {
        provenance.addAll(
          jsonDecode(provenanceFile.readAsStringSync()) as Map<String, dynamic>,
        );
      }

      // Which questions model inference actually wrote, per paper. A reserved
      // record with `written: false` (the disputed 2016_12_3 Q44) is excluded
      // so it does not demand provenance for an answer it never supplied.
      final Map<String, Set<String>> miWritten = <String, Set<String>>{};
      final Directory miDir =
          Directory('${papersDir.path}/cet6/_meta/model_inference');
      if (miDir.existsSync()) {
        for (final FileSystemEntity e in miDir.listSync()) {
          if (e is! File || !e.path.endsWith('.json')) {
            continue;
          }
          final Map<String, dynamic> rec =
              jsonDecode(e.readAsStringSync()) as Map<String, dynamic>;
          if (rec['written'] == false) {
            continue;
          }
          final String pid = rec['paper_id'] as String;
          (miWritten[pid] ??= <String>{}).add(rec['question'].toString());
        }
      }

      for (final PaperSummary entry in cet6Entries) {
        if (!entry.hasListeningKeys || !entry.hasReadingKeys) {
          continue;
        }
        final List<String> parts = entry.answerSource
            .split('+')
            .where((String s) => s.isNotEmpty)
            .toList(growable: false);
        final Set<String> tokens = parts.map((String s) => s.trim()).toSet();
        final Set<String> families = parts
            .map((String s) => s.split(':').first.trim())
            .where((String s) => s.isNotEmpty)
            .toSet();

        final ExamPaper paper = PaperCorpusParser.parsePaper(
          File('${papersDir.path}/${entry.path}').readAsStringSync(),
        );
        final Set<String> written = <String>{
          ...paper.listeningKeys.keys
              .map((QuestionNum q) => q.value.toString()),
          ...paper.readingKeys.keys.map((QuestionNum q) => q.value.toString()),
        };
        final Map<String, dynamic> provForPaper =
            (provenance[entry.id.value] as Map<String, dynamic>?) ??
                <String, dynamic>{};
        final Set<String> covered = provForPaper.keys.toSet();
        final List<String> missing = written.difference(covered).toList()
          ..sort();

        // A model_inference family is allowed at ANY family count, but it must
        // always carry the inline helium verifier (as its own '+' token) and a
        // per-question provenance entry for every question model inference
        // actually wrote.
        if (families.contains('model_inference')) {
          expect(
            tokens.contains('verified_by:gemini-helium'),
            isTrue,
            reason: '${entry.id.value}: model_inference missing '
                'verified_by:gemini-helium',
          );
          final Set<String> miKeys = miWritten[entry.id.value] ?? <String>{};
          expect(
            miKeys,
            isNotEmpty,
            reason: '${entry.id.value}: answer_source claims model_inference '
                'but no model_inference record exists',
          );
          final List<String> miSorted = miKeys.toList()..sort();
          for (final String q in miSorted) {
            expect(
              written.contains(q),
              isTrue,
              reason: '${entry.id.value}: model_inference Q$q is not a '
                  'written key',
            );
            expect(
              covered.contains(q),
              isTrue,
              reason: '${entry.id.value}: model_inference Q$q lacks '
                  'provenance',
            );
            final Map<String, dynamic> pe =
                (provForPaper[q] as Map).cast<String, dynamic>();
            expect(
              pe['verified_by'],
              'gemini-helium',
              reason: '${entry.id.value}: model_inference Q$q not '
                  'helium-verified',
            );
            final List<dynamic> peFamilies =
                (pe['families'] as List<dynamic>?) ?? <dynamic>[];
            expect(
              peFamilies.contains('model_inference'),
              isTrue,
              reason: '${entry.id.value}: provenance Q$q is not a '
                  'model_inference family',
            );
          }
        }

        if (families.length >= 2) {
          continue;
        }
        expect(families.length, 1, reason: entry.id.value);
        final String family = families.first;
        final bool auditedSingleSource = family == 'repo_pdf' ||
            family == 'aron0525_repo' ||
            family == 'guojiya_web' ||
            family == 'model_inference';
        expect(auditedSingleSource, isTrue, reason: entry.id.value);
        if (family == 'guojiya_web') {
          final Iterable<String> urls = parts
              .where((String s) => s.startsWith('guojiya_web:'))
              .map((String s) => s.substring('guojiya_web:'.length).trim());
          expect(
            urls.isNotEmpty && urls.every((String u) => u.isNotEmpty),
            isTrue,
            reason: '${entry.id.value}: guojiya_web source missing URL',
          );
        }

        expect(
          missing,
          isEmpty,
          reason: '${entry.id.value}: single-source $family lacks provenance '
              'for $missing',
        );
      }
    });

    test('source family treats same-site URLs as one family', () {
      List<String> familiesOf(String source) => source
          .split('+')
          .where((String s) => s.isNotEmpty)
          .map((String s) => s.split(':').first.trim())
          .where((String s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      expect(familiesOf('guojiya_web:https://a/answers+guojiya_web:https://b/answers'),
          <String>['guojiya_web']);
      expect(familiesOf('repo_pdf+exam_db'), <String>['exam_db', 'repo_pdf']);
      expect(familiesOf('guojiya_web:https://a/answers'), <String>['guojiya_web']);
    });
  });
}
