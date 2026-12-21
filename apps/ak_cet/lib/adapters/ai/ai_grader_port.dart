import 'package:dio/dio.dart';

/// Result of calling an OpenAI-compatible chat completions endpoint.
sealed class AiGradeRequestResult {
  const AiGradeRequestResult();
}

final class AiGradeRequestSuccess extends AiGradeRequestResult {
  const AiGradeRequestSuccess({
    required this.reply,
    required this.statusCode,
    required this.elapsedMs,
  });

  final String reply;
  final int statusCode;
  final int elapsedMs;
}

/// Machine-readable category for a failed custom AI request.
enum AiGradeRequestErrorKind {
  invalidBaseUrl,
  missingApiKey,
  missingModel,
  emptyResponse,
  timeout,
  connectionError,
  httpError,
  unknown,
}

final class AiGradeRequestFailure extends AiGradeRequestResult {
  const AiGradeRequestFailure({
    required this.message,
    this.statusCode,
    this.kind = AiGradeRequestErrorKind.unknown,
  });

  final String message;
  final int? statusCode;
  final AiGradeRequestErrorKind kind;
}

/// Port for sending a grading prompt to a user-configured LLM provider.
abstract interface class AiGraderPort {
  Future<AiGradeRequestResult> sendPrompt({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String prompt,
  });

  Future<AiGradeRequestResult> testConnection({
    required String baseUrl,
    required String apiKey,
    required String model,
  });
}

