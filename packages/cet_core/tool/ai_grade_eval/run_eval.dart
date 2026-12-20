import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cet_core/cet_core.dart';

import 'corpus.dart';
import 'exam_prompt.dart';
import 'grading_metrics.dart';
import 'gateway_client.dart';
import 'prompt_variants.dart';
import 'reply_fixtures.dart';
import 'reply_shape.dart';
import 'report.dart';

/// Runs the AI grading calibration eval.
///
///     dart run tool/ai_grade_eval/run_eval.dart run --out <dir>
///     dart run tool/ai_grade_eval/run_eval.dart reply-fixtures
///
/// `run` sends the real grading prompt, or one prompt variant of it, for every
/// corpus answer to every judge, parses the reply with the shipped parser, and
/// writes `rows.jsonl`, `summary.json` and the Markdown tables. Replies are
/// cached by prompt, so an interrupted run resumes for free.
///
/// `run` needs an OpenAI-compatible gateway: set AK_CET4_EVAL_GATEWAY (or
/// OPENAI_BASE_URL) and AK_CET4_EVAL_GATEWAY_KEY (or OPENAI_API_KEY). The
/// offline `reply-fixtures` and `--dry` modes need no gateway.
Future<void> main(List<String> argv) async {
  final _Args args = _Args.parse(argv);
  switch (args.mode) {
    case 'reply-fixtures':
      return _runReplyFixtures(args);
    case 'run':
      return _runEval(args);
    default:
      stderr
        ..writeln('unknown mode "${args.mode}"')
        ..writeln(
          'modes: run [--out dir] [--limit n] [--variants a,b] [--judges m,..] '
          '[--concurrency n] [--dry] | reply-fixtures [--fixtures path]',
        );
      exitCode = 64;
      return;
  }
}

Future<void> _runReplyFixtures(_Args args) async {
  final String path = args.flag('fixtures') ??
      _resolvePath(<String>[
        'test/fixtures/ai_grade_replies.jsonl',
        'packages/cet_core/test/fixtures/ai_grade_replies.jsonl',
      ]);
  final List<ReplyFixture> fixtures = ReplyFixture.load(path);
  final Map<String, int> outcomes = <String, int>{};
  int failures = 0;
  stdout.writeln('| case | section | parser outcome | tags | result |');
  stdout.writeln('|---|---|---|---|---|');
  for (final ReplyFixture fixture in fixtures) {
    final String? problem = fixture.check();
    outcomes[fixture.outcome] = (outcomes[fixture.outcome] ?? 0) + 1;
    if (problem != null) {
      failures++;
    }
    stdout.writeln(
      '| ${fixture.id} | ${fixture.scope.label} | ${fixture.outcome} | '
      '${(ReplyShape.inspect(fixture.reply, scope: fixture.scope).toList()..sort()).join(', ')} | '
      '${problem == null ? 'matches' : 'MISMATCH: $problem'} |',
    );
  }
  stdout
    ..writeln()
    ..writeln('parser outcomes: $outcomes')
    ..writeln('cases: ${fixtures.length}, mismatches: $failures');
  if (failures > 0) {
    exitCode = 1;
  }
}

