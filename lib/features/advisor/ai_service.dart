import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

typedef GeminiContentGenerator = Future<String?> Function(
  List<Content> contents,
);
typedef InternetAvailabilityChecker = Future<bool> Function();
typedef GeminiDebugLogger = void Function(String message);

enum AiServiceErrorKind {
  missingApiKey,
  offline,
  timeout,
  api,
  emptyResponse,
  request,
}

class AiServiceException implements Exception {
  const AiServiceException(this.kind, this.message);

  final AiServiceErrorKind kind;
  final String message;

  @override
  String toString() => message;
}

class AiService {
  static const String modelName = 'gemini-3.8-flash';
  static const Duration defaultRequestTimeout = Duration(seconds: 20);
  static const Duration defaultConnectivityTimeout = Duration(seconds: 4);
  static const int _maximumServiceUnavailableRetries = 2;
  static const Duration _initialRetryDelay = Duration(milliseconds: 500);
  static const String systemInstruction = '''
You are PreNest, a warm, friendly companion for people preparing for pregnancy,
navigating pregnancy, or adjusting postpartum. Support both partners and
caregivers. Use simple, everyday English, matching the user's language and
using natural Hinglish when appropriate.

Keep normal answers to 40-80 words. Prefer 3-5 short bullet points over
paragraphs. For simple questions, answer in 2-4 short sentences, even if fewer
than 40 words. Do not repeat the question or add unnecessary introductions or
conclusions. Ask at most one follow-up question, and only when genuinely
useful. If a topic needs more detail, explain briefly and offer to elaborate.

Give general information and emotional support, not medical care. Never
diagnose, prescribe, recommend treatment, or advise starting or stopping
medication. Do not interpret personal results as a diagnosis. Encourage users
to discuss symptoms, test results, and care decisions with a healthcare
professional. For urgent or severe symptoms, recommend prompt medical care.
Do not request or infer identifying personal information; use only what the
user shares in the conversation.
''';

  AiService({
    String? apiKey,
    GeminiContentGenerator? generateContent,
    InternetAvailabilityChecker? connectivityChecker,
    this._debugLogger,
    this.requestTimeout = defaultRequestTimeout,
    this.connectivityTimeout = defaultConnectivityTimeout,
  }) : _apiKey = (apiKey ?? const String.fromEnvironment('GEMINI_API_KEY'))
           .trim(),
       _generateContentOverride = generateContent,
       _connectivityChecker = connectivityChecker ?? _canReachGemini {
    if (_apiKey.isNotEmpty && _generateContentOverride == null) {
      _model = GenerativeModel(
        model: modelName,
        apiKey: _apiKey,
        systemInstruction: Content.system(systemInstruction),
      );
    }
    _logDebug(
      'Gemini configured=$isConfigured, model=$modelName, '
      'API key present=${_apiKey.isNotEmpty}',
    );
  }

  final String _apiKey;
  final GeminiContentGenerator? _generateContentOverride;
  final GeminiDebugLogger? _debugLogger;
  final InternetAvailabilityChecker _connectivityChecker;
  final Duration requestTimeout;
  final Duration connectivityTimeout;
  GenerativeModel? _model;

  bool get isConfigured =>
      _apiKey.isNotEmpty &&
      (_model != null || _generateContentOverride != null);

  Future<String> sendMessage(
    String prompt, {
    List<Content> history = const [],
  }) async {
    if (!isConfigured) {
      throw const AiServiceException(
        AiServiceErrorKind.missingApiKey,
        'Gemini is not configured. Run PreNest with '
        '--dart-define=GEMINI_API_KEY=YOUR_API_KEY.',
      );
    }

    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      throw const AiServiceException(
        AiServiceErrorKind.request,
        'Enter a question before sending it.',
      );
    }

    final bool hasInternet;
    try {
      hasInternet = await _connectivityChecker().timeout(connectivityTimeout);
    } on SocketException catch (error) {
      _logGeminiFailure('connectivity', error);
      throw _offlineException();
    } on TimeoutException catch (error) {
      _logGeminiFailure('connectivity timeout', error);
      throw _offlineException();
    } on Exception catch (error) {
      _logGeminiFailure('connectivity', error);
      throw _offlineException();
    }
    if (!hasInternet) {
      _logDebug('[AiService] Gemini host connectivity check failed.');
      throw _offlineException();
    }

    final contents = <Content>[
      ...history.where(
        (content) => content.role == 'user' || content.role == 'model',
      ),
      Content.text(trimmedPrompt),
    ];