/// Default OpenAI-compatible `/chat/completions` client backed by [Dio].
final class OpenAiCompatibleAiGrader implements AiGraderPort {
  OpenAiCompatibleAiGrader({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 90),
              responseType: ResponseType.json,
            ),
          );

  final Dio _dio;

  /// Normalizes a user-supplied base URL into a chat completions endpoint.
  ///
  /// Accepts both `https://api.example.com/v1` and full
  /// `https://api.example.com/v1/chat/completions` URLs. Remote endpoints must
  /// use HTTPS; plain HTTP is accepted only for loopback hosts (localhost,
  /// 127.0.0.1, ::1). Returns `null` when the value is empty, not an HTTP(S)
  /// URL with a host, or an insecure remote HTTP URL.
  static Uri? resolveChatCompletionsUri(String rawBaseUrl) {
    final String trimmed = rawBaseUrl.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final Uri? parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      return null;
    }
    if (parsed.scheme == 'http' && !isLoopbackHost(parsed.host)) {
      return null;
    }
    final String path = parsed.path.replaceAll(RegExp(r'/+$'), '');
    final String nextPath = path.endsWith('/chat/completions')
        ? path
        : path.isEmpty
        ? '/v1/chat/completions'
        : '$path/chat/completions';
    return parsed.replace(path: nextPath);
  }

  /// Whether [host] names the local machine, where plain HTTP is allowed.
  static bool isLoopbackHost(String host) {
    final String lower = host.toLowerCase();
    return lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '::1' ||
        lower == '[::1]' ||
        lower.endsWith('.localhost');
  }

  /// Extracts assistant text from an OpenAI-compatible chat completion JSON map.
  static String? extractReplyText(Object? data) {
    if (data is! Map<Object?, Object?>) {
      return null;
    }
    final Object? choices = data['choices'];
    if (choices is! List<Object?> || choices.isEmpty) {
      return null;
    }
    final Object? first = choices.first;
    if (first is! Map<Object?, Object?>) {
      return null;
    }
    final Object? message = first['message'];
    if (message is! Map<Object?, Object?>) {
      return null;
    }
    final Object? content = message['content'];
    if (content is String) {
      final String trimmed = content.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (content is List<Object?>) {
      final StringBuffer buffer = StringBuffer();
      for (final Object? part in content) {
        if (part is Map<Object?, Object?>) {
          final Object? text = part['text'];
          if (text is String) {
            buffer.write(text);
          }
        }
      }
      final String combined = buffer.toString().trim();
      return combined.isEmpty ? null : combined;
    }
    return null;
  }

  static String _extractErrorMessage(Object? data, String fallback) {
    if (data is Map<Object?, Object?>) {
      final Object? error = data['error'];
      if (error is Map<Object?, Object?>) {
        final Object? msg = error['message'];
        if (msg is String && msg.trim().isNotEmpty) {
          return msg.trim();
        }
      }
      final Object? msg = data['message'];
      if (msg is String && msg.trim().isNotEmpty) {
        return msg.trim();
      }
    }
    return fallback;
  }

  @override
  Future<AiGradeRequestResult> sendPrompt({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String prompt,
  }) => _postCompletion(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
    prompt: prompt,
  );

  @override
  Future<AiGradeRequestResult> testConnection({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) => _postCompletion(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
    prompt: 'Reply with OK.',
    maxTokens: 16,
  );

  Future<AiGradeRequestResult> _postCompletion({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String prompt,
    int? maxTokens,
  }) async {
    final Uri? endpoint = resolveChatCompletionsUri(baseUrl);
    if (endpoint == null) {
      return const AiGradeRequestFailure(
        message:
            'Invalid API base URL. Remote endpoints must use https://; '
            'http:// is only allowed for localhost.',
        kind: AiGradeRequestErrorKind.invalidBaseUrl,
      );
    }
    final String trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      return const AiGradeRequestFailure(
        message: 'API key is required.',
        kind: AiGradeRequestErrorKind.missingApiKey,
      );
    }
    final String trimmedModel = model.trim();
    if (trimmedModel.isEmpty) {
      return const AiGradeRequestFailure(
        message: 'Model ID is required.',
        kind: AiGradeRequestErrorKind.missingModel,
      );
    }

    final Stopwatch stopwatch = Stopwatch()..start();
    try {
      final Map<String, Object?> payload = <String, Object?>{
        'model': trimmedModel,
        'messages': <Map<String, String>>[
          <String, String>{'role': 'user', 'content': prompt},
        ],
        'max_tokens': ?maxTokens,
      };
      final Response<Object?> response = await _dio.postUri<Object?>(
        endpoint,
        data: payload,
        options: Options(
          headers: <String, String>{
            'Authorization': 'Bearer $trimmedKey',
            'Content-Type': 'application/json',
          },
          validateStatus: (int? status) => status != null && status < 600,
        ),
      );
      stopwatch.stop();
      final int status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        final String detail = _extractErrorMessage(
          response.data,
          'HTTP $status',
        );
        return AiGradeRequestFailure(
          message: 'HTTP $status: $detail',
          statusCode: status,
          kind: AiGradeRequestErrorKind.httpError,
        );
      }
      final String? reply = extractReplyText(response.data);
      if (reply == null) {
        return AiGradeRequestFailure(
          message: 'Response contained no assistant message text.',
          statusCode: status,
          kind: AiGradeRequestErrorKind.emptyResponse,
        );
      }
      return AiGradeRequestSuccess(
        reply: reply,
        statusCode: status,
        elapsedMs: stopwatch.elapsedMilliseconds,
      );
    } on DioException catch (error) {
      stopwatch.stop();
      final int? status = error.response?.statusCode;
      final (AiGradeRequestErrorKind kind, String fallback) =
          switch (error.type) {
            DioExceptionType.connectionTimeout ||
            DioExceptionType.sendTimeout ||
            DioExceptionType.receiveTimeout => (
              AiGradeRequestErrorKind.timeout,
              'Request timed out.',
            ),
            DioExceptionType.connectionError => (
              AiGradeRequestErrorKind.connectionError,
              'Connection failed.',
            ),
            _ => (
              status == null
                  ? AiGradeRequestErrorKind.unknown
                  : AiGradeRequestErrorKind.httpError,
              error.message ?? 'Network request failed.',
            ),
          };
      final String detail = _extractErrorMessage(
        error.response?.data,
        fallback,
      );
      return AiGradeRequestFailure(
        message: status == null ? detail : 'HTTP $status: $detail',
        statusCode: status,
        kind: kind,
      );
    } catch (error) {
      stopwatch.stop();
      return AiGradeRequestFailure(message: error.toString());
    }
  }
}