Future<void> _runEval(_Args args) async {
  final String corpusPath = args.flag('corpus') ??
      _resolvePath(<String>[
        'test/fixtures/ai_grade_corpus.jsonl',
        'packages/cet_core/test/fixtures/ai_grade_corpus.jsonl',
      ]);
  final String papersPath = args.flag('papers') ??
      _resolveDir(<String>['papers', '../../papers', '../papers']);
  final String outDirPath = args.flag('out') ?? '../../.cache/ai-grade-eval';
  final int limit = int.tryParse(args.flag('limit') ?? '') ?? 0;
  final int concurrency = int.tryParse(args.flag('concurrency') ?? '') ?? 6;
  if (concurrency <= 0) {
    stderr.writeln('invalid --concurrency "$concurrency": must be a positive integer');
    exitCode = 64;
    return;
  }
  final int maxTokens = int.tryParse(args.flag('max-tokens') ?? '') ?? 12000;
  const double temperature = 0.2;
  final List<String> variantList =
      (args.flag('variants') ?? GradingPromptVariants.all.join(',')).split(',');
  final bool dry = args.flag('dry') == 'true';
  final String? judgeFlag = args.flag('judges');
  if (!dry && (judgeFlag == null || judgeFlag.trim().isEmpty)) {
    stderr.writeln(
      'missing --judges: pass a comma-separated list of model names your '
      'gateway expects, optionally with @effort, for example '
      '"gpt-4.1-mini@low,deepseek-chat@off"',
    );
    exitCode = 64;
    return;
  }
  // A judge is written `model@effort`; the model name is whatever the
  // configured OpenAI-compatible gateway accepts.
  final Map<String, String> judgeEfforts;
  final List<String> judgeModels;
  try {
    final (List<String> models, Map<String, String> efforts) =
        parseJudgeSpecs(judgeFlag);
    judgeModels = models;
    judgeEfforts = efforts;
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
    return;
  }

  for (final String variant in variantList) {
    if (!GradingPromptVariants.all.contains(variant)) {
      stderr.writeln('unknown variant "$variant"');
      exitCode = 64;
      return;
    }
  }

  final List<CalibrationItem> corpus = CalibrationCorpus.load(corpusPath);
  final List<CalibrationItem> items =
      limit > 0 ? _stratified(corpus, limit) : corpus;
  final ExamPromptSource source = ExamPromptSource.load(papersPath);
  final Map<String, String> productionPrompts = <String, String>{
    for (final CalibrationItem item in items) item.id: source.build(item),
  };
  final List<int> promptSizes = productionPrompts.values
      .map((String prompt) => prompt.length)
      .toList()
    ..sort();

  if (dry) {
    stdout
      ..writeln('corpus: ${corpus.length} items, selected: ${items.length}')
      ..writeln('prompts: min ${promptSizes.first} chars, '
          'median ${promptSizes[promptSizes.length ~/ 2]}, '
          'max ${promptSizes.last}')
      ..writeln(_variantSizes(items, productionPrompts));
    return;
  }

  final Directory outDir = Directory(outDirPath)..createSync(recursive: true);
  final File rowsFile = File('${outDir.path}/rows.jsonl');
  final File cacheFile = File('${outDir.path}/replies.cache.jsonl');
  final Uri gateway;
  try {
    gateway = GatewayJudge.gatewayUri();
    GatewayJudge.gatewayKey();
  } on StateError catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
    return;
  }
  final Map<String, GatewayJudge> judges = <String, GatewayJudge>{
    for (final String model in judgeModels)
      model: GatewayJudge(
        model: model,
        cacheFile: cacheFile,
        maxTokens: maxTokens,
        temperature: temperature,
        reasoningEffort: judgeEfforts[model] ?? 'low',
      ),
  };

  final Map<String, String> variantPrompts = <String, String>{};
  for (final CalibrationItem item in items) {
    for (final String variant in variantList) {
      variantPrompts[_cellKey(item.id, variant)] = GradingPromptVariants.apply(
        productionPrompts[item.id]!,
        scope: item.scope,
        variant: variant,
      );
    }
  }

  final String runFingerprint = evalRunFingerprint(
    maxTokens: maxTokens,
    judgeEfforts: judgeEfforts,
    variants: variantList,
    prompts: variantPrompts,
    temperature: temperature,
    corpusPath: corpusPath,
    contractVersion: AiGradeContract.version,
  );
  final Map<String, EvalRow> existing = loadEvalRows(
    rowsFile,
    runFingerprint: runFingerprint,
  );

  final List<_Cell> cells = <_Cell>[];
  for (final CalibrationItem item in items) {
    for (final String variant in variantList) {
      for (final String model in judgeModels) {
        if (existing.containsKey(_rowKey(item.id, variant, model))) {
          continue;
        }
        cells.add(_Cell(item: item, variant: variant, judge: model));
      }
    }
  }

  stdout
    ..writeln('corpus: ${corpus.length} items, selected: ${items.length}')
    ..writeln('variants: ${variantList.join(', ')}')
    ..writeln(
        'judges: ${judgeModels.map((String model) => '$model@${judgeEfforts[model]}').join(', ')}')
    ..writeln(
      'prompts: min ${promptSizes.first} chars, '
      'median ${promptSizes[promptSizes.length ~/ 2]}, max ${promptSizes.last}',
    )
    ..writeln('calls to make: ${cells.length}, already recorded: '
        '${items.length * variantList.length * judgeModels.length - cells.length}');

  final DateTime started = DateTime.now();
  int done = 0;
  int failed = 0;
  await _pool(cells, concurrency, (_Cell cell) async {
    try {
      final JudgeReply reply = await judges[cell.judge]!.ask(
        variantPrompts[_cellKey(cell.item.id, cell.variant)]!,
      );
      final AiGradeParseResult parsed = AiGradeParser.parse(
        reply.content,
        scope: cell.item.scope,
      );
      final int? score = switch (parsed) {
        AiGradeAccepted(:final AiGrade grade) =>
          cell.item.isWriting ? grade.writing15 : grade.translation15,
        AiGradeRejected() => null,
      };
      final String outcome = switch (parsed) {
        AiGradeAccepted() when score != null => 'accepted',
        AiGradeAccepted() => 'score_unreadable',
        AiGradeRejected(:final AiGradeRejection reason) => reason.key,
      };
      final EvalRow row = EvalRow(
        itemId: cell.item.id,
        section: cell.item.isWriting ? 'writing' : 'translation',
        band: cell.item.band.key,
        reference: cell.item.reference,
        variant: cell.variant,
        judge: cell.judge,
        outcome: outcome,
        score15: score,
        truncated: reply.truncated,
        latencyMs: reply.latencyMs,
        replyTags: (ReplyShape.inspect(
          reply.content,
          scope: cell.item.scope,
        ).toList()
          ..sort()),
        reply: reply.content,
        promptTokens: reply.promptTokens,
        completionTokens: reply.completionTokens,
        runFingerprint: runFingerprint,
      );
      rowsFile.writeAsStringSync(
        '${jsonEncode(row.toJson())}\n',
        mode: FileMode.append,
      );
    } on Object catch (error) {
      failed++;
      stderr.writeln(
          'call failed (${cell.item.id} ${cell.variant} ${cell.judge}): $error');
      final EvalRow row = EvalRow(
        itemId: cell.item.id,
        section: cell.item.isWriting ? 'writing' : 'translation',
        band: cell.item.band.key,
        reference: cell.item.reference,
        variant: cell.variant,
        judge: cell.judge,
        outcome: 'gateway_error',
        score15: null,
        truncated: false,
        latencyMs: 0,
        replyTags: const <String>[],
        reply: '',
        promptTokens: 0,
        completionTokens: 0,
        runFingerprint: runFingerprint,
      );
      rowsFile.writeAsStringSync(
        '${jsonEncode(row.toJson())}\n',
        mode: FileMode.append,
      );
    }
    done++;
    if (done % 25 == 0 || done == cells.length) {
      stdout.writeln('  $done / ${cells.length} calls');
    }
  });
  final DateTime finished = DateTime.now();

  final Set<String> wanted = <String>{
    for (final CalibrationItem item in items) item.id,
  };
  final List<EvalRow> rows = <EvalRow>[
    for (final EvalRow row
        in loadEvalRows(rowsFile, runFingerprint: runFingerprint).values)
      if (wanted.contains(row.itemId) &&
          variantList.contains(row.variant) &&
          judgeModels.contains(row.judge))
        row,
  ];
  final Map<String, Object?> summary = GradingMetrics.summarize(
    rows,
    context: <String, Object?>{
      'corpus': corpusPath,
      'corpus_items': corpus.length,
      'selected_items': items.length,
      'variants': variantList,
      'judges': judgeModels,
      'max_tokens': maxTokens,
      'run_fingerprint': runFingerprint,
      'temperature': temperature,
      'papers': papersPath,
      'gateway': gateway.toString(),
      'band_order': <String>[
        for (final CalibrationBand b in CalibrationBand.values) b.key
      ],
      'bands': <String, String>{
        for (final CalibrationBand b in CalibrationBand.values)
          b.key: '${b.minReference}-${b.maxReference}',
      },
      'sections': const <String>['writing', 'translation'],
      'prompt_chars': <String, int>{
        'min': promptSizes.first,
        'median': promptSizes[promptSizes.length ~/ 2],
        'max': promptSizes.last,
      },
      'usage_tokens': <String, int>{
        'prompt': rows.fold(0, (int sum, EvalRow r) => sum + r.promptTokens),
        'completion': rows.fold(
          0,
          (int sum, EvalRow r) => sum + r.completionTokens,
        ),
      },
      'started': started.toIso8601String(),
      'finished': finished.toIso8601String(),
      'elapsed_ms': finished.difference(started).inMilliseconds,
      'gateway_failures': failed,
    },
  );
  File('${outDir.path}/summary.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(summary),
  );
  final String tables = EvalReport.render(summary, rows);
  File('${outDir.path}/tables.md').writeAsStringSync(tables);

  stdout
    ..writeln()
    ..writeln(tables)
    ..writeln(
      'tokens: '
      '${_map(_map(summary['context'])['usage_tokens'])['prompt']} prompt, '
      '${_map(_map(summary['context'])['usage_tokens'])['completion']} completion',
    );
  final Map<String, Object?> calls = _map(summary['calls']);
  stdout.writeln(
    'calls: ${calls['n']}, accepted: ${calls['accepted']}, '
    'acceptance: ${calls['acceptance_rate']}',
  );
  if (failed > 0) {
    exitCode = 1;
  }
}

