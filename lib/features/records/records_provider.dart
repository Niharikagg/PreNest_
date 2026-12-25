import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di.dart';
import '../../core/models/medical_report.dart';
import '../../core/models/verified_result.dart';
import '../profile/profile_provider.dart';

final initialVerifiedResultsProvider = Provider<List<VerifiedResult>>((ref) {
  return const [];
});

final reportsByPersonProvider =
    FutureProvider.family<List<MedicalReport>, String>((ref, personId) {
      return ref.watch(databaseServiceProvider).getReportsByPerson(personId);
    });

class RecordsNotifier extends Notifier<List<VerifiedResult>> {
  @override
  List<VerifiedResult> build() {
    return List<VerifiedResult>.from(ref.watch(initialVerifiedResultsProvider));
  }

  Future<void> saveReport(MedicalReport report) async {
    final database = ref.read(databaseServiceProvider);
    await database.saveReport(report);
    state = [...state, ...report.toVerifiedResults()];
    ref.invalidate(reportsByPersonProvider(report.personId));
  }
}

final recordsProvider = NotifierProvider<RecordsNotifier, List<VerifiedResult>>(
  () {
    return RecordsNotifier();
  },
);

final activePartnerRecordsProvider = Provider<List<VerifiedResult>>((ref) {
  final records = ref.watch(recordsProvider);
  final activePartnerId = ref.watch(coupleProvider).activePartnerId;
  return records.where((r) => r.personId == activePartnerId).toList();
});