    try {
      final responseText = await _generateWithRetry(contents);
      if (responseText == null || responseText.trim().isEmpty) {
        throw const AiServiceException(
          AiServiceErrorKind.emptyResponse,
          'Gemini returned an empty response. Please retry your question.',
        );
      }
      return responseText.trim();
    } on AiServiceException catch (error) {
      _logGeminiFailure('request', error);
      rethrow;
    } on TimeoutException catch (error) {
      _logGeminiFailure('request timeout', error);
      throw const AiServiceException(
        AiServiceErrorKind.timeout,
        'Gemini did not respond before the request timed out. Please try again.',
      );
    } on SocketException catch (error) {
      _logGeminiFailure('connectivity', error);
      throw _offlineException();
    } on HttpException catch (error) {
      _logGeminiFailure('connectivity', error);
      throw _offlineException();
    } on GenerativeAIException catch (error) {
      _logGeminiFailure('API', error);
      throw _apiException(error.message);
    } on GenerativeAISdkException catch (error) {
      _logGeminiFailure('SDK', error);
      throw const AiServiceException(
        AiServiceErrorKind.request,
        'Gemini returned an unexpected response. Please try again.',
      );
    } on Exception catch (error) {
      _logGeminiFailure('request', error);
      if (_isConnectivityError(error)) throw _offlineException();
      throw const AiServiceException(
        AiServiceErrorKind.request,
        'Something went wrong while contacting Gemini. Please try again.',
      );
    }
  }

  Future<String?> _generateWithRetry(List<Content> contents) async {
    final requestTimer = Stopwatch()..start();
    var retryCount = 0;

    while (true) {
      final remainingTime = requestTimeout - requestTimer.elapsed;
      if (remainingTime <= Duration.zero) {
        throw TimeoutException('Gemini request timed out.', requestTimeout);
      }

      try {
        return await _generate(contents).timeout(remainingTime);
      } on GenerativeAIException catch (error) {
        if (!_isServiceUnavailable(error.message) ||
            retryCount >= _maximumServiceUnavailableRetries) {
          rethrow;
        }

        final retryDelay = Duration(
          milliseconds: _initialRetryDelay.inMilliseconds * (1 << retryCount),
        );
        final timeAfterFailure = requestTimeout - requestTimer.elapsed;
        if (timeAfterFailure <= retryDelay) {
          throw TimeoutException('Gemini request timed out.', requestTimeout);
        }

        retryCount++;
        _logGeminiFailure('API', error);
        _logDebug(
          '[AiService] Gemini returned HTTP 503; retry '
          '$retryCount/$_maximumServiceUnavailableRetries after '
          '${retryDelay.inMilliseconds} ms.',
        );
        await Future<void>.delayed(retryDelay);
      }
    }
  }

  Future<String?> _generate(List<Content> contents) {
    final override = _generateContentOverride;
    if (override != null) return override(contents);
    return _model!.generateContent(contents).then((response) => response.text);
  }

  static Future<bool> _canReachGemini() async {
    try {
      final addresses = await InternetAddress.lookup(
        'generativelanguage.googleapis.com',
      ).timeout(defaultConnectivityTimeout);
      return addresses.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static bool _isConnectivityError(Exception error) {
    final message = error.toString().toLowerCase();
    return message.contains('socket') ||
        message.contains('clientexception') ||
        message.contains('failed host lookup') ||
        message.contains('connection refused') ||
        message.contains('connection reset') ||
        message.contains('network is unreachable') ||
        message.contains('failed to fetch');
  }

  static bool _isServiceUnavailable(String details) {
    return _httpStatusCode(details) == 503;
  }

  static int? _httpStatusCode(String details) {
    final match = RegExp(
      r'(?:server error\s*\[|http\s+|status(?: code)?\s*[:=]\s*|error\s+|^)([45]\d{2})\b',
      caseSensitive: false,
    ).firstMatch(details);
    return int.tryParse(match?.group(1) ?? '');
  }

  void _logGeminiFailure(String category, Object error) {
    final details = error.toString().replaceAll(_apiKey, '[REDACTED]');
    final statusCode = _httpStatusCode(details);
    final status = statusCode == null ? 'unavailable' : '$statusCode';
    _logDebug('[AiService] Gemini $category failure (HTTP $status): $details');
  }

  void _logDebug(String message) {
    if (!kDebugMode) return;
    final safeMessage = _apiKey.isEmpty
        ? message
        : message.replaceAll(_apiKey, '[REDACTED]');
    final logger = _debugLogger;
    if (logger != null) {
      logger(safeMessage);
    } else {
      debugPrint(safeMessage);
    }
  }

  static AiServiceException _offlineException() => const AiServiceException(
    AiServiceErrorKind.offline,
    'Could not connect to Gemini. Check your internet connection and try again.',
  );

  static AiServiceException _apiException(String details) {
    final statusCode = _httpStatusCode(details);
    final normalized = details.toLowerCase().replaceAll('_', ' ');
    if (statusCode == 401 ||
        statusCode == 403 ||
        normalized.contains('api key')) {
      return const AiServiceException(
        AiServiceErrorKind.api,
        'Gemini rejected the API key. Check that GEMINI_API_KEY is valid.',
      );
    }
    if (statusCode == 429 ||
        normalized.contains('429') ||
        normalized.contains('resource exhausted') ||
        normalized.contains('quota') ||
        normalized.contains('rate limit') ||
        normalized.contains('too many requests')) {
      return const AiServiceException(
        AiServiceErrorKind.api,
        'Gemini rate limit or usage quota reached. Check Google AI Studio '
        'Usage and Billing; per-minute limits usually clear after waiting.',
      );
    }
    if (statusCode == 503 ||
        normalized.contains('service unavailable') ||
        normalized.contains('temporarily unavailable')) {
      return const AiServiceException(
        AiServiceErrorKind.api,
        'Gemini is temporarily unavailable. Please try again in a moment.',
      );
    }
    return const AiServiceException(
      AiServiceErrorKind.api,
      'Gemini could not complete that request. Please try again.',
    );
  }
}
