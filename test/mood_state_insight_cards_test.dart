import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/insights/mood_state_insight_card.dart';

void main() {
  testWidgets('split insight cards share data and preserve disclosures', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  PartnerSupportInsightCard(),
                  ClinicalStageInsightCard(),
                  DoctorVisitQuestionsCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mood & State Insights'), findsOneWidget);
    expect(find.text('Clinical Stage Insight'), findsOneWidget);
    expect(find.text('Questions for Your Next Doctor Visit'), findsOneWidget);
    expect(find.text('2 questions'), findsOneWidget);

    await tester.tap(find.text('Read more'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Source: '), findsOneWidget);

    await tester.tap(find.text('2 questions'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Are my baseline complete blood count and thyroid (TSH) levels in the ideal pre-pregnancy bracket?',
      ),
      findsOneWidget,
    );
  });
}