String _variantSizes(
  List<CalibrationItem> items,
  Map<String, String> productionPrompts,
) {
  final List<String> parts = <String>[
    for (final String variant in GradingPromptVariants.all)
      '$variant: +${_deltaSize(items, productionPrompts, variant)} chars '
          '(median over the first 20 items)',
  ];
  return 'variants, prompt growth over the production text: ${parts.join('; ')}';
}

/// How much longer the variant's prompt is than the production prompt, median
/// over the first 20 items.
int _deltaSize(
  List<CalibrationItem> items,
  Map<String, String> productionPrompts,
  String variant,
) {
  final List<int> deltas = <int>[
    for (final CalibrationItem item in items.take(20))
      GradingPromptVariants.apply(
            productionPrompts[item.id]!,
            scope: item.scope,
            variant: variant,
          ).length -
          productionPrompts[item.id]!.length,
  ]..sort();
  return deltas[deltas.length ~/ 2];
}

/// Round-robin across section and band, so a small `--limit` still covers the
/// whole scale instead of the first N items of one band.
List<CalibrationItem> _stratified(List<CalibrationItem> items, int limit) {
  final Map<String, List<CalibrationItem>> buckets =
      <String, List<CalibrationItem>>{};
  for (final CalibrationItem item in items) {
    final String key =
        '${item.isWriting ? 'writing' : 'translation'}/${item.band.key}';
    buckets.putIfAbsent(key, () => <CalibrationItem>[]).add(item);
  }
  final List<String> keys = buckets.keys.toList()..sort();
  final List<CalibrationItem> out = <CalibrationItem>[];
  for (int round = 0; out.length < limit; round++) {
    bool added = false;
    for (final String key in keys) {
      final List<CalibrationItem> bucket = buckets[key]!;
      if (round >= bucket.length) {
        continue;
      }
      out.add(bucket[round]);
      added = true;
      if (out.length == limit) {
        break;
      }
    }
    if (!added) {
      break;
    }
  }
  return out;
}

