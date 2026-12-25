import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/security/app_security_service.dart';

/// Manages lifecycle state observing and periodic inactivity checking for auto-locking.
class AutoLockController with WidgetsBindingObserver {
  final AppSecurityService securityService;
  final Duration checkInterval;

  Timer? _inactivityCheckTimer;
  bool _isDisposed = false;

  /// Reference count of active in-app system flows (e.g. document scanner,
  /// camera, gallery picker) during which pausing the activity must not
  /// trigger auto-lock or unmount the calling screen.
  static int _suppressLockDepth = 0;

  static bool get isLockSuppressed => _suppressLockDepth > 0;

  static Future<T> runWithoutLock<T>(Future<T> Function() action) async {
    _suppressLockDepth++;
    try {
      return await action();
    } finally {
      _suppressLockDepth = (_suppressLockDepth - 1).clamp(0, 1 << 30);
    }
  }

  AutoLockController({
    required this.securityService,
    this.checkInterval = const Duration(seconds: 15),
  }) {
    WidgetsBinding.instance.addObserver(this);
    _startInactivityTimer();
  }

  void _startInactivityTimer() {
    _inactivityCheckTimer?.cancel();
    _inactivityCheckTimer = Timer.periodic(checkInterval, (_) {
      if (!_isDisposed) {
        securityService.checkInactivityTimeout();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        // Automatically lock when transitioning to background or inactive,
        // unless the user is inside an in-app scanner/camera/gallery picker.
        if (!isLockSuppressed) {
          securityService.lock();
        }
        break;
      case AppLifecycleState.resumed:
        // When resumed, verify lock state or check timeout
        securityService.checkInactivityTimeout();
        break;
      case AppLifecycleState.detached:
        securityService.lock();
        break;
    }
  }

  void dispose() {
    _isDisposed = true;
    _inactivityCheckTimer?.cancel();
    _inactivityCheckTimer = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
