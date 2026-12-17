// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ActiveSessionsTable extends ActiveSessions
    with TableInfo<$ActiveSessionsTable, ActiveSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActiveSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _paperIdMeta = const VerificationMeta(
    'paperId',
  );
  @override
  late final GeneratedColumn<String> paperId = GeneratedColumn<String>(
    'paper_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeJsonMeta = const VerificationMeta(
    'modeJson',
  );
  @override
  late final GeneratedColumn<String> modeJson = GeneratedColumn<String>(
    'mode_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentSectionMeta = const VerificationMeta(
    'currentSection',
  );
  @override
  late final GeneratedColumn<String> currentSection = GeneratedColumn<String>(
    'current_section',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeQuestionMeta = const VerificationMeta(
    'activeQuestion',
  );
  @override
  late final GeneratedColumn<int> activeQuestion = GeneratedColumn<int>(
    'active_question',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeReadingSubTypeMeta =
      const VerificationMeta('activeReadingSubType');
  @override
  late final GeneratedColumn<String> activeReadingSubType =
      GeneratedColumn<String>(
        'active_reading_sub_type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _activeCarefulPassageMeta =
      const VerificationMeta('activeCarefulPassage');
  @override
  late final GeneratedColumn<int> activeCarefulPassage = GeneratedColumn<int>(
    'active_careful_passage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sectionOrderJsonMeta = const VerificationMeta(
    'sectionOrderJson',
  );
  @override
  late final GeneratedColumn<String> sectionOrderJson = GeneratedColumn<String>(
    'section_order_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sectionElapsedJsonMeta =
      const VerificationMeta('sectionElapsedJson');
  @override
  late final GeneratedColumn<String> sectionElapsedJson =
      GeneratedColumn<String>(
        'section_elapsed_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _sectionSubmittedJsonMeta =
      const VerificationMeta('sectionSubmittedJson');
  @override
  late final GeneratedColumn<String> sectionSubmittedJson =
      GeneratedColumn<String>(
        'section_submitted_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _writingDraftMeta = const VerificationMeta(
    'writingDraft',
  );
  @override
  late final GeneratedColumn<String> writingDraft = GeneratedColumn<String>(
    'writing_draft',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _translationDraftMeta = const VerificationMeta(
    'translationDraft',
  );
  @override
  late final GeneratedColumn<String> translationDraft = GeneratedColumn<String>(
    'translation_draft',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _listeningAnswersJsonMeta =
      const VerificationMeta('listeningAnswersJson');
  @override
  late final GeneratedColumn<String> listeningAnswersJson =
      GeneratedColumn<String>(
        'listening_answers_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _readingAnswersJsonMeta =
      const VerificationMeta('readingAnswersJson');
  @override
  late final GeneratedColumn<String> readingAnswersJson =
      GeneratedColumn<String>(
        'reading_answers_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _eliminationsJsonMeta = const VerificationMeta(
    'eliminationsJson',
  );
  @override
  late final GeneratedColumn<String> eliminationsJson = GeneratedColumn<String>(
    'eliminations_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flaggedQuestionsJsonMeta =
      const VerificationMeta('flaggedQuestionsJson');
  @override
  late final GeneratedColumn<String> flaggedQuestionsJson =
      GeneratedColumn<String>(
        'flagged_questions_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _revealedQuestionsJsonMeta =
      const VerificationMeta('revealedQuestionsJson');
  @override
  late final GeneratedColumn<String> revealedQuestionsJson =
      GeneratedColumn<String>(
        'revealed_questions_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _savedAtMeta = const VerificationMeta(
    'savedAt',
  );
  @override
  late final GeneratedColumn<int> savedAt = GeneratedColumn<int>(
    'saved_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    paperId,
    modeJson,
    currentSection,
    activeQuestion,
    activeReadingSubType,
    activeCarefulPassage,
    sectionOrderJson,
    sectionElapsedJson,
    sectionSubmittedJson,
    writingDraft,
    translationDraft,
    listeningAnswersJson,
    readingAnswersJson,
    eliminationsJson,
    flaggedQuestionsJson,
    revealedQuestionsJson,
    savedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'active_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ActiveSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('paper_id')) {
      context.handle(
        _paperIdMeta,
        paperId.isAcceptableOrUnknown(data['paper_id']!, _paperIdMeta),
      );
    } else if (isInserting) {
      context.missing(_paperIdMeta);
    }
    if (data.containsKey('mode_json')) {
      context.handle(
        _modeJsonMeta,
        modeJson.isAcceptableOrUnknown(data['mode_json']!, _modeJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_modeJsonMeta);
    }
    if (data.containsKey('current_section')) {
      context.handle(
        _currentSectionMeta,
        currentSection.isAcceptableOrUnknown(
          data['current_section']!,
          _currentSectionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currentSectionMeta);
    }
    if (data.containsKey('active_question')) {
      context.handle(
        _activeQuestionMeta,
        activeQuestion.isAcceptableOrUnknown(
          data['active_question']!,
          _activeQuestionMeta,
        ),
      );
    }
    if (data.containsKey('active_reading_sub_type')) {
      context.handle(
        _activeReadingSubTypeMeta,
        activeReadingSubType.isAcceptableOrUnknown(
          data['active_reading_sub_type']!,
          _activeReadingSubTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activeReadingSubTypeMeta);
    }
    if (data.containsKey('active_careful_passage')) {
      context.handle(
        _activeCarefulPassageMeta,
        activeCarefulPassage.isAcceptableOrUnknown(
          data['active_careful_passage']!,
          _activeCarefulPassageMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activeCarefulPassageMeta);
    }
    if (data.containsKey('section_order_json')) {
      context.handle(
        _sectionOrderJsonMeta,
        sectionOrderJson.isAcceptableOrUnknown(
          data['section_order_json']!,
          _sectionOrderJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sectionOrderJsonMeta);
    }
    if (data.containsKey('section_elapsed_json')) {
      context.handle(
        _sectionElapsedJsonMeta,
        sectionElapsedJson.isAcceptableOrUnknown(
          data['section_elapsed_json']!,
          _sectionElapsedJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sectionElapsedJsonMeta);
    }
    if (data.containsKey('section_submitted_json')) {
      context.handle(
        _sectionSubmittedJsonMeta,
        sectionSubmittedJson.isAcceptableOrUnknown(
          data['section_submitted_json']!,
          _sectionSubmittedJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sectionSubmittedJsonMeta);
    }
    if (data.containsKey('writing_draft')) {
      context.handle(
        _writingDraftMeta,
        writingDraft.isAcceptableOrUnknown(
          data['writing_draft']!,
          _writingDraftMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_writingDraftMeta);
    }
    if (data.containsKey('translation_draft')) {
      context.handle(
        _translationDraftMeta,
        translationDraft.isAcceptableOrUnknown(
          data['translation_draft']!,
          _translationDraftMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_translationDraftMeta);
    }
    if (data.containsKey('listening_answers_json')) {
      context.handle(
        _listeningAnswersJsonMeta,
        listeningAnswersJson.isAcceptableOrUnknown(
          data['listening_answers_json']!,
          _listeningAnswersJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_listeningAnswersJsonMeta);
    }
    if (data.containsKey('reading_answers_json')) {
      context.handle(
        _readingAnswersJsonMeta,
        readingAnswersJson.isAcceptableOrUnknown(
          data['reading_answers_json']!,
          _readingAnswersJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingAnswersJsonMeta);
    }
    if (data.containsKey('eliminations_json')) {
      context.handle(
        _eliminationsJsonMeta,
        eliminationsJson.isAcceptableOrUnknown(
          data['eliminations_json']!,
          _eliminationsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_eliminationsJsonMeta);
    }
    if (data.containsKey('flagged_questions_json')) {
      context.handle(
        _flaggedQuestionsJsonMeta,
        flaggedQuestionsJson.isAcceptableOrUnknown(
          data['flagged_questions_json']!,
          _flaggedQuestionsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_flaggedQuestionsJsonMeta);
    }
    if (data.containsKey('revealed_questions_json')) {
      context.handle(
        _revealedQuestionsJsonMeta,
        revealedQuestionsJson.isAcceptableOrUnknown(
          data['revealed_questions_json']!,
          _revealedQuestionsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_revealedQuestionsJsonMeta);
    }
    if (data.containsKey('saved_at')) {
      context.handle(
        _savedAtMeta,
        savedAt.isAcceptableOrUnknown(data['saved_at']!, _savedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_savedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {paperId};
  @override
  ActiveSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ActiveSession(
      paperId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_id'],
      )!,
      modeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode_json'],
      )!,
      currentSection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_section'],
      )!,
      activeQuestion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_question'],
      ),
      activeReadingSubType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_reading_sub_type'],
      )!,
      activeCarefulPassage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_careful_passage'],
      )!,
      sectionOrderJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_order_json'],
      )!,
      sectionElapsedJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_elapsed_json'],
      )!,
      sectionSubmittedJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_submitted_json'],
      )!,
      writingDraft: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}writing_draft'],
      )!,
      translationDraft: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}translation_draft'],
      )!,
      listeningAnswersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}listening_answers_json'],
      )!,
      readingAnswersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reading_answers_json'],
      )!,
      eliminationsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}eliminations_json'],
      )!,
      flaggedQuestionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}flagged_questions_json'],
      )!,
      revealedQuestionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}revealed_questions_json'],
      )!,
      savedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}saved_at'],
      )!,
    );
  }

  @override
  $ActiveSessionsTable createAlias(String alias) {
    return $ActiveSessionsTable(attachedDatabase, alias);
  }
}

class ActiveSession extends DataClass implements Insertable<ActiveSession> {
  final String paperId;
  final String modeJson;
  final String currentSection;
  final int? activeQuestion;
  final String activeReadingSubType;
  final int activeCarefulPassage;
  final String sectionOrderJson;
  final String sectionElapsedJson;
  final String sectionSubmittedJson;
  final String writingDraft;
  final String translationDraft;
  final String listeningAnswersJson;
  final String readingAnswersJson;
  final String eliminationsJson;
  final String flaggedQuestionsJson;
  final String revealedQuestionsJson;
  final int savedAt;
  const ActiveSession({
    required this.paperId,
    required this.modeJson,
    required this.currentSection,
    this.activeQuestion,
    required this.activeReadingSubType,
    required this.activeCarefulPassage,
    required this.sectionOrderJson,
    required this.sectionElapsedJson,
    required this.sectionSubmittedJson,
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswersJson,
    required this.readingAnswersJson,
    required this.eliminationsJson,
    required this.flaggedQuestionsJson,
    required this.revealedQuestionsJson,
    required this.savedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['paper_id'] = Variable<String>(paperId);
    map['mode_json'] = Variable<String>(modeJson);
    map['current_section'] = Variable<String>(currentSection);
    if (!nullToAbsent || activeQuestion != null) {
      map['active_question'] = Variable<int>(activeQuestion);
    }
    map['active_reading_sub_type'] = Variable<String>(activeReadingSubType);
    map['active_careful_passage'] = Variable<int>(activeCarefulPassage);
    map['section_order_json'] = Variable<String>(sectionOrderJson);
    map['section_elapsed_json'] = Variable<String>(sectionElapsedJson);
    map['section_submitted_json'] = Variable<String>(sectionSubmittedJson);
    map['writing_draft'] = Variable<String>(writingDraft);
    map['translation_draft'] = Variable<String>(translationDraft);
    map['listening_answers_json'] = Variable<String>(listeningAnswersJson);
    map['reading_answers_json'] = Variable<String>(readingAnswersJson);
    map['eliminations_json'] = Variable<String>(eliminationsJson);
    map['flagged_questions_json'] = Variable<String>(flaggedQuestionsJson);
    map['revealed_questions_json'] = Variable<String>(revealedQuestionsJson);
    map['saved_at'] = Variable<int>(savedAt);
    return map;
  }

  ActiveSessionsCompanion toCompanion(bool nullToAbsent) {
    return ActiveSessionsCompanion(
      paperId: Value(paperId),
      modeJson: Value(modeJson),
      currentSection: Value(currentSection),
      activeQuestion: activeQuestion == null && nullToAbsent
          ? const Value.absent()
          : Value(activeQuestion),
      activeReadingSubType: Value(activeReadingSubType),
      activeCarefulPassage: Value(activeCarefulPassage),
      sectionOrderJson: Value(sectionOrderJson),
      sectionElapsedJson: Value(sectionElapsedJson),
      sectionSubmittedJson: Value(sectionSubmittedJson),
      writingDraft: Value(writingDraft),
      translationDraft: Value(translationDraft),
      listeningAnswersJson: Value(listeningAnswersJson),
      readingAnswersJson: Value(readingAnswersJson),
      eliminationsJson: Value(eliminationsJson),
      flaggedQuestionsJson: Value(flaggedQuestionsJson),
      revealedQuestionsJson: Value(revealedQuestionsJson),
      savedAt: Value(savedAt),
    );
  }

  factory ActiveSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ActiveSession(
      paperId: serializer.fromJson<String>(json['paperId']),
      modeJson: serializer.fromJson<String>(json['modeJson']),
      currentSection: serializer.fromJson<String>(json['currentSection']),
      activeQuestion: serializer.fromJson<int?>(json['activeQuestion']),
      activeReadingSubType: serializer.fromJson<String>(
        json['activeReadingSubType'],
      ),
      activeCarefulPassage: serializer.fromJson<int>(
        json['activeCarefulPassage'],
      ),
      sectionOrderJson: serializer.fromJson<String>(json['sectionOrderJson']),
      sectionElapsedJson: serializer.fromJson<String>(
        json['sectionElapsedJson'],
      ),
      sectionSubmittedJson: serializer.fromJson<String>(
        json['sectionSubmittedJson'],
      ),
      writingDraft: serializer.fromJson<String>(json['writingDraft']),
      translationDraft: serializer.fromJson<String>(json['translationDraft']),
      listeningAnswersJson: serializer.fromJson<String>(
        json['listeningAnswersJson'],
      ),
      readingAnswersJson: serializer.fromJson<String>(
        json['readingAnswersJson'],
      ),
      eliminationsJson: serializer.fromJson<String>(json['eliminationsJson']),
      flaggedQuestionsJson: serializer.fromJson<String>(
        json['flaggedQuestionsJson'],
      ),
      revealedQuestionsJson: serializer.fromJson<String>(
        json['revealedQuestionsJson'],
      ),
      savedAt: serializer.fromJson<int>(json['savedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'paperId': serializer.toJson<String>(paperId),
      'modeJson': serializer.toJson<String>(modeJson),
      'currentSection': serializer.toJson<String>(currentSection),
      'activeQuestion': serializer.toJson<int?>(activeQuestion),
      'activeReadingSubType': serializer.toJson<String>(activeReadingSubType),
      'activeCarefulPassage': serializer.toJson<int>(activeCarefulPassage),
      'sectionOrderJson': serializer.toJson<String>(sectionOrderJson),
      'sectionElapsedJson': serializer.toJson<String>(sectionElapsedJson),
      'sectionSubmittedJson': serializer.toJson<String>(sectionSubmittedJson),
      'writingDraft': serializer.toJson<String>(writingDraft),
      'translationDraft': serializer.toJson<String>(translationDraft),
      'listeningAnswersJson': serializer.toJson<String>(listeningAnswersJson),
      'readingAnswersJson': serializer.toJson<String>(readingAnswersJson),
      'eliminationsJson': serializer.toJson<String>(eliminationsJson),
      'flaggedQuestionsJson': serializer.toJson<String>(flaggedQuestionsJson),
      'revealedQuestionsJson': serializer.toJson<String>(revealedQuestionsJson),
      'savedAt': serializer.toJson<int>(savedAt),
    };
  }

  ActiveSession copyWith({
    String? paperId,
    String? modeJson,
    String? currentSection,
    Value<int?> activeQuestion = const Value.absent(),
    String? activeReadingSubType,
    int? activeCarefulPassage,
    String? sectionOrderJson,
    String? sectionElapsedJson,
    String? sectionSubmittedJson,
    String? writingDraft,
    String? translationDraft,
    String? listeningAnswersJson,
    String? readingAnswersJson,
    String? eliminationsJson,
    String? flaggedQuestionsJson,
    String? revealedQuestionsJson,
    int? savedAt,
  }) => ActiveSession(
    paperId: paperId ?? this.paperId,
    modeJson: modeJson ?? this.modeJson,
    currentSection: currentSection ?? this.currentSection,
    activeQuestion: activeQuestion.present
        ? activeQuestion.value
        : this.activeQuestion,
    activeReadingSubType: activeReadingSubType ?? this.activeReadingSubType,
    activeCarefulPassage: activeCarefulPassage ?? this.activeCarefulPassage,
    sectionOrderJson: sectionOrderJson ?? this.sectionOrderJson,
    sectionElapsedJson: sectionElapsedJson ?? this.sectionElapsedJson,
    sectionSubmittedJson: sectionSubmittedJson ?? this.sectionSubmittedJson,
    writingDraft: writingDraft ?? this.writingDraft,
    translationDraft: translationDraft ?? this.translationDraft,
    listeningAnswersJson: listeningAnswersJson ?? this.listeningAnswersJson,
    readingAnswersJson: readingAnswersJson ?? this.readingAnswersJson,
    eliminationsJson: eliminationsJson ?? this.eliminationsJson,
    flaggedQuestionsJson: flaggedQuestionsJson ?? this.flaggedQuestionsJson,
    revealedQuestionsJson: revealedQuestionsJson ?? this.revealedQuestionsJson,
    savedAt: savedAt ?? this.savedAt,
  );
  ActiveSession copyWithCompanion(ActiveSessionsCompanion data) {
    return ActiveSession(
      paperId: data.paperId.present ? data.paperId.value : this.paperId,
      modeJson: data.modeJson.present ? data.modeJson.value : this.modeJson,
      currentSection: data.currentSection.present
          ? data.currentSection.value
          : this.currentSection,
      activeQuestion: data.activeQuestion.present
          ? data.activeQuestion.value
          : this.activeQuestion,
      activeReadingSubType: data.activeReadingSubType.present
          ? data.activeReadingSubType.value
          : this.activeReadingSubType,
      activeCarefulPassage: data.activeCarefulPassage.present
          ? data.activeCarefulPassage.value
          : this.activeCarefulPassage,
      sectionOrderJson: data.sectionOrderJson.present
          ? data.sectionOrderJson.value
          : this.sectionOrderJson,
      sectionElapsedJson: data.sectionElapsedJson.present
          ? data.sectionElapsedJson.value
          : this.sectionElapsedJson,
      sectionSubmittedJson: data.sectionSubmittedJson.present
          ? data.sectionSubmittedJson.value
          : this.sectionSubmittedJson,
      writingDraft: data.writingDraft.present
          ? data.writingDraft.value
          : this.writingDraft,
      translationDraft: data.translationDraft.present
          ? data.translationDraft.value
          : this.translationDraft,
      listeningAnswersJson: data.listeningAnswersJson.present
          ? data.listeningAnswersJson.value
          : this.listeningAnswersJson,
      readingAnswersJson: data.readingAnswersJson.present
          ? data.readingAnswersJson.value
          : this.readingAnswersJson,
      eliminationsJson: data.eliminationsJson.present
          ? data.eliminationsJson.value
          : this.eliminationsJson,
      flaggedQuestionsJson: data.flaggedQuestionsJson.present
          ? data.flaggedQuestionsJson.value
          : this.flaggedQuestionsJson,
      revealedQuestionsJson: data.revealedQuestionsJson.present
          ? data.revealedQuestionsJson.value
          : this.revealedQuestionsJson,
      savedAt: data.savedAt.present ? data.savedAt.value : this.savedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ActiveSession(')
          ..write('paperId: $paperId, ')
          ..write('modeJson: $modeJson, ')
          ..write('currentSection: $currentSection, ')
          ..write('activeQuestion: $activeQuestion, ')
          ..write('activeReadingSubType: $activeReadingSubType, ')
          ..write('activeCarefulPassage: $activeCarefulPassage, ')
          ..write('sectionOrderJson: $sectionOrderJson, ')
          ..write('sectionElapsedJson: $sectionElapsedJson, ')
          ..write('sectionSubmittedJson: $sectionSubmittedJson, ')
          ..write('writingDraft: $writingDraft, ')
          ..write('translationDraft: $translationDraft, ')
          ..write('listeningAnswersJson: $listeningAnswersJson, ')
          ..write('readingAnswersJson: $readingAnswersJson, ')
          ..write('eliminationsJson: $eliminationsJson, ')
          ..write('flaggedQuestionsJson: $flaggedQuestionsJson, ')
          ..write('revealedQuestionsJson: $revealedQuestionsJson, ')
          ..write('savedAt: $savedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    paperId,
    modeJson,
    currentSection,
    activeQuestion,
    activeReadingSubType,
    activeCarefulPassage,
    sectionOrderJson,
    sectionElapsedJson,
    sectionSubmittedJson,
    writingDraft,
    translationDraft,
    listeningAnswersJson,
    readingAnswersJson,
    eliminationsJson,
    flaggedQuestionsJson,
    revealedQuestionsJson,
    savedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActiveSession &&
          other.paperId == this.paperId &&
          other.modeJson == this.modeJson &&
          other.currentSection == this.currentSection &&
          other.activeQuestion == this.activeQuestion &&
          other.activeReadingSubType == this.activeReadingSubType &&
          other.activeCarefulPassage == this.activeCarefulPassage &&
          other.sectionOrderJson == this.sectionOrderJson &&
          other.sectionElapsedJson == this.sectionElapsedJson &&
          other.sectionSubmittedJson == this.sectionSubmittedJson &&
          other.writingDraft == this.writingDraft &&
          other.translationDraft == this.translationDraft &&
          other.listeningAnswersJson == this.listeningAnswersJson &&
          other.readingAnswersJson == this.readingAnswersJson &&
          other.eliminationsJson == this.eliminationsJson &&
          other.flaggedQuestionsJson == this.flaggedQuestionsJson &&
          other.revealedQuestionsJson == this.revealedQuestionsJson &&
          other.savedAt == this.savedAt);
}

class ActiveSessionsCompanion extends UpdateCompanion<ActiveSession> {
  final Value<String> paperId;
  final Value<String> modeJson;
  final Value<String> currentSection;
  final Value<int?> activeQuestion;
  final Value<String> activeReadingSubType;
  final Value<int> activeCarefulPassage;
  final Value<String> sectionOrderJson;
  final Value<String> sectionElapsedJson;
  final Value<String> sectionSubmittedJson;
  final Value<String> writingDraft;
  final Value<String> translationDraft;
  final Value<String> listeningAnswersJson;
  final Value<String> readingAnswersJson;
  final Value<String> eliminationsJson;
  final Value<String> flaggedQuestionsJson;
  final Value<String> revealedQuestionsJson;
  final Value<int> savedAt;
  final Value<int> rowid;
  const ActiveSessionsCompanion({
    this.paperId = const Value.absent(),
    this.modeJson = const Value.absent(),
    this.currentSection = const Value.absent(),
    this.activeQuestion = const Value.absent(),
    this.activeReadingSubType = const Value.absent(),
    this.activeCarefulPassage = const Value.absent(),
    this.sectionOrderJson = const Value.absent(),
    this.sectionElapsedJson = const Value.absent(),
    this.sectionSubmittedJson = const Value.absent(),
    this.writingDraft = const Value.absent(),
    this.translationDraft = const Value.absent(),
    this.listeningAnswersJson = const Value.absent(),
    this.readingAnswersJson = const Value.absent(),
    this.eliminationsJson = const Value.absent(),
    this.flaggedQuestionsJson = const Value.absent(),
    this.revealedQuestionsJson = const Value.absent(),
    this.savedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ActiveSessionsCompanion.insert({
    required String paperId,
    required String modeJson,
    required String currentSection,
    this.activeQuestion = const Value.absent(),
    required String activeReadingSubType,
    required int activeCarefulPassage,
    required String sectionOrderJson,
    required String sectionElapsedJson,
    required String sectionSubmittedJson,
    required String writingDraft,
    required String translationDraft,
    required String listeningAnswersJson,
    required String readingAnswersJson,
    required String eliminationsJson,
    required String flaggedQuestionsJson,
    required String revealedQuestionsJson,
    required int savedAt,
    this.rowid = const Value.absent(),
  }) : paperId = Value(paperId),
       modeJson = Value(modeJson),
       currentSection = Value(currentSection),
       activeReadingSubType = Value(activeReadingSubType),
       activeCarefulPassage = Value(activeCarefulPassage),
       sectionOrderJson = Value(sectionOrderJson),
       sectionElapsedJson = Value(sectionElapsedJson),
       sectionSubmittedJson = Value(sectionSubmittedJson),
       writingDraft = Value(writingDraft),
       translationDraft = Value(translationDraft),
       listeningAnswersJson = Value(listeningAnswersJson),
       readingAnswersJson = Value(readingAnswersJson),
       eliminationsJson = Value(eliminationsJson),
       flaggedQuestionsJson = Value(flaggedQuestionsJson),
       revealedQuestionsJson = Value(revealedQuestionsJson),
       savedAt = Value(savedAt);
  static Insertable<ActiveSession> custom({
    Expression<String>? paperId,
    Expression<String>? modeJson,
    Expression<String>? currentSection,
    Expression<int>? activeQuestion,
    Expression<String>? activeReadingSubType,
    Expression<int>? activeCarefulPassage,
    Expression<String>? sectionOrderJson,
    Expression<String>? sectionElapsedJson,
    Expression<String>? sectionSubmittedJson,
    Expression<String>? writingDraft,
    Expression<String>? translationDraft,
    Expression<String>? listeningAnswersJson,
    Expression<String>? readingAnswersJson,
    Expression<String>? eliminationsJson,
    Expression<String>? flaggedQuestionsJson,
    Expression<String>? revealedQuestionsJson,
    Expression<int>? savedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (paperId != null) 'paper_id': paperId,
      if (modeJson != null) 'mode_json': modeJson,
      if (currentSection != null) 'current_section': currentSection,
      if (activeQuestion != null) 'active_question': activeQuestion,
      if (activeReadingSubType != null)
        'active_reading_sub_type': activeReadingSubType,
      if (activeCarefulPassage != null)
        'active_careful_passage': activeCarefulPassage,
      if (sectionOrderJson != null) 'section_order_json': sectionOrderJson,
      if (sectionElapsedJson != null)
        'section_elapsed_json': sectionElapsedJson,
      if (sectionSubmittedJson != null)
        'section_submitted_json': sectionSubmittedJson,
      if (writingDraft != null) 'writing_draft': writingDraft,
      if (translationDraft != null) 'translation_draft': translationDraft,
      if (listeningAnswersJson != null)
        'listening_answers_json': listeningAnswersJson,
      if (readingAnswersJson != null)
        'reading_answers_json': readingAnswersJson,
      if (eliminationsJson != null) 'eliminations_json': eliminationsJson,
      if (flaggedQuestionsJson != null)
        'flagged_questions_json': flaggedQuestionsJson,
      if (revealedQuestionsJson != null)
        'revealed_questions_json': revealedQuestionsJson,
      if (savedAt != null) 'saved_at': savedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ActiveSessionsCompanion copyWith({
    Value<String>? paperId,
    Value<String>? modeJson,
    Value<String>? currentSection,
    Value<int?>? activeQuestion,
    Value<String>? activeReadingSubType,
    Value<int>? activeCarefulPassage,
    Value<String>? sectionOrderJson,
    Value<String>? sectionElapsedJson,
    Value<String>? sectionSubmittedJson,
    Value<String>? writingDraft,
    Value<String>? translationDraft,
    Value<String>? listeningAnswersJson,
    Value<String>? readingAnswersJson,
    Value<String>? eliminationsJson,
    Value<String>? flaggedQuestionsJson,
    Value<String>? revealedQuestionsJson,
    Value<int>? savedAt,
    Value<int>? rowid,
  }) {
    return ActiveSessionsCompanion(
      paperId: paperId ?? this.paperId,
      modeJson: modeJson ?? this.modeJson,
      currentSection: currentSection ?? this.currentSection,
      activeQuestion: activeQuestion ?? this.activeQuestion,
      activeReadingSubType: activeReadingSubType ?? this.activeReadingSubType,
      activeCarefulPassage: activeCarefulPassage ?? this.activeCarefulPassage,
      sectionOrderJson: sectionOrderJson ?? this.sectionOrderJson,
      sectionElapsedJson: sectionElapsedJson ?? this.sectionElapsedJson,
      sectionSubmittedJson: sectionSubmittedJson ?? this.sectionSubmittedJson,
      writingDraft: writingDraft ?? this.writingDraft,
      translationDraft: translationDraft ?? this.translationDraft,
      listeningAnswersJson: listeningAnswersJson ?? this.listeningAnswersJson,
      readingAnswersJson: readingAnswersJson ?? this.readingAnswersJson,
      eliminationsJson: eliminationsJson ?? this.eliminationsJson,
      flaggedQuestionsJson: flaggedQuestionsJson ?? this.flaggedQuestionsJson,
      revealedQuestionsJson:
          revealedQuestionsJson ?? this.revealedQuestionsJson,
      savedAt: savedAt ?? this.savedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (paperId.present) {
      map['paper_id'] = Variable<String>(paperId.value);
    }
    if (modeJson.present) {
      map['mode_json'] = Variable<String>(modeJson.value);
    }
    if (currentSection.present) {
      map['current_section'] = Variable<String>(currentSection.value);
    }
    if (activeQuestion.present) {
      map['active_question'] = Variable<int>(activeQuestion.value);
    }
    if (activeReadingSubType.present) {
      map['active_reading_sub_type'] = Variable<String>(
        activeReadingSubType.value,
      );
    }
    if (activeCarefulPassage.present) {
      map['active_careful_passage'] = Variable<int>(activeCarefulPassage.value);
    }
    if (sectionOrderJson.present) {
      map['section_order_json'] = Variable<String>(sectionOrderJson.value);
    }
    if (sectionElapsedJson.present) {
      map['section_elapsed_json'] = Variable<String>(sectionElapsedJson.value);
    }
    if (sectionSubmittedJson.present) {
      map['section_submitted_json'] = Variable<String>(
        sectionSubmittedJson.value,
      );
    }
    if (writingDraft.present) {
      map['writing_draft'] = Variable<String>(writingDraft.value);
    }
    if (translationDraft.present) {
      map['translation_draft'] = Variable<String>(translationDraft.value);
    }
    if (listeningAnswersJson.present) {
      map['listening_answers_json'] = Variable<String>(
        listeningAnswersJson.value,
      );
    }
    if (readingAnswersJson.present) {
      map['reading_answers_json'] = Variable<String>(readingAnswersJson.value);
    }
    if (eliminationsJson.present) {
      map['eliminations_json'] = Variable<String>(eliminationsJson.value);
    }
    if (flaggedQuestionsJson.present) {
      map['flagged_questions_json'] = Variable<String>(
        flaggedQuestionsJson.value,
      );
    }
    if (revealedQuestionsJson.present) {
      map['revealed_questions_json'] = Variable<String>(
        revealedQuestionsJson.value,
      );
    }
    if (savedAt.present) {
      map['saved_at'] = Variable<int>(savedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActiveSessionsCompanion(')
          ..write('paperId: $paperId, ')
          ..write('modeJson: $modeJson, ')
          ..write('currentSection: $currentSection, ')
          ..write('activeQuestion: $activeQuestion, ')
          ..write('activeReadingSubType: $activeReadingSubType, ')
          ..write('activeCarefulPassage: $activeCarefulPassage, ')
          ..write('sectionOrderJson: $sectionOrderJson, ')
          ..write('sectionElapsedJson: $sectionElapsedJson, ')
          ..write('sectionSubmittedJson: $sectionSubmittedJson, ')
          ..write('writingDraft: $writingDraft, ')
          ..write('translationDraft: $translationDraft, ')
          ..write('listeningAnswersJson: $listeningAnswersJson, ')
          ..write('readingAnswersJson: $readingAnswersJson, ')
          ..write('eliminationsJson: $eliminationsJson, ')
          ..write('flaggedQuestionsJson: $flaggedQuestionsJson, ')
          ..write('revealedQuestionsJson: $revealedQuestionsJson, ')
          ..write('savedAt: $savedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttemptsTable extends Attempts with TableInfo<$AttemptsTable, Attempt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttemptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paperIdMeta = const VerificationMeta(
    'paperId',
  );
  @override
  late final GeneratedColumn<String> paperId = GeneratedColumn<String>(
    'paper_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paperTitleMeta = const VerificationMeta(
    'paperTitle',
  );
  @override
  late final GeneratedColumn<String> paperTitle = GeneratedColumn<String>(
    'paper_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _submittedAtMeta = const VerificationMeta(
    'submittedAt',
  );
  @override
  late final GeneratedColumn<int> submittedAt = GeneratedColumn<int>(
    'submitted_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeJsonMeta = const VerificationMeta(
    'modeJson',
  );
  @override
  late final GeneratedColumn<String> modeJson = GeneratedColumn<String>(
    'mode_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resultJsonMeta = const VerificationMeta(
    'resultJson',
  );
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
    'result_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalElapsedMsMeta = const VerificationMeta(
    'totalElapsedMs',
  );
  @override
  late final GeneratedColumn<int> totalElapsedMs = GeneratedColumn<int>(
    'total_elapsed_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sectionElapsedJsonMeta =
      const VerificationMeta('sectionElapsedJson');
  @override
  late final GeneratedColumn<String> sectionElapsedJson =
      GeneratedColumn<String>(
        'section_elapsed_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant<String>(''),
      );
  static const VerificationMeta _writingDraftMeta = const VerificationMeta(
    'writingDraft',
  );
  @override
  late final GeneratedColumn<String> writingDraft = GeneratedColumn<String>(
    'writing_draft',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _translationDraftMeta = const VerificationMeta(
    'translationDraft',
  );
  @override
  late final GeneratedColumn<String> translationDraft = GeneratedColumn<String>(
    'translation_draft',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _listeningAnswersJsonMeta =
      const VerificationMeta('listeningAnswersJson');
  @override
  late final GeneratedColumn<String> listeningAnswersJson =
      GeneratedColumn<String>(
        'listening_answers_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _readingAnswersJsonMeta =
      const VerificationMeta('readingAnswersJson');
  @override
  late final GeneratedColumn<String> readingAnswersJson =
      GeneratedColumn<String>(
        'reading_answers_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _aiGradeJsonMeta = const VerificationMeta(
    'aiGradeJson',
  );
  @override
  late final GeneratedColumn<String> aiGradeJson = GeneratedColumn<String>(
    'ai_grade_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _aiReplyMeta = const VerificationMeta(
    'aiReply',
  );
  @override
  late final GeneratedColumn<String> aiReply = GeneratedColumn<String>(
    'ai_reply',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _examLevelMeta = const VerificationMeta(
    'examLevel',
  );
  @override
  late final GeneratedColumn<String> examLevel = GeneratedColumn<String>(
    'exam_level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant<String>('cet4'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    paperId,
    paperTitle,
    submittedAt,
    modeJson,
    resultJson,
    totalElapsedMs,
    sectionElapsedJson,
    writingDraft,
    translationDraft,
    listeningAnswersJson,
    readingAnswersJson,
    aiGradeJson,
    aiReply,
    examLevel,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attempts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Attempt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('paper_id')) {
      context.handle(
        _paperIdMeta,
        paperId.isAcceptableOrUnknown(data['paper_id']!, _paperIdMeta),
      );
    } else if (isInserting) {
      context.missing(_paperIdMeta);
    }
    if (data.containsKey('paper_title')) {
      context.handle(
        _paperTitleMeta,
        paperTitle.isAcceptableOrUnknown(data['paper_title']!, _paperTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_paperTitleMeta);
    }
    if (data.containsKey('submitted_at')) {
      context.handle(
        _submittedAtMeta,
        submittedAt.isAcceptableOrUnknown(
          data['submitted_at']!,
          _submittedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_submittedAtMeta);
    }
    if (data.containsKey('mode_json')) {
      context.handle(
        _modeJsonMeta,
        modeJson.isAcceptableOrUnknown(data['mode_json']!, _modeJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_modeJsonMeta);
    }
    if (data.containsKey('result_json')) {
      context.handle(
        _resultJsonMeta,
        resultJson.isAcceptableOrUnknown(data['result_json']!, _resultJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_resultJsonMeta);
    }
    if (data.containsKey('total_elapsed_ms')) {
      context.handle(
        _totalElapsedMsMeta,
        totalElapsedMs.isAcceptableOrUnknown(
          data['total_elapsed_ms']!,
          _totalElapsedMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalElapsedMsMeta);
    }
    if (data.containsKey('section_elapsed_json')) {
      context.handle(
        _sectionElapsedJsonMeta,
        sectionElapsedJson.isAcceptableOrUnknown(
          data['section_elapsed_json']!,
          _sectionElapsedJsonMeta,
        ),
      );
    }
    if (data.containsKey('writing_draft')) {
      context.handle(
        _writingDraftMeta,
        writingDraft.isAcceptableOrUnknown(
          data['writing_draft']!,
          _writingDraftMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_writingDraftMeta);
    }
    if (data.containsKey('translation_draft')) {
      context.handle(
        _translationDraftMeta,
        translationDraft.isAcceptableOrUnknown(
          data['translation_draft']!,
          _translationDraftMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_translationDraftMeta);
    }
    if (data.containsKey('listening_answers_json')) {
      context.handle(
        _listeningAnswersJsonMeta,
        listeningAnswersJson.isAcceptableOrUnknown(
          data['listening_answers_json']!,
          _listeningAnswersJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_listeningAnswersJsonMeta);
    }
    if (data.containsKey('reading_answers_json')) {
      context.handle(
        _readingAnswersJsonMeta,
        readingAnswersJson.isAcceptableOrUnknown(
          data['reading_answers_json']!,
          _readingAnswersJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingAnswersJsonMeta);
    }
    if (data.containsKey('ai_grade_json')) {
      context.handle(
        _aiGradeJsonMeta,
        aiGradeJson.isAcceptableOrUnknown(
          data['ai_grade_json']!,
          _aiGradeJsonMeta,
        ),
      );
    }
    if (data.containsKey('ai_reply')) {
      context.handle(
        _aiReplyMeta,
        aiReply.isAcceptableOrUnknown(data['ai_reply']!, _aiReplyMeta),
      );
    }
    if (data.containsKey('exam_level')) {
      context.handle(
        _examLevelMeta,
        examLevel.isAcceptableOrUnknown(data['exam_level']!, _examLevelMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Attempt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Attempt(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      paperId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_id'],
      )!,
      paperTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_title'],
      )!,
      submittedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}submitted_at'],
      )!,
      modeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode_json'],
      )!,
      resultJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}result_json'],
      )!,
      totalElapsedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_elapsed_ms'],
      )!,
      sectionElapsedJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_elapsed_json'],
      )!,
      writingDraft: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}writing_draft'],
      )!,
      translationDraft: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}translation_draft'],
      )!,
      listeningAnswersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}listening_answers_json'],
      )!,
      readingAnswersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reading_answers_json'],
      )!,
      aiGradeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ai_grade_json'],
      ),
      aiReply: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ai_reply'],
      ),
      examLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exam_level'],
      )!,
    );
  }

  @override
  $AttemptsTable createAlias(String alias) {
    return $AttemptsTable(attachedDatabase, alias);
  }
}

class Attempt extends DataClass implements Insertable<Attempt> {
  final String id;
  final String paperId;
  final String paperTitle;
  final int submittedAt;
  final String modeJson;
  final String resultJson;
  final int totalElapsedMs;
  final String sectionElapsedJson;
  final String writingDraft;
  final String translationDraft;
  final String listeningAnswersJson;
  final String readingAnswersJson;

  /// The AI grade the student pasted back, and the raw reply it came from.
  /// Both stay null until the paste-back step.
  final String? aiGradeJson;
  final String? aiReply;

  /// The exam level the attempt was sat at; rows older than v5 read CET-4.
  final String examLevel;
  const Attempt({
    required this.id,
    required this.paperId,
    required this.paperTitle,
    required this.submittedAt,
    required this.modeJson,
    required this.resultJson,
    required this.totalElapsedMs,
    required this.sectionElapsedJson,
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswersJson,
    required this.readingAnswersJson,
    this.aiGradeJson,
    this.aiReply,
    required this.examLevel,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['paper_id'] = Variable<String>(paperId);
    map['paper_title'] = Variable<String>(paperTitle);
    map['submitted_at'] = Variable<int>(submittedAt);
    map['mode_json'] = Variable<String>(modeJson);
    map['result_json'] = Variable<String>(resultJson);
    map['total_elapsed_ms'] = Variable<int>(totalElapsedMs);
    map['section_elapsed_json'] = Variable<String>(sectionElapsedJson);
    map['writing_draft'] = Variable<String>(writingDraft);
    map['translation_draft'] = Variable<String>(translationDraft);
    map['listening_answers_json'] = Variable<String>(listeningAnswersJson);
    map['reading_answers_json'] = Variable<String>(readingAnswersJson);
    if (!nullToAbsent || aiGradeJson != null) {
      map['ai_grade_json'] = Variable<String>(aiGradeJson);
    }
    if (!nullToAbsent || aiReply != null) {
      map['ai_reply'] = Variable<String>(aiReply);
    }
    map['exam_level'] = Variable<String>(examLevel);
    return map;
  }

  AttemptsCompanion toCompanion(bool nullToAbsent) {
    return AttemptsCompanion(
      id: Value(id),
      paperId: Value(paperId),
      paperTitle: Value(paperTitle),
      submittedAt: Value(submittedAt),
      modeJson: Value(modeJson),
      resultJson: Value(resultJson),
      totalElapsedMs: Value(totalElapsedMs),
      sectionElapsedJson: Value(sectionElapsedJson),
      writingDraft: Value(writingDraft),
      translationDraft: Value(translationDraft),
      listeningAnswersJson: Value(listeningAnswersJson),
      readingAnswersJson: Value(readingAnswersJson),
      aiGradeJson: aiGradeJson == null && nullToAbsent
          ? const Value.absent()
          : Value(aiGradeJson),
      aiReply: aiReply == null && nullToAbsent
          ? const Value.absent()
          : Value(aiReply),
      examLevel: Value(examLevel),
    );
  }

  factory Attempt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Attempt(
      id: serializer.fromJson<String>(json['id']),
      paperId: serializer.fromJson<String>(json['paperId']),
      paperTitle: serializer.fromJson<String>(json['paperTitle']),
      submittedAt: serializer.fromJson<int>(json['submittedAt']),
      modeJson: serializer.fromJson<String>(json['modeJson']),
      resultJson: serializer.fromJson<String>(json['resultJson']),
      totalElapsedMs: serializer.fromJson<int>(json['totalElapsedMs']),
      sectionElapsedJson: serializer.fromJson<String>(
        json['sectionElapsedJson'],
      ),
      writingDraft: serializer.fromJson<String>(json['writingDraft']),
      translationDraft: serializer.fromJson<String>(json['translationDraft']),
      listeningAnswersJson: serializer.fromJson<String>(
        json['listeningAnswersJson'],
      ),
      readingAnswersJson: serializer.fromJson<String>(
        json['readingAnswersJson'],
      ),
      aiGradeJson: serializer.fromJson<String?>(json['aiGradeJson']),
      aiReply: serializer.fromJson<String?>(json['aiReply']),
      examLevel: serializer.fromJson<String>(json['examLevel']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'paperId': serializer.toJson<String>(paperId),
      'paperTitle': serializer.toJson<String>(paperTitle),
      'submittedAt': serializer.toJson<int>(submittedAt),
      'modeJson': serializer.toJson<String>(modeJson),
      'resultJson': serializer.toJson<String>(resultJson),
      'totalElapsedMs': serializer.toJson<int>(totalElapsedMs),
      'sectionElapsedJson': serializer.toJson<String>(sectionElapsedJson),
      'writingDraft': serializer.toJson<String>(writingDraft),
      'translationDraft': serializer.toJson<String>(translationDraft),
      'listeningAnswersJson': serializer.toJson<String>(listeningAnswersJson),
      'readingAnswersJson': serializer.toJson<String>(readingAnswersJson),
      'aiGradeJson': serializer.toJson<String?>(aiGradeJson),
      'aiReply': serializer.toJson<String?>(aiReply),
      'examLevel': serializer.toJson<String>(examLevel),
    };
  }

  Attempt copyWith({
    String? id,
    String? paperId,
    String? paperTitle,
    int? submittedAt,
    String? modeJson,
    String? resultJson,
    int? totalElapsedMs,
    String? sectionElapsedJson,
    String? writingDraft,
    String? translationDraft,
    String? listeningAnswersJson,
    String? readingAnswersJson,
    Value<String?> aiGradeJson = const Value.absent(),
    Value<String?> aiReply = const Value.absent(),
    String? examLevel,
  }) => Attempt(
    id: id ?? this.id,
    paperId: paperId ?? this.paperId,
    paperTitle: paperTitle ?? this.paperTitle,
    submittedAt: submittedAt ?? this.submittedAt,
    modeJson: modeJson ?? this.modeJson,
    resultJson: resultJson ?? this.resultJson,
    totalElapsedMs: totalElapsedMs ?? this.totalElapsedMs,
    sectionElapsedJson: sectionElapsedJson ?? this.sectionElapsedJson,
    writingDraft: writingDraft ?? this.writingDraft,
    translationDraft: translationDraft ?? this.translationDraft,
    listeningAnswersJson: listeningAnswersJson ?? this.listeningAnswersJson,
    readingAnswersJson: readingAnswersJson ?? this.readingAnswersJson,
    aiGradeJson: aiGradeJson.present ? aiGradeJson.value : this.aiGradeJson,
    aiReply: aiReply.present ? aiReply.value : this.aiReply,
    examLevel: examLevel ?? this.examLevel,
  );
  Attempt copyWithCompanion(AttemptsCompanion data) {
    return Attempt(
      id: data.id.present ? data.id.value : this.id,
      paperId: data.paperId.present ? data.paperId.value : this.paperId,
      paperTitle: data.paperTitle.present
          ? data.paperTitle.value
          : this.paperTitle,
      submittedAt: data.submittedAt.present
          ? data.submittedAt.value
          : this.submittedAt,
      modeJson: data.modeJson.present ? data.modeJson.value : this.modeJson,
      resultJson: data.resultJson.present
          ? data.resultJson.value
          : this.resultJson,
      totalElapsedMs: data.totalElapsedMs.present
          ? data.totalElapsedMs.value
          : this.totalElapsedMs,
      sectionElapsedJson: data.sectionElapsedJson.present
          ? data.sectionElapsedJson.value
          : this.sectionElapsedJson,
      writingDraft: data.writingDraft.present
          ? data.writingDraft.value
          : this.writingDraft,
      translationDraft: data.translationDraft.present
          ? data.translationDraft.value
          : this.translationDraft,
      listeningAnswersJson: data.listeningAnswersJson.present
          ? data.listeningAnswersJson.value
          : this.listeningAnswersJson,
      readingAnswersJson: data.readingAnswersJson.present
          ? data.readingAnswersJson.value
          : this.readingAnswersJson,
      aiGradeJson: data.aiGradeJson.present
          ? data.aiGradeJson.value
          : this.aiGradeJson,
      aiReply: data.aiReply.present ? data.aiReply.value : this.aiReply,
      examLevel: data.examLevel.present ? data.examLevel.value : this.examLevel,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Attempt(')
          ..write('id: $id, ')
          ..write('paperId: $paperId, ')
          ..write('paperTitle: $paperTitle, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('modeJson: $modeJson, ')
          ..write('resultJson: $resultJson, ')
          ..write('totalElapsedMs: $totalElapsedMs, ')
          ..write('sectionElapsedJson: $sectionElapsedJson, ')
          ..write('writingDraft: $writingDraft, ')
          ..write('translationDraft: $translationDraft, ')
          ..write('listeningAnswersJson: $listeningAnswersJson, ')
          ..write('readingAnswersJson: $readingAnswersJson, ')
          ..write('aiGradeJson: $aiGradeJson, ')
          ..write('aiReply: $aiReply, ')
          ..write('examLevel: $examLevel')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    paperId,
    paperTitle,
    submittedAt,
    modeJson,
    resultJson,
    totalElapsedMs,
    sectionElapsedJson,
    writingDraft,
    translationDraft,
    listeningAnswersJson,
    readingAnswersJson,
    aiGradeJson,
    aiReply,
    examLevel,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Attempt &&
          other.id == this.id &&
          other.paperId == this.paperId &&
          other.paperTitle == this.paperTitle &&
          other.submittedAt == this.submittedAt &&
          other.modeJson == this.modeJson &&
          other.resultJson == this.resultJson &&
          other.totalElapsedMs == this.totalElapsedMs &&
          other.sectionElapsedJson == this.sectionElapsedJson &&
          other.writingDraft == this.writingDraft &&
          other.translationDraft == this.translationDraft &&
          other.listeningAnswersJson == this.listeningAnswersJson &&
          other.readingAnswersJson == this.readingAnswersJson &&
          other.aiGradeJson == this.aiGradeJson &&
          other.aiReply == this.aiReply &&
          other.examLevel == this.examLevel);
}

class AttemptsCompanion extends UpdateCompanion<Attempt> {
  final Value<String> id;
  final Value<String> paperId;
  final Value<String> paperTitle;
  final Value<int> submittedAt;
  final Value<String> modeJson;
  final Value<String> resultJson;
  final Value<int> totalElapsedMs;
  final Value<String> sectionElapsedJson;
  final Value<String> writingDraft;
  final Value<String> translationDraft;
  final Value<String> listeningAnswersJson;
  final Value<String> readingAnswersJson;
  final Value<String?> aiGradeJson;
  final Value<String?> aiReply;
  final Value<String> examLevel;
  final Value<int> rowid;
  const AttemptsCompanion({
    this.id = const Value.absent(),
    this.paperId = const Value.absent(),
    this.paperTitle = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.modeJson = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.totalElapsedMs = const Value.absent(),
    this.sectionElapsedJson = const Value.absent(),
    this.writingDraft = const Value.absent(),
    this.translationDraft = const Value.absent(),
    this.listeningAnswersJson = const Value.absent(),
    this.readingAnswersJson = const Value.absent(),
    this.aiGradeJson = const Value.absent(),
    this.aiReply = const Value.absent(),
    this.examLevel = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttemptsCompanion.insert({
    required String id,
    required String paperId,
    required String paperTitle,
    required int submittedAt,
    required String modeJson,
    required String resultJson,
    required int totalElapsedMs,
    this.sectionElapsedJson = const Value.absent(),
    required String writingDraft,
    required String translationDraft,
    required String listeningAnswersJson,
    required String readingAnswersJson,
    this.aiGradeJson = const Value.absent(),
    this.aiReply = const Value.absent(),
    this.examLevel = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       paperId = Value(paperId),
       paperTitle = Value(paperTitle),
       submittedAt = Value(submittedAt),
       modeJson = Value(modeJson),
       resultJson = Value(resultJson),
       totalElapsedMs = Value(totalElapsedMs),
       writingDraft = Value(writingDraft),
       translationDraft = Value(translationDraft),
       listeningAnswersJson = Value(listeningAnswersJson),
       readingAnswersJson = Value(readingAnswersJson);
  static Insertable<Attempt> custom({
    Expression<String>? id,
    Expression<String>? paperId,
    Expression<String>? paperTitle,
    Expression<int>? submittedAt,
    Expression<String>? modeJson,
    Expression<String>? resultJson,
    Expression<int>? totalElapsedMs,
    Expression<String>? sectionElapsedJson,
    Expression<String>? writingDraft,
    Expression<String>? translationDraft,
    Expression<String>? listeningAnswersJson,
    Expression<String>? readingAnswersJson,
    Expression<String>? aiGradeJson,
    Expression<String>? aiReply,
    Expression<String>? examLevel,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (paperId != null) 'paper_id': paperId,
      if (paperTitle != null) 'paper_title': paperTitle,
      if (submittedAt != null) 'submitted_at': submittedAt,
      if (modeJson != null) 'mode_json': modeJson,
      if (resultJson != null) 'result_json': resultJson,
      if (totalElapsedMs != null) 'total_elapsed_ms': totalElapsedMs,
      if (sectionElapsedJson != null)
        'section_elapsed_json': sectionElapsedJson,
      if (writingDraft != null) 'writing_draft': writingDraft,
      if (translationDraft != null) 'translation_draft': translationDraft,
      if (listeningAnswersJson != null)
        'listening_answers_json': listeningAnswersJson,
      if (readingAnswersJson != null)
        'reading_answers_json': readingAnswersJson,
      if (aiGradeJson != null) 'ai_grade_json': aiGradeJson,
      if (aiReply != null) 'ai_reply': aiReply,
      if (examLevel != null) 'exam_level': examLevel,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttemptsCompanion copyWith({
    Value<String>? id,
    Value<String>? paperId,
    Value<String>? paperTitle,
    Value<int>? submittedAt,
    Value<String>? modeJson,
    Value<String>? resultJson,
    Value<int>? totalElapsedMs,
    Value<String>? sectionElapsedJson,
    Value<String>? writingDraft,
    Value<String>? translationDraft,
    Value<String>? listeningAnswersJson,
    Value<String>? readingAnswersJson,
    Value<String?>? aiGradeJson,
    Value<String?>? aiReply,
    Value<String>? examLevel,
    Value<int>? rowid,
  }) {
    return AttemptsCompanion(
      id: id ?? this.id,
      paperId: paperId ?? this.paperId,
      paperTitle: paperTitle ?? this.paperTitle,
      submittedAt: submittedAt ?? this.submittedAt,
      modeJson: modeJson ?? this.modeJson,
      resultJson: resultJson ?? this.resultJson,
      totalElapsedMs: totalElapsedMs ?? this.totalElapsedMs,
      sectionElapsedJson: sectionElapsedJson ?? this.sectionElapsedJson,
      writingDraft: writingDraft ?? this.writingDraft,
      translationDraft: translationDraft ?? this.translationDraft,
      listeningAnswersJson: listeningAnswersJson ?? this.listeningAnswersJson,
      readingAnswersJson: readingAnswersJson ?? this.readingAnswersJson,
      aiGradeJson: aiGradeJson ?? this.aiGradeJson,
      aiReply: aiReply ?? this.aiReply,
      examLevel: examLevel ?? this.examLevel,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (paperId.present) {
      map['paper_id'] = Variable<String>(paperId.value);
    }
    if (paperTitle.present) {
      map['paper_title'] = Variable<String>(paperTitle.value);
    }
    if (submittedAt.present) {
      map['submitted_at'] = Variable<int>(submittedAt.value);
    }
    if (modeJson.present) {
      map['mode_json'] = Variable<String>(modeJson.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (totalElapsedMs.present) {
      map['total_elapsed_ms'] = Variable<int>(totalElapsedMs.value);
    }
    if (sectionElapsedJson.present) {
      map['section_elapsed_json'] = Variable<String>(sectionElapsedJson.value);
    }
    if (writingDraft.present) {
      map['writing_draft'] = Variable<String>(writingDraft.value);
    }
    if (translationDraft.present) {
      map['translation_draft'] = Variable<String>(translationDraft.value);
    }
    if (listeningAnswersJson.present) {
      map['listening_answers_json'] = Variable<String>(
        listeningAnswersJson.value,
      );
    }
    if (readingAnswersJson.present) {
      map['reading_answers_json'] = Variable<String>(readingAnswersJson.value);
    }
    if (aiGradeJson.present) {
      map['ai_grade_json'] = Variable<String>(aiGradeJson.value);
    }
    if (aiReply.present) {
      map['ai_reply'] = Variable<String>(aiReply.value);
    }
    if (examLevel.present) {
      map['exam_level'] = Variable<String>(examLevel.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttemptsCompanion(')
          ..write('id: $id, ')
          ..write('paperId: $paperId, ')
          ..write('paperTitle: $paperTitle, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('modeJson: $modeJson, ')
          ..write('resultJson: $resultJson, ')
          ..write('totalElapsedMs: $totalElapsedMs, ')
          ..write('sectionElapsedJson: $sectionElapsedJson, ')
          ..write('writingDraft: $writingDraft, ')
          ..write('translationDraft: $translationDraft, ')
          ..write('listeningAnswersJson: $listeningAnswersJson, ')
          ..write('readingAnswersJson: $readingAnswersJson, ')
          ..write('aiGradeJson: $aiGradeJson, ')
          ..write('aiReply: $aiReply, ')
          ..write('examLevel: $examLevel, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MistakesTable extends Mistakes with TableInfo<$MistakesTable, Mistake> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MistakesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paperIdMeta = const VerificationMeta(
    'paperId',
  );
  @override
  late final GeneratedColumn<String> paperId = GeneratedColumn<String>(
    'paper_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sectionMeta = const VerificationMeta(
    'section',
  );
  @override
  late final GeneratedColumn<String> section = GeneratedColumn<String>(
    'section',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionNumMeta = const VerificationMeta(
    'questionNum',
  );
  @override
  late final GeneratedColumn<int> questionNum = GeneratedColumn<int>(
    'question_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userAnswerMeta = const VerificationMeta(
    'userAnswer',
  );
  @override
  late final GeneratedColumn<String> userAnswer = GeneratedColumn<String>(
    'user_answer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _correctAnswerMeta = const VerificationMeta(
    'correctAnswer',
  );
  @override
  late final GeneratedColumn<String> correctAnswer = GeneratedColumn<String>(
    'correct_answer',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordedAtMeta = const VerificationMeta(
    'recordedAt',
  );
  @override
  late final GeneratedColumn<int> recordedAt = GeneratedColumn<int>(
    'recorded_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wrongCountMeta = const VerificationMeta(
    'wrongCount',
  );
  @override
  late final GeneratedColumn<int> wrongCount = GeneratedColumn<int>(
    'wrong_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _masteredMeta = const VerificationMeta(
    'mastered',
  );
  @override
  late final GeneratedColumn<bool> mastered = GeneratedColumn<bool>(
    'mastered',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mastered" IN (0, 1))',
    ),
  );
  static const VerificationMeta _examLevelMeta = const VerificationMeta(
    'examLevel',
  );
  @override
  late final GeneratedColumn<String> examLevel = GeneratedColumn<String>(
    'exam_level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant<String>('cet4'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    paperId,
    section,
    questionNum,
    userAnswer,
    correctAnswer,
    recordedAt,
    wrongCount,
    mastered,
    examLevel,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'mistakes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Mistake> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('paper_id')) {
      context.handle(
        _paperIdMeta,
        paperId.isAcceptableOrUnknown(data['paper_id']!, _paperIdMeta),
      );
    } else if (isInserting) {
      context.missing(_paperIdMeta);
    }
    if (data.containsKey('section')) {
      context.handle(
        _sectionMeta,
        section.isAcceptableOrUnknown(data['section']!, _sectionMeta),
      );
    } else if (isInserting) {
      context.missing(_sectionMeta);
    }
    if (data.containsKey('question_num')) {
      context.handle(
        _questionNumMeta,
        questionNum.isAcceptableOrUnknown(
          data['question_num']!,
          _questionNumMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionNumMeta);
    }
    if (data.containsKey('user_answer')) {
      context.handle(
        _userAnswerMeta,
        userAnswer.isAcceptableOrUnknown(data['user_answer']!, _userAnswerMeta),
      );
    }
    if (data.containsKey('correct_answer')) {
      context.handle(
        _correctAnswerMeta,
        correctAnswer.isAcceptableOrUnknown(
          data['correct_answer']!,
          _correctAnswerMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_correctAnswerMeta);
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
        _recordedAtMeta,
        recordedAt.isAcceptableOrUnknown(data['recorded_at']!, _recordedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMeta);
    }
    if (data.containsKey('wrong_count')) {
      context.handle(
        _wrongCountMeta,
        wrongCount.isAcceptableOrUnknown(data['wrong_count']!, _wrongCountMeta),
      );
    } else if (isInserting) {
      context.missing(_wrongCountMeta);
    }
    if (data.containsKey('mastered')) {
      context.handle(
        _masteredMeta,
        mastered.isAcceptableOrUnknown(data['mastered']!, _masteredMeta),
      );
    } else if (isInserting) {
      context.missing(_masteredMeta);
    }
    if (data.containsKey('exam_level')) {
      context.handle(
        _examLevelMeta,
        examLevel.isAcceptableOrUnknown(data['exam_level']!, _examLevelMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Mistake map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Mistake(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      paperId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_id'],
      )!,
      section: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section'],
      )!,
      questionNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}question_num'],
      )!,
      userAnswer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_answer'],
      ),
      correctAnswer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}correct_answer'],
      )!,
      recordedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recorded_at'],
      )!,
      wrongCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wrong_count'],
      )!,
      mastered: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mastered'],
      )!,
      examLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exam_level'],
      )!,
    );
  }

  @override
  $MistakesTable createAlias(String alias) {
    return $MistakesTable(attachedDatabase, alias);
  }
}

class Mistake extends DataClass implements Insertable<Mistake> {
  final String id;
  final String paperId;
  final String section;
  final int questionNum;
  final String? userAnswer;
  final String correctAnswer;
  final int recordedAt;
  final int wrongCount;
  final bool mastered;

  /// The exam level the mistake was made at; rows older than v5 read CET-4.
  final String examLevel;
  const Mistake({
    required this.id,
    required this.paperId,
    required this.section,
    required this.questionNum,
    this.userAnswer,
    required this.correctAnswer,
    required this.recordedAt,
    required this.wrongCount,
    required this.mastered,
    required this.examLevel,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['paper_id'] = Variable<String>(paperId);
    map['section'] = Variable<String>(section);
    map['question_num'] = Variable<int>(questionNum);
    if (!nullToAbsent || userAnswer != null) {
      map['user_answer'] = Variable<String>(userAnswer);
    }
    map['correct_answer'] = Variable<String>(correctAnswer);
    map['recorded_at'] = Variable<int>(recordedAt);
    map['wrong_count'] = Variable<int>(wrongCount);
    map['mastered'] = Variable<bool>(mastered);
    map['exam_level'] = Variable<String>(examLevel);
    return map;
  }

  MistakesCompanion toCompanion(bool nullToAbsent) {
    return MistakesCompanion(
      id: Value(id),
      paperId: Value(paperId),
      section: Value(section),
      questionNum: Value(questionNum),
      userAnswer: userAnswer == null && nullToAbsent
          ? const Value.absent()
          : Value(userAnswer),
      correctAnswer: Value(correctAnswer),
      recordedAt: Value(recordedAt),
      wrongCount: Value(wrongCount),
      mastered: Value(mastered),
      examLevel: Value(examLevel),
    );
  }

  factory Mistake.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Mistake(
      id: serializer.fromJson<String>(json['id']),
      paperId: serializer.fromJson<String>(json['paperId']),
      section: serializer.fromJson<String>(json['section']),
      questionNum: serializer.fromJson<int>(json['questionNum']),
      userAnswer: serializer.fromJson<String?>(json['userAnswer']),
      correctAnswer: serializer.fromJson<String>(json['correctAnswer']),
      recordedAt: serializer.fromJson<int>(json['recordedAt']),
      wrongCount: serializer.fromJson<int>(json['wrongCount']),
      mastered: serializer.fromJson<bool>(json['mastered']),
      examLevel: serializer.fromJson<String>(json['examLevel']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'paperId': serializer.toJson<String>(paperId),
      'section': serializer.toJson<String>(section),
      'questionNum': serializer.toJson<int>(questionNum),
      'userAnswer': serializer.toJson<String?>(userAnswer),
      'correctAnswer': serializer.toJson<String>(correctAnswer),
      'recordedAt': serializer.toJson<int>(recordedAt),
      'wrongCount': serializer.toJson<int>(wrongCount),
      'mastered': serializer.toJson<bool>(mastered),
      'examLevel': serializer.toJson<String>(examLevel),
    };
  }

  Mistake copyWith({
    String? id,
    String? paperId,
    String? section,
    int? questionNum,
    Value<String?> userAnswer = const Value.absent(),
    String? correctAnswer,
    int? recordedAt,
    int? wrongCount,
    bool? mastered,
    String? examLevel,
  }) => Mistake(
    id: id ?? this.id,
    paperId: paperId ?? this.paperId,
    section: section ?? this.section,
    questionNum: questionNum ?? this.questionNum,
    userAnswer: userAnswer.present ? userAnswer.value : this.userAnswer,
    correctAnswer: correctAnswer ?? this.correctAnswer,
    recordedAt: recordedAt ?? this.recordedAt,
    wrongCount: wrongCount ?? this.wrongCount,
    mastered: mastered ?? this.mastered,
    examLevel: examLevel ?? this.examLevel,
  );
  Mistake copyWithCompanion(MistakesCompanion data) {
    return Mistake(
      id: data.id.present ? data.id.value : this.id,
      paperId: data.paperId.present ? data.paperId.value : this.paperId,
      section: data.section.present ? data.section.value : this.section,
      questionNum: data.questionNum.present
          ? data.questionNum.value
          : this.questionNum,
      userAnswer: data.userAnswer.present
          ? data.userAnswer.value
          : this.userAnswer,
      correctAnswer: data.correctAnswer.present
          ? data.correctAnswer.value
          : this.correctAnswer,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
      wrongCount: data.wrongCount.present
          ? data.wrongCount.value
          : this.wrongCount,
      mastered: data.mastered.present ? data.mastered.value : this.mastered,
      examLevel: data.examLevel.present ? data.examLevel.value : this.examLevel,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Mistake(')
          ..write('id: $id, ')
          ..write('paperId: $paperId, ')
          ..write('section: $section, ')
          ..write('questionNum: $questionNum, ')
          ..write('userAnswer: $userAnswer, ')
          ..write('correctAnswer: $correctAnswer, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('wrongCount: $wrongCount, ')
          ..write('mastered: $mastered, ')
          ..write('examLevel: $examLevel')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    paperId,
    section,
    questionNum,
    userAnswer,
    correctAnswer,
    recordedAt,
    wrongCount,
    mastered,
    examLevel,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Mistake &&
          other.id == this.id &&
          other.paperId == this.paperId &&
          other.section == this.section &&
          other.questionNum == this.questionNum &&
          other.userAnswer == this.userAnswer &&
          other.correctAnswer == this.correctAnswer &&
          other.recordedAt == this.recordedAt &&
          other.wrongCount == this.wrongCount &&
          other.mastered == this.mastered &&
          other.examLevel == this.examLevel);
}

class MistakesCompanion extends UpdateCompanion<Mistake> {
  final Value<String> id;
  final Value<String> paperId;
  final Value<String> section;
  final Value<int> questionNum;
  final Value<String?> userAnswer;
  final Value<String> correctAnswer;
  final Value<int> recordedAt;
  final Value<int> wrongCount;
  final Value<bool> mastered;
  final Value<String> examLevel;
  final Value<int> rowid;
  const MistakesCompanion({
    this.id = const Value.absent(),
    this.paperId = const Value.absent(),
    this.section = const Value.absent(),
    this.questionNum = const Value.absent(),
    this.userAnswer = const Value.absent(),
    this.correctAnswer = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.wrongCount = const Value.absent(),
    this.mastered = const Value.absent(),
    this.examLevel = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MistakesCompanion.insert({
    required String id,
    required String paperId,
    required String section,
    required int questionNum,
    this.userAnswer = const Value.absent(),
    required String correctAnswer,
    required int recordedAt,
    required int wrongCount,
    required bool mastered,
    this.examLevel = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       paperId = Value(paperId),
       section = Value(section),
       questionNum = Value(questionNum),
       correctAnswer = Value(correctAnswer),
       recordedAt = Value(recordedAt),
       wrongCount = Value(wrongCount),
       mastered = Value(mastered);
  static Insertable<Mistake> custom({
    Expression<String>? id,
    Expression<String>? paperId,
    Expression<String>? section,
    Expression<int>? questionNum,
    Expression<String>? userAnswer,
    Expression<String>? correctAnswer,
    Expression<int>? recordedAt,
    Expression<int>? wrongCount,
    Expression<bool>? mastered,
    Expression<String>? examLevel,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (paperId != null) 'paper_id': paperId,
      if (section != null) 'section': section,
      if (questionNum != null) 'question_num': questionNum,
      if (userAnswer != null) 'user_answer': userAnswer,
      if (correctAnswer != null) 'correct_answer': correctAnswer,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (wrongCount != null) 'wrong_count': wrongCount,
      if (mastered != null) 'mastered': mastered,
      if (examLevel != null) 'exam_level': examLevel,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MistakesCompanion copyWith({
    Value<String>? id,
    Value<String>? paperId,
    Value<String>? section,
    Value<int>? questionNum,
    Value<String?>? userAnswer,
    Value<String>? correctAnswer,
    Value<int>? recordedAt,
    Value<int>? wrongCount,
    Value<bool>? mastered,
    Value<String>? examLevel,
    Value<int>? rowid,
  }) {
    return MistakesCompanion(
      id: id ?? this.id,
      paperId: paperId ?? this.paperId,
      section: section ?? this.section,
      questionNum: questionNum ?? this.questionNum,
      userAnswer: userAnswer ?? this.userAnswer,
      correctAnswer: correctAnswer ?? this.correctAnswer,
      recordedAt: recordedAt ?? this.recordedAt,
      wrongCount: wrongCount ?? this.wrongCount,
      mastered: mastered ?? this.mastered,
      examLevel: examLevel ?? this.examLevel,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (paperId.present) {
      map['paper_id'] = Variable<String>(paperId.value);
    }
    if (section.present) {
      map['section'] = Variable<String>(section.value);
    }
    if (questionNum.present) {
      map['question_num'] = Variable<int>(questionNum.value);
    }
    if (userAnswer.present) {
      map['user_answer'] = Variable<String>(userAnswer.value);
    }
    if (correctAnswer.present) {
      map['correct_answer'] = Variable<String>(correctAnswer.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<int>(recordedAt.value);
    }
    if (wrongCount.present) {
      map['wrong_count'] = Variable<int>(wrongCount.value);
    }
    if (mastered.present) {
      map['mastered'] = Variable<bool>(mastered.value);
    }
    if (examLevel.present) {
      map['exam_level'] = Variable<String>(examLevel.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MistakesCompanion(')
          ..write('id: $id, ')
          ..write('paperId: $paperId, ')
          ..write('section: $section, ')
          ..write('questionNum: $questionNum, ')
          ..write('userAnswer: $userAnswer, ')
          ..write('correctAnswer: $correctAnswer, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('wrongCount: $wrongCount, ')
          ..write('mastered: $mastered, ')
          ..write('examLevel: $examLevel, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserKeysTable extends UserKeys with TableInfo<$UserKeysTable, UserKey> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserKeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _paperIdMeta = const VerificationMeta(
    'paperId',
  );
  @override
  late final GeneratedColumn<String> paperId = GeneratedColumn<String>(
    'paper_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionNumMeta = const VerificationMeta(
    'questionNum',
  );
  @override
  late final GeneratedColumn<int> questionNum = GeneratedColumn<int>(
    'question_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _answerKeyMeta = const VerificationMeta(
    'answerKey',
  );
  @override
  late final GeneratedColumn<String> answerKey = GeneratedColumn<String>(
    'answer_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [paperId, questionNum, answerKey];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_keys';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserKey> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('paper_id')) {
      context.handle(
        _paperIdMeta,
        paperId.isAcceptableOrUnknown(data['paper_id']!, _paperIdMeta),
      );
    } else if (isInserting) {
      context.missing(_paperIdMeta);
    }
    if (data.containsKey('question_num')) {
      context.handle(
        _questionNumMeta,
        questionNum.isAcceptableOrUnknown(
          data['question_num']!,
          _questionNumMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionNumMeta);
    }
    if (data.containsKey('answer_key')) {
      context.handle(
        _answerKeyMeta,
        answerKey.isAcceptableOrUnknown(data['answer_key']!, _answerKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_answerKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {paperId, questionNum};
  @override
  UserKey map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserKey(
      paperId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_id'],
      )!,
      questionNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}question_num'],
      )!,
      answerKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}answer_key'],
      )!,
    );
  }

  @override
  $UserKeysTable createAlias(String alias) {
    return $UserKeysTable(attachedDatabase, alias);
  }
}

class UserKey extends DataClass implements Insertable<UserKey> {
  final String paperId;
  final int questionNum;
  final String answerKey;
  const UserKey({
    required this.paperId,
    required this.questionNum,
    required this.answerKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['paper_id'] = Variable<String>(paperId);
    map['question_num'] = Variable<int>(questionNum);
    map['answer_key'] = Variable<String>(answerKey);
    return map;
  }

  UserKeysCompanion toCompanion(bool nullToAbsent) {
    return UserKeysCompanion(
      paperId: Value(paperId),
      questionNum: Value(questionNum),
      answerKey: Value(answerKey),
    );
  }

  factory UserKey.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserKey(
      paperId: serializer.fromJson<String>(json['paperId']),
      questionNum: serializer.fromJson<int>(json['questionNum']),
      answerKey: serializer.fromJson<String>(json['answerKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'paperId': serializer.toJson<String>(paperId),
      'questionNum': serializer.toJson<int>(questionNum),
      'answerKey': serializer.toJson<String>(answerKey),
    };
  }

  UserKey copyWith({String? paperId, int? questionNum, String? answerKey}) =>
      UserKey(
        paperId: paperId ?? this.paperId,
        questionNum: questionNum ?? this.questionNum,
        answerKey: answerKey ?? this.answerKey,
      );
  UserKey copyWithCompanion(UserKeysCompanion data) {
    return UserKey(
      paperId: data.paperId.present ? data.paperId.value : this.paperId,
      questionNum: data.questionNum.present
          ? data.questionNum.value
          : this.questionNum,
      answerKey: data.answerKey.present ? data.answerKey.value : this.answerKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserKey(')
          ..write('paperId: $paperId, ')
          ..write('questionNum: $questionNum, ')
          ..write('answerKey: $answerKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(paperId, questionNum, answerKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserKey &&
          other.paperId == this.paperId &&
          other.questionNum == this.questionNum &&
          other.answerKey == this.answerKey);
}

class UserKeysCompanion extends UpdateCompanion<UserKey> {
  final Value<String> paperId;
  final Value<int> questionNum;
  final Value<String> answerKey;
  final Value<int> rowid;
  const UserKeysCompanion({
    this.paperId = const Value.absent(),
    this.questionNum = const Value.absent(),
    this.answerKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserKeysCompanion.insert({
    required String paperId,
    required int questionNum,
    required String answerKey,
    this.rowid = const Value.absent(),
  }) : paperId = Value(paperId),
       questionNum = Value(questionNum),
       answerKey = Value(answerKey);
  static Insertable<UserKey> custom({
    Expression<String>? paperId,
    Expression<int>? questionNum,
    Expression<String>? answerKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (paperId != null) 'paper_id': paperId,
      if (questionNum != null) 'question_num': questionNum,
      if (answerKey != null) 'answer_key': answerKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserKeysCompanion copyWith({
    Value<String>? paperId,
    Value<int>? questionNum,
    Value<String>? answerKey,
    Value<int>? rowid,
  }) {
    return UserKeysCompanion(
      paperId: paperId ?? this.paperId,
      questionNum: questionNum ?? this.questionNum,
      answerKey: answerKey ?? this.answerKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (paperId.present) {
      map['paper_id'] = Variable<String>(paperId.value);
    }
    if (questionNum.present) {
      map['question_num'] = Variable<int>(questionNum.value);
    }
    if (answerKey.present) {
      map['answer_key'] = Variable<String>(answerKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserKeysCompanion(')
          ..write('paperId: $paperId, ')
          ..write('questionNum: $questionNum, ')
          ..write('answerKey: $answerKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PreferencesTable extends Preferences
    with TableInfo<$PreferencesTable, Preference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _darkModeMeta = const VerificationMeta(
    'darkMode',
  );
  @override
  late final GeneratedColumn<bool> darkMode = GeneratedColumn<bool>(
    'dark_mode',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dark_mode" IN (0, 1))',
    ),
  );
  static const VerificationMeta _fontScaleMeta = const VerificationMeta(
    'fontScale',
  );
  @override
  late final GeneratedColumn<double> fontScale = GeneratedColumn<double>(
    'font_scale',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultPlaybackSpeedMeta =
      const VerificationMeta('defaultPlaybackSpeed');
  @override
  late final GeneratedColumn<double> defaultPlaybackSpeed =
      GeneratedColumn<double>(
        'default_playback_speed',
        aliasedName,
        false,
        type: DriftSqlType.double,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _showTimerInPracticeMeta =
      const VerificationMeta('showTimerInPractice');
  @override
  late final GeneratedColumn<bool> showTimerInPractice = GeneratedColumn<bool>(
    'show_timer_in_practice',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_timer_in_practice" IN (0, 1))',
    ),
  );
  static const VerificationMeta _instantRevealInPracticeMeta =
      const VerificationMeta('instantRevealInPractice');
  @override
  late final GeneratedColumn<bool> instantRevealInPractice =
      GeneratedColumn<bool>(
        'instant_reveal_in_practice',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: true,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("instant_reveal_in_practice" IN (0, 1))',
        ),
      );
  static const VerificationMeta _languageMeta = const VerificationMeta(
    'language',
  );
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant<String>('en'),
  );
  static const VerificationMeta _defaultExamLevelMeta = const VerificationMeta(
    'defaultExamLevel',
  );
  @override
  late final GeneratedColumn<String> defaultExamLevel = GeneratedColumn<String>(
    'default_exam_level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant<String>('cet4'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    darkMode,
    fontScale,
    defaultPlaybackSpeed,
    showTimerInPractice,
    instantRevealInPractice,
    language,
    defaultExamLevel,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<Preference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('dark_mode')) {
      context.handle(
        _darkModeMeta,
        darkMode.isAcceptableOrUnknown(data['dark_mode']!, _darkModeMeta),
      );
    } else if (isInserting) {
      context.missing(_darkModeMeta);
    }
    if (data.containsKey('font_scale')) {
      context.handle(
        _fontScaleMeta,
        fontScale.isAcceptableOrUnknown(data['font_scale']!, _fontScaleMeta),
      );
    } else if (isInserting) {
      context.missing(_fontScaleMeta);
    }
    if (data.containsKey('default_playback_speed')) {
      context.handle(
        _defaultPlaybackSpeedMeta,
        defaultPlaybackSpeed.isAcceptableOrUnknown(
          data['default_playback_speed']!,
          _defaultPlaybackSpeedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_defaultPlaybackSpeedMeta);
    }
    if (data.containsKey('show_timer_in_practice')) {
      context.handle(
        _showTimerInPracticeMeta,
        showTimerInPractice.isAcceptableOrUnknown(
          data['show_timer_in_practice']!,
          _showTimerInPracticeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_showTimerInPracticeMeta);
    }
    if (data.containsKey('instant_reveal_in_practice')) {
      context.handle(
        _instantRevealInPracticeMeta,
        instantRevealInPractice.isAcceptableOrUnknown(
          data['instant_reveal_in_practice']!,
          _instantRevealInPracticeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_instantRevealInPracticeMeta);
    }
    if (data.containsKey('language')) {
      context.handle(
        _languageMeta,
        language.isAcceptableOrUnknown(data['language']!, _languageMeta),
      );
    }
    if (data.containsKey('default_exam_level')) {
      context.handle(
        _defaultExamLevelMeta,
        defaultExamLevel.isAcceptableOrUnknown(
          data['default_exam_level']!,
          _defaultExamLevelMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Preference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Preference(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      darkMode: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dark_mode'],
      )!,
      fontScale: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}font_scale'],
      )!,
      defaultPlaybackSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}default_playback_speed'],
      )!,
      showTimerInPractice: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_timer_in_practice'],
      )!,
      instantRevealInPractice: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}instant_reveal_in_practice'],
      )!,
      language: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language'],
      )!,
      defaultExamLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_exam_level'],
      )!,
    );
  }

  @override
  $PreferencesTable createAlias(String alias) {
    return $PreferencesTable(attachedDatabase, alias);
  }
}

class Preference extends DataClass implements Insertable<Preference> {
  final int id;
  final bool darkMode;
  final double fontScale;
  final double defaultPlaybackSpeed;
  final bool showTimerInPractice;
  final bool instantRevealInPractice;
  final String language;

  /// The level the library preselects; rows older than v5 read CET-4.
  final String defaultExamLevel;
  const Preference({
    required this.id,
    required this.darkMode,
    required this.fontScale,
    required this.defaultPlaybackSpeed,
    required this.showTimerInPractice,
    required this.instantRevealInPractice,
    required this.language,
    required this.defaultExamLevel,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['dark_mode'] = Variable<bool>(darkMode);
    map['font_scale'] = Variable<double>(fontScale);
    map['default_playback_speed'] = Variable<double>(defaultPlaybackSpeed);
    map['show_timer_in_practice'] = Variable<bool>(showTimerInPractice);
    map['instant_reveal_in_practice'] = Variable<bool>(instantRevealInPractice);
    map['language'] = Variable<String>(language);
    map['default_exam_level'] = Variable<String>(defaultExamLevel);
    return map;
  }

  PreferencesCompanion toCompanion(bool nullToAbsent) {
    return PreferencesCompanion(
      id: Value(id),
      darkMode: Value(darkMode),
      fontScale: Value(fontScale),
      defaultPlaybackSpeed: Value(defaultPlaybackSpeed),
      showTimerInPractice: Value(showTimerInPractice),
      instantRevealInPractice: Value(instantRevealInPractice),
      language: Value(language),
      defaultExamLevel: Value(defaultExamLevel),
    );
  }

  factory Preference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Preference(
      id: serializer.fromJson<int>(json['id']),
      darkMode: serializer.fromJson<bool>(json['darkMode']),
      fontScale: serializer.fromJson<double>(json['fontScale']),
      defaultPlaybackSpeed: serializer.fromJson<double>(
        json['defaultPlaybackSpeed'],
      ),
      showTimerInPractice: serializer.fromJson<bool>(
        json['showTimerInPractice'],
      ),
      instantRevealInPractice: serializer.fromJson<bool>(
        json['instantRevealInPractice'],
      ),
      language: serializer.fromJson<String>(json['language']),
      defaultExamLevel: serializer.fromJson<String>(json['defaultExamLevel']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'darkMode': serializer.toJson<bool>(darkMode),
      'fontScale': serializer.toJson<double>(fontScale),
      'defaultPlaybackSpeed': serializer.toJson<double>(defaultPlaybackSpeed),
      'showTimerInPractice': serializer.toJson<bool>(showTimerInPractice),
      'instantRevealInPractice': serializer.toJson<bool>(
        instantRevealInPractice,
      ),
      'language': serializer.toJson<String>(language),
      'defaultExamLevel': serializer.toJson<String>(defaultExamLevel),
    };
  }

  Preference copyWith({
    int? id,
    bool? darkMode,
    double? fontScale,
    double? defaultPlaybackSpeed,
    bool? showTimerInPractice,
    bool? instantRevealInPractice,
    String? language,
    String? defaultExamLevel,
  }) => Preference(
    id: id ?? this.id,
    darkMode: darkMode ?? this.darkMode,
    fontScale: fontScale ?? this.fontScale,
    defaultPlaybackSpeed: defaultPlaybackSpeed ?? this.defaultPlaybackSpeed,
    showTimerInPractice: showTimerInPractice ?? this.showTimerInPractice,
    instantRevealInPractice:
        instantRevealInPractice ?? this.instantRevealInPractice,
    language: language ?? this.language,
    defaultExamLevel: defaultExamLevel ?? this.defaultExamLevel,
  );
  Preference copyWithCompanion(PreferencesCompanion data) {
    return Preference(
      id: data.id.present ? data.id.value : this.id,
      darkMode: data.darkMode.present ? data.darkMode.value : this.darkMode,
      fontScale: data.fontScale.present ? data.fontScale.value : this.fontScale,
      defaultPlaybackSpeed: data.defaultPlaybackSpeed.present
          ? data.defaultPlaybackSpeed.value
          : this.defaultPlaybackSpeed,
      showTimerInPractice: data.showTimerInPractice.present
          ? data.showTimerInPractice.value
          : this.showTimerInPractice,
      instantRevealInPractice: data.instantRevealInPractice.present
          ? data.instantRevealInPractice.value
          : this.instantRevealInPractice,
      language: data.language.present ? data.language.value : this.language,
      defaultExamLevel: data.defaultExamLevel.present
          ? data.defaultExamLevel.value
          : this.defaultExamLevel,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Preference(')
          ..write('id: $id, ')
          ..write('darkMode: $darkMode, ')
          ..write('fontScale: $fontScale, ')
          ..write('defaultPlaybackSpeed: $defaultPlaybackSpeed, ')
          ..write('showTimerInPractice: $showTimerInPractice, ')
          ..write('instantRevealInPractice: $instantRevealInPractice, ')
          ..write('language: $language, ')
          ..write('defaultExamLevel: $defaultExamLevel')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    darkMode,
    fontScale,
    defaultPlaybackSpeed,
    showTimerInPractice,
    instantRevealInPractice,
    language,
    defaultExamLevel,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Preference &&
          other.id == this.id &&
          other.darkMode == this.darkMode &&
          other.fontScale == this.fontScale &&
          other.defaultPlaybackSpeed == this.defaultPlaybackSpeed &&
          other.showTimerInPractice == this.showTimerInPractice &&
          other.instantRevealInPractice == this.instantRevealInPractice &&
          other.language == this.language &&
          other.defaultExamLevel == this.defaultExamLevel);
}

class PreferencesCompanion extends UpdateCompanion<Preference> {
  final Value<int> id;
  final Value<bool> darkMode;
  final Value<double> fontScale;
  final Value<double> defaultPlaybackSpeed;
  final Value<bool> showTimerInPractice;
  final Value<bool> instantRevealInPractice;
  final Value<String> language;
  final Value<String> defaultExamLevel;
  const PreferencesCompanion({
    this.id = const Value.absent(),
    this.darkMode = const Value.absent(),
    this.fontScale = const Value.absent(),
    this.defaultPlaybackSpeed = const Value.absent(),
    this.showTimerInPractice = const Value.absent(),
    this.instantRevealInPractice = const Value.absent(),
    this.language = const Value.absent(),
    this.defaultExamLevel = const Value.absent(),
  });
  PreferencesCompanion.insert({
    this.id = const Value.absent(),
    required bool darkMode,
    required double fontScale,
    required double defaultPlaybackSpeed,
    required bool showTimerInPractice,
    required bool instantRevealInPractice,
    this.language = const Value.absent(),
    this.defaultExamLevel = const Value.absent(),
  }) : darkMode = Value(darkMode),
       fontScale = Value(fontScale),
       defaultPlaybackSpeed = Value(defaultPlaybackSpeed),
       showTimerInPractice = Value(showTimerInPractice),
       instantRevealInPractice = Value(instantRevealInPractice);
  static Insertable<Preference> custom({
    Expression<int>? id,
    Expression<bool>? darkMode,
    Expression<double>? fontScale,
    Expression<double>? defaultPlaybackSpeed,
    Expression<bool>? showTimerInPractice,
    Expression<bool>? instantRevealInPractice,
    Expression<String>? language,
    Expression<String>? defaultExamLevel,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (darkMode != null) 'dark_mode': darkMode,
      if (fontScale != null) 'font_scale': fontScale,
      if (defaultPlaybackSpeed != null)
        'default_playback_speed': defaultPlaybackSpeed,
      if (showTimerInPractice != null)
        'show_timer_in_practice': showTimerInPractice,
      if (instantRevealInPractice != null)
        'instant_reveal_in_practice': instantRevealInPractice,
      if (language != null) 'language': language,
      if (defaultExamLevel != null) 'default_exam_level': defaultExamLevel,
    });
  }

  PreferencesCompanion copyWith({
    Value<int>? id,
    Value<bool>? darkMode,
    Value<double>? fontScale,
    Value<double>? defaultPlaybackSpeed,
    Value<bool>? showTimerInPractice,
    Value<bool>? instantRevealInPractice,
    Value<String>? language,
    Value<String>? defaultExamLevel,
  }) {
    return PreferencesCompanion(
      id: id ?? this.id,
      darkMode: darkMode ?? this.darkMode,
      fontScale: fontScale ?? this.fontScale,
      defaultPlaybackSpeed: defaultPlaybackSpeed ?? this.defaultPlaybackSpeed,
      showTimerInPractice: showTimerInPractice ?? this.showTimerInPractice,
      instantRevealInPractice:
          instantRevealInPractice ?? this.instantRevealInPractice,
      language: language ?? this.language,
      defaultExamLevel: defaultExamLevel ?? this.defaultExamLevel,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (darkMode.present) {
      map['dark_mode'] = Variable<bool>(darkMode.value);
    }
    if (fontScale.present) {
      map['font_scale'] = Variable<double>(fontScale.value);
    }
    if (defaultPlaybackSpeed.present) {
      map['default_playback_speed'] = Variable<double>(
        defaultPlaybackSpeed.value,
      );
    }
    if (showTimerInPractice.present) {
      map['show_timer_in_practice'] = Variable<bool>(showTimerInPractice.value);
    }
    if (instantRevealInPractice.present) {
      map['instant_reveal_in_practice'] = Variable<bool>(
        instantRevealInPractice.value,
      );
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (defaultExamLevel.present) {
      map['default_exam_level'] = Variable<String>(defaultExamLevel.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PreferencesCompanion(')
          ..write('id: $id, ')
          ..write('darkMode: $darkMode, ')
          ..write('fontScale: $fontScale, ')
          ..write('defaultPlaybackSpeed: $defaultPlaybackSpeed, ')
          ..write('showTimerInPractice: $showTimerInPractice, ')
          ..write('instantRevealInPractice: $instantRevealInPractice, ')
          ..write('language: $language, ')
          ..write('defaultExamLevel: $defaultExamLevel')
          ..write(')'))
        .toString();
  }
}

class $AudioCacheTable extends AudioCache
    with TableInfo<$AudioCacheTable, AudioCacheData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AudioCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bvidMeta = const VerificationMeta('bvid');
  @override
  late final GeneratedColumn<String> bvid = GeneratedColumn<String>(
    'bvid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageMeta = const VerificationMeta('page');
  @override
  late final GeneratedColumn<int> page = GeneratedColumn<int>(
    'page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byteLengthMeta = const VerificationMeta(
    'byteLength',
  );
  @override
  late final GeneratedColumn<int> byteLength = GeneratedColumn<int>(
    'byte_length',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tierUsedMeta = const VerificationMeta(
    'tierUsed',
  );
  @override
  late final GeneratedColumn<String> tierUsed = GeneratedColumn<String>(
    'tier_used',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    cacheKey,
    bvid,
    page,
    localPath,
    byteLength,
    tierUsed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audio_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<AudioCacheData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('bvid')) {
      context.handle(
        _bvidMeta,
        bvid.isAcceptableOrUnknown(data['bvid']!, _bvidMeta),
      );
    } else if (isInserting) {
      context.missing(_bvidMeta);
    }
    if (data.containsKey('page')) {
      context.handle(
        _pageMeta,
        page.isAcceptableOrUnknown(data['page']!, _pageMeta),
      );
    } else if (isInserting) {
      context.missing(_pageMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    if (data.containsKey('byte_length')) {
      context.handle(
        _byteLengthMeta,
        byteLength.isAcceptableOrUnknown(data['byte_length']!, _byteLengthMeta),
      );
    } else if (isInserting) {
      context.missing(_byteLengthMeta);
    }
    if (data.containsKey('tier_used')) {
      context.handle(
        _tierUsedMeta,
        tierUsed.isAcceptableOrUnknown(data['tier_used']!, _tierUsedMeta),
      );
    } else if (isInserting) {
      context.missing(_tierUsedMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  AudioCacheData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AudioCacheData(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      bvid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bvid'],
      )!,
      page: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      byteLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_length'],
      )!,
      tierUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier_used'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AudioCacheTable createAlias(String alias) {
    return $AudioCacheTable(attachedDatabase, alias);
  }
}

class AudioCacheData extends DataClass implements Insertable<AudioCacheData> {
  final String cacheKey;
  final String bvid;
  final int page;
  final String localPath;
  final int byteLength;
  final String tierUsed;
  final int updatedAt;
  const AudioCacheData({
    required this.cacheKey,
    required this.bvid,
    required this.page,
    required this.localPath,
    required this.byteLength,
    required this.tierUsed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['bvid'] = Variable<String>(bvid);
    map['page'] = Variable<int>(page);
    map['local_path'] = Variable<String>(localPath);
    map['byte_length'] = Variable<int>(byteLength);
    map['tier_used'] = Variable<String>(tierUsed);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  AudioCacheCompanion toCompanion(bool nullToAbsent) {
    return AudioCacheCompanion(
      cacheKey: Value(cacheKey),
      bvid: Value(bvid),
      page: Value(page),
      localPath: Value(localPath),
      byteLength: Value(byteLength),
      tierUsed: Value(tierUsed),
      updatedAt: Value(updatedAt),
    );
  }

  factory AudioCacheData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AudioCacheData(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      bvid: serializer.fromJson<String>(json['bvid']),
      page: serializer.fromJson<int>(json['page']),
      localPath: serializer.fromJson<String>(json['localPath']),
      byteLength: serializer.fromJson<int>(json['byteLength']),
      tierUsed: serializer.fromJson<String>(json['tierUsed']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'bvid': serializer.toJson<String>(bvid),
      'page': serializer.toJson<int>(page),
      'localPath': serializer.toJson<String>(localPath),
      'byteLength': serializer.toJson<int>(byteLength),
      'tierUsed': serializer.toJson<String>(tierUsed),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  AudioCacheData copyWith({
    String? cacheKey,
    String? bvid,
    int? page,
    String? localPath,
    int? byteLength,
    String? tierUsed,
    int? updatedAt,
  }) => AudioCacheData(
    cacheKey: cacheKey ?? this.cacheKey,
    bvid: bvid ?? this.bvid,
    page: page ?? this.page,
    localPath: localPath ?? this.localPath,
    byteLength: byteLength ?? this.byteLength,
    tierUsed: tierUsed ?? this.tierUsed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AudioCacheData copyWithCompanion(AudioCacheCompanion data) {
    return AudioCacheData(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      bvid: data.bvid.present ? data.bvid.value : this.bvid,
      page: data.page.present ? data.page.value : this.page,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      byteLength: data.byteLength.present
          ? data.byteLength.value
          : this.byteLength,
      tierUsed: data.tierUsed.present ? data.tierUsed.value : this.tierUsed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AudioCacheData(')
          ..write('cacheKey: $cacheKey, ')
          ..write('bvid: $bvid, ')
          ..write('page: $page, ')
          ..write('localPath: $localPath, ')
          ..write('byteLength: $byteLength, ')
          ..write('tierUsed: $tierUsed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    cacheKey,
    bvid,
    page,
    localPath,
    byteLength,
    tierUsed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AudioCacheData &&
          other.cacheKey == this.cacheKey &&
          other.bvid == this.bvid &&
          other.page == this.page &&
          other.localPath == this.localPath &&
          other.byteLength == this.byteLength &&
          other.tierUsed == this.tierUsed &&
          other.updatedAt == this.updatedAt);
}

class AudioCacheCompanion extends UpdateCompanion<AudioCacheData> {
  final Value<String> cacheKey;
  final Value<String> bvid;
  final Value<int> page;
  final Value<String> localPath;
  final Value<int> byteLength;
  final Value<String> tierUsed;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const AudioCacheCompanion({
    this.cacheKey = const Value.absent(),
    this.bvid = const Value.absent(),
    this.page = const Value.absent(),
    this.localPath = const Value.absent(),
    this.byteLength = const Value.absent(),
    this.tierUsed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AudioCacheCompanion.insert({
    required String cacheKey,
    required String bvid,
    required int page,
    required String localPath,
    required int byteLength,
    required String tierUsed,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       bvid = Value(bvid),
       page = Value(page),
       localPath = Value(localPath),
       byteLength = Value(byteLength),
       tierUsed = Value(tierUsed),
       updatedAt = Value(updatedAt);
  static Insertable<AudioCacheData> custom({
    Expression<String>? cacheKey,
    Expression<String>? bvid,
    Expression<int>? page,
    Expression<String>? localPath,
    Expression<int>? byteLength,
    Expression<String>? tierUsed,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (bvid != null) 'bvid': bvid,
      if (page != null) 'page': page,
      if (localPath != null) 'local_path': localPath,
      if (byteLength != null) 'byte_length': byteLength,
      if (tierUsed != null) 'tier_used': tierUsed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AudioCacheCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? bvid,
    Value<int>? page,
    Value<String>? localPath,
    Value<int>? byteLength,
    Value<String>? tierUsed,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return AudioCacheCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      bvid: bvid ?? this.bvid,
      page: page ?? this.page,
      localPath: localPath ?? this.localPath,
      byteLength: byteLength ?? this.byteLength,
      tierUsed: tierUsed ?? this.tierUsed,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (bvid.present) {
      map['bvid'] = Variable<String>(bvid.value);
    }
    if (page.present) {
      map['page'] = Variable<int>(page.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (byteLength.present) {
      map['byte_length'] = Variable<int>(byteLength.value);
    }
    if (tierUsed.present) {
      map['tier_used'] = Variable<String>(tierUsed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AudioCacheCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('bvid: $bvid, ')
          ..write('page: $page, ')
          ..write('localPath: $localPath, ')
          ..write('byteLength: $byteLength, ')
          ..write('tierUsed: $tierUsed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ActiveSessionsTable activeSessions = $ActiveSessionsTable(this);
  late final $AttemptsTable attempts = $AttemptsTable(this);
  late final $MistakesTable mistakes = $MistakesTable(this);
  late final $UserKeysTable userKeys = $UserKeysTable(this);
  late final $PreferencesTable preferences = $PreferencesTable(this);
  late final $AudioCacheTable audioCache = $AudioCacheTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    activeSessions,
    attempts,
    mistakes,
    userKeys,
    preferences,
    audioCache,
  ];
}

typedef $$ActiveSessionsTableCreateCompanionBuilder =
    ActiveSessionsCompanion Function({
      required String paperId,
      required String modeJson,
      required String currentSection,
      Value<int?> activeQuestion,
      required String activeReadingSubType,
      required int activeCarefulPassage,
      required String sectionOrderJson,
      required String sectionElapsedJson,
      required String sectionSubmittedJson,
      required String writingDraft,
      required String translationDraft,
      required String listeningAnswersJson,
      required String readingAnswersJson,
      required String eliminationsJson,
      required String flaggedQuestionsJson,
      required String revealedQuestionsJson,
      required int savedAt,
      Value<int> rowid,
    });
typedef $$ActiveSessionsTableUpdateCompanionBuilder =
    ActiveSessionsCompanion Function({
      Value<String> paperId,
      Value<String> modeJson,
      Value<String> currentSection,
      Value<int?> activeQuestion,
      Value<String> activeReadingSubType,
      Value<int> activeCarefulPassage,
      Value<String> sectionOrderJson,
      Value<String> sectionElapsedJson,
      Value<String> sectionSubmittedJson,
      Value<String> writingDraft,
      Value<String> translationDraft,
      Value<String> listeningAnswersJson,
      Value<String> readingAnswersJson,
      Value<String> eliminationsJson,
      Value<String> flaggedQuestionsJson,
      Value<String> revealedQuestionsJson,
      Value<int> savedAt,
      Value<int> rowid,
    });

class $$ActiveSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modeJson => $composableBuilder(
    column: $table.modeJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentSection => $composableBuilder(
    column: $table.currentSection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeQuestion => $composableBuilder(
    column: $table.activeQuestion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeReadingSubType => $composableBuilder(
    column: $table.activeReadingSubType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeCarefulPassage => $composableBuilder(
    column: $table.activeCarefulPassage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionOrderJson => $composableBuilder(
    column: $table.sectionOrderJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionSubmittedJson => $composableBuilder(
    column: $table.sectionSubmittedJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eliminationsJson => $composableBuilder(
    column: $table.eliminationsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flaggedQuestionsJson => $composableBuilder(
    column: $table.flaggedQuestionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revealedQuestionsJson => $composableBuilder(
    column: $table.revealedQuestionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ActiveSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modeJson => $composableBuilder(
    column: $table.modeJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentSection => $composableBuilder(
    column: $table.currentSection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeQuestion => $composableBuilder(
    column: $table.activeQuestion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeReadingSubType => $composableBuilder(
    column: $table.activeReadingSubType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeCarefulPassage => $composableBuilder(
    column: $table.activeCarefulPassage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionOrderJson => $composableBuilder(
    column: $table.sectionOrderJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionSubmittedJson => $composableBuilder(
    column: $table.sectionSubmittedJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eliminationsJson => $composableBuilder(
    column: $table.eliminationsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flaggedQuestionsJson => $composableBuilder(
    column: $table.flaggedQuestionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revealedQuestionsJson => $composableBuilder(
    column: $table.revealedQuestionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ActiveSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get paperId =>
      $composableBuilder(column: $table.paperId, builder: (column) => column);

  GeneratedColumn<String> get modeJson =>
      $composableBuilder(column: $table.modeJson, builder: (column) => column);

  GeneratedColumn<String> get currentSection => $composableBuilder(
    column: $table.currentSection,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeQuestion => $composableBuilder(
    column: $table.activeQuestion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeReadingSubType => $composableBuilder(
    column: $table.activeReadingSubType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeCarefulPassage => $composableBuilder(
    column: $table.activeCarefulPassage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sectionOrderJson => $composableBuilder(
    column: $table.sectionOrderJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sectionSubmittedJson => $composableBuilder(
    column: $table.sectionSubmittedJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => column,
  );

  GeneratedColumn<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => column,
  );

  GeneratedColumn<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eliminationsJson => $composableBuilder(
    column: $table.eliminationsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get flaggedQuestionsJson => $composableBuilder(
    column: $table.flaggedQuestionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get revealedQuestionsJson => $composableBuilder(
    column: $table.revealedQuestionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get savedAt =>
      $composableBuilder(column: $table.savedAt, builder: (column) => column);
}

class $$ActiveSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ActiveSessionsTable,
          ActiveSession,
          $$ActiveSessionsTableFilterComposer,
          $$ActiveSessionsTableOrderingComposer,
          $$ActiveSessionsTableAnnotationComposer,
          $$ActiveSessionsTableCreateCompanionBuilder,
          $$ActiveSessionsTableUpdateCompanionBuilder,
          (
            ActiveSession,
            BaseReferences<_$AppDatabase, $ActiveSessionsTable, ActiveSession>,
          ),
          ActiveSession,
          PrefetchHooks Function()
        > {
  $$ActiveSessionsTableTableManager(
    _$AppDatabase db,
    $ActiveSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActiveSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ActiveSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActiveSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> paperId = const Value.absent(),
                Value<String> modeJson = const Value.absent(),
                Value<String> currentSection = const Value.absent(),
                Value<int?> activeQuestion = const Value.absent(),
                Value<String> activeReadingSubType = const Value.absent(),
                Value<int> activeCarefulPassage = const Value.absent(),
                Value<String> sectionOrderJson = const Value.absent(),
                Value<String> sectionElapsedJson = const Value.absent(),
                Value<String> sectionSubmittedJson = const Value.absent(),
                Value<String> writingDraft = const Value.absent(),
                Value<String> translationDraft = const Value.absent(),
                Value<String> listeningAnswersJson = const Value.absent(),
                Value<String> readingAnswersJson = const Value.absent(),
                Value<String> eliminationsJson = const Value.absent(),
                Value<String> flaggedQuestionsJson = const Value.absent(),
                Value<String> revealedQuestionsJson = const Value.absent(),
                Value<int> savedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ActiveSessionsCompanion(
                paperId: paperId,
                modeJson: modeJson,
                currentSection: currentSection,
                activeQuestion: activeQuestion,
                activeReadingSubType: activeReadingSubType,
                activeCarefulPassage: activeCarefulPassage,
                sectionOrderJson: sectionOrderJson,
                sectionElapsedJson: sectionElapsedJson,
                sectionSubmittedJson: sectionSubmittedJson,
                writingDraft: writingDraft,
                translationDraft: translationDraft,
                listeningAnswersJson: listeningAnswersJson,
                readingAnswersJson: readingAnswersJson,
                eliminationsJson: eliminationsJson,
                flaggedQuestionsJson: flaggedQuestionsJson,
                revealedQuestionsJson: revealedQuestionsJson,
                savedAt: savedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String paperId,
                required String modeJson,
                required String currentSection,
                Value<int?> activeQuestion = const Value.absent(),
                required String activeReadingSubType,
                required int activeCarefulPassage,
                required String sectionOrderJson,
                required String sectionElapsedJson,
                required String sectionSubmittedJson,
                required String writingDraft,
                required String translationDraft,
                required String listeningAnswersJson,
                required String readingAnswersJson,
                required String eliminationsJson,
                required String flaggedQuestionsJson,
                required String revealedQuestionsJson,
                required int savedAt,
                Value<int> rowid = const Value.absent(),
              }) => ActiveSessionsCompanion.insert(
                paperId: paperId,
                modeJson: modeJson,
                currentSection: currentSection,
                activeQuestion: activeQuestion,
                activeReadingSubType: activeReadingSubType,
                activeCarefulPassage: activeCarefulPassage,
                sectionOrderJson: sectionOrderJson,
                sectionElapsedJson: sectionElapsedJson,
                sectionSubmittedJson: sectionSubmittedJson,
                writingDraft: writingDraft,
                translationDraft: translationDraft,
                listeningAnswersJson: listeningAnswersJson,
                readingAnswersJson: readingAnswersJson,
                eliminationsJson: eliminationsJson,
                flaggedQuestionsJson: flaggedQuestionsJson,
                revealedQuestionsJson: revealedQuestionsJson,
                savedAt: savedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ActiveSessionsTable, ActiveSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ActiveSessionsTable,
                    ActiveSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ActiveSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ActiveSessionsTable,
      ActiveSession,
      $$ActiveSessionsTableFilterComposer,
      $$ActiveSessionsTableOrderingComposer,
      $$ActiveSessionsTableAnnotationComposer,
      $$ActiveSessionsTableCreateCompanionBuilder,
      $$ActiveSessionsTableUpdateCompanionBuilder,
      (
        ActiveSession,
        BaseReferences<_$AppDatabase, $ActiveSessionsTable, ActiveSession>,
      ),
      ActiveSession,
      PrefetchHooks Function()
    >;
typedef $$AttemptsTableCreateCompanionBuilder = AttemptsCompanion Function({
  required String id,
  required String paperId,
  required String paperTitle,
  required int submittedAt,
  required String modeJson,
  required String resultJson,
  required int totalElapsedMs,
  Value<String> sectionElapsedJson,
  required String writingDraft,
  required String translationDraft,
  required String listeningAnswersJson,
  required String readingAnswersJson,
  Value<String?> aiGradeJson,
  Value<String?> aiReply,
  Value<String> examLevel,
  Value<int> rowid,
});
typedef $$AttemptsTableUpdateCompanionBuilder = AttemptsCompanion Function({
  Value<String> id,
  Value<String> paperId,
  Value<String> paperTitle,
  Value<int> submittedAt,
  Value<String> modeJson,
  Value<String> resultJson,
  Value<int> totalElapsedMs,
  Value<String> sectionElapsedJson,
  Value<String> writingDraft,
  Value<String> translationDraft,
  Value<String> listeningAnswersJson,
  Value<String> readingAnswersJson,
  Value<String?> aiGradeJson,
  Value<String?> aiReply,
  Value<String> examLevel,
  Value<int> rowid,
});

class $$AttemptsTableFilterComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paperTitle => $composableBuilder(
    column: $table.paperTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modeJson => $composableBuilder(
    column: $table.modeJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalElapsedMs => $composableBuilder(
    column: $table.totalElapsedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aiGradeJson => $composableBuilder(
    column: $table.aiGradeJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aiReply => $composableBuilder(
    column: $table.aiReply,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get examLevel => $composableBuilder(
    column: $table.examLevel,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AttemptsTableOrderingComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paperTitle => $composableBuilder(
    column: $table.paperTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modeJson => $composableBuilder(
    column: $table.modeJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalElapsedMs => $composableBuilder(
    column: $table.totalElapsedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aiGradeJson => $composableBuilder(
    column: $table.aiGradeJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aiReply => $composableBuilder(
    column: $table.aiReply,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get examLevel => $composableBuilder(
    column: $table.examLevel,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AttemptsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get paperId =>
      $composableBuilder(column: $table.paperId, builder: (column) => column);

  GeneratedColumn<String> get paperTitle => $composableBuilder(
    column: $table.paperTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modeJson =>
      $composableBuilder(column: $table.modeJson, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalElapsedMs => $composableBuilder(
    column: $table.totalElapsedMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sectionElapsedJson => $composableBuilder(
    column: $table.sectionElapsedJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get writingDraft => $composableBuilder(
    column: $table.writingDraft,
    builder: (column) => column,
  );

  GeneratedColumn<String> get translationDraft => $composableBuilder(
    column: $table.translationDraft,
    builder: (column) => column,
  );

  GeneratedColumn<String> get listeningAnswersJson => $composableBuilder(
    column: $table.listeningAnswersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get readingAnswersJson => $composableBuilder(
    column: $table.readingAnswersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get aiGradeJson => $composableBuilder(
    column: $table.aiGradeJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get aiReply =>
      $composableBuilder(column: $table.aiReply, builder: (column) => column);

  GeneratedColumn<String> get examLevel =>
      $composableBuilder(column: $table.examLevel, builder: (column) => column);
}

class $$AttemptsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttemptsTable,
          Attempt,
          $$AttemptsTableFilterComposer,
          $$AttemptsTableOrderingComposer,
          $$AttemptsTableAnnotationComposer,
          $$AttemptsTableCreateCompanionBuilder,
          $$AttemptsTableUpdateCompanionBuilder,
          (Attempt, BaseReferences<_$AppDatabase, $AttemptsTable, Attempt>),
          Attempt,
          PrefetchHooks Function()
        > {
  $$AttemptsTableTableManager(_$AppDatabase db, $AttemptsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttemptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttemptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttemptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> paperId = const Value.absent(),
                Value<String> paperTitle = const Value.absent(),
                Value<int> submittedAt = const Value.absent(),
                Value<String> modeJson = const Value.absent(),
                Value<String> resultJson = const Value.absent(),
                Value<int> totalElapsedMs = const Value.absent(),
                Value<String> sectionElapsedJson = const Value.absent(),
                Value<String> writingDraft = const Value.absent(),
                Value<String> translationDraft = const Value.absent(),
                Value<String> listeningAnswersJson = const Value.absent(),
                Value<String> readingAnswersJson = const Value.absent(),
                Value<String?> aiGradeJson = const Value.absent(),
                Value<String?> aiReply = const Value.absent(),
                Value<String> examLevel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttemptsCompanion(
                id: id,
                paperId: paperId,
                paperTitle: paperTitle,
                submittedAt: submittedAt,
                modeJson: modeJson,
                resultJson: resultJson,
                totalElapsedMs: totalElapsedMs,
                sectionElapsedJson: sectionElapsedJson,
                writingDraft: writingDraft,
                translationDraft: translationDraft,
                listeningAnswersJson: listeningAnswersJson,
                readingAnswersJson: readingAnswersJson,
                aiGradeJson: aiGradeJson,
                aiReply: aiReply,
                examLevel: examLevel,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String paperId,
                required String paperTitle,
                required int submittedAt,
                required String modeJson,
                required String resultJson,
                required int totalElapsedMs,
                Value<String> sectionElapsedJson = const Value.absent(),
                required String writingDraft,
                required String translationDraft,
                required String listeningAnswersJson,
                required String readingAnswersJson,
                Value<String?> aiGradeJson = const Value.absent(),
                Value<String?> aiReply = const Value.absent(),
                Value<String> examLevel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttemptsCompanion.insert(
                id: id,
                paperId: paperId,
                paperTitle: paperTitle,
                submittedAt: submittedAt,
                modeJson: modeJson,
                resultJson: resultJson,
                totalElapsedMs: totalElapsedMs,
                sectionElapsedJson: sectionElapsedJson,
                writingDraft: writingDraft,
                translationDraft: translationDraft,
                listeningAnswersJson: listeningAnswersJson,
                readingAnswersJson: readingAnswersJson,
                aiGradeJson: aiGradeJson,
                aiReply: aiReply,
                examLevel: examLevel,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttemptsTable, Attempt>(table),
                  BaseReferences<_$AppDatabase, $AttemptsTable, Attempt>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AttemptsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttemptsTable,
      Attempt,
      $$AttemptsTableFilterComposer,
      $$AttemptsTableOrderingComposer,
      $$AttemptsTableAnnotationComposer,
      $$AttemptsTableCreateCompanionBuilder,
      $$AttemptsTableUpdateCompanionBuilder,
      (Attempt, BaseReferences<_$AppDatabase, $AttemptsTable, Attempt>),
      Attempt,
      PrefetchHooks Function()
    >;
typedef $$MistakesTableCreateCompanionBuilder = MistakesCompanion Function({
  required String id,
  required String paperId,
  required String section,
  required int questionNum,
  Value<String?> userAnswer,
  required String correctAnswer,
  required int recordedAt,
  required int wrongCount,
  required bool mastered,
  Value<String> examLevel,
  Value<int> rowid,
});
typedef $$MistakesTableUpdateCompanionBuilder = MistakesCompanion Function({
  Value<String> id,
  Value<String> paperId,
  Value<String> section,
  Value<int> questionNum,
  Value<String?> userAnswer,
  Value<String> correctAnswer,
  Value<int> recordedAt,
  Value<int> wrongCount,
  Value<bool> mastered,
  Value<String> examLevel,
  Value<int> rowid,
});

class $$MistakesTableFilterComposer
    extends Composer<_$AppDatabase, $MistakesTable> {
  $$MistakesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get section => $composableBuilder(
    column: $table.section,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userAnswer => $composableBuilder(
    column: $table.userAnswer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get correctAnswer => $composableBuilder(
    column: $table.correctAnswer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get wrongCount => $composableBuilder(
    column: $table.wrongCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get mastered => $composableBuilder(
    column: $table.mastered,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get examLevel => $composableBuilder(
    column: $table.examLevel,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MistakesTableOrderingComposer
    extends Composer<_$AppDatabase, $MistakesTable> {
  $$MistakesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get section => $composableBuilder(
    column: $table.section,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userAnswer => $composableBuilder(
    column: $table.userAnswer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctAnswer => $composableBuilder(
    column: $table.correctAnswer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get wrongCount => $composableBuilder(
    column: $table.wrongCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get mastered => $composableBuilder(
    column: $table.mastered,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get examLevel => $composableBuilder(
    column: $table.examLevel,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MistakesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MistakesTable> {
  $$MistakesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get paperId =>
      $composableBuilder(column: $table.paperId, builder: (column) => column);

  GeneratedColumn<String> get section =>
      $composableBuilder(column: $table.section, builder: (column) => column);

  GeneratedColumn<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get userAnswer => $composableBuilder(
    column: $table.userAnswer,
    builder: (column) => column,
  );

  GeneratedColumn<String> get correctAnswer => $composableBuilder(
    column: $table.correctAnswer,
    builder: (column) => column,
  );

  GeneratedColumn<int> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get wrongCount => $composableBuilder(
    column: $table.wrongCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get mastered =>
      $composableBuilder(column: $table.mastered, builder: (column) => column);

  GeneratedColumn<String> get examLevel =>
      $composableBuilder(column: $table.examLevel, builder: (column) => column);
}

class $$MistakesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MistakesTable,
          Mistake,
          $$MistakesTableFilterComposer,
          $$MistakesTableOrderingComposer,
          $$MistakesTableAnnotationComposer,
          $$MistakesTableCreateCompanionBuilder,
          $$MistakesTableUpdateCompanionBuilder,
          (Mistake, BaseReferences<_$AppDatabase, $MistakesTable, Mistake>),
          Mistake,
          PrefetchHooks Function()
        > {
  $$MistakesTableTableManager(_$AppDatabase db, $MistakesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MistakesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MistakesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MistakesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> paperId = const Value.absent(),
                Value<String> section = const Value.absent(),
                Value<int> questionNum = const Value.absent(),
                Value<String?> userAnswer = const Value.absent(),
                Value<String> correctAnswer = const Value.absent(),
                Value<int> recordedAt = const Value.absent(),
                Value<int> wrongCount = const Value.absent(),
                Value<bool> mastered = const Value.absent(),
                Value<String> examLevel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MistakesCompanion(
                id: id,
                paperId: paperId,
                section: section,
                questionNum: questionNum,
                userAnswer: userAnswer,
                correctAnswer: correctAnswer,
                recordedAt: recordedAt,
                wrongCount: wrongCount,
                mastered: mastered,
                examLevel: examLevel,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String paperId,
                required String section,
                required int questionNum,
                Value<String?> userAnswer = const Value.absent(),
                required String correctAnswer,
                required int recordedAt,
                required int wrongCount,
                required bool mastered,
                Value<String> examLevel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MistakesCompanion.insert(
                id: id,
                paperId: paperId,
                section: section,
                questionNum: questionNum,
                userAnswer: userAnswer,
                correctAnswer: correctAnswer,
                recordedAt: recordedAt,
                wrongCount: wrongCount,
                mastered: mastered,
                examLevel: examLevel,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MistakesTable, Mistake>(table),
                  BaseReferences<_$AppDatabase, $MistakesTable, Mistake>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MistakesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MistakesTable,
      Mistake,
      $$MistakesTableFilterComposer,
      $$MistakesTableOrderingComposer,
      $$MistakesTableAnnotationComposer,
      $$MistakesTableCreateCompanionBuilder,
      $$MistakesTableUpdateCompanionBuilder,
      (Mistake, BaseReferences<_$AppDatabase, $MistakesTable, Mistake>),
      Mistake,
      PrefetchHooks Function()
    >;
typedef $$UserKeysTableCreateCompanionBuilder = UserKeysCompanion Function({
  required String paperId,
  required int questionNum,
  required String answerKey,
  Value<int> rowid,
});
typedef $$UserKeysTableUpdateCompanionBuilder = UserKeysCompanion Function({
  Value<String> paperId,
  Value<int> questionNum,
  Value<String> answerKey,
  Value<int> rowid,
});

class $$UserKeysTableFilterComposer
    extends Composer<_$AppDatabase, $UserKeysTable> {
  $$UserKeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get answerKey => $composableBuilder(
    column: $table.answerKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserKeysTableOrderingComposer
    extends Composer<_$AppDatabase, $UserKeysTable> {
  $$UserKeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get paperId => $composableBuilder(
    column: $table.paperId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get answerKey => $composableBuilder(
    column: $table.answerKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserKeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserKeysTable> {
  $$UserKeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get paperId =>
      $composableBuilder(column: $table.paperId, builder: (column) => column);

  GeneratedColumn<int> get questionNum => $composableBuilder(
    column: $table.questionNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get answerKey =>
      $composableBuilder(column: $table.answerKey, builder: (column) => column);
}

class $$UserKeysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserKeysTable,
          UserKey,
          $$UserKeysTableFilterComposer,
          $$UserKeysTableOrderingComposer,
          $$UserKeysTableAnnotationComposer,
          $$UserKeysTableCreateCompanionBuilder,
          $$UserKeysTableUpdateCompanionBuilder,
          (UserKey, BaseReferences<_$AppDatabase, $UserKeysTable, UserKey>),
          UserKey,
          PrefetchHooks Function()
        > {
  $$UserKeysTableTableManager(_$AppDatabase db, $UserKeysTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserKeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserKeysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserKeysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> paperId = const Value.absent(),
                Value<int> questionNum = const Value.absent(),
                Value<String> answerKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserKeysCompanion(
                paperId: paperId,
                questionNum: questionNum,
                answerKey: answerKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String paperId,
                required int questionNum,
                required String answerKey,
                Value<int> rowid = const Value.absent(),
              }) => UserKeysCompanion.insert(
                paperId: paperId,
                questionNum: questionNum,
                answerKey: answerKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserKeysTable, UserKey>(table),
                  BaseReferences<_$AppDatabase, $UserKeysTable, UserKey>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserKeysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserKeysTable,
      UserKey,
      $$UserKeysTableFilterComposer,
      $$UserKeysTableOrderingComposer,
      $$UserKeysTableAnnotationComposer,
      $$UserKeysTableCreateCompanionBuilder,
      $$UserKeysTableUpdateCompanionBuilder,
      (UserKey, BaseReferences<_$AppDatabase, $UserKeysTable, UserKey>),
      UserKey,
      PrefetchHooks Function()
    >;
typedef $$PreferencesTableCreateCompanionBuilder =
    PreferencesCompanion Function({
      Value<int> id,
      required bool darkMode,
      required double fontScale,
      required double defaultPlaybackSpeed,
      required bool showTimerInPractice,
      required bool instantRevealInPractice,
      Value<String> language,
      Value<String> defaultExamLevel,
    });
typedef $$PreferencesTableUpdateCompanionBuilder =
    PreferencesCompanion Function({
      Value<int> id,
      Value<bool> darkMode,
      Value<double> fontScale,
      Value<double> defaultPlaybackSpeed,
      Value<bool> showTimerInPractice,
      Value<bool> instantRevealInPractice,
      Value<String> language,
      Value<String> defaultExamLevel,
    });

class $$PreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get darkMode => $composableBuilder(
    column: $table.darkMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fontScale => $composableBuilder(
    column: $table.fontScale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get defaultPlaybackSpeed => $composableBuilder(
    column: $table.defaultPlaybackSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showTimerInPractice => $composableBuilder(
    column: $table.showTimerInPractice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get instantRevealInPractice => $composableBuilder(
    column: $table.instantRevealInPractice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultExamLevel => $composableBuilder(
    column: $table.defaultExamLevel,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get darkMode => $composableBuilder(
    column: $table.darkMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fontScale => $composableBuilder(
    column: $table.fontScale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get defaultPlaybackSpeed => $composableBuilder(
    column: $table.defaultPlaybackSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showTimerInPractice => $composableBuilder(
    column: $table.showTimerInPractice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get instantRevealInPractice => $composableBuilder(
    column: $table.instantRevealInPractice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultExamLevel => $composableBuilder(
    column: $table.defaultExamLevel,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get darkMode =>
      $composableBuilder(column: $table.darkMode, builder: (column) => column);

  GeneratedColumn<double> get fontScale =>
      $composableBuilder(column: $table.fontScale, builder: (column) => column);

  GeneratedColumn<double> get defaultPlaybackSpeed => $composableBuilder(
    column: $table.defaultPlaybackSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showTimerInPractice => $composableBuilder(
    column: $table.showTimerInPractice,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get instantRevealInPractice => $composableBuilder(
    column: $table.instantRevealInPractice,
    builder: (column) => column,
  );

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get defaultExamLevel => $composableBuilder(
    column: $table.defaultExamLevel,
    builder: (column) => column,
  );
}

class $$PreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PreferencesTable,
          Preference,
          $$PreferencesTableFilterComposer,
          $$PreferencesTableOrderingComposer,
          $$PreferencesTableAnnotationComposer,
          $$PreferencesTableCreateCompanionBuilder,
          $$PreferencesTableUpdateCompanionBuilder,
          (
            Preference,
            BaseReferences<_$AppDatabase, $PreferencesTable, Preference>,
          ),
          Preference,
          PrefetchHooks Function()
        > {
  $$PreferencesTableTableManager(_$AppDatabase db, $PreferencesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> darkMode = const Value.absent(),
                Value<double> fontScale = const Value.absent(),
                Value<double> defaultPlaybackSpeed = const Value.absent(),
                Value<bool> showTimerInPractice = const Value.absent(),
                Value<bool> instantRevealInPractice = const Value.absent(),
                Value<String> language = const Value.absent(),
                Value<String> defaultExamLevel = const Value.absent(),
              }) => PreferencesCompanion(
                id: id,
                darkMode: darkMode,
                fontScale: fontScale,
                defaultPlaybackSpeed: defaultPlaybackSpeed,
                showTimerInPractice: showTimerInPractice,
                instantRevealInPractice: instantRevealInPractice,
                language: language,
                defaultExamLevel: defaultExamLevel,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required bool darkMode,
                required double fontScale,
                required double defaultPlaybackSpeed,
                required bool showTimerInPractice,
                required bool instantRevealInPractice,
                Value<String> language = const Value.absent(),
                Value<String> defaultExamLevel = const Value.absent(),
              }) => PreferencesCompanion.insert(
                id: id,
                darkMode: darkMode,
                fontScale: fontScale,
                defaultPlaybackSpeed: defaultPlaybackSpeed,
                showTimerInPractice: showTimerInPractice,
                instantRevealInPractice: instantRevealInPractice,
                language: language,
                defaultExamLevel: defaultExamLevel,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PreferencesTable, Preference>(table),
                  BaseReferences<_$AppDatabase, $PreferencesTable, Preference>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PreferencesTable,
      Preference,
      $$PreferencesTableFilterComposer,
      $$PreferencesTableOrderingComposer,
      $$PreferencesTableAnnotationComposer,
      $$PreferencesTableCreateCompanionBuilder,
      $$PreferencesTableUpdateCompanionBuilder,
      (
        Preference,
        BaseReferences<_$AppDatabase, $PreferencesTable, Preference>,
      ),
      Preference,
      PrefetchHooks Function()
    >;
typedef $$AudioCacheTableCreateCompanionBuilder = AudioCacheCompanion Function({
  required String cacheKey,
  required String bvid,
  required int page,
  required String localPath,
  required int byteLength,
  required String tierUsed,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$AudioCacheTableUpdateCompanionBuilder = AudioCacheCompanion Function({
  Value<String> cacheKey,
  Value<String> bvid,
  Value<int> page,
  Value<String> localPath,
  Value<int> byteLength,
  Value<String> tierUsed,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$AudioCacheTableFilterComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bvid => $composableBuilder(
    column: $table.bvid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tierUsed => $composableBuilder(
    column: $table.tierUsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AudioCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bvid => $composableBuilder(
    column: $table.bvid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tierUsed => $composableBuilder(
    column: $table.tierUsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AudioCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get bvid =>
      $composableBuilder(column: $table.bvid, builder: (column) => column);

  GeneratedColumn<int> get page =>
      $composableBuilder(column: $table.page, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tierUsed =>
      $composableBuilder(column: $table.tierUsed, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AudioCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AudioCacheTable,
          AudioCacheData,
          $$AudioCacheTableFilterComposer,
          $$AudioCacheTableOrderingComposer,
          $$AudioCacheTableAnnotationComposer,
          $$AudioCacheTableCreateCompanionBuilder,
          $$AudioCacheTableUpdateCompanionBuilder,
          (
            AudioCacheData,
            BaseReferences<_$AppDatabase, $AudioCacheTable, AudioCacheData>,
          ),
          AudioCacheData,
          PrefetchHooks Function()
        > {
  $$AudioCacheTableTableManager(_$AppDatabase db, $AudioCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AudioCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AudioCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AudioCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> bvid = const Value.absent(),
                Value<int> page = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<int> byteLength = const Value.absent(),
                Value<String> tierUsed = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioCacheCompanion(
                cacheKey: cacheKey,
                bvid: bvid,
                page: page,
                localPath: localPath,
                byteLength: byteLength,
                tierUsed: tierUsed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String bvid,
                required int page,
                required String localPath,
                required int byteLength,
                required String tierUsed,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AudioCacheCompanion.insert(
                cacheKey: cacheKey,
                bvid: bvid,
                page: page,
                localPath: localPath,
                byteLength: byteLength,
                tierUsed: tierUsed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AudioCacheTable, AudioCacheData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AudioCacheTable,
                    AudioCacheData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AudioCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AudioCacheTable,
      AudioCacheData,
      $$AudioCacheTableFilterComposer,
      $$AudioCacheTableOrderingComposer,
      $$AudioCacheTableAnnotationComposer,
      $$AudioCacheTableCreateCompanionBuilder,
      $$AudioCacheTableUpdateCompanionBuilder,
      (
        AudioCacheData,
        BaseReferences<_$AppDatabase, $AudioCacheTable, AudioCacheData>,
      ),
      AudioCacheData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ActiveSessionsTableTableManager get activeSessions =>
      $$ActiveSessionsTableTableManager(_db, _db.activeSessions);
  $$AttemptsTableTableManager get attempts =>
      $$AttemptsTableTableManager(_db, _db.attempts);
  $$MistakesTableTableManager get mistakes =>
      $$MistakesTableTableManager(_db, _db.mistakes);
  $$UserKeysTableTableManager get userKeys =>
      $$UserKeysTableTableManager(_db, _db.userKeys);
  $$PreferencesTableTableManager get preferences =>
      $$PreferencesTableTableManager(_db, _db.preferences);
  $$AudioCacheTableTableManager get audioCache =>
      $$AudioCacheTableTableManager(_db, _db.audioCache);
}
