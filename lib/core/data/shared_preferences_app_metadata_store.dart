import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/app_metadata_store.dart';

class SharedPreferencesAppMetadataStore implements AppMetadataStore {
  const SharedPreferencesAppMetadataStore();

  static const _keyPrefix = 'prenest.app_metadata.';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  Future<void> initialize() async {
    await _preferences;
  }

  @override
  Future<String?> readAppMetadata(String key) async {
    final preferences = await _preferences;
    return preferences.getString('$_keyPrefix$key');
  }

  @override
  Future<Map<String, String>> readAppMetadataByPrefix(String prefix) async {
    final preferences = await _preferences;
    final fullPrefix = '$_keyPrefix$prefix';
    final values = <String, String>{};
    for (final key in preferences.getKeys()) {
      if (!key.startsWith(fullPrefix)) continue;
      final value = preferences.getString(key);
      if (value == null) {
        throw FormatException('Saved app metadata "$key" is not a string.');
      }
      values[key.substring(_keyPrefix.length)] = value;
    }
    return values;
  }

  @override
  Future<void> writeAppMetadata(String key, String value) async {
    final preferences = await _preferences;
    final saved = await preferences.setString('$_keyPrefix$key', value);
    if (!saved) {
      throw StateError('SharedPreferences did not save app metadata.');
    }
  }
}