Future<void> _pool<T>(
  List<T> work,
  int concurrency,
  Future<void> Function(T) run,
) async {
  int next = 0;
  Future<void> worker() async {
    while (true) {
      final int index = next++;
      if (index >= work.length) {
        return;
      }
      await run(work[index]);
    }
  }

  await Future.wait(<Future<void>>[
    for (int i = 0;
        i < (concurrency < work.length ? concurrency : work.length);
        i++)
      worker(),
  ]);
}

/// Rows already on disk, keyed by item, variant and judge. A gateway error is
/// not kept, so a rerun retries that cell instead of baking the failure in.
/// When [runFingerprint] is provided, rows from other runs are skipped before
/// deduplication so they cannot clobber matching rows from the current run.
Map<String, EvalRow> loadEvalRows(File file, {String? runFingerprint}) {
  final Map<String, EvalRow> rows = <String, EvalRow>{};
  if (!file.existsSync()) {
    return rows;
  }
  for (final String line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) {
      continue;
    }
    try {
      final Object? decoded = jsonDecode(line);
      if (decoded is! Map<String, Object?>) {
        continue;
      }
      final EvalRow row = EvalRow.fromJson(decoded);
      if (row.outcome == 'gateway_error') {
        continue;
      }
      if (runFingerprint != null && row.runFingerprint != runFingerprint) {
        continue;
      }
      rows[_rowKey(row.itemId, row.variant, row.judge)] = row;
    } on Object {
      // A half-written final line is retried on the next run.
    }
  }
  return rows;
}

