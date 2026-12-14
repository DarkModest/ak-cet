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
  });
}
