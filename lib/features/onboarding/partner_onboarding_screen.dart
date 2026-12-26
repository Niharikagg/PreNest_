import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config/supabase_config.dart';
import '../profile/profile_provider.dart';
import '../sync/couple_sync_repository.dart';
import '../sync/supabase_couple_sync_repository.dart';
import 'entry_state.dart';
import 'onboarding_persistence.dart';

/// Partner Login & Profile Link screen:
/// 1. Ask for his Name (text field)
/// 2. Ask for the 6-character partner code (text field, no stage selection)
/// 3. Link his session as partner, auto-sync to active stage/mode, and route to /timeline.
class PartnerOnboardingScreen extends ConsumerStatefulWidget {
  const PartnerOnboardingScreen({super.key});

  @override
  ConsumerState<PartnerOnboardingScreen> createState() =>
      _PartnerOnboardingScreenState();
}

class _PartnerOnboardingScreenState
    extends ConsumerState<PartnerOnboardingScreen> {
  static const _backgroundColor = AppTheme.scaffoldBg;
  static const _wine = AppTheme.textDark;
  static const _dark = AppTheme.primaryTeal;
  static const _deep = AppTheme.warmRose;
  static const _light = AppTheme.primaryTealLight;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  String? _nameError;
  String? _codeError;
  bool _isConnecting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _onConnect() async {
    if (_isConnecting) return;

    final name = _nameController.text.trim();
    final rawCode = _codeController.text.trim().toUpperCase();

    setState(() {
      _nameError = name.isEmpty ? 'Please enter your name.' : null;
      _codeError = rawCode.length != 6
          ? 'Partner code must be 6 characters.'
          : null;
    });

    if (_nameError != null || _codeError != null) {
      return;
    }

    setState(() => _isConnecting = true);
    try {
      final repository = ref.read(coupleSyncRepositoryProvider);
      final MotherSyncSnapshot? syncSnapshot;
      if (repository is SupabaseCoupleSyncRepository &&
          SupabaseConfig.isConfigured) {
        final linkResult = await repository.linkFatherWithCode(rawCode);
        if (!mounted) return;
        syncSnapshot = linkResult?.snapshot;
        if (syncSnapshot == null || !syncSnapshot.inviteActive) {
          setState(() {
            _codeError =
                'Could not find an active partner code. Check the code, '
                'internet connection, and Supabase setup on both devices.';
          });
          return;
        }
      } else {
        if (SupabaseConfig.isConfigured) {
          setState(() {
            _codeError =
                'Cloud pairing is not ready. Check the Supabase setup and try again.';
          });
          return;
        }
        syncSnapshot = await repository.loadSnapshotByCode(rawCode);
        if (!mounted) return;
      }

      // 1. Link session as Father in coupleProvider (never picks stage manually).
      ref
          .read(coupleProvider.notifier)
          .completeOnboardingWithPartnerCode(
            partnerName: name,
            partnerCode: rawCode,
            syncedMotherSnapshot: syncSnapshot,
          );

      // 2. Bind Father's stage and mode to Mother's synced setup.
      ref.read(entryProvider.notifier).pairWithCode(rawCode);

      // 3. Persist Father's role, name & onboarding completion locally.
      unawaited(
        ref
            .read(onboardingPersistenceProvider)
            .setUserRole(UserRole.father.name),
      );
      unawaited(ref.read(onboardingPersistenceProvider).setDisplayName(name));
      unawaited(
        ref.read(onboardingPersistenceProvider).setOnboardingCompleted(true),
      );
      setOnboardingCompletedForRouter(true);

      if (SupabaseConfig.isConfigured) {
        final repo = ref.read(coupleSyncRepositoryProvider);
        if (repo is SupabaseCoupleSyncRepository) {
          unawaited(
            repo.upsertProfile(
              role: UserRole.father.name,
              displayName: name,
              preferredLang: 'en',
            ),
          );
        }
      }

      final matched = syncSnapshot != null && syncSnapshot.inviteActive;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            matched
                ? 'Connected as Him ($name). Synced to Her active stage.'
                : 'Entered as Him ($name). No local Her profile matched $rawCode yet — temporary unpaired state until cloud sync is connected.',
          ),
          backgroundColor: matched
              ? const Color(0xFF15803D)
              : AppTheme.primaryTealDark,
          duration: const Duration(seconds: 3),
        ),
      );

      // 4. Skip stage selection completely and route straight to Home (/timeline).
      if (mounted) context.go('/timeline');
    } catch (error) {
      debugPrint('Partner code connection failed: $error');
      if (mounted) {
        setState(() {
          _codeError =
              'Could not connect with that partner code. Check your internet connection and try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppTheme.textDark,
          onPressed: () => context.go('/onboarding'),
        ),
        title: const Text(
          'PRENEST',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
            letterSpacing: 1.8,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_backgroundColor, AppTheme.warmRoseLight],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -95,
              right: -85,
              width: 280,
              height: 280,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _light.withValues(alpha: 0.16),
                        _light.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -125,
              left: -100,
              width: 340,
              height: 340,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppTheme.warmRose.withValues(alpha: 0.15),
                        AppTheme.warmRose.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 450),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryTealLight,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: const Icon(
                              Icons.handshake_rounded,
                              color: _dark,
                              size: 34,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Join Her Care Circle',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Enter your name and the 6-character partner code '
                          'displayed on her PreNest home screen to link your '
                          'sessions.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.textMuted,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 27),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppTheme.borderLight),
                            boxShadow: [
                              BoxShadow(
                                color: _dark.withValues(alpha: 0.08),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildInputLabel('Your Name'),
                              TextField(
                                controller: _nameController,
                                autofocus: true,
                                textCapitalization: TextCapitalization.words,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: _wine,
                                ),
                                decoration: _inputDecoration(
                                  hintText: 'Enter your name',
                                  errorText: _nameError,
                                  prefixIcon: Icons.person_outline_rounded,
                                ),
                              ),
                              const SizedBox(height: 20),
                              _buildInputLabel('6-Character Partner Code'),
                              TextField(
                                controller: _codeController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(6),
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[a-zA-Z0-9]'),
                                  ),
                                ],
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 4,
                                  color: _wine,
                                ),
                                textAlign: TextAlign.center,
                                decoration: _inputDecoration(
                                  hintText: 'PNH8K2',
                                  errorText: _codeError,
                                  prefixIcon: Icons.vpn_key_outlined,
                                ),
                                onSubmitted: (_) => _onConnect(),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Use the six letters or numbers shown in her app.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _dark,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 24),
                              FilledButton(
                                onPressed: _isConnecting ? null : _onConnect,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _dark,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_isConnecting) ...[
                                      const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Flexible(
                                      child: Text(
                                        _isConnecting
                                            ? 'Connecting...'
                                            : 'Connect & Enter Partner Dashboard',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded, size: 18),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: _light.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: _deep.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 17,
                                      color: _deep,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Your stage is automatically synced from '
                                        'Her profile. We won\'t share '
                                        'your private answers with your partner.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _dark,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          color: _dark,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required String? errorText,
    required IconData prefixIcon,
  }) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );

    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        color: _dark.withValues(alpha: 0.55),
        letterSpacing: 0,
      ),
      errorText: errorText,
      prefixIcon: Icon(prefixIcon, color: _deep),
      filled: true,
      fillColor: AppTheme.scaffoldBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      enabledBorder: border(AppTheme.borderLight),
      focusedBorder: border(_deep),
      errorBorder: border(Colors.red.shade700),
      focusedErrorBorder: border(Colors.red.shade700),
    );
  }
}