String _rowKey(String itemId, String variant, String judge) =>
    '$itemId\u0000$variant\u0000$judge';

/// Fingerprint of everything that can change an eval row's answer.
String evalRunFingerprint({
  required int maxTokens,
  required Map<String, String> judgeEfforts,
  required List<String> variants,
  required Map<String, String> prompts,
  double temperature = 0.2,
  String corpusPath = '',
  int contractVersion = AiGradeContract.version,
}) {
  final List<String> judges = judgeEfforts.keys.toList()..sort();
  final List<String> items = prompts.keys.toList()..sort();
  final StringBuffer buffer = StringBuffer('max_tokens=$maxTokens\n')
    ..writeln('temperature=$temperature')
    ..writeln('corpus_path=$corpusPath')
    ..writeln('contract_version=$contractVersion')
    ..writeln('variants=${variants.join(',')}');
  for (final String judge in judges) {
    buffer.writeln('judge=$judge@${judgeEfforts[judge]}');
  }
  for (final String item in items) {
    buffer.writeln('prompt=$item:${GatewayJudge.fingerprint(prompts[item]!)}');
  }
  return GatewayJudge.fingerprint(buffer.toString());
}

/// Parses `--judges` entries (`model` or `model@effort`), deduplicating exact
/// repeats and rejecting conflicting efforts for the same model.
(List<String>, Map<String, String>) parseJudgeSpecs(String? judgeFlag) {
  final Map<String, String> efforts = <String, String>{};
  final List<String> models = <String>[];
  for (final String rawSpec in (judgeFlag ?? '').split(',')) {
    final String spec = rawSpec.trim();
    if (spec.isEmpty) {
      continue;
    }
    final List<String> parts = spec.split('@');
    final String model = parts.first;
    final String effort = parts.length > 1 ? parts[1] : 'low';
    final String? previous = efforts[model];
    if (previous != null) {
      if (previous != effort) {
        throw FormatException(
          'conflicting efforts for judge "$model": "$previous" vs "$effort"',
        );
      }
      continue;
    }
    efforts[model] = effort;
    models.add(model);
  }
  return (models, efforts);
}

String _cellKey(String itemId, String variant) => '$itemId\u0000$variant';

String _resolvePath(List<String> candidates) {
  for (final String candidate in candidates) {
    if (File(candidate).existsSync()) {
      return File(candidate).absolute.path;
    }
  }
  throw StateError(
    'none of these exist from ${Directory.current.path}: ${candidates.join(', ')}',
  );
}

String _resolveDir(List<String> candidates) {
  for (final String candidate in candidates) {
    if (Directory(candidate).existsSync()) {
      return Directory(candidate).absolute.path;
    }
  }
  throw StateError(
    'none of these directories exist from ${Directory.current.path}: '
    '${candidates.join(', ')}',
  );
}

Map<String, Object?> _map(Object? raw) =>
    raw is Map<String, Object?> ? raw : const <String, Object?>{};

final class _Cell {
  const _Cell({required this.item, required this.variant, required this.judge});

  final CalibrationItem item;
  final String variant;
  final String judge;
}

final class _Args {
  const _Args(this.mode, this._flags);

  final String mode;
  final Map<String, String> _flags;

  String? flag(String name) => _flags[name];

  static _Args parse(List<String> argv) {
    final Map<String, String> flags = <String, String>{};
    final List<String> positional = <String>[];
    for (int i = 0; i < argv.length; i++) {
      final String arg = argv[i];
      if (!arg.startsWith('--')) {
        positional.add(arg);
        continue;
      }
      final String name = arg.substring(2);
      final bool hasValue =
          i + 1 < argv.length && !argv[i + 1].startsWith('--');
      if (hasValue) {
        flags[name] = argv[i + 1];
        i++;
      } else {
        flags[name] = 'true';
      }
    }
    return _Args(positional.isEmpty ? 'run' : positional.first, flags);
  }
}
