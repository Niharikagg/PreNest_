import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:prenest/features/advisor/ai_provider.dart';
import 'package:prenest/features/advisor/ai_service.dart';
import 'package:prenest/features/advisor/chat_screen.dart';

void main() {
  group('AiService', () {
    test('reports a missing API key instead of returning a demo response', () {
      final service = AiService(apiKey: '  ');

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

    test('reports unavailable internet without calling Gemini', () async {
      var generated = false;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => false,
        generateContent: (_) async {
          generated = true;
          return 'unexpected';
        },
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>()
              .having((error) => error.kind, 'kind', AiServiceErrorKind.offline)
              .having(
                (error) => error.message,
                'message',
                contains('internet'),
              ),
        ),
      );
      expect(generated, isFalse);
    });

    test('sends prior user and assistant messages to Gemini', () async {
      List<Content>? received;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (contents) async {
          received = contents;
          return 'A real response';
        },
      );

      final response = await service.sendMessage(
        'Follow-up question',
        history: [
          Content.text('Earlier question'),
          Content.model([TextPart('Earlier answer')]),
        ],
      );

      expect(response, 'A real response');
      expect(received!.map((content) => content.role), [
        'user',
        'model',
        'user',
      ]);
      expect((received![0].parts.single as TextPart).text, 'Earlier question');
      expect((received![1].parts.single as TextPart).text, 'Earlier answer');
      expect(
        (received![2].parts.single as TextPart).text,
        'Follow-up question',
      );
    });

    test(
      'surfaces Gemini API errors without substituting a response',
      () async {
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (_) async =>
              throw GenerativeAIException('quota limit'),
        );

        await expectLater(
          service.sendMessage('Hello'),
          throwsA(
            isA<AiServiceException>()
                .having((error) => error.kind, 'kind', AiServiceErrorKind.api)
                .having((error) => error.message, 'message', contains('quota')),
          ),
        );
      },
    );

    test('gives a brief retry message for Gemini 503 errors', () async {
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) async =>
            throw GenerativeAIException('503 Service Unavailable'),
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
    });

    test(
      'does not expose raw details for unexpected request failures',
      () async {
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (_) async =>
              throw Exception('private transport detail'),
        );

        await expectLater(
          service.sendMessage('Hello'),
          throwsA(
            isA<AiServiceException>()
                .having(
                  (error) => error.kind,
                  'kind',
                  AiServiceErrorKind.request,
                )
                .having(
                  (error) => error.message,
                  'message',
                  isNot(contains('private transport detail')),
                ),
          ),
        );
      },
    );

    test('reports request timeouts', () async {
      final response = Completer<String?>();
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        requestTimeout: const Duration(milliseconds: 1),
        generateContent: (_) => response.future,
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
      response.complete('late response');
    });

    test('rejects empty Gemini responses', () async {
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) async => '  ',
      );

      await expectLater(
        service.sendMessage('Hello'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.kind,
            'kind',
            AiServiceErrorKind.emptyResponse,
          ),
        ),
      );
    });

    test('classifies connection failures as offline', () async {
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) async => throw const SocketException('offline'),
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
    });
  });

  group('ChatNotifier', () {
    test(
      'keeps successful conversation history and retries failed turns',
      () async {
        final requests = <List<Content>>[];
        var requestCount = 0;
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (contents) async {
            requests.add(contents);
            requestCount++;
            if (requestCount == 2) {
              throw const SocketException('offline');
            }
            return requestCount == 1 ? 'First answer' : 'Retried answer';
          },
        );
        final container = ProviderContainer(
          overrides: [aiServiceProvider.overrideWithValue(service)],
        );
        addTearDown(container.dispose);
        final notifier = container.read(chatProvider.notifier);

        await notifier.sendMessage('First question');
        await notifier.sendMessage('Question that needs a retry');

        expect(container.read(chatProvider).messages.last.isError, isTrue);
        expect(requests[1].map((content) => content.role), [
          'user',
          'model',
          'user',
        ]);
        expect(
          (requests[1].first.parts.single as TextPart).text,
          contains('First question'),
        );
        expect(
          (requests[0].last.parts.single as TextPart).text,
          contains('Partner profile role: Her'),
        );
        expect(
          (requests[0].last.parts.single as TextPart).text,
          isNot(contains('Priya')),
        );

        await notifier.retryLastFailedMessage();

        final finalState = container.read(chatProvider);
        expect(
          finalState.messages.where((message) => message.isUser),
          hasLength(2),
        );
        expect(
          finalState.messages.where((message) => message.isError),
          isEmpty,
        );
        expect(finalState.messages.last.text, 'Retried answer');
        expect(requests[2].map((content) => content.role), [
          'user',
          'model',
          'user',
        ]);
        expect(
          (requests[2].last.parts.single as TextPart).text,
          contains('Question that needs a retry'),
        );
      },
    );

    test(
      'retrying an older failure preserves later turns and blocks duplicates',
      () async {
        final requests = <List<Content>>[];
        var requestCount = 0;
        final retryResponse = Completer<String?>();
        final service = AiService(
          apiKey: 'test-key',
          connectivityChecker: () async => true,
          generateContent: (contents) async {
            requests.add(contents);
            requestCount++;
            if (requestCount == 1) {
              throw const SocketException('offline');
            }
            if (requestCount == 2) return 'Later answer';
            return retryResponse.future;
          },
        );
        final container = ProviderContainer(
          overrides: [aiServiceProvider.overrideWithValue(service)],
        );
        addTearDown(container.dispose);
        final notifier = container.read(chatProvider.notifier);

        await notifier.sendMessage('First question fails');
        await notifier.sendMessage('Later question');
        expect(container.read(chatProvider).messages.last.text, 'Later answer');

        final retryRequest = notifier.retryLastFailedMessage();
        await Future<void>.delayed(Duration.zero);
        await notifier.retryLastFailedMessage();
        await notifier.sendMessage('Duplicate during retry');

        expect(requestCount, 3);
        expect(requests[2], hasLength(1));
        expect(
          (requests[2].single.parts.single as TextPart).text,
          contains('First question fails'),
        );
        expect(
          (requests[2].single.parts.single as TextPart).text,
          isNot(contains('Later question')),
        );

        retryResponse.complete('Recovered first answer');
        await retryRequest;

        final messages = container.read(chatProvider).messages;
        expect(messages.map((message) => message.text), [
          "Hi, I'm PreNest. How can I help you today?",
          'First question fails',
          'Recovered first answer',
          'Later question',
          'Later answer',
        ]);
        expect(messages.where((message) => message.isError), isEmpty);
      },
    );

    test('ignores additional messages while a request is loading', () async {
      final response = Completer<String?>();
      var requestCount = 0;
      final service = AiService(
        apiKey: 'test-key',
        connectivityChecker: () async => true,
        generateContent: (_) {
          requestCount++;
          return response.future;
        },
      );
      final container = ProviderContainer(
        overrides: [aiServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      final notifier = container.read(chatProvider.notifier);

      final request = notifier.sendMessage('First question');
      await Future<void>.delayed(Duration.zero);
      await notifier.sendMessage('Duplicate question');

      expect(requestCount, 1);
      expect(container.read(chatProvider).isLoading, isTrue);
      expect(
        container
            .read(chatProvider)
            .messages
            .where((message) => message.isUser),
        hasLength(1),
      );

      response.complete('Answer');
      await request;
    });
  });

  testWidgets('shows connection errors and lets the user retry', (
    WidgetTester tester,
  ) async {
    var requestCount = 0;
    final service = AiService(
      apiKey: 'test-key',
      connectivityChecker: () async => true,
      generateContent: (_) async {
        requestCount++;
        if (requestCount == 1) {
          throw const SocketException('offline');
        }
        return 'Gemini is available again.';
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [aiServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(home: ChatScreen()),
      ),
    );
    expect(find.textContaining('Gemini uses the internet'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Explain TSH');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not connect to Gemini'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(
      find.text('Gemini is available again.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
    expect(requestCount, 2);
  });

  testWidgets('renders basic Markdown formatting in assistant messages', (
    WidgetTester tester,
  ) async {
    final service = AiService(
      apiKey: 'test-key',
      connectivityChecker: () async => true,
      generateContent: (_) async =>
          '# Heading\n\n- **Important**\n1. *Be kind*\n2) Inline `code`\n'
          '```dart\nfinal x = 1;\n```',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [aiServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(home: ChatScreen()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    final important = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Important'),
      ),
    );
    expect(
      (important.text as TextSpan).children!.single.style!.fontWeight,
      FontWeight.bold,
    );
    final beKind = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains('Be kind'),
      ),
    );
    expect(
      (beKind.text as TextSpan).children!.single.style!.fontStyle,
      FontStyle.italic,
    );
    final heading = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'Heading',
      ),
    );
    expect((heading.text as TextSpan).style!.fontSize, greaterThan(14));
    expect(find.text('• '), findsOneWidget);
    expect(find.text('1. '), findsOneWidget);
    expect(find.text('2) '), findsOneWidget);
    final inlineCode = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'Inline code',
      ),
    );
    final codeSpan = (inlineCode.text as TextSpan).children!.last as TextSpan;
    expect(codeSpan.text, 'code');
    expect(find.text('final x = 1;'), findsOneWidget);
  });
}
