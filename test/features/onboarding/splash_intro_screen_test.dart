import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/app/router.dart';
import 'package:prenest/core/l10n/app_l10n.dart';
import 'package:prenest/core/l10n/tts_service.dart';

void main() {
  testWidgets('shows the welcome and advances to onboarding', (tester) async {
    appRouter.go('/splash');
    final tts = _SilentTtsService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ttsServiceProvider.overrideWithValue(tts)],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );

    expect(find.text('PreNest, your body, your data.'), findsOneWidget);
    expect(
      find.text(
        'Your information is protected and you control what you share.',
      ),
      findsOneWidget,
    );
    expect(
      tts.spokenText,
      'PreNest, your body, your data. '
      'Your information is protected and you control what you share.',
    );
    expect(tts.speechRate, 0.58);

    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump();

    expect(find.text('Welcome to PreNest'), findsOneWidget);
  });
}

class _SilentTtsService extends TtsService {
  String? spokenText;
  double? speechRate;

  @override
  Future<void> speakAndWait(
    String text,
    AppLanguage lang, {
    double speechRate = 0.42,
  }) async {
    spokenText = text;
    this.speechRate = speechRate;
  }
}
