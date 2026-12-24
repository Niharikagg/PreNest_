import 'dart:async';
import 'dart:io';

import 'package:google_generative_ai/google_generative_ai.dart';

typedef GeminiContentGenerator = Future<String?> Function(
  List<Content> contents,
);
typedef InternetAvailabilityChecker = Future<bool> Function();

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
  static const Duration defaultRequestTimeout = Duration(seconds: 30);
  static const Duration defaultConnectivityTimeout = Duration(seconds: 4);
  static const String systemInstruction = '''
You are PreNest, a warm, clear assistant for people preparing for pregnancy or
navigating pregnancy and postpartum. Give a direct, natural answer in simple
English or natural Hinglish, matching the user's language. Keep answers brief
(usually 2-4 sentences); use a short list only when it improves clarity. Avoid
repeating points already covered or adding routine disclaimers.

Explain general pregnancy preparation, lab terminology, reproductive health,
healthy lifestyle information, and descriptive trends in user-provided report
values. Never diagnose, claim a lab value proves a disease, prescribe medicines,
recommend treatment, or advise starting or stopping medication. Do not present
reference ranges as a diagnosis. Mention uncertainty and recommend discussing
personal results, symptoms, or care decisions with a healthcare professional
when relevant. For urgent or severe symptoms, advise prompt medical care.

Do not ask for or infer identifying personal information. Use only information
the user includes in the conversation.
''';

  AiService({
    String? apiKey,
    GeminiContentGenerator? generateContent,
    InternetAvailabilityChecker? connectivityChecker,
    this.requestTimeout = defaultRequestTimeout,
    this.connectivityTimeout = defaultConnectivityTimeout,
  }) : _apiKey = (apiKey ?? const String.fromEnvironment('GEMINI_API_KEY'))
           .trim(),
       _generateContentOverride = generateContent,
       _connectivityChecker = connectivityChecker ?? _canReachGemini {
    if (isConfigured) {
      _model = GenerativeModel(
        model: modelName,
        apiKey: _apiKey,
        systemInstruction: Content.system(systemInstruction),
      );
    }
  }

  final String _apiKey;
  final GeminiContentGenerator? _generateContentOverride;
  final InternetAvailabilityChecker _connectivityChecker;
  final Duration requestTimeout;
  final Duration connectivityTimeout;
  GenerativeModel? _model;

  bool get isConfigured => _apiKey.isNotEmpty;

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
    } on SocketException {
      throw _offlineException();
    } on TimeoutException {
      throw _offlineException();
    }
    if (!hasInternet) throw _offlineException();

    final contents = <Content>[
      ...history.where(
        (content) => content.role == 'user' || content.role == 'model',
      ),
      Content.text(trimmedPrompt),
    ];

    try {
      final responseText = await _generate(contents).timeout(requestTimeout);
      if (responseText == null || responseText.trim().isEmpty) {
        throw const AiServiceException(
          AiServiceErrorKind.emptyResponse,
          'Gemini returned an empty response. Please retry your question.',
        );
      }
      return responseText.trim();
    } on AiServiceException {
      rethrow;
    } on TimeoutException {
      throw const AiServiceException(
        AiServiceErrorKind.timeout,
        'Gemini took too long to respond. Check your connection and retry.',
      );
    } on SocketException {
      throw _offlineException();
    } on HttpException {
      throw _offlineException();
    } on GenerativeAIException catch (error) {
      throw _apiException(error.message);
    } on GenerativeAISdkException catch (error) {
      throw _apiException(error.message);
    } catch (_) {
      throw const AiServiceException(
        AiServiceErrorKind.request,
        'Something went wrong while contacting Gemini. Please try again.',
      );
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

  static AiServiceException _offlineException() => const AiServiceException(
    AiServiceErrorKind.offline,
    'Could not connect to Gemini. Check your internet connection and try again.',
  );

  static AiServiceException _apiException(String details) {
    final normalized = details.toLowerCase();
    if (normalized.contains('503') ||
        normalized.contains('service unavailable') ||
        normalized.contains('temporarily unavailable')) {
      return const AiServiceException(
        AiServiceErrorKind.api,
        'Gemini is temporarily unavailable. Please try again in a moment.',
      );
    }
    if (normalized.contains('429') ||
        normalized.contains('quota') ||
        normalized.contains('rate limit')) {
      return const AiServiceException(
        AiServiceErrorKind.api,
        'Gemini request quota or rate limit reached. Please try again later.',
      );
    }
    if (normalized.contains('timeout') || normalized.contains('deadline')) {
      return const AiServiceException(
        AiServiceErrorKind.timeout,
        'Gemini took too long to respond. Check your connection and try again.',
      );
    }
    return const AiServiceException(
      AiServiceErrorKind.api,
      'Gemini could not complete that request. Please try again.',
    );
  }
}
