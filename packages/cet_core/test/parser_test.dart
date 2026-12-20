import 'dart:io';

import 'package:cet_core/src/grading/ai_grade_parser.dart';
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
  final String indexJson =
      File('${papersDir.path}/papers_index.json').readAsStringSync();
  final List<PaperSummary> indexEntries = PaperCorpusParser.parseIndex(indexJson);
  // This suite locks the CET-4 corpus; CET-6 has its own known defects.
  final List<PaperSummary> cet4Entries = indexEntries
      .where((PaperSummary e) => e.examLevel == ExamLevel.cet4)
      .toList(growable: false);
  final Map<PaperId, String> rawById = <PaperId, String>{
    for (final PaperSummary entry in indexEntries)
      entry.id: File('${papersDir.path}/${entry.path}').readAsStringSync(),
  };

  group('PaperCorpusParser.parseIndex', () {
    test('parses all 70 corpus index entries and listening modes', () {
      expect(cet4Entries, hasLength(70));

      final PaperSummary p2016Set1 = indexEntries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('2016_06_1'),
      );
      expect(p2016Set1.session, '2016.06');
      expect(p2016Set1.setNumber, 1);
      expect(p2016Set1.format, PaperFormat.modern);
      expect(p2016Set1.sharedReadingFrom, isNull);
      expect(p2016Set1.listeningSource, isA<StandardListening>());
      expect((p2016Set1.listeningSource as StandardListening).biliPage, 45);
      expect(p2016Set1.hasListeningKeys, isTrue);
      expect(p2016Set1.hasReadingKeys, isTrue);

      final PaperSummary p2016Set3 = indexEntries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('2016_06_3'),
      );
      expect(p2016Set3.listeningSource, isA<NoListening>());
      expect(p2016Set3.hasListeningKeys, isFalse);

      final PaperSummary p2020Set3 = indexEntries.firstWhere(
        (PaperSummary e) => e.id == const PaperId('2020_09_3'),
      );
      expect(p2020Set3.listeningSource, isA<StandardListening>());
      final StandardListening p2020Set3Listening =
          p2020Set3.listeningSource as StandardListening;
      expect(p2020Set3Listening.biliPage, 28);
      expect(p2020Set3Listening.biliBvid, StandardListening.defaultBiliBvid);
      expect(p2020Set3.sharedReadingFrom, const PaperId('2020_09_1'));
    });

    test('parses legacy format and warnings and rejects malformed input', () {
      const String sampleJson = '''
[
  {
    "id": "2015_12_1",
    "title": "2015年12月大学英语四级真题（第1套）",
    "session": "2015.12",
    "set": 1,
    "format": "legacy",
    "source_mode": "pdf",
    "listening_mode": "standard",
    "shared_reading_from": null,
    "bili_page": 12,
    "answer_source": "ocr",
    "has_listening_keys": true,
    "has_reading_keys": true,
    "has_ref_writing": false,
    "has_ref_translation": false,
    "path": "2015_12/2015_12_1.txt",
    "warnings": ["spot dictation section"]
  }
]
''';
      final List<PaperSummary> parsed = PaperCorpusParser.parseIndex(sampleJson);
      expect(parsed, hasLength(1));
      expect(parsed.first.format, PaperFormat.legacy);
      expect(
        (parsed.first.listeningSource as StandardListening).biliPage,
        12,
      );
      expect(parsed.first.warnings, <String>['spot dictation section']);

      expect(
        () => PaperCorpusParser.parseIndex('{}'),
        throwsFormatException,
      );
      expect(
        () => PaperCorpusParser.parseIndex('[{"id": "x"}]'),
        throwsFormatException,
      );
    });
  });

  group('Real 70-paper corpus', () {
    test('parses and resolves every paper in papers_index.json', () {
      int standardCount = 0;
      int noListeningCount = 0;

      for (final PaperSummary entry in cet4Entries) {
        final String raw = rawById[entry.id]!;
        final ExamPaper direct = PaperCorpusParser.parsePaper(raw);
        expect(direct.summary.id, entry.id);
        expect(direct.writingPrompt.trim(), isNotEmpty);
        expect(direct.translationZh.trim(), isNotEmpty);

        final ExamPaper resolved = PaperCorpusParser.resolvePaper(
          id: entry.id,
          rawById: rawById,
        );
        expect(resolved.summary.id, entry.id);
        expect(resolved.isLegacy, isFalse);

        switch (entry.listeningSource) {
          case StandardListening(:final int? biliPage, :final String biliBvid):
            standardCount++;
            expect(entry.id, isNot(const PaperId('2016_06_3')));
            expect(biliPage, isNotNull, reason: entry.id.value);
            expect(biliPage, greaterThan(0), reason: entry.id.value);
            expect(biliBvid, isNotEmpty, reason: entry.id.value);
            if (entry.id == const PaperId('2020_07_1')) {
              expect(biliPage, 27);
              expect(biliBvid, 'BV1kdz3YkEET');
            } else {
              expect(biliBvid, StandardListening.defaultBiliBvid);
            }
            expect(resolved.hasListening, isTrue);
            expect(resolved.listeningSections, hasLength(3));
            expect(resolved.listeningQuestions, hasLength(25));
            for (final McqQuestion q in resolved.listeningQuestions) {
              expect(q.options, hasLength(4));
            }
            expect(resolved.listeningKeys, hasLength(25));
          case NoListening():
            noListeningCount++;
            expect(entry.id, const PaperId('2016_06_3'));
            expect(resolved.hasListening, isFalse);
            expect(resolved.listeningSections, isEmpty);
            expect(resolved.listeningQuestions, isEmpty);
            expect(resolved.listeningKeys, isEmpty);
        }

        final ClozeSection? cloze = resolved.cloze;
        expect(cloze, isNotNull);
        expect(cloze!.minNum, 26);
        expect(cloze.maxNum, 35);
        expect(cloze.blankNums, hasLength(10));
        expect(cloze.wordBank, hasLength(15));

        final MatchSection? match = resolved.match;
        expect(match, isNotNull);
        expect(match!.minNum, 36);
        expect(match.maxNum, 45);
        expect(match.paragraphs.length, greaterThanOrEqualTo(9));
        expect(match.statements, hasLength(10));

        final CarefulSection? careful = resolved.careful;
        expect(careful, isNotNull);
        expect(careful!.minNum, 46);
        expect(careful.maxNum, 55);
        expect(careful.passages, hasLength(2));
        for (final CarefulPassage passage in careful.passages) {
          expect(passage.prose.trim(), isNotEmpty);
          expect(passage.questions, hasLength(5));
          for (final McqQuestion q in passage.questions) {
            expect(q.stem, isNotEmpty);
            expect(q.options, hasLength(4));
          }
        }

        expect(resolved.readingKeys, hasLength(30));
        expect(
          resolved.readingQuestionSubType(const QuestionNum(26)),
          ReadingSubType.cloze,
        );
        expect(
          resolved.readingQuestionSubType(const QuestionNum(36)),
          ReadingSubType.match,
        );
        expect(
          resolved.readingQuestionSubType(const QuestionNum(46)),
          ReadingSubType.careful,
        );
      }

      expect(standardCount, 69);
      expect(noListeningCount, 1);
    });

    test('parses 2026_06_1 content, keys, and references accurately', () {
      final ExamPaper paper = PaperCorpusParser.resolvePaper(
        id: const PaperId('2026_06_1'),
        rawById: rawById,
      );
      expect(paper.summary.title, '2026年6月大学英语四级真题（第1套）');
      expect((paper.summary.listeningSource as StandardListening).biliPage, 2);
      expect(paper.writingPrompt, contains('robots on campus'));
      expect(paper.listeningSections.first.name, 'Section A');
      expect(paper.listeningQuestions.first.num, const QuestionNum(1));
      expect(paper.listeningQuestions.first.stem, isEmpty);
      expect(
        paper.listeningQuestions.first.options[2],
        'His son had ordered food from several restaurants.',
      );
      expect(paper.listeningKeys[const QuestionNum(1)], 'C');
      expect(paper.readingKeys[const QuestionNum(26)], 'N');
      expect(paper.readingKeys[const QuestionNum(55)], 'D');
      expect(paper.cloze!.wordBank.first.letter, 'A');
      expect(paper.cloze!.wordBank.first.word, 'available');
      expect(paper.careful!.passages.first.index, 1);
      expect(
        paper.findCarefulQuestion(const QuestionNum(46))!.stem,
        'What is the classic grocery store dilemma?',
      );
      expect(paper.references.writing, isNotNull);
      expect(paper.references.translation, isNotNull);
    });

    test('resolves 2020_09_3 self-contained listening and shared reading from 2020_09_1', () {
      const PaperId id = PaperId('2020_09_3');
      final ExamPaper unresolved = PaperCorpusParser.parsePaper(rawById[id]!);
      expect(unresolved.hasListening, isTrue);
      expect(unresolved.listeningQuestions, hasLength(25));
      expect(unresolved.cloze, isNull);
      expect(unresolved.match, isNull);
      expect(unresolved.careful, isNull);

      final ExamPaper resolved = PaperCorpusParser.resolvePaper(
        id: id,
        rawById: rawById,
      );
      expect(resolved.summary.listeningSource, isA<StandardListening>());
      final StandardListening listening =
          resolved.summary.listeningSource as StandardListening;
      expect(listening.biliPage, 28);
      expect(listening.biliBvid, StandardListening.defaultBiliBvid);
      expect(resolved.summary.sharedReadingFrom, const PaperId('2020_09_1'));
      expect(resolved.writingPrompt, contains('online dictionaries'));
      expect(resolved.translationZh, contains('北京烤鸭'));
      expect(resolved.hasListening, isTrue);
      expect(resolved.listeningQuestions, hasLength(25));
      expect(resolved.listeningKeys[const QuestionNum(1)], 'A');
      expect(resolved.cloze!.wordBank.first.word, 'appearance');
      expect(resolved.readingKeys[const QuestionNum(26)], 'J');
      expect(resolved.summary.hasListeningKeys, isTrue);
      expect(resolved.summary.hasReadingKeys, isTrue);
    });

    test('parses 2016_06_3 with NoListening', () {
      final ExamPaper paper = PaperCorpusParser.resolvePaper(
        id: const PaperId('2016_06_3'),
        rawById: rawById,
      );
      expect(paper.summary.listeningSource, isA<NoListening>());
      expect(paper.hasListening, isFalse);
      expect(paper.listeningSections, isEmpty);
      expect(paper.listeningQuestions, isEmpty);
      expect(paper.listeningKeys, isEmpty);
      expect(paper.summary.hasListeningKeys, isFalse);
      expect(paper.summary.hasReadingKeys, isTrue);
      expect(paper.readingKeys, hasLength(30));
      expect(paper.references.writing, isNotNull);
      expect(paper.references.translation, isNull);
    });

    test('assigns concrete StandardListening tracks for 2021_06_1/2 and formerly shared papers',
        () {
      const Map<String, int> expectedPages = <String, int>{
        '2021_06_1': 24,
        '2021_06_2': 23,
        '2019_06_3': 31,
        '2020_09_2': 27,
        '2022_06_2': 20,
        '2023_12_3': 12,
        '2024_06_3': 10,
        '2024_12_3': 8,
        '2025_06_3': 6,
        '2025_12_3': 4,
        '2016_12_3': 42,
        '2017_12_3': 37,
        '2018_06_3': 35,
        '2018_12_3': 33,
        '2019_12_3': 29,
        '2020_12_3': 25,
        '2021_06_3': 23,
        '2021_12_3': 21,
        '2022_12_3': 17,
        '2023_06_3': 14,
        '2026_06_3': 3,
      };
      for (final MapEntry<String, int> entry in expectedPages.entries) {
        final PaperId id = PaperId(entry.key);
        final ExamPaper paper = PaperCorpusParser.resolvePaper(
          id: id,
          rawById: rawById,
        );
        expect(
          paper.summary.listeningSource,
          isA<StandardListening>(),
          reason: '${entry.key} should be StandardListening',
        );
        final StandardListening listening =
            paper.summary.listeningSource as StandardListening;
        expect(
          listening.biliPage,
          entry.value,
          reason: '${entry.key} biliPage should be ${entry.value}',
        );
        expect(
          listening.biliBvid,
          StandardListening.defaultBiliBvid,
          reason: '${entry.key} should use default biliBvid',
        );
        expect(paper.hasListening, isTrue, reason: entry.key);
        expect(paper.listeningQuestions, hasLength(25), reason: entry.key);
        expect(paper.listeningKeys, hasLength(25), reason: entry.key);
        expect(
          paper.writingPrompt,
          isNot(contains('Listening Comprehension')),
          reason: entry.key,
        );
        expect(
          paper.writingPrompt,
          isNot(contains('Section A')),
          reason: entry.key,
        );
      }
    });

    test('cloze passages contain no underscore blank markers', () {
      for (final PaperSummary entry in cet4Entries) {
        final ExamPaper resolved = PaperCorpusParser.resolvePaper(
          id: entry.id,
          rawById: rawById,
        );
        final ClozeSection? cloze = resolved.cloze;
        if (cloze != null) {
          expect(
            cloze.passage,
            isNot(contains('_')),
            reason: '${entry.id.value} cloze passage contains "_"',
          );
          expect(
            cloze.passage,
            isNot(contains('＿')),
            reason: '${entry.id.value} cloze passage contains "＿"',
          );
          expect(
            cloze.blankNums,
            hasLength(10),
            reason: '${entry.id.value} cloze should have 10 blanks',
          );
        }
      }
    });
  });

  group('Normalization, legacy format, and error guards', () {
    test('normalizes CRLF line endings identically to LF', () {
      final String lfRaw = rawById[const PaperId('2016_06_3')]!;
      final String crlfRaw = lfRaw.replaceAll('\n', '\r\n');

      final ExamPaper lfPaper = PaperCorpusParser.parsePaper(lfRaw);
      final ExamPaper crlfPaper = PaperCorpusParser.parsePaper(crlfRaw);

      expect(crlfPaper.summary.id, lfPaper.summary.id);
      expect(crlfPaper.writingPrompt, lfPaper.writingPrompt);
      expect(crlfPaper.cloze!.passage, lfPaper.cloze!.passage);
      expect(crlfPaper.readingKeys, lfPaper.readingKeys);
    });

    test('parses synthetic legacy paper with 1-35 listening and 36-65 reading', () {
      final StringBuffer legacyBuf = StringBuffer()
        ..writeln('=== META ===')
        ..writeln('id: 2015_12_1')
        ..writeln('title: 2015年12月大学英语四级真题（第1套）')
        ..writeln('session: 2015.12')
        ..writeln('set: 1')
        ..writeln('format: legacy')
        ..writeln('source_mode: pdf')
        ..writeln('listening_mode: standard')
        ..writeln('bili_page: 7')
        ..writeln('answer_source: legacy_fixture')
        ..writeln('warnings: ["legacy sample", "3 passages"]')
        ..writeln()
        ..writeln('=== WRITING ===')
        ..writeln('Write an essay on perseverance.')
        ..writeln()
        ..writeln('=== LISTENING:Section A ===');
      for (int q = 1; q <= 15; q++) {
        legacyBuf
          ..writeln('$q.')
          ..writeln('A) Opt A$q')
          ..writeln('B) Opt B$q')
          ..writeln('C) Opt C$q')
          ..writeln('D) Opt D$q');
      }
      legacyBuf.writeln('\n=== LISTENING:Section B ===');
      for (int q = 16; q <= 25; q++) {
        legacyBuf
          ..writeln('$q.')
          ..writeln('A) Opt A$q')
          ..writeln('B) Opt B$q')
          ..writeln('C) Opt C$q')
          ..writeln('D) Opt D$q');
      }
      legacyBuf.writeln('\n=== LISTENING:Section C ===');
      for (int q = 26; q <= 35; q++) {
        legacyBuf
          ..writeln('$q.')
          ..writeln('A) Opt A$q')
          ..writeln('B) Opt B$q')
          ..writeln('C) Opt C$q')
          ..writeln('D) Opt D$q');
      }
      legacyBuf
        ..writeln()
        ..writeln('=== READING:Cloze ===')
        ..writeln(
          'Legacy cloze [36] [37] [38] [39] [40] [41] [42] [43] [44] [45].',
        )
        ..writeln()
        ..writeln('=== READING:ClozeBank ===');
      for (int i = 0; i < 15; i++) {
        final String letter = String.fromCharCode('A'.codeUnitAt(0) + i);
        legacyBuf.writeln('$letter) word$i');
      }
      legacyBuf
        ..writeln()
        ..writeln('=== READING:Match:Passages ===');
      for (int i = 0; i < 10; i++) {
        final String letter = String.fromCharCode('A'.codeUnitAt(0) + i);
        legacyBuf.writeln('$letter) Paragraph $letter content.');
      }
      legacyBuf
        ..writeln()
        ..writeln('=== READING:Match:Statements ===');
      for (int q = 46; q <= 55; q++) {
        legacyBuf.writeln('$q. Statement $q.');
      }
      for (int p = 1; p <= 3; p++) {
        legacyBuf
          ..writeln()
          ..writeln('=== READING:Careful:Passage $p ===')
          ..writeln('Legacy passage $p prose content.');
        final int start = 56 + (p - 1) * 3;
        final int end = p == 3 ? 65 : start + 2;
        for (int q = start; q <= end; q++) {
          legacyBuf
            ..writeln('$q. Legacy question $q?')
            ..writeln('A) Choice A')
            ..writeln('B) Choice B')
            ..writeln('C) Choice C')
            ..writeln('D) Choice D');
        }
      }
      legacyBuf
        ..writeln()
        ..writeln('=== TRANSLATION ===')
        ..writeln('这是旧题型翻译文本。')
        ..writeln()
        ..writeln('=== KEYS:Listening ===');
      for (int q = 1; q <= 35; q++) {
        legacyBuf.writeln('$q: A');
      }
      legacyBuf.writeln('\n=== KEYS:Reading ===');
      for (int q = 36; q <= 65; q++) {
        legacyBuf.writeln('$q: B');
      }

      final ExamPaper paper =
          PaperCorpusParser.parsePaper(legacyBuf.toString());
      expect(paper.isLegacy, isTrue);
      expect(paper.summary.warnings, <String>['legacy sample', '3 passages']);
      expect(paper.listeningQuestions, hasLength(35));
      expect(paper.listeningKeys, hasLength(35));
      expect(paper.cloze!.minNum, 36);
      expect(paper.cloze!.maxNum, 45);
      expect(paper.cloze!.blankNums, hasLength(10));
      expect(paper.match!.minNum, 46);
      expect(paper.match!.maxNum, 55);
      expect(paper.match!.statements, hasLength(10));
      expect(paper.careful!.minNum, 56);
      expect(paper.careful!.maxNum, 65);
      expect(paper.careful!.passages, hasLength(3));
      expect(paper.careful!.passages[2].index, 3);
      expect(paper.readingKeys, hasLength(30));
      expect(
        paper.readingQuestionSubType(const QuestionNum(36)),
        ReadingSubType.cloze,
      );
      expect(
        paper.readingQuestionSubType(const QuestionNum(46)),
        ReadingSubType.match,
      );
      expect(
        paper.readingQuestionSubType(const QuestionNum(65)),
        ReadingSubType.careful,
      );
    });

    test('rejects legacy shared_with listening_mode', () {
      const String rawSharedPaper = '''
=== META ===
id: legacy_shared
title: Shared
session: 2020.09
set: 2
format: modern
listening_mode: shared_with:2020_09_1
''';
      expect(
        () => PaperCorpusParser.parsePaper(rawSharedPaper),
        throwsFormatException,
      );

      const String sharedIndexJson = '''
[
  {
    "id": "legacy_shared",
    "title": "Shared",
    "session": "2020.09",
    "set": 2,
    "format": "modern",
    "listening_mode": "shared_with:2020_09_1",
    "bili_page": "none"
  }
]
''';
      expect(
        () => PaperCorpusParser.parseIndex(sharedIndexJson),
        throwsFormatException,
      );
    });

    test('detects dependency cycles and missing papers in resolvePaper', () {
      const String paperA = '''
=== META ===
id: paper_a
title: A
session: 2020.09
set: 1
format: modern
listening_mode: none
shared_reading_from: paper_b
''';
      const String paperB = '''
=== META ===
id: paper_b
title: B
session: 2020.09
set: 2
format: modern
listening_mode: none
shared_reading_from: paper_a
''';
      expect(
        () => PaperCorpusParser.resolvePaper(
          id: const PaperId('paper_a'),
          rawById: const <PaperId, String>{
            PaperId('paper_a'): paperA,
            PaperId('paper_b'): paperB,
          },
        ),
        throwsFormatException,
      );

      expect(
        () => PaperCorpusParser.resolvePaper(
          id: const PaperId('missing'),
          rawById: const <PaperId, String>{},
        ),
        throwsFormatException,
      );
    });

    test('preserves numbered prose lines and splits multiline careful headers',
        () {
      const String modernRaw = '''
=== META ===
id: careful_edge_modern
title: Careful Edge Modern
session: 2026.06
set: 1
format: modern
listening_mode: none

=== READING:Careful:Passage 1 ===
10. Percent.
The survey showed 25.5% growth and listed:
25. Years later the trend continued.
46.
What is the main finding?
A) First option
B) Second option
C) Third option
D) Fourth option
''';
      final ExamPaper modern = PaperCorpusParser.parsePaper(modernRaw);
      final CarefulPassage modernP1 = modern.careful!.passages.single;
      expect(modernP1.prose, contains('10. Percent.'));
      expect(modernP1.prose, contains('25. Years later the trend continued.'));
      expect(modernP1.questions, hasLength(1));
      expect(modernP1.questions.single.num, const QuestionNum(46));
      expect(modernP1.questions.single.stem, 'What is the main finding?');

      const String legacyRaw = '''
=== META ===
id: careful_edge_legacy
title: Careful Edge Legacy
session: 2015.12
set: 1
format: legacy
listening_mode: none

=== READING:Careful:Passage 1 ===
46. Numbered prose outside legacy careful range 56-65.
56.
Legacy multiline stem?
A) Alpha
B) Beta
C) Gamma
D) Delta
''';
      final ExamPaper legacy = PaperCorpusParser.parsePaper(legacyRaw);
      final CarefulPassage legacyP1 = legacy.careful!.passages.single;
      expect(
        legacyP1.prose,
        '46. Numbered prose outside legacy careful range 56-65.',
      );
      expect(legacyP1.questions, hasLength(1));
      expect(legacyP1.questions.single.num, const QuestionNum(56));
      expect(legacyP1.questions.single.stem, 'Legacy multiline stem?');
    });
  });

  group('Exam level parsing', () {
    test('defaults an unlabelled paper and profile to CET-4', () {
      const String raw = '''
=== META ===
id: level_default
title: Default
session: 2020.09
set: 1
format: modern
listening_mode: none
''';
      final ExamPaper paper = PaperCorpusParser.parsePaper(raw);
      expect(paper.summary.examLevel, ExamLevel.cet4);
      expect(paper.profile, same(ExamProfile.cet4));
    });

    test('reads a CET-6 META level and resolves its profile', () {
      const String raw = '''
=== META ===
id: cet6_demo_1
title: Demo CET-6
session: 2020.09
set: 1
format: modern
level: cet6
listening_mode: standard
bili_bvid: BV6DemoTrack
bili_page: 1
''';
      final ExamPaper paper = PaperCorpusParser.parsePaper(raw);
      expect(paper.summary.examLevel, ExamLevel.cet6);
      expect(paper.profile, same(ExamProfile.cet6));
      final StandardListening listening =
          paper.summary.listeningSource as StandardListening;
      expect(listening.biliBvid, 'BV6DemoTrack');
      expect(listening.biliPage, 1);
    });

    test('reads level from index entries and rejects unknown values', () {
      const String indexJson = '''
[
  {
    "id": "idx_cet4",
    "title": "A",
    "session": "2020.09",
    "set": 1,
    "listening_mode": "none"
  },
  {
    "id": "idx_cet6",
    "title": "B",
    "session": "2020.09",
    "set": 2,
    "level": "cet6",
    "listening_mode": "standard",
    "bili_bvid": "BV6DemoTrack"
  }
]
''';
      final List<PaperSummary> entries =
          PaperCorpusParser.parseIndex(indexJson);
      expect(entries.map((PaperSummary e) => e.examLevel), <ExamLevel>[
        ExamLevel.cet4,
        ExamLevel.cet6,
      ]);

      const String badLevelJson = '''
[
  {
    "id": "idx_bad",
    "title": "Bad",
    "session": "2020.09",
    "set": 1,
    "level": "cet5",
    "listening_mode": "none"
  }
]
''';
      expect(
        () => PaperCorpusParser.parseIndex(badLevelJson),
        throwsFormatException,
      );
    });
  });

  group('CET-6 audio and level guards', () {
    test('CET-6 standard listening requires its own bili_bvid', () {
      const String missing = '''
=== META ===
id: cet6_missing_bvid
title: Missing
session: 2020.09
set: 1
format: modern
level: cet6
listening_mode: standard
bili_page: 1
''';
      expect(
        () => PaperCorpusParser.parsePaper(missing),
        throwsFormatException,
      );

      const String none = '''
=== META ===
id: cet6_none_bvid
title: None
session: 2020.09
set: 1
format: modern
level: cet6
listening_mode: standard
bili_bvid: none
''';
      expect(() => PaperCorpusParser.parsePaper(none), throwsFormatException);
    });

    test('CET-4 standard listening still falls back to the default BVID', () {
      const String raw = '''
=== META ===
id: cet4_default_bvid
title: Default BVID
session: 2020.09
set: 1
format: modern
listening_mode: standard
''';
      final ExamPaper paper = PaperCorpusParser.parsePaper(raw);
      final StandardListening listening =
          paper.summary.listeningSource as StandardListening;
      expect(listening.biliBvid, StandardListening.defaultBiliBvid);
    });

    test('CET-6 index entries also refuse a missing BVID', () {
      const String indexJson = '''
[
  {
    "id": "idx_cet6_no_bvid",
    "title": "B",
    "session": "2020.09",
    "set": 1,
    "level": "cet6",
    "listening_mode": "standard"
  }
]
''';
      expect(
        () => PaperCorpusParser.parseIndex(indexJson),
        throwsFormatException,
      );
    });

    test('rejects an index and META level conflict', () {
      const String cet6Meta = '''
=== META ===
id: conflict_paper
title: Conflict
session: 2020.09
set: 1
format: modern
level: cet6
listening_mode: none
''';
      expect(
        () => PaperCorpusParser.parsePaper(
          cet6Meta,
          indexLevel: ExamLevel.cet4,
        ),
        throwsFormatException,
      );

      const String cet4Meta = '''
=== META ===
id: conflict_paper
title: Conflict
session: 2020.09
set: 1
format: modern
listening_mode: none
''';
      expect(
        () => PaperCorpusParser.parsePaper(
          cet4Meta,
          indexLevel: ExamLevel.cet6,
        ),
        throwsFormatException,
      );
    });

    test('rejects cross-level shared_reading_from and keeps same-level sharing',
        () {
      const String cet4Raw = '''
=== META ===
id: shared_cet4
title: CET-4 half
session: 2020.09
set: 1
format: modern
listening_mode: none
shared_reading_from: shared_cet6
''';
      const String cet6Raw = '''
=== META ===
id: shared_cet6
title: CET-6 half
session: 2020.09
set: 2
format: modern
level: cet6
listening_mode: none
''';
      const Map<PaperId, String> rawById = <PaperId, String>{
        PaperId('shared_cet4'): cet4Raw,
        PaperId('shared_cet6'): cet6Raw,
      };
      expect(
        () => PaperCorpusParser.resolvePaper(
          id: const PaperId('shared_cet4'),
          rawById: rawById,
        ),
        throwsFormatException,
      );

      final ExamPaper cet6Paper = PaperCorpusParser.parsePaper(cet6Raw);
      expect(
        () => PaperCorpusParser.parsePaper(
          cet4Raw,
          sharedReadingSource: cet6Paper,
        ),
        throwsFormatException,
      );

      const String cet4Source = '''
=== META ===
id: shared_cet4_source
title: CET-4 source
session: 2020.09
set: 3
format: modern
listening_mode: none
''';
      const String cet4Ok = '''
=== META ===
id: shared_cet4_ok
title: CET-4 same-level share
session: 2020.09
set: 4
format: modern
listening_mode: none
shared_reading_from: shared_cet4_source
''';
      final ExamPaper resolved = PaperCorpusParser.resolvePaper(
        id: const PaperId('shared_cet4_ok'),
        rawById: const <PaperId, String>{
          PaperId('shared_cet4_ok'): cet4Ok,
          PaperId('shared_cet4_source'): cet4Source,
        },
      );
      expect(resolved.summary.examLevel, ExamLevel.cet4);
      expect(
        resolved.summary.sharedReadingFrom,
        const PaperId('shared_cet4_source'),
      );
    });

    test('rejects path-unsafe ids in META and in the index', () {
      for (final String badId in <String>[
        'bad:id',
        'bad/id',
        r'bad\id',
        'BadUpper',
        'bad id',
        'bad.id',
        '中文id',
      ]) {
        final String raw = '''
=== META ===
id: $badId
title: Bad
session: 2020.09
set: 1
format: modern
listening_mode: none
''';
        expect(
          () => PaperCorpusParser.parsePaper(raw),
          throwsFormatException,
          reason: 'META id $badId must be rejected',
        );
      }

      const String badIndex = '''
[
  {
    "id": "bad:index",
    "title": "Bad",
    "session": "2020.09",
    "set": 1,
    "listening_mode": "none"
  }
]
''';
      expect(
        () => PaperCorpusParser.parseIndex(badIndex),
        throwsFormatException,
      );
    });
  });

  group('AiGradeParser schema support', () {
    const ReportScope mockScope = ReportScope(
      isStrictMock: true,
      sections: ReportScope.allSections,
      readingSubTypes: ReportScope.allReadingSubTypes,
    );

    const String cet6Block = '''
```cet6-ai-grade
{
  "schema": "cet6-ai-grade",
  "version": 1,
  "writing_15": 12,
  "writing_feedback": "论证充分。",
  "translation_15": 10,
  "translation_feedback": "漏译一处。",
  "confidence": "high"
}
```''';

    test('accepts a CET-6 schema block', () {
      final AiGradeParseResult result =
          AiGradeParser.parse(cet6Block, scope: mockScope);
      final AiGradeAccepted accepted = result as AiGradeAccepted;
      expect(accepted.grade.writing15, 12);
      expect(accepted.grade.translation15, 10);
      expect(accepted.grade.confidence, AiConfidence.high);
    });

    test('still accepts the CET-4 schema block', () {
      const String cet4Block = '''
```cet4-ai-grade
{
  "schema": "cet4-ai-grade",
  "version": 1,
  "writing_15": 11,
  "writing_feedback": "结构完整。",
  "translation_15": 9,
  "translation_feedback": "两处搭配不准。"
}
```''';
      final AiGradeAccepted accepted =
          AiGradeParser.parse(cet4Block, scope: mockScope) as AiGradeAccepted;
      expect(accepted.grade.writing15, 11);
    });

    test('ignores an unknown schema instead of scoring it', () {
      const String cet5Block = '''
```cet5-ai-grade
{
  "schema": "cet5-ai-grade",
  "version": 1,
  "writing_15": 12,
  "writing_feedback": "x",
  "translation_15": 10,
  "translation_feedback": "y"
}
```''';
      final AiGradeRejected rejected =
          AiGradeParser.parse(cet5Block, scope: mockScope) as AiGradeRejected;
      expect(rejected.reason, AiGradeRejection.blockMissing);
    });

    test('reports malformed CET-6 JSON as invalid', () {
      const String malformed = '''
```cet6-ai-grade
{"schema": "cet6-ai-grade", "version": 1,
```
''';
      final AiGradeRejected rejected =
          AiGradeParser.parse(malformed, scope: mockScope) as AiGradeRejected;
      expect(rejected.reason, AiGradeRejection.invalidJson);
    });

    test('reads an unclosed CET-6 code block at the end of the reply', () {
      const String unclosed = '''
Here is the grade.
```cet6-ai-grade
{
  "schema": "cet6-ai-grade",
  "version": 1,
  "writing_15": 13,
  "writing_feedback": "清楚。",
  "translation_15": 11,
  "translation_feedback": "准确。"
}''';
      final AiGradeAccepted accepted =
          AiGradeParser.parse(unclosed, scope: mockScope) as AiGradeAccepted;
      expect(accepted.grade.writing15, 13);
    });
  });

  group('PaperCorpusParser index and id validation', () {
    String indexEntry({required String id, String path = 'cet4/2026_06/a.txt'}) =>
        '{"id": "$id", "title": "T", "session": "2026_06", "set": 1, '
        '"listening_mode": "none", "path": "$path"}';

    test('interpolates fieldName and id in invalid id FormatException', () {
      expect(
        () => PaperCorpusParser.parseIndex('[${indexEntry(id: "BAD-ID")}]'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            allOf(
              contains('Invalid id "BAD-ID"'),
              isNot(contains(r'$fieldName')),
              isNot(contains(r'$id')),
            ),
          ),
        ),
      );
    });

    test('rejects duplicate paper ids in parseIndex', () {
      expect(
        () => PaperCorpusParser.parseIndex(
          '[${indexEntry(id: "dup_1")}, ${indexEntry(id: "dup_1")}]',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('Duplicate paper id "dup_1"'),
          ),
        ),
      );
    });

    test('rejects unsafe relative paths in parseIndex', () {
      for (final String badPath in <String>[
        '/etc/passwd',
        '../outside.txt',
        'cet4/../../escape.txt',
        r'cet4\2026_06\paper.txt',
        'C:/windows/system32/a.txt',
      ]) {
        expect(
          () => PaperCorpusParser.parseIndex(
            '[${indexEntry(id: "safe_1", path: badPath.replaceAll(r'\', r'\\'))}]',
          ),
          throwsA(isA<FormatException>()),
          reason: 'expected unsafe path "$badPath" to be rejected',
        );
      }
    });
  });
}
