import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/theme.dart';

/// Immutable state for the daily Hydration Tracker persisted on-device.
@immutable
class HydrationState {
  const HydrationState({
    required this.dateKey,
    this.glasses = 0,
    this.dailyGoal = 8,
  });

  final String dateKey;
  final int glasses;
  final int dailyGoal;

  double get progress =>
      dailyGoal <= 0 ? 0.0 : (glasses / dailyGoal).clamp(0.0, 1.0);

  HydrationState copyWith({String? dateKey, int? glasses, int? dailyGoal}) {
    return HydrationState(
      dateKey: dateKey ?? this.dateKey,
      glasses: glasses ?? this.glasses,
      dailyGoal: dailyGoal ?? this.dailyGoal,
    );
  }
}

/// Manages daily water intake count on Home with local [SharedPreferences]
/// persistence and automatic daily reset when the calendar date changes.
class HydrationNotifier extends Notifier<HydrationState> {
  static const String _prefDateKey = 'prenest_hydration_date';
  static const String _prefCountKey = 'prenest_hydration_glasses';
  static const String _prefGoalKey = 'prenest_hydration_goal';

  static String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  @override
  HydrationState build() {
    final today = _todayKey();
    unawaited(_hydrate(today));
    return HydrationState(dateKey: today, glasses: 0, dailyGoal: 8);
  }

  Future<void> _hydrate(String today) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDate = prefs.getString(_prefDateKey);
      final savedGoal = prefs.getInt(_prefGoalKey) ?? 8;
      if (savedDate == today) {
        final savedCount = prefs.getInt(_prefCountKey) ?? 0;
        if (state.dateKey == today) {
          state = HydrationState(
            dateKey: today,
            glasses: savedCount.clamp(0, 30),
            dailyGoal: savedGoal.clamp(1, 20),
          );
        }
      } else {
        await prefs.setString(_prefDateKey, today);
        await prefs.setInt(_prefCountKey, 0);
        if (state.dateKey == today) {
          state = HydrationState(
            dateKey: today,
            glasses: 0,
            dailyGoal: savedGoal.clamp(1, 20),
          );
        }
      }
    } catch (_) {
      // Keep in-memory state working when platform channels are unavailable.
    }
  }

  Future<void> _persist(HydrationState next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefDateKey, next.dateKey);
      await prefs.setInt(_prefCountKey, next.glasses);
      await prefs.setInt(_prefGoalKey, next.dailyGoal);
    } catch (_) {
      // Ignore persistence errors in environments without SharedPreferences.
    }
  }

  void _ensureToday() {
    final today = _todayKey();
    if (state.dateKey != today) {
      state = state.copyWith(dateKey: today, glasses: 0);
    }
  }

  void increment() {
    _ensureToday();
    final next = state.copyWith(glasses: (state.glasses + 1).clamp(0, 30));
    state = next;
    unawaited(_persist(next));
  }

  void decrement() {
    _ensureToday();
    final next = state.copyWith(glasses: (state.glasses - 1).clamp(0, 30));
    state = next;
    unawaited(_persist(next));
  }

  void resetToday() {
    final next = state.copyWith(dateKey: _todayKey(), glasses: 0);
    state = next;
    unawaited(_persist(next));
  }
}

final hydrationProvider = NotifierProvider<HydrationNotifier, HydrationState>(
  HydrationNotifier.new,
);

/// Clean Hydration Tracker card rendered directly on the Home tab.
class HomeHydrationTrackerCard extends ConsumerWidget {
  const HomeHydrationTrackerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hydration = ref.watch(hydrationProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final goalReached = hydration.glasses >= hydration.dailyGoal;

    return Container(
      key: const ValueKey('home-hydration-tracker-card'),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        boxShadow: AppTheme.softShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppTheme.tintSky,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.water_drop_outlined,
                  size: 18,
                  color: AppTheme.primaryTeal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Hydration',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      goalReached
                          ? 'Daily goal reached — nice work!'
                          : '${hydration.glasses} of ${hydration.dailyGoal} glasses today • resets daily',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('hydration-reset-button'),
                tooltip: 'Reset today',
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: AppTheme.textMuted,
                ),
                onPressed: hydration.glasses == 0
                    ? null
                    : () => ref.read(hydrationProvider.notifier).resetToday(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Semantics(
                button: true,
                label: 'Remove',
                child: Material(
                  key: const ValueKey('hydration-decrement-button'),
                  color: hydration.glasses <= 0
                      ? AppTheme.surfaceMuted.withValues(alpha: 0.6)
                      : AppTheme.surfaceMuted,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: hydration.glasses <= 0
                        ? null
                        : () =>
                              ref.read(hydrationProvider.notifier).decrement(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.remove_rounded,
                        size: 20,
                        color: hydration.glasses <= 0
                            ? AppTheme.textMuted.withValues(alpha: 0.5)
                            : AppTheme.textDark,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 28),
              Text(
                '${hydration.glasses} / ${hydration.dailyGoal}',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(width: 28),
              Semantics(
                button: true,
                label: '+1 Glass',
                child: Material(
                  key: const ValueKey('hydration-increment-button'),
                  color: colorScheme.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () =>
                        ref.read(hydrationProvider.notifier).increment(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.add_rounded,
                        size: 22,
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: hydration.progress,
              minHeight: 5,
              backgroundColor: AppTheme.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}
