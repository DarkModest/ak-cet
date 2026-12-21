import 'dart:convert';

import '../model/models.dart';

abstract final class PaperCorpusParser {
  static final RegExp _sectionHeaderRe = RegExp(r'^===\s*(.+?)\s*===$');
  static final RegExp _questionStartRe = RegExp(r'^\s*(\d{1,2})\.(?!\d)\s*(.*)$');
  static final RegExp _optionStartRe = RegExp(r'^\s*([A-D])\)\s*(.*)$');
  static final RegExp _clozeBlankRe = RegExp(r'\[(\d{1,2})\]');
  static final RegExp _clozeBankRe = RegExp(r'^\s*([A-O])\)\s*(.+?)\s*$');
  static final RegExp _matchParaRe = RegExp(r'^\s*([A-Z])\)\s*(.*)$');
  static final RegExp _matchStmtRe = RegExp(r'^\s*(\d{1,2})\.(?!\d)\s*(.*)$');
  static final RegExp _carefulHeaderRe = RegExp(r'^READING:Careful:Passage\s+(\d+)$');
  static final RegExp _keyLineRe = RegExp(r'^\s*(\d{1,2})\s*:\s*(.+?)\s*$');

  static List<PaperSummary> parseIndex(String jsonString) {
    final Object? decoded = jsonDecode(jsonString);
    if (decoded is! List<Object?>) {
      throw const FormatException('Paper index JSON must be a list.');
    }

    final List<PaperSummary> summaries = <PaperSummary>[];
    final Set<String> seenIds = <String>{};
    for (final Object? item in decoded) {
      if (item is! Map<Object?, Object?>) {
        throw const FormatException('Each paper index entry must be an object.');
      }
      final String idRaw = _requireString(item['id'], 'id');
      _validateId(idRaw, 'id');
      if (!seenIds.add(idRaw)) {
        throw FormatException('Duplicate paper id "$idRaw" in paper index.');
      }
      final ExamLevel examLevel = _parseLevel(item['level'], 'level');
      final String listeningMode =
          _requireString(item['listening_mode'], 'listening_mode');
      final String path = _optionalString(item['path'], 'path') ?? '';
      _validateIndexPath(path, idRaw);

      summaries.add(
        PaperSummary(
          id: PaperId(idRaw),
          title: _requireString(item['title'], 'title'),
          session: _requireString(item['session'], 'session'),
          setNumber: _parseSetNumber(item['set']),
          format: _parseFormat(_optionalString(item['format'], 'format')),
          sourceMode: _optionalString(item['source_mode'], 'source_mode') ?? '',
          listeningSource: _parseListeningSource(
            mode: listeningMode,
            biliPage: item['bili_page'],
            biliBvid: item['bili_bvid'],
            level: examLevel,
          ),
          sharedReadingFrom: _parseSharedReadingFrom(
            _optionalString(item['shared_reading_from'], 'shared_reading_from'),
          ),
          answerSource:
              _optionalString(item['answer_source'], 'answer_source') ?? '',
          hasListeningKeys: item['has_listening_keys'] == true,
          hasReadingKeys: item['has_reading_keys'] == true,
          hasRefWriting: item['has_ref_writing'] == true,
          hasRefTranslation: item['has_ref_translation'] == true,
          listeningKeysCount: _optionalInt(item['listening_keys_count']),
          readingKeysCount: _optionalInt(item['reading_keys_count']),
          keysState: _parseKeysState(item['keys_state']),
          path: path,
          warnings: _parseWarnings(item['warnings']),
          examLevel: examLevel,
        ),
      );
    }
    return summaries;
  }

