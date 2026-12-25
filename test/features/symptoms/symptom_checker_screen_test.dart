import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/contracts/app_metadata_store.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/features/symptoms/symptom_checker_screen.dart';
import 'package:prenest/features/symptoms/symptom_day_log.dart';

void main() {
  testWidgets('red-flag daily log shows urgent guidance and saves tier', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final metadataStore = _MemoryMetadataStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appMetadataStoreProvider.overrideWithValue(metadataStore)],
        child: const MaterialApp(home: SymptomCheckerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Generate Summary'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Worse'));
    await tester.pumpAndSettle();

    final redFlag = find.widgetWithText(
      FilterChip,
      'Acute Severe One-Sided Abdominal Pain',
    );
    await tester.ensureVisible(redFlag);
    await tester.tap(redFlag);
    await tester.pumpAndSettle();
    expect(find.text('Urgent care guidance'), findsOneWidget);

    await tester.tap(find.text('Save Daily Log'));
    await tester.pumpAndSettle();

    final encoded = await metadataStore.readAppMetadata(
      'symptom_day_log:${SymptomDayLog.dateKeyFor(DateTime.now())}',
    );
    final saved = SymptomDayLog.fromJson(
      Map<String, Object?>.from(jsonDecode(encoded!) as Map),
    );
    expect(saved.tier, SymptomTier.worse);
    expect(saved.hasRedFlag, isTrue);
    expect(saved.symptomIds, contains('plan_acute_unilateral_pain'));
  });
}

class _MemoryMetadataStore implements AppMetadataStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> readAppMetadata(String key) async => _values[key];

  @override
  Future<Map<String, String>> readAppMetadataByPrefix(String prefix) async =>
      Map.fromEntries(
        _values.entries.where((entry) => entry.key.startsWith(prefix)),
      );

  @override
  Future<void> writeAppMetadata(String key, String value) async {
    _values[key] = value;
  }
}
