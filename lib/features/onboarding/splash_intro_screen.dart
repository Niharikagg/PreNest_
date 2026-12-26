import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/l10n/tts_service.dart';

class SplashIntroScreen extends ConsumerStatefulWidget {
  const SplashIntroScreen({super.key});

  @override
  ConsumerState<SplashIntroScreen> createState() => _SplashIntroScreenState();
}

class _SplashIntroScreenState extends ConsumerState<SplashIntroScreen>
    with TickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _breath;
  late final AnimationController _introController;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _subtitleOpacity;
  late final Animation<Offset> _titleSlide;
  bool _isFinishing = false;
  Timer? _minimumDisplayTimer;
  Timer? _speechTimeoutTimer;
  Completer<void>? _minimumDisplayCompleter;
  Completer<void>? _speechTimeoutCompleter;

  static const _spokenMessage =
      'PreNest, your body, your data. '
      'Your information is protected and you control what you share.';

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _breath = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOutSine,
    );
    _animationController.repeat(reverse: true);
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
    _titleOpacity = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOut,
    );
    _subtitleOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.3, 1, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.14), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _introController, curve: Curves.easeOutCubic),
        );
    _minimumDisplayCompleter = Completer<void>();
    _minimumDisplayTimer = Timer(
      const Duration(milliseconds: 2400),
      () => _minimumDisplayCompleter?.complete(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakIntro());
  }

  Future<void> _speakIntro() async {
    final tts = ref.read(ttsServiceProvider);
    final speechTimedOut = Completer<void>();
    _speechTimeoutCompleter = speechTimedOut;
    _speechTimeoutTimer = Timer(const Duration(seconds: 7), () {
      if (!speechTimedOut.isCompleted) speechTimedOut.complete();
      unawaited(tts.stop());
    });

    await Future.wait([
      Future.any([
        tts.speakAndWait(_spokenMessage, AppLanguage.en, speechRate: 0.58),
        speechTimedOut.future,
      ]),
      _minimumDisplayCompleter!.future,
    ]);
    _speechTimeoutTimer?.cancel();
    if (mounted) _finishIntro();
  }

  void _finishIntro() {
    if (_isFinishing || !mounted) return;
    _isFinishing = true;
    context.go(isOnboardingCompletedCached ? '/timeline' : '/onboarding');
  }

  @override
  void dispose() {
    _minimumDisplayTimer?.cancel();
    _speechTimeoutTimer?.cancel();
    if (!(_minimumDisplayCompleter?.isCompleted ?? true)) {
      _minimumDisplayCompleter!.complete();
    }
    if (!(_speechTimeoutCompleter?.isCompleted ?? true)) {
      _speechTimeoutCompleter!.complete();
    }
    _animationController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.warmRoseLight,
              AppTheme.scaffoldBg,
              AppTheme.scaffoldBg,
            ],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(
              top: -105,
              right: -85,
              child: _GlowOrb(size: 270, color: AppTheme.tintBlush),
            ),
            const Positioned(
              bottom: -130,
              left: -95,
              child: _GlowOrb(size: 290, color: AppTheme.tintPeach),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 224,
                        height: 224,
                        child: AnimatedBuilder(
                          animation: _breath,
                          builder: (context, _) {
                            final pulse = _breath.value;
                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 194 + pulse * 12,
                                  height: 194 + pulse * 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppTheme.warmRose.withValues(
                                      alpha: 0.08 + pulse * 0.04,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 174,
                                  height: 174,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.82),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.95,
                                      ),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppTheme.warmRose.withValues(
                                          alpha: 0.16,
                                        ),
                                        blurRadius: 34,
                                        offset: const Offset(0, 14),
                                      ),
                                    ],
                                  ),
                                ),
                                Transform.scale(
                                  scale: 0.96 + pulse * 0.04,
                                  child: Image.asset(
                                    'lib/features/onboarding/'
                                    'SmallSquareLogoJpg-removebg-preview.png',
                                    width: 142,
                                    height: 174,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                                Positioned(
                                  top: 28,
                                  right: 35,
                                  child: Transform.translate(
                                    offset: Offset(0, -4 + pulse * 8),
                                    child: const _Sparkle(
                                      size: 11,
                                      color: AppTheme.warmRose,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 40,
                                  left: 29,
                                  child: Transform.translate(
                                    offset: Offset(0, 4 - pulse * 8),
                                    child: const _Sparkle(
                                      size: 8,
                                      color: AppTheme.primaryTeal,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeTransition(
                        opacity: _titleOpacity,
                        child: SlideTransition(
                          position: _titleSlide,
                          child: const Text(
                            'PreNest, your body, your data.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.textDark,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FadeTransition(
                        opacity: _subtitleOpacity,
                        child: Text(
                          'Your information is protected and you control what you share.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppTheme.textMuted,
                                height: 1.55,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.52),
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.8),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.24),
            blurRadius: 8,
            spreadRadius: 3,
          ),
        ],
      ),
    );
  }
}