  static ExamPaper parsePaper(
    String rawText, {
    ExamPaper? sharedReadingSource,
    ExamLevel? indexLevel,
  }) {
    final Map<String, String> sections = _splitSections(rawText);
    final String? metaBody = sections['META'];
    if (metaBody == null || metaBody.isEmpty) {
      throw const FormatException('Missing META section.');
    }
    final Map<String, String> meta = _parseMeta(metaBody);

    final String idRaw = _requireString(meta['id'], 'META.id');
    _validateId(idRaw, 'META.id');
    final ExamLevel examLevel = _parseLevel(meta['level'], 'META.level');
    if (indexLevel != null && indexLevel != examLevel) {
      throw FormatException(
        'Exam level mismatch for ${idRaw}: index says ${indexLevel.key}, '
        'META says ${examLevel.key}.',
      );
    }
    if (sharedReadingSource != null &&
        sharedReadingSource.summary.examLevel != examLevel) {
      throw FormatException(
        'shared_reading_from crosses exam levels for ${idRaw}: '
        '${examLevel.key} cannot share ${sharedReadingSource.summary.id.value} '
        'from ${sharedReadingSource.summary.examLevel.key}.',
      );
    }
    final PaperFormat format = _parseFormat(meta['format']);
    final bool isLegacy = format == PaperFormat.legacy;

    final String listeningMode =
        _requireString(meta['listening_mode'], 'META.listening_mode');
    final ListeningSource listeningSource = _parseListeningSource(
      mode: listeningMode,
      biliPage: meta['bili_page'],
      biliBvid: meta['bili_bvid'],
      level: examLevel,
    );
    final PaperId? sharedReadingFrom =
        _parseSharedReadingFrom(meta['shared_reading_from']);

    final List<ListeningSection> listeningSections =
        _parseListeningSections(sections);
    final Map<QuestionNum, String> listeningKeys =
        _parseKeys(sections['KEYS:Listening']);

    ClozeSection? cloze = _parseCloze(
      passageBody: sections['READING:Cloze'],
      bankBody: sections['READING:ClozeBank'],
      isLegacy: isLegacy,
    );
    MatchSection? match = _parseMatch(
      passagesBody: sections['READING:Match:Passages'],
      statementsBody: sections['READING:Match:Statements'],
      isLegacy: isLegacy,
    );
    CarefulSection? careful = _parseCareful(
      sections: sections,
      isLegacy: isLegacy,
    );
    Map<QuestionNum, String> readingKeys = _parseKeys(sections['KEYS:Reading']);

    if (sharedReadingFrom != null && sharedReadingSource != null) {
      cloze ??= sharedReadingSource.cloze;
      match ??= sharedReadingSource.match;
      careful ??= sharedReadingSource.careful;
      if (readingKeys.isEmpty) {
        readingKeys = sharedReadingSource.readingKeys;
      }
    }

    final String? refWriting = _nullIfEmpty(sections['REFERENCE:Writing']);
    final String? refTranslation =
        _nullIfEmpty(sections['REFERENCE:Translation']);

    final PaperSummary summary = PaperSummary(
      id: PaperId(idRaw),
      title: meta['title'] ?? '',
      session: meta['session'] ?? '',
      setNumber: _parseSetNumber(meta['set'], allowMissing: true),
      format: format,
      sourceMode: meta['source_mode'] ?? '',
      listeningSource: listeningSource,
      sharedReadingFrom: sharedReadingFrom,
      answerSource: meta['answer_source'] ?? '',
      hasListeningKeys: listeningKeys.isNotEmpty,
      hasReadingKeys: readingKeys.isNotEmpty,
      listeningKeysCount: listeningKeys.length,
      readingKeysCount: readingKeys.length,
      keysState: _keysStateFromCounts(
        listeningKeys.length,
        readingKeys.length,
      ),
      hasRefWriting: refWriting != null,
      hasRefTranslation: refTranslation != null,
      path: meta['path'] ?? '',
      warnings: _parseWarnings(meta['warnings']),
      examLevel: examLevel,
    );

    return ExamPaper(
      summary: summary,
      writingPrompt: sections['WRITING'] ?? '',
      listeningSections: listeningSections,
      cloze: cloze,
      match: match,
      careful: careful,
      translationZh: sections['TRANSLATION'] ?? '',
      listeningKeys: listeningKeys,
      readingKeys: readingKeys,
      references: PaperReferences(
        writing: refWriting,
        translation: refTranslation,
      ),
    );
  }

  static ExamPaper resolvePaper({
    required PaperId id,
    required Map<PaperId, String> rawById,
    Map<PaperId, ExamLevel>? indexLevels,
  }) {
    final Map<PaperId, ExamPaper> resolved = <PaperId, ExamPaper>{};
    final Set<PaperId> visiting = <PaperId>{};
    return _resolveRecursive(
      id: id,
      rawById: rawById,
      indexLevels: indexLevels,
      resolved: resolved,
      visiting: visiting,
    );
  }

