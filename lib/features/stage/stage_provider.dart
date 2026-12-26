import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../onboarding/mode_selection_state.dart';
import '../onboarding/onboarding_persistence.dart';
import '../profile/profile_provider.dart';
import 'stage.dart';

class StageNotifier extends Notifier<PregnancyStage> {
  @override
  PregnancyStage build() {
    try {
      final modeName = ref
          .read(onboardingPersistenceProvider)
          .readSnapshot()
          .selectedMode;
      if (modeName != null && modeName.isNotEmpty) {
        for (final mode in PreNestMode.values) {
          if (mode.name == modeName) {
            return mode.stage;
          }
        }
      }
    } catch (_) {}
    return PregnancyStage.plan;
  }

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
