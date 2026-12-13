import 'package:test/test.dart';

import '../tool/ai_grade_eval/gateway_client.dart';

void main() {
  group('the eval gateway is configured only from environment variables', () {
    test('uses AK_CET4_EVAL_GATEWAY when both endpoint names are set', () {
      expect(
        GatewayJudge.resolveGatewayUri(<String, String>{
          'AK_CET4_EVAL_GATEWAY': 'https://gateway.example/v1',
          'OPENAI_BASE_URL': 'https://api.openai.com/v1',
        }).toString(),
        'https://gateway.example/v1',
      );
    });

    test('falls back to OPENAI_BASE_URL', () {
      expect(
        GatewayJudge.resolveGatewayUri(<String, String>{
          'OPENAI_BASE_URL': 'https://api.openai.com/v1',
        }).toString(),
        'https://api.openai.com/v1',
      );
    });

    test('fails with both endpoint names when neither is set', () {
      expect(
        () => GatewayJudge.resolveGatewayUri(<String, String>{}),
        throwsA(
          isA<StateError>().having(
            (StateError error) => error.message,
            'message',
            allOf(
              contains('AK_CET4_EVAL_GATEWAY'),
              contains('OPENAI_BASE_URL'),
            ),
          ),
        ),
      );
    });

    test('rejects a non-http gateway', () {
      expect(
        () => GatewayJudge.resolveGatewayUri(<String, String>{
          'AK_CET4_EVAL_GATEWAY': 'ftp://gateway.example',
        }),
        throwsA(isA<StateError>()),
      );
    });

    test('adds the chat completions path without doubling /v1', () {
      expect(
        GatewayJudge.chatCompletionsUri(Uri.parse('https://gateway.example'))
            .toString(),
        'https://gateway.example/v1/chat/completions',
      );
      expect(
        GatewayJudge.chatCompletionsUri(
          Uri.parse('https://gateway.example/v1/'),
        ).toString(),
        'https://gateway.example/v1/chat/completions',
      );
      expect(
        GatewayJudge.chatCompletionsUri(
          Uri.parse('https://gateway.example/openai/v1'),
        ).toString(),
        'https://gateway.example/openai/v1/chat/completions',
      );
    });

    test('uses AK_CET4_EVAL_GATEWAY_KEY before OPENAI_API_KEY', () {
      expect(
        GatewayJudge.resolveGatewayKey(<String, String>{
          'AK_CET4_EVAL_GATEWAY_KEY': 'eval-key',
          'OPENAI_API_KEY': 'openai-key',
        }),
        'eval-key',
      );
      expect(
        GatewayJudge.resolveGatewayKey(<String, String>{
          'OPENAI_API_KEY': 'openai-key',
        }),
        'openai-key',
      );
    });

    test('fails with both key names when neither is set', () {
      expect(
        () => GatewayJudge.resolveGatewayKey(<String, String>{}),
        throwsA(
          isA<StateError>().having(
            (StateError error) => error.message,
            'message',
            allOf(
              contains('AK_CET4_EVAL_GATEWAY_KEY'),
              contains('OPENAI_API_KEY'),
            ),
          ),
        ),
      );
    });
  });
}
