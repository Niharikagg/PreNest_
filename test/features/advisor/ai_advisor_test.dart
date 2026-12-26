import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:prenest/features/advisor/ai_provider.dart';
import 'package:prenest/features/advisor/ai_service.dart';
import 'package:prenest/features/profile/profile_provider.dart';

void main() {
  group('AiService', () {
    test(
      'system instructions require concise, simple, medically safe answers',
      () {
        expect(AiService.systemInstruction, contains('40-80 words'));
        expect(
          AiService.systemInstruction,
          contains('3-5 short bullet points'),
        );
        expect(AiService.systemInstruction, contains('2-4 short sentences'));
        expect(AiService.systemInstruction, contains('Never'));
        expect(AiService.systemInstruction, contains('diagnose, prescribe'));
        expect(AiService.systemInstruction, contains('offer to elaborate'));
      },
    );

    test('configures Gemini Helium when an API key is provided', () {
      final service = AiService(apiKey: 'test-key');

      expect(AiService.modelName, 'gemini-helium');
      expect(service.isConfigured, isTrue);
    });

    test('reports a missing API key instead of returning a demo response', () {
      final service = AiService(apiKey: '');

      expect(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.kind,
            'kind',
            AiServiceErrorKind.missingApiKey,
          ),
        ),
      );
    });

    test('reports unavailable connectivity before requesting Gemini', () async {
      var requestStarted = false;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => false,
        generateContent: (_) async {
          requestStarted = true;
          return 'unexpected';
        },
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.kind,
            'kind',
            AiServiceErrorKind.offline,
          ),
        ),
      );
      expect(requestStarted, isFalse);
    });

    test('times out a Gemini request with a visible typed error', () async {
      final pendingResponse = Completer<String?>();
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        requestTimeout: const Duration(milliseconds: 5),
        generateContent: (_) => pendingResponse.future,
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.kind,
            'kind',
            AiServiceErrorKind.timeout,
          ),
        ),
      );
    });

    test('sends bounded-history contents and trims Gemini responses', () async {
      List<Content>? receivedContents;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (contents) async {
          receivedContents = contents;
          return '  Answer  ';
        },
      );

      final reply = await service.sendMessage(
        '  Current question  ',
        history: [
          Content.text('Earlier question'),
          Content.model([TextPart('Earlier answer')]),
        ],
      );

      expect(reply, 'Answer');
      expect(receivedContents!.map((content) => content.role), [
        'user',
        'model',
        'user',
      ]);
    });

    test('does not retry a 429 resource-exhausted response', () async {
      var attempts = 0;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) async {
          attempts++;
          throw GenerativeAIException(
            'Resource exhausted: per-minute quota exceeded',
          );
        },
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>()
              .having((error) => error.kind, 'kind', AiServiceErrorKind.api)
              .having(
                (error) => error.message,
                'message',
                contains('rate limit or usage quota'),
              ),
        ),
      );
      expect(attempts, 1);
    });

    test('retries 503 twice with backoff and redacts the API key', () async {
      const apiKey = 'TEST_GEMINI_KEY_SECRET';
      final logs = <String>[];
      var attempts = 0;
      final service = AiService(
        apiKey: apiKey,
        connectivityChecker: () async => true,
        debugLogger: logs.add,
        generateContent: (_) async {
          attempts++;
          if (attempts < 3) {
            throw GenerativeAIException(
              'Server Error [503]: unavailable; key=$apiKey',
            );
          }
          return 'Recovered';
        },
      );

      final reply = await service.sendMessage('Hello');

      expect(reply, 'Recovered');
      expect(attempts, 3);
      expect(logs.any((message) => message.contains('HTTP 503')), isTrue);
      expect(
        logs.any((message) => message.contains('retry 1/2 after 500 ms')),
        isTrue,
      );
      expect(
        logs.any((message) => message.contains('retry 2/2 after 1000 ms')),
        isTrue,
      );
      expect(logs.join('\n'), isNot(contains(apiKey)));
      expect(logs.join('\n'), contains('[REDACTED]'));
    });

    test(
      'shows a friendly unavailable message after bounded 503 retries',
      () async {
        var attempts = 0;
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (_) async {
            attempts++;
            throw GenerativeAIException('Server Error [503]: unavailable');
          },
        );

        await expectLater(
          service.sendMessage('Hello'),
          throwsA(
            isA<AiServiceException>()
                .having((error) => error.kind, 'kind', AiServiceErrorKind.api)
                .having(
                  (error) => error.message,
                  'message',
                  contains('temporarily unavailable'),
                ),
          ),
        );
        expect(attempts, 3);
      },
    );

    test('includes retries in the total request timeout', () async {
      var attempts = 0;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        requestTimeout: const Duration(milliseconds: 5),
        generateContent: (_) async {
          attempts++;
          throw GenerativeAIException('Server Error [503]: unavailable');
        },
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.kind,
            'kind',
            AiServiceErrorKind.timeout,
          ),
        ),
      );
      expect(attempts, 1);
    });
  });

  group('ChatNotifier', () {
    test('keeps the welcome message scoped to the session role', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(chatProvider.notifier);
      expect(
        container.read(chatProvider).messages.single.text,
        contains('strictly private to Her profile'),
      );

      notifier.clearChat();

      expect(
        container.read(chatProvider).messages.single.text,
        contains('strictly private to Her profile'),
      );
    });

    test(
      'does not expose one session role conversation to the other',
      () async {
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (_) async => 'Private response',
        );
        final container = ProviderContainer(
          overrides: [aiServiceProvider.overrideWithValue(service)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(chatProvider.notifier);
        await notifier.sendMessage('Mother private question');
        container.read(coupleProvider.notifier).setRole(UserRole.father);

        final fatherMessages = container.read(chatProvider).messages;
        expect(fatherMessages, hasLength(1));
        expect(fatherMessages.single.text, contains('strictly private to His'));
        expect(
          fatherMessages.map((message) => message.text),
          isNot(contains('Mother private question')),
        );

        container.read(coupleProvider.notifier).setRole(UserRole.mother);
        expect(
          container.read(chatProvider).messages.map((message) => message.text),
          contains('Mother private question'),
        );
      },
    );

    test(
      'retries a failed message without replaying that failed turn',
      () async {
        var attempts = 0;
        List<Content>? retryContents;
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (contents) async {
            attempts++;
            if (attempts == 1) {
              throw GenerativeAIException('429 quota exceeded');
            }
            retryContents = contents;
            return 'Recovered answer';
          },
        );
        final container = ProviderContainer(
          overrides: [aiServiceProvider.overrideWithValue(service)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(chatProvider.notifier);
        await notifier.sendMessage('My question');

        final failedState = container.read(chatProvider);
        expect(failedState.messages.last.isError, isTrue);
        expect(failedState.messages.last.retryPrompt, 'My question');

        await notifier.retryLastFailedMessage();

        final recoveredState = container.read(chatProvider);
        expect(recoveredState.messages.last.text, 'Recovered answer');
        expect(recoveredState.messages.last.isError, isFalse);
        expect(recoveredState.messages, hasLength(3));
        expect(retryContents, hasLength(1));
        expect(attempts, 2);
      },
    );

    test('limits prior conversation history to twelve messages', () async {
      List<Content>? latestContents;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (contents) async {
          latestContents = contents;
          return 'Answer';
        },
      );
      final container = ProviderContainer(
        overrides: [aiServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(chatProvider.notifier);
      for (var index = 0; index < 7; index++) {
        await notifier.sendMessage('Question $index');
      }

      expect(latestContents, hasLength(13));
    });

    test('discards an in-flight response after clearing the chat', () async {
      final requestStarted = Completer<void>();
      final pendingResponse = Completer<String?>();
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) {
          requestStarted.complete();
          return pendingResponse.future;
        },
      );
      final container = ProviderContainer(
        overrides: [aiServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(chatProvider.notifier);
      final sendFuture = notifier.sendMessage('Old question');
      await requestStarted.future;

      notifier.clearChat();
      pendingResponse.complete('Stale answer');
      await sendFuture;

      final state = container.read(chatProvider);
      expect(state.messages, hasLength(1));
      expect(state.messages.single.isUser, isFalse);
      expect(
        state.messages.single.text,
        contains('strictly private to Her profile'),
      );
      expect(state.isLoading, isFalse);
    });
  });
}
