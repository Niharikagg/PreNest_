import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/security/secure_key_storage.dart';

/// A partner's explicit grant to view period lab summaries and tasks.
@immutable
class PartnerAccessGrant {
  const PartnerAccessGrant({
    required this.coupleId,
    required this.granterId,
    required this.partnerId,
    required this.grantedAt,
    this.scope = 'periodLabSummary',
  });

  factory PartnerAccessGrant.fromJson(Map<String, dynamic> json) {
    return PartnerAccessGrant(
      coupleId: json['coupleId'] as String,
      granterId: json['granterId'] as String,
      partnerId: json['partnerId'] as String,
      grantedAt: DateTime.parse(json['grantedAt'] as String),
      scope: json['scope'] as String? ?? 'periodLabSummary',
    );
  }

  final String coupleId;
  final String granterId;
  final String partnerId;
  final DateTime grantedAt;
  final String scope;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'coupleId': coupleId,
    'granterId': granterId,
    'partnerId': partnerId,
    'grantedAt': grantedAt.toIso8601String(),
    'scope': scope,
  };

  Map<String, dynamic> toMap() => toJson();
}

/// Secure-storage-backed store for explicit partner-access grants, with an
/// in-memory fallback for tests and mock storage environments.
class PartnerAccessStore {
  PartnerAccessStore({required this.secureStorage});

  final SecureKeyStorage secureStorage;
  final Map<String, PartnerAccessGrant> _memory = {};

  static String _key({
    required String coupleId,
    required String granterId,
    required String partnerId,
  }) => 'prenest_partner_access:$coupleId:$granterId:$partnerId';

  /// Returns the active grant from [granterId] to [partnerId] in [coupleId],
  /// if any.
  Future<PartnerAccessGrant?> getGrant({
    required String coupleId,
    required String granterId,
    required String partnerId,
  }) async {
    final key = _key(
      coupleId: coupleId,
      granterId: granterId,
      partnerId: partnerId,
    );
    try {
      final secureValue = await secureStorage.read(key: key);
      if (secureValue != null) {
        return PartnerAccessGrant.fromJson(
          jsonDecode(secureValue) as Map<String, dynamic>,
        );
      }
    } on Exception {
      // Fall back to in-memory storage when secure storage is unavailable.
    }
    return _memory[key];
  }

  /// Records an explicit grant from [granterId] to [partnerId].
  Future<void> grantAccess({
    required String coupleId,
    required String granterId,
    required String partnerId,
    required DateTime grantedAt,
    String scope = 'periodLabSummary',
  }) async {
    final grant = PartnerAccessGrant(
      coupleId: coupleId,
      granterId: granterId,
      partnerId: partnerId,
      grantedAt: grantedAt,
      scope: scope,
    );
    final key = _key(
      coupleId: coupleId,
      granterId: granterId,
      partnerId: partnerId,
    );
    try {
      await secureStorage.write(key: key, value: jsonEncode(grant.toJson()));
    } on Exception {
      // Fall back to in-memory storage when secure storage is unavailable.
    }
    _memory[key] = grant;
  }

  /// Revokes access from [granterId] to [partnerId].
  Future<void> revokeAccess({
    required String coupleId,
    required String granterId,
    required String partnerId,
  }) async {
    final key = _key(
      coupleId: coupleId,
      granterId: granterId,
      partnerId: partnerId,
    );
    try {
      await secureStorage.delete(key: key);
    } on Exception {
      // Ignore secure storage failures; clear memory regardless.
    }
    _memory.remove(key);
  }

  /// Whether [granterId] has explicitly granted [partnerId] access.
  Future<bool> hasAccess({
    required String coupleId,
    required String granterId,
    required String partnerId,
  }) async =>
      (await getGrant(
        coupleId: coupleId,
        granterId: granterId,
        partnerId: partnerId,
      )) !=
      null;

  void clearMemory() {
    _memory.clear();
  }
}
