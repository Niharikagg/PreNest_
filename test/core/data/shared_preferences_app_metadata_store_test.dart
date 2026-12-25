import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/data/shared_preferences_app_metadata_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('stores and reloads prefixed app metadata', () async {
    SharedPreferences.setMockInitialValues({});
    const store = SharedPreferencesAppMetadataStore();
    await store.writeAppMetadata(
      'symptom_day_log:2026-12-25',
      '{"tier":"worse"}',
    );

    const reloadedStore = SharedPreferencesAppMetadataStore();
    expect(
      await reloadedStore.readAppMetadata('symptom_day_log:2026-12-25'),
      '{"tier":"worse"}',
    );
    expect(await reloadedStore.readAppMetadataByPrefix('symptom_day_log:'), {
      'symptom_day_log:2026-12-25': '{"tier":"worse"}',
    });
  });
}
