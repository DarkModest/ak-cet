import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../tool/ai_grade_eval/gateway_client.dart';
import '../tool/ai_grade_eval/grading_metrics.dart';
import '../tool/ai_grade_eval/run_eval.dart';

GatewayJudge _judge({
  required int maxTokens,
  required String effort,
}) =>
    GatewayJudge(
      model: 'judge-model',
      cacheFile: File('unused.jsonl'),
      maxTokens: maxTokens,
      reasoningEffort: effort,
    );

void main() {
  test('eval rows carry the config fingerprint across a JSON round trip', () {
    final EvalRow row = EvalRow(
      itemId: 'item',
      section: 'writing',
      band: 'mid',
      reference: 10,
      variant: 'v2',
      judge: 'judge',
      outcome: 'accepted',
      score15: 11,
      truncated: false,
      latencyMs: 1,
      replyTags: const <String>[],
      reply: 'reply',
      promptTokens: 1,
      completionTokens: 1,
      runFingerprint: 'abc123',
    );

    expect(EvalRow.fromJson(row.toJson()).runFingerprint, 'abc123');
  });

  test('reply cache key changes with max_tokens, effort and prompt', () {
    final GatewayJudge base = _judge(maxTokens: 3000, effort: 'low');
    final String key = base.cacheKey('prompt A');

    expect(_judge(maxTokens: 12000, effort: 'low').cacheKey('prompt A'),
        isNot(key));
    expect(_judge(maxTokens: 3000, effort: 'high').cacheKey('prompt A'),
        isNot(key));
    expect(base.cacheKey('prompt B'), isNot(key));
  });

  test('run fingerprint changes when the eval configuration changes', () {
    final String base = evalRunFingerprint(
      maxTokens: 3000,
      judgeEfforts: <String, String>{'judge': 'low'},
      variants: <String>['v2'],
      prompts: <String, String>{'item': 'prompt'},
    );

    expect(
      evalRunFingerprint(
        maxTokens: 12000,
        judgeEfforts: <String, String>{'judge': 'low'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'prompt'},
      ),
      isNot(base),
    );
    expect(
      evalRunFingerprint(
        maxTokens: 3000,
        judgeEfforts: <String, String>{'judge': 'high'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'prompt'},
      ),
      isNot(base),
    );
    expect(
      evalRunFingerprint(
        maxTokens: 3000,
        judgeEfforts: <String, String>{'judge': 'low'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'a different prompt'},
      ),
      isNot(base),
    );
    expect(
      evalRunFingerprint(
        maxTokens: 3000,
        judgeEfforts: <String, String>{'judge': 'low'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'prompt'},
        temperature: 0.7,
      ),
      isNot(base),
    );
    expect(
      evalRunFingerprint(
        maxTokens: 3000,
        judgeEfforts: <String, String>{'judge': 'low'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'prompt'},
        corpusPath: 'other_corpus.jsonl',
      ),
      isNot(base),
    );
    expect(
      evalRunFingerprint(
        maxTokens: 3000,
        judgeEfforts: <String, String>{'judge': 'low'},
        variants: <String>['v2'],
        prompts: <String, String>{'item': 'prompt'},
        contractVersion: 99,
      ),
      isNot(base),
    );
  });

  test('loadEvalRows filters by runFingerprint before deduplicating', () {
    final Directory dir = Directory.systemTemp.createTempSync('eval_rows_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final File rowsFile = File('${dir.path}/rows.jsonl');
    EvalRow makeRow({required String fp, required int score}) => EvalRow(
          itemId: 'item-1',
          section: 'writing',
          band: 'mid',
          reference: 10,
          variant: 'v2',
          judge: 'judge',
          outcome: 'accepted',
          score15: score,
          truncated: false,
          latencyMs: 1,
          replyTags: const <String>[],
          reply: 'reply',
          promptTokens: 1,
          completionTokens: 1,
          runFingerprint: fp,
        );
    rowsFile.writeAsStringSync(
      '${jsonEncode(makeRow(fp: 'run-a', score: 9).toJson())}\n'
      '${jsonEncode(makeRow(fp: 'run-b', score: 13).toJson())}\n',
    );

    final Map<String, EvalRow> loadedA =
        loadEvalRows(rowsFile, runFingerprint: 'run-a');
    expect(loadedA.values.single.score15, 9);

    final Map<String, EvalRow> loadedB =
        loadEvalRows(rowsFile, runFingerprint: 'run-b');
    expect(loadedB.values.single.score15, 13);
  });

  test('parseJudgeSpecs deduplicates exact repeats and rejects conflicts', () {
    final (List<String> models, Map<String, String> efforts) =
        parseJudgeSpecs('foo@low, bar@high, foo@low');
    expect(models, <String>['foo', 'bar']);
    expect(efforts, <String, String>{'foo': 'low', 'bar': 'high'});

    expect(
      () => parseJudgeSpecs('foo@low,foo@high'),
      throwsA(isA<FormatException>()),
    );
  });

  test('GatewayJudge ignores corrupted cache entries instead of throwing TypeError',
      () async {
    final Directory dir = Directory.systemTemp.createTempSync('eval_cache_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final File cacheFile = File('${dir.path}/cache.jsonl');
    final GatewayJudge judge = GatewayJudge(
      model: 'judge-model',
      cacheFile: cacheFile,
      maxTokens: 3000,
      reasoningEffort: 'low',
    );
    final String key = judge.cacheKey('prompt A');
    cacheFile.writeAsStringSync(
      '${jsonEncode(<String, Object?>{
        'key': key,
        'content': 123,
        'finish': true,
      })}\n',
    );

    await expectLater(
      () => judge.ask('prompt A'),
      throwsA(isA<StateError>()),
    );
  });
}
