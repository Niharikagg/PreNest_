import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';

/// Handles private file uploads, downloads, signed URLs, and deletion for
/// PreNest's `lab-reports` and `media-vault` Supabase Storage buckets.
///
/// Objects are always scoped to `<coupleId>/<fileName>` to match the Storage
/// Row-Level Security policies defined in `supabase/schema.sql`.
///
/// When [SupabaseConfig.isConfigured] is `false` (or no session exists), all
/// methods perform a safe no-op fallback and return `null` / `false`.
class SupabaseStorageService {
  const SupabaseStorageService({SupabaseClient? client})
    : _explicitClient = client;

  static const String labReportsBucket = 'lab-reports';
  static const String mediaVaultBucket = 'media-vault';

  final SupabaseClient? _explicitClient;

  SupabaseClient? get _clientOrNull {
    if (_explicitClient != null) return _explicitClient;
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Whether cloud storage is configured and initialized.
  bool get isAvailable => _clientOrNull != null;

  /// Builds the RLS-scoped storage object path `<coupleId>/<fileName>`.
  String buildObjectPath({required String coupleId, required String fileName}) {
    final cleanCouple = coupleId.trim();
    final cleanFile = fileName.trim().replaceAll('\\', '/').split('/').last;
    return '$cleanCouple/$cleanFile';
  }

  /// Uploads raw bytes to the `lab-reports` bucket and returns the stored
  /// object path, or `null` on offline fallback / failure.
  Future<String?> uploadLabReport({
    required String coupleId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/pdf',
  }) {
    return _uploadBytes(
      bucket: labReportsBucket,
      coupleId: coupleId,
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );
  }

  /// Uploads raw bytes to the `media-vault` bucket and returns the stored
  /// object path, or `null` on offline fallback / failure.
  Future<String?> uploadVaultMedia({
    required String coupleId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) {
    return _uploadBytes(
      bucket: mediaVaultBucket,
      coupleId: coupleId,
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );
  }

  /// Generates a time-limited signed URL for a private file in either bucket.
  Future<String?> createSignedUrl({
    required String bucket,
    required String storagePath,
    int expiresInSeconds = 3600,
  }) async {
    final client = _clientOrNull;
    if (client == null || storagePath.trim().isEmpty) return null;

    try {
      return await client.storage
          .from(bucket)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (error) {
      debugPrint('Supabase createSignedUrl failed ($bucket): $error');
      return null;
    }
  }

  /// Downloads file bytes directly from a private bucket.
  Future<Uint8List?> downloadBytes({
    required String bucket,
    required String storagePath,
  }) async {
    final client = _clientOrNull;
    if (client == null || storagePath.trim().isEmpty) return null;

    try {
      return await client.storage.from(bucket).download(storagePath);
    } catch (error) {
      debugPrint('Supabase downloadBytes failed ($bucket): $error');
      return null;
    }
  }

  /// Deletes a file from a private bucket. Returns `true` if deleted.
  Future<bool> deleteFile({
    required String bucket,
    required String storagePath,
  }) async {
    final client = _clientOrNull;
    if (client == null || storagePath.trim().isEmpty) return false;

    try {
      await client.storage.from(bucket).remove(<String>[storagePath]);
      return true;
    } catch (error) {
      debugPrint('Supabase deleteFile failed ($bucket): $error');
      return false;
    }
  }

  Future<String?> _uploadBytes({
    required String bucket,
    required String coupleId,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final client = _clientOrNull;
    if (client == null || coupleId.trim().isEmpty || fileName.trim().isEmpty) {
      return null;
    }

    final objectPath = buildObjectPath(coupleId: coupleId, fileName: fileName);
    try {
      await client.storage
          .from(bucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: true),
          );
      return objectPath;
    } catch (error) {
      debugPrint('Supabase upload failed ($bucket): $error');
      return null;
    }
  }
}