  static ExamPaper _resolveRecursive({
    required PaperId id,
    required Map<PaperId, String> rawById,
    Map<PaperId, ExamLevel>? indexLevels,
    required Map<PaperId, ExamPaper> resolved,
    required Set<PaperId> visiting,
  }) {
    final ExamPaper? cached = resolved[id];
    if (cached != null) {
      return cached;
    }
    if (!visiting.add(id)) {
      throw FormatException('Cyclic paper dependency involving ${id.value}.');
    }

    final String? rawText = rawById[id];
    if (rawText == null) {
      throw FormatException('Missing raw text for paper ${id.value}.');
    }

    final Map<String, String> sections = _splitSections(rawText);
    final String? metaBody = sections['META'];
    if (metaBody == null || metaBody.isEmpty) {
      throw FormatException('Missing META section in ${id.value}.');
    }
    final Map<String, String> meta = _parseMeta(metaBody);

    final ExamLevel examLevel = _parseLevel(meta['level'], 'META.level');
    _parseListeningSource(
      mode: _requireString(meta['listening_mode'], 'META.listening_mode'),
      biliPage: meta['bili_page'],
      biliBvid: meta['bili_bvid'],
      level: examLevel,
    );
    final PaperId? sharedReadingFrom =
        _parseSharedReadingFrom(meta['shared_reading_from']);

    ExamPaper? sharedReadingSource;
    if (sharedReadingFrom != null) {
      sharedReadingSource = _resolveRecursive(
        id: sharedReadingFrom,
        rawById: rawById,
        indexLevels: indexLevels,
        resolved: resolved,
        visiting: visiting,
      );
    }

    final ExamPaper paper = parsePaper(
      rawText,
      sharedReadingSource: sharedReadingSource,
      indexLevel: indexLevels?[id],
    );
    visiting.remove(id);
    resolved[id] = paper;
    return paper;
  }

  static Map<String, String> _splitSections(String rawText) {
    final String normalized =
        rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final Map<String, String> sections = <String, String>{};
    String? currentHeader;
    final List<String> currentLines = <String>[];

    for (final String line in normalized.split('\n')) {
      final RegExpMatch? match = _sectionHeaderRe.firstMatch(line.trim());
      if (match != null) {
        if (currentHeader != null) {
          sections[currentHeader] = currentLines.join('\n').trim();
        }
        currentHeader = match.group(1)!;
        currentLines.clear();
      } else if (currentHeader != null) {
        currentLines.add(line);
      }
    }

    if (currentHeader != null) {
      sections[currentHeader] = currentLines.join('\n').trim();
    }
    return sections;
  }

  static Map<String, String> _parseMeta(String metaBody) {
    final Map<String, String> meta = <String, String>{};
    for (final String line in metaBody.split('\n')) {
      final int colon = line.indexOf(':');
      if (colon < 0) {
        continue;
      }
      final String key = line.substring(0, colon).trim();
      final String value = line.substring(colon + 1).trim();
      if (key.isNotEmpty) {
        meta[key] = value;
      }
    }
    return meta;
  }

