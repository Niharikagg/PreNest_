import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/advisor/ai_provider.dart';
import 'package:prenest/features/advisor/chat_screen.dart';

class _PresetChatNotifier extends ChatNotifier {
  _PresetChatNotifier(this._presetState);

  final ChatState _presetState;

  @override
  ChatState build() => _presetState;
}

String _plainText(InlineSpan span) {
  if (span is! TextSpan) return '';
  return '${span.text ?? ''}${span.children?.map(_plainText).join() ?? ''}';
}

bool _containsBoldPhrase(InlineSpan span, String phrase) {
  if (span is! TextSpan) return false;
  final hasBoldPhrase =
      (span.text?.contains(phrase) ?? false) &&
      span.style?.fontWeight == FontWeight.w700;
  return hasBoldPhrase ||
      (span.children?.any((child) => _containsBoldPhrase(child, phrase)) ??
          false);
}

void main() {
  testWidgets('assistant Markdown renders formatting without raw markers', (
    tester,
  ) async {
    const response = '''
# A gentle reminder

**Nourish well:** Eat colorful foods and drink water.

- Take a calm walk
- Rest when you need to

1. Write down your question
2. Ask your clinician

A second paragraph keeps the answer easy to read.''';
    final state = ChatState(
      messages: [
        ChatMessage(text: response, isUser: false, timestamp: DateTime(2025)),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatProvider.overrideWith(() => _PresetChatNotifier(state)),
        ],
        child: const MaterialApp(home: ChatScreen()),
      ),
    );

    final markdownFinder = find.byType(MarkdownBody);
    expect(markdownFinder, findsOneWidget);
    final markdown = tester.widget<MarkdownBody>(markdownFinder);
    expect(markdown.softLineBreak, isTrue);
    expect(markdown.styleSheet!.pPadding, const EdgeInsets.only(bottom: 8));
    expect(markdown.styleSheet!.blockSpacing, 6);

    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    expect(
      richTexts.any(
        (widget) => _containsBoldPhrase(widget.text, 'Nourish well:'),
      ),
      isTrue,
    );
    expect(find.text('•'), findsNWidgets(2));
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);

    final renderedText = [
      ...richTexts.map((widget) => _plainText(widget.text)),
      ...tester
          .widgetList<Text>(find.byType(Text))
          .map((widget) => widget.data ?? ''),
    ].join();
    expect(renderedText, isNot(contains('**')));
    expect(renderedText, isNot(contains('*')));
    expect(renderedText, isNot(contains('#')));
    expect(renderedText, contains('A gentle reminder'));
    expect(renderedText, contains('A second paragraph'));
  });
}
