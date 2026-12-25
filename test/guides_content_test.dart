import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/guides/guides_provider.dart';

void main() {
  test('guide library has auditable metadata for every published article', () {
    expect(kSeedGuideArticles, hasLength(11));

    for (final article in kSeedGuideArticles) {
      expect(article.priority, greaterThan(0));
      expect(article.displayOrder, greaterThan(0));
      expect(article.source, isNotEmpty);
      expect(article.sourceUrl, startsWith('https://'));
      expect(article.lastReviewed, isNotEmpty);
      expect(article.region, isNotEmpty);
      expect(article.body, isNotEmpty);
    }
  });

  test('guide categories and priority ordering match the curated structure', () {
    final pregnancy = kSeedGuideArticles
        .where((article) => article.category == 'Pregnancy')
        .toList()
      ..sort((a, b) {
        final priorityOrder = b.priority.compareTo(a.priority);
        return priorityOrder != 0
            ? priorityOrder
            : a.displayOrder.compareTo(b.displayOrder);
      });
    final postpartum = kSeedGuideArticles
        .where((article) => article.category == 'Postpartum')
        .toList()
      ..sort((a, b) {
        final priorityOrder = b.priority.compareTo(a.priority);
        return priorityOrder != 0
            ? priorityOrder
            : a.displayOrder.compareTo(b.displayOrder);
      });

    expect(
      pregnancy.map((article) => article.title),
      [
        'Pregnancy Danger Signs',
        'ANC Visit Preparation',
        'Pregnancy Nutrition',
        'Iron & Anaemia',
      ],
    );
    expect(
      postpartum.map((article) => article.title),
      [
        'Postpartum Warning Signs',
        'Recovery & Breastfeeding',
        'Emotional Wellbeing',
      ],
    );
    expect(
      kSeedGuideArticles.map((article) => article.category).toSet(),
      {'Period & PCOS', 'Planning', 'Pregnancy', 'Postpartum', 'Partner'},
    );
  });
}
