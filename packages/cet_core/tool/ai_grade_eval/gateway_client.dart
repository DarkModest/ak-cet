import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// One model reply plus what the gateway charged for it.
final class JudgeReply {
  const JudgeReply({
    required this.content,
    required this.finishReason,
    required this.promptTokens,
    required this.completionTokens,
    required this.latencyMs,
    required this.cached,
  });

  final String content;
  final String finishReason;
  final int promptTokens;
  final int completionTokens;
  final int latencyMs;
  final bool cached;

  /// The reply hit the output cap and may be cut off mid-JSON.
  bool get truncated => finishReason == 'length';

  Map<String, Object?> toCacheJson() => <String, Object?>{
        'content': content,
        'finish': finishReason,
        'prompt_tokens': promptTokens,
        'completion_tokens': completionTokens,
        'latency_ms': latencyMs,
      };
}

/// One model behind an OpenAI-compatible gateway, with an on-disk reply cache.
///
/// Every call is keyed by model, limits and the full prompt, so an interrupted
/// or repeated run never pays twice for the same reply. The cache is a JSONL
/// file the caller owns and can delete.
final class GatewayJudge {
  GatewayJudge({
    required this.model,
    required this.cacheFile,
    this.maxTokens = 3000,
    this.temperature = 0.2,
    this.reasoningEffort = 'low',
    this.timeout = const Duration(minutes: 4),
  });

  final String model;
  final File cacheFile;
  final int maxTokens;
  final double temperature;
  final String reasoningEffort;
  final Duration timeout;

  final Map<String, Map<String, Object?>> _cache =
      <String, Map<String, Object?>>{};
  bool _loaded = false;

  static const String _userAgent = 'ak-cet4-grade-eval/1';
  static const int _attempts = 3;

  Uri get _endpoint => chatCompletionsUri(gatewayUri());

  static const List<String> _endpointVariables = <String>[
    'AK_CET4_EVAL_GATEWAY',
    'OPENAI_BASE_URL',
  ];
  static const List<String> _keyVariables = <String>[
    'AK_CET4_EVAL_GATEWAY_KEY',
    'OPENAI_API_KEY',
  ];

  /// Base URL of the OpenAI-compatible gateway.
  ///
  /// There is deliberately no localhost default: a machine without either
  /// variable fails here instead of silently calling something local.
  static Uri gatewayUri() => resolveGatewayUri(Platform.environment);

