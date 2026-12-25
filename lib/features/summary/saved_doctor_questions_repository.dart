import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contracts/app_metadata_store.dart';
import '../../core/di.dart';

class SavedDoctorQuestionsRepository {
  SavedDoctorQuestionsRepository(this._store);

  static const _metadataKey = 'doctor_saved_questions_v1';
  final AppMetadataStore _store;

  Future<List<String>> getQuestions({
    List<String> initialQuestions = const [],
  }) async {
    final encoded = await _store.readAppMetadata(_metadataKey);
    if (encoded == null) return initialQuestions;
    final decoded = jsonDecode(encoded);
    if (decoded is! List || decoded.any((question) => question is! String)) {
      throw const FormatException('Saved doctor questions are invalid.');
    }
    return decoded.cast<String>();
  }

  Future<void> saveQuestions(List<String> questions) {
    return _store.writeAppMetadata(_metadataKey, jsonEncode(questions));
  }
}

final savedDoctorQuestionsRepositoryProvider =
    Provider<SavedDoctorQuestionsRepository>((ref) {
      return SavedDoctorQuestionsRepository(
        ref.watch(appMetadataStoreProvider),
      );
    });
