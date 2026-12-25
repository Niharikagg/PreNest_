import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/care/care_screen.dart';
import 'package:prenest/features/together/together_screen.dart';
import 'package:prenest/features/timeline/timeline_screen.dart';

void main() {
  testWidgets(
    'CareScreen renders symptom checker, medicine reminders, and doctor visit questions',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: CareScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Care'), findsOneWidget);
      expect(find.text('Symptom Checker'), findsOneWidget);
      expect(find.text('Medicine Reminders'), findsOneWidget);
      expect(find.text('Questions for Your Next Doctor Visit'), findsOneWidget);
    },
  );

  testWidgets(
    'TogetherScreen renders partner support insight and couple quizzes',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: TogetherScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Together'), findsOneWidget);
      expect(find.text('Mood & State Insights'), findsOneWidget);
      expect(find.text('Couple Quizzes'), findsOneWidget);
    },
  );

  testWidgets(
    'TimelineScreen no longer has moved cards, media vault or symptom checker in explore',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: TimelineScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Journey'), findsOneWidget);
      expect(find.text('Medicine Reminders'), findsNothing);
      expect(find.text('Mood & State Insights'), findsNothing);
      expect(find.text('Questions for Your Next Doctor Visit'), findsNothing);
      expect(find.text('Couple Quizzes'), findsNothing);
      expect(find.text('Media Vault'), findsNothing);
      expect(find.text('Privacy & Lock'), findsOneWidget);
    },
  );
}
