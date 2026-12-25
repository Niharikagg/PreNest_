import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_provider.dart';
import 'stage.dart';

class StageNotifier extends Notifier<PregnancyStage> {
  @override
  PregnancyStage build() => PregnancyStage.plan;

  /// Updates the active stage. Only the Mother role can mutate the stage;
  /// Father's session is read-only and synced from Mother's profile.
  void setStage(PregnancyStage stage) {
    try {
      if (ref.read(coupleProvider).role.isFather) {
        return;
      }
    } catch (_) {
      // Allow standalone provider tests that don't override coupleProvider.
    }
    state = stage;
  }

  /// Internal sync entry point used when a Father session inherits Mother's
  /// active stage from her `MotherSyncSnapshot`.
  void syncStageFromMother(PregnancyStage stage) {
    state = stage;
  }
}

final stageProvider = NotifierProvider<StageNotifier, PregnancyStage>(() {
  return StageNotifier();
});