  static String _requireString(Object? value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing or invalid string field: $fieldName.');
    }
    return value.trim();
  }

  static String? _optionalString(Object? value, String fieldName) {
    if (value == null) {
      return null;
    }
    if (value is! String) {
      throw FormatException('Expected string for field: $fieldName.');
    }
    return value;
  }

  /// Optional non-negative integer field; missing or malformed values
  /// fall back to 0 so legacy index entries stay loadable.
  static int _optionalInt(Object? value) {
    if (value is int) {
      return value < 0 ? 0 : value;
    }
    if (value is num) {
      final int truncated = value.toInt();
      return truncated < 0 ? 0 : truncated;
    }
    if (value is String) {
      final int? parsed = int.tryParse(value.trim());
      if (parsed != null && parsed >= 0) {
        return parsed;
      }
    }
    return 0;
  }

  /// Parse an explicit ``keys_state`` string; returns [KeysState.unknown]
  /// when absent so callers can fall back to legacy badge logic.
  static KeysState _parseKeysState(Object? value) {
    switch (value) {
      case 'full':
        return KeysState.full;
      case 'partial':
        return KeysState.partial;
      case 'none':
        return KeysState.none;
      default:
        return KeysState.unknown;
    }
  }

  static KeysState _keysStateFromCounts(int listening, int reading) {
    if (listening == 0 && reading == 0) {
      return KeysState.none;
    }
    if (listening == 25 && reading == 30) {
      return KeysState.full;
    }
    return KeysState.partial;
  }

  static int _parseSetNumber(Object? value, {bool allowMissing = false}) {
    if (value == null) {
      if (allowMissing) {
        return 0;
      }
      throw const FormatException('Missing set field.');
    }
    if (value is int) {
      return value;
    }
    final int? parsed = int.tryParse(value.toString().trim());
    if (parsed == null) {
      if (allowMissing && value.toString().trim().isEmpty) {
        return 0;
      }
      throw FormatException('Invalid set number: $value');
    }
    return parsed;
  }

  static PaperFormat _parseFormat(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.trim() == 'modern') {
      return PaperFormat.modern;
    }
    if (raw.trim() == 'legacy') {
      return PaperFormat.legacy;
    }
    throw FormatException('Invalid paper format: $raw');
  }

  static ListeningSource _parseListeningSource({
    required String mode,
    required Object? biliPage,
    Object? biliBvid,
    required ExamLevel level,
  }) {
    final String trimmed = mode.trim();
    if (trimmed == 'none') {
      return const NoListening();
    }
    if (trimmed == 'standard') {
      return StandardListening(
        _parseBiliPage(biliPage),
        biliBvid: _resolveBiliBvid(biliBvid, level),
      );
    }
    throw FormatException('Invalid listening_mode: $mode');
  }

  static int? _parseBiliPage(Object? biliPage) {
    if (biliPage == null) {
      return null;
    }
    if (biliPage is int) {
      return biliPage;
    }
    final String pageRaw = biliPage.toString().trim();
    if (pageRaw.isEmpty || pageRaw == 'none') {
      return null;
    }
    final int? page = int.tryParse(pageRaw);
    if (page == null) {
      throw FormatException('Invalid numeric bili_page: $biliPage');
    }
    return page;
  }

  static String _resolveBiliBvid(Object? biliBvid, ExamLevel level) {
    final String raw = biliBvid?.toString().trim() ?? '';
    if (raw.isNotEmpty && raw != 'none') {
      return raw;
    }
    final String? fallback = ExamProfile.of(level).defaultBiliBvid;
    if (fallback == null) {
      throw FormatException(
        'Missing bili_bvid for ${level.key} standard listening; only a level '
        'with a declared default may omit it.',
      );
    }
    return fallback;
  }

  static PaperId? _parseSharedReadingFrom(String? raw) {
    if (raw == null) {
      return null;
    }
    final String trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'none') {
      return null;
    }
    _validateId(trimmed, 'shared_reading_from');
    return PaperId(trimmed);
  }

  static ExamLevel _parseLevel(Object? raw, String fieldName) {
    if (raw == null) {
      return ExamLevel.cet4;
    }
    final String trimmed = raw.toString().trim();
    if (trimmed.isEmpty) {
      return ExamLevel.cet4;
    }
    final ExamLevel? level = ExamLevel.tryParse(trimmed);
    if (level == null) {
      throw FormatException(
        'Invalid exam level for $fieldName: $raw (expected cet4 or cet6).',
      );
    }
    return level;
  }

  /// A paper id becomes a file name, an index key, and an export name, so it
  /// is restricted to lower-case ASCII letters, digits, and underscores.
  // ignore: prefer_const_constructors — RegExp has no const constructor here.
  static final RegExp _paperIdPattern = RegExp(r'^[a-z0-9_]+$');

  static void _validateId(String id, String fieldName) {
    if (!_paperIdPattern.hasMatch(id)) {
      throw FormatException(
        'Invalid $fieldName "$id": ids must match ^[a-z0-9_]+\$.',
      );
    }
  }

  static void _validateIndexPath(String path, String idRaw) {
    if (path.isEmpty) {
      return;
    }
    if (path.contains('\\')) {
      throw FormatException(
        'Invalid path "$path" for paper "$idRaw": backslashes are not allowed.',
      );
    }
    if (path.startsWith('/') ||
        path.contains(':') ||
        path.split('/').any((String seg) => seg == '..')) {
      throw FormatException(
        'Invalid path "$path" for paper "$idRaw": path must be a safe relative path.',
      );
    }
  }

  static List<String> _parseWarnings(Object? raw) {
    if (raw == null) {
      return const <String>[];
    }
    if (raw is List<Object?>) {
      return raw
          .map((Object? item) => item?.toString().trim() ?? '')
          .where((String item) => item.isNotEmpty)
          .toList(growable: false);
    }
    if (raw is String) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed == '[]') {
        return const <String>[];
      }
      if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        try {
          final Object? decoded = jsonDecode(trimmed);
          if (decoded is List<Object?>) {
            return _parseWarnings(decoded);
          }
        } on FormatException {
          // Fall through to delimiter splitting when META warnings is bracketed prose.
        }
      }
      return trimmed
          .split(';')
          .map((String item) => item.trim())
          .where((String item) => item.isNotEmpty)
          .toList(growable: false);
    }
    throw FormatException('Invalid warnings value: $raw');
  }

  static List<ListeningSection> _parseListeningSections(
    Map<String, String> sections,
  ) {
    final List<ListeningSection> result = <ListeningSection>[];
    for (final MapEntry<String, String> entry in sections.entries) {
      if (!entry.key.startsWith('LISTENING:')) {
        continue;
      }
      final String name = entry.key.substring('LISTENING:'.length).trim();
      final String rawText = entry.value;
      result.add(
        ListeningSection(
          name: name,
          questions: _parseMcqQuestions(rawText),
          rawText: rawText,
        ),
      );
    }
    return result;
  }

  static List<McqQuestion> _parseMcqQuestions(String body) {
    final List<McqQuestion> questions = <McqQuestion>[];
    int? currentNum;
    final List<String> stemLines = <String>[];
    final Map<String, List<String>> optionLines = <String, List<String>>{};
    String? currentOption;

    void flushCurrent() {
      final int? num = currentNum;
      if (num == null || optionLines.isEmpty) {
        return;
      }
      final List<String> options = <String>[
        for (final String letter in const <String>['A', 'B', 'C', 'D'])
          if (optionLines.containsKey(letter))
            optionLines[letter]!.join(' ').trim(),
      ];
      questions.add(
        McqQuestion(
          num: QuestionNum(num),
          stem: stemLines.join(' ').trim(),
          options: options,
        ),
      );
    }

    for (final String rawLine in body.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final RegExpMatch? qMatch = _questionStartRe.firstMatch(line);
      if (qMatch != null) {
        flushCurrent();
        currentNum = int.parse(qMatch.group(1)!);
        stemLines.clear();
        optionLines.clear();
        currentOption = null;
        final String rest = qMatch.group(2)!.trim();
        if (rest.isNotEmpty) {
          stemLines.add(rest);
        }
        continue;
      }

      if (currentNum == null) {
        continue;
      }

      final RegExpMatch? optMatch = _optionStartRe.firstMatch(line);
      if (optMatch != null) {
        final String letter = optMatch.group(1)!;
        currentOption = letter;
        optionLines[letter] = <String>[];
        final String optText = optMatch.group(2)!.trim();
        if (optText.isNotEmpty) {
          optionLines[letter]!.add(optText);
        }
        continue;
      }

      if (currentOption != null) {
        optionLines[currentOption]!.add(line);
      } else {
        stemLines.add(line);
      }
    }

    flushCurrent();
    return questions;
  }

  static ClozeSection? _parseCloze({
    required String? passageBody,
    required String? bankBody,
    required bool isLegacy,
  }) {
    final String passage = (passageBody ?? '').trim();
    final String bank = (bankBody ?? '').trim();
    if (passage.isEmpty && bank.isEmpty) {
      return null;
    }

    final int minNum = isLegacy ? 36 : 26;
    final int maxNum = isLegacy ? 45 : 35;

    final Set<int> blankSet = <int>{};
    for (final RegExpMatch match in _clozeBlankRe.allMatches(passage)) {
      final int num = int.parse(match.group(1)!);
      if (num >= minNum && num <= maxNum) {
        blankSet.add(num);
      }
    }
    final List<int> sortedBlanks = blankSet.toList()..sort();

    final List<ClozeWordItem> wordBank = <ClozeWordItem>[];
    for (final String line in bank.split('\n')) {
      final RegExpMatch? match = _clozeBankRe.firstMatch(line.trim());
      if (match != null) {
        wordBank.add(
          ClozeWordItem(
            letter: match.group(1)!,
            word: match.group(2)!.trim(),
          ),
        );
      }
    }

    return ClozeSection(
      passage: passage,
      blankNums: sortedBlanks.map(QuestionNum.new).toList(growable: false),
      wordBank: wordBank,
      minNum: minNum,
      maxNum: maxNum,
    );
  }

  static MatchSection? _parseMatch({
    required String? passagesBody,
    required String? statementsBody,
    required bool isLegacy,
  }) {
    final String passagesRaw = (passagesBody ?? '').trim();
    final String statementsRaw = (statementsBody ?? '').trim();
    if (passagesRaw.isEmpty && statementsRaw.isEmpty) {
      return null;
    }

    final int minNum = isLegacy ? 46 : 36;
    final int maxNum = isLegacy ? 55 : 45;

    final List<MatchParagraph> paragraphs = <MatchParagraph>[];
    String? curLetter;
    final List<String> curParaLines = <String>[];

    void flushParagraph() {
      if (curLetter != null) {
        paragraphs.add(
          MatchParagraph(
            letter: curLetter,
            text: curParaLines.join(' ').trim(),
          ),
        );
      }
    }

    for (final String rawLine in passagesRaw.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }
      final RegExpMatch? match = _matchParaRe.firstMatch(line);
      if (match != null) {
        flushParagraph();
        curLetter = match.group(1)!;
        curParaLines.clear();
        final String text = match.group(2)!.trim();
        if (text.isNotEmpty) {
          curParaLines.add(text);
        }
      } else if (curLetter != null) {
        curParaLines.add(line);
      }
    }
    flushParagraph();

    final List<MatchStatement> statements = <MatchStatement>[];
    int? curNum;
    final List<String> curStmtLines = <String>[];

    void flushStatement() {
      if (curNum != null) {
        statements.add(
          MatchStatement(
            num: QuestionNum(curNum),
            stem: curStmtLines.join(' ').trim(),
          ),
        );
      }
    }

    for (final String rawLine in statementsRaw.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }
      final RegExpMatch? match = _matchStmtRe.firstMatch(line);
      if (match != null) {
        flushStatement();
        curNum = int.parse(match.group(1)!);
        curStmtLines.clear();
        final String stem = match.group(2)!.trim();
        if (stem.isNotEmpty) {
          curStmtLines.add(stem);
        }
      } else if (curNum != null) {
        curStmtLines.add(line);
      }
    }
    flushStatement();

    return MatchSection(
      paragraphs: paragraphs,
      statements: statements,
      minNum: minNum,
      maxNum: maxNum,
    );
  }

  static CarefulSection? _parseCareful({
    required Map<String, String> sections,
    required bool isLegacy,
  }) {
    final int minNum = isLegacy ? 56 : 46;
    final int maxNum = isLegacy ? 65 : 55;
    final List<CarefulPassage> passages = <CarefulPassage>[];
    for (final MapEntry<String, String> entry in sections.entries) {
      final RegExpMatch? headerMatch = _carefulHeaderRe.firstMatch(entry.key);
      if (headerMatch == null) {
        continue;
      }
      final int index = int.parse(headerMatch.group(1)!);
      final List<String> lines = entry.value.split('\n');
      int firstQuestionLine = lines.length;
      for (int i = 0; i < lines.length; i++) {
        final RegExpMatch? qMatch = _questionStartRe.firstMatch(lines[i]);
        if (qMatch != null) {
          final int qNum = int.parse(qMatch.group(1)!);
          if (qNum >= minNum && qNum <= maxNum) {
            firstQuestionLine = i;
            break;
          }
        }
      }
      final String prose =
          lines.sublist(0, firstQuestionLine).join('\n').trim();
      final String questionsBody =
          lines.sublist(firstQuestionLine).join('\n').trim();

      passages.add(
        CarefulPassage(
          index: index,
          title: 'Passage $index',
          prose: prose,
          questions: _parseMcqQuestions(questionsBody),
        ),
      );
    }

    if (passages.isEmpty) {
      return null;
    }
    passages.sort(
      (CarefulPassage a, CarefulPassage b) => a.index.compareTo(b.index),
    );
    return CarefulSection(
      passages: passages,
      minNum: minNum,
      maxNum: maxNum,
    );
  }

  static Map<QuestionNum, String> _parseKeys(String? body) {
    if (body == null || body.trim().isEmpty) {
      return const <QuestionNum, String>{};
    }
    final Map<QuestionNum, String> keys = <QuestionNum, String>{};
    for (final String line in body.split('\n')) {
      final RegExpMatch? match = _keyLineRe.firstMatch(line.trim());
      if (match != null) {
        final int num = int.parse(match.group(1)!);
        final String rawVal = match.group(2)!.trim();
        final String normalized =
            rawVal.length == 1 ? rawVal.toUpperCase() : rawVal;
        keys[QuestionNum(num)] = normalized;
      }
    }
    return keys;
  }

  static String? _nullIfEmpty(String? value) {
    if (value == null) {
      return null;
    }
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
