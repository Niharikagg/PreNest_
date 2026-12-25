import 'dart:convert';

import '../../core/security/secure_key_storage.dart';

/// Persists user-confirmed test-name corrections so future extractions can
/// suggest the verified canonical name. Secure storage is preferred with an
/// in-memory fallback for tests and mock storage environments.
class NameAliasStore {
  NameAliasStore({required this.secureStorage});

  final SecureKeyStorage secureStorage;
  final Map<String, String> _memory = {};

  static String _normalize(String rawName) {
    return rawName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }

  static String _key(String rawName) =>
      'prenest_name_alias:${_normalize(rawName)}';

  /// Returns the canonical name previously saved for [rawName], if any.
  Future<String?> readAlias(String rawName) async {
    final key = _key(rawName);
    try {
      final secureValue = await secureStorage.read(key: key);
      if (secureValue != null) {
        return _decodeCanonical(secureValue);
      }
    } on Exception {
      // Fall back to in-memory storage when secure storage is unavailable.
    }
    final memoryValue = _memory[key];
    return memoryValue == null ? null : _decodeCanonical(memoryValue);
  }

  /// Saves a correction from [rawName] to [canonicalName].
  Future<void> saveAlias({
    required String rawName,
    required String canonicalName,
    String? personId,
    DateTime? savedAt,
  }) async {
    final key = _key(rawName);
    final value = _encodeAlias(canonicalName, personId, savedAt);
    try {
      await secureStorage.write(key: key, value: value);
    } on Exception {
      // Fall back to in-memory storage when secure storage is unavailable.
    }
    _memory[key] = value;
  }

  /// Removes the alias for [rawName].
  Future<void> clearAlias(String rawName) async {
    final key = _key(rawName);
    try {
      await secureStorage.delete(key: key);
    } on Exception {
      // Ignore secure storage failures; clear memory regardless.
    }
    _memory.remove(key);
  }

  /// Clears all in-memory aliases. Secure storage entries are intentionally
  /// left intact to avoid deleting unrelated secure keys.
  void clearMemory() {
    _memory.clear();
  }

  static String _encodeAlias(
    String canonicalName,
    String? personId,
    DateTime? savedAt,
  ) {
    final alias = <String, Object?>{'canonicalName': canonicalName};
    if (personId != null) alias['personId'] = personId;
    if (savedAt != null) alias['savedAt'] = savedAt.toIso8601String();
    return jsonEncode(alias);
  }

  static String? _decodeCanonical(String value) {
    try {
      final decoded = jsonDecode(value) as Map<String, dynamic>;
      return decoded['canonicalName'] as String?;
    } on FormatException {
      return null;
    }
  }
}