  static Uri resolveGatewayUri(Map<String, String> environment) {
    final String? raw = _firstNonEmpty(environment, _endpointVariables);
    if (raw == null) {
      throw StateError(
        'no eval gateway configured. Set AK_CET4_EVAL_GATEWAY (or '
        'OPENAI_BASE_URL) to an OpenAI-compatible base URL, and set '
        'AK_CET4_EVAL_GATEWAY_KEY (or OPENAI_API_KEY) for its key.',
      );
    }
    final Uri? uri = Uri.tryParse(raw);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw StateError(
        'invalid eval gateway "$raw": set AK_CET4_EVAL_GATEWAY or '
        'OPENAI_BASE_URL to an http(s) base URL',
      );
    }
    return uri;
  }

  /// The gateway key, from the environment.
  static String gatewayKey() => resolveGatewayKey(Platform.environment);

  static String resolveGatewayKey(Map<String, String> environment) {
    final String? key = _firstNonEmpty(environment, _keyVariables);
    if (key == null) {
      throw StateError(
        'no eval gateway key: set AK_CET4_EVAL_GATEWAY_KEY or OPENAI_API_KEY',
      );
    }
    return key;
  }

  /// `[base]/v1/chat/completions`, keeping a base path that already ends in
  /// `/v1`.
  static Uri chatCompletionsUri(Uri base) {
    final String path = base.path.replaceFirst(RegExp(r'/+$'), '');
    final String suffix =
        path.endsWith('/v1') ? '/chat/completions' : '/v1/chat/completions';
    return base.replace(path: '$path$suffix');
  }

  static String? _firstNonEmpty(
    Map<String, String> environment,
    List<String> names,
  ) {
    for (final String name in names) {
      final String value = environment[name]?.trim() ?? '';
      if (value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  Future<JudgeReply> ask(String prompt) async {
    _loadCache();
    final String key = cacheKey(prompt);
    final Map<String, Object?>? hit = _cache[key];
    if (hit != null) {
      final Object? content = hit['content'];
      final Object? finish = hit['finish'];
      if (content is String && finish is String) {
        final Object? promptTokens = hit['prompt_tokens'];
        final Object? completionTokens = hit['completion_tokens'];
        final Object? latencyMs = hit['latency_ms'];
        return JudgeReply(
          content: content,
          finishReason: finish,
          promptTokens: promptTokens is int ? promptTokens : 0,
          completionTokens: completionTokens is int ? completionTokens : 0,
          latencyMs: latencyMs is int ? latencyMs : 0,
          cached: true,
        );
      }
    }
    final JudgeReply reply = await _post(prompt);
    _cache[key] = reply.toCacheJson();
    cacheFile.parent.createSync(recursive: true);
    cacheFile.writeAsStringSync(
      '${jsonEncode(<String, Object?>{
            'key': key,
            'model': model,
            'prompt_chars': prompt.length,
            'at': DateTime.now().toIso8601String(),
            ...reply.toCacheJson(),
          })}\n',
      mode: FileMode.append,
    );
    return reply;
  }

  /// Cache identity for one prompt under this judge's limits.
  String cacheKey(String prompt) => fingerprint(
        '$model\u0000$maxTokens\u0000$temperature\u0000$reasoningEffort\u0000$prompt',
      );

  void _loadCache() {
    if (_loaded) {
      return;
    }
    _loaded = true;
    if (!cacheFile.existsSync()) {
      return;
    }
    for (final String line in cacheFile.readAsLinesSync()) {
      if (line.trim().isEmpty) {
        continue;
      }
      try {
        final Object? decoded = jsonDecode(line);
        if (decoded is Map<String, Object?> && decoded['key'] is String) {
          _cache[decoded['key']! as String] = decoded;
        }
      } on FormatException {
        // A half-written line from an interrupted run is ignored, not fatal.
      }
    }
  }

  Future<JudgeReply> _post(String prompt) async {
    Object? lastError;
    for (int attempt = 1; attempt <= _attempts; attempt++) {
      final Stopwatch watch = Stopwatch()..start();
      try {
        return await _send(prompt, watch).timeout(timeout);
      } on SocketException catch (error) {
        lastError = error;
      } on HttpException catch (error) {
        lastError = error;
      } on TimeoutException catch (error) {
        lastError = error;
      }
      if (attempt < _attempts) {
        await Future<void>.delayed(Duration(seconds: 2 * attempt * attempt));
      }
    }
    throw StateError('$model failed after $_attempts attempts: $lastError');
  }

  Future<JudgeReply> _send(String prompt, Stopwatch watch) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final HttpClientRequest request = await client.postUrl(_endpoint);
      request.headers
        ..set('Authorization', 'Bearer ${gatewayKey()}')
        ..set('Content-Type', 'application/json; charset=utf-8')
        ..set('User-Agent', _userAgent);
      // Bytes, not `request.write`: its Latin-1 default encoder kills every
      // Chinese prompt on the first character above U+00FF.
      final List<int> payload = utf8.encode(
        jsonEncode(<String, Object?>{
          'model': model,
          'messages': <Object?>[
            <String, Object?>{'role': 'user', 'content': prompt},
          ],
          'max_tokens': maxTokens,
          'temperature': temperature,
          'reasoning_effort': reasoningEffort,
        }),
      );
      request.contentLength = payload.length;
      request.add(payload);
      final HttpClientResponse response = await request.close();
      final String body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException(
          'gateway ${response.statusCode}: ${body.substring(0, body.length.clamp(0, 400))}',
        );
      }
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) {
        throw FormatException('gateway returned a non-object: $body');
      }
      final Object? choices = decoded['choices'];
      if (choices is! List<Object?> || choices.isEmpty) {
        throw FormatException('gateway returned no choice: $body');
      }
      final Object? choice = choices.first;
      if (choice is! Map<String, Object?>) {
        throw FormatException('gateway returned a broken choice: $body');
      }
      final Object? message = choice['message'];
      final Object? content =
          message is Map<String, Object?> ? message['content'] : null;
      final Object? usage = decoded['usage'];
      final Map<String, Object?> usageMap =
          usage is Map<String, Object?> ? usage : const <String, Object?>{};
      return JudgeReply(
        content: content is String ? content : '',
        finishReason: choice['finish_reason'] as String? ?? 'stop',
        promptTokens: usageMap['prompt_tokens'] as int? ?? 0,
        completionTokens: usageMap['completion_tokens'] as int? ?? 0,
        latencyMs: watch.elapsedMilliseconds,
        cached: false,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// FNV-1a 64-bit over the prompt, hex encoded. Stable across runs and
  /// isolates, which `Object.hash` is not.
  static String fingerprint(String text) {
    int hash = 0xcbf29ce484222325;
    for (final int byte in utf8.encode(text)) {
      hash ^= byte;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
  }
}
