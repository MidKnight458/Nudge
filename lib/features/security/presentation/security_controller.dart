import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/security/data/biometric_auth_service.dart';
import 'package:nudge/features/security/domain/security_preferences.dart';

/// Persistence seam for device-local [SecurityPreferences] so tests can run
/// cleanly without SQLite.
abstract interface class SecurityPreferencesStore {
  Future<SecurityPreferences> read();
  Future<void> write(SecurityPreferences prefs);
}

class LocalSecurityPreferencesStore implements SecurityPreferencesStore {
  LocalSecurityPreferencesStore(this._ref);

  final Ref _ref;

  @override
  Future<SecurityPreferences> read() {
    return _ref
        .read(localAppointmentsDatasourceProvider)
        .getSecurityPreferences();
  }

  @override
  Future<void> write(SecurityPreferences prefs) {
    return _ref
        .read(localAppointmentsDatasourceProvider)
        .saveSecurityPreferences(prefs);
  }
}

final securityPreferencesStoreProvider = Provider<SecurityPreferencesStore>((
  Ref ref,
) {
  return LocalSecurityPreferencesStore(ref);
});

/// Live state for both persisted security/supporter settings and runtime app
/// lock status.
class SecurityLockState {
  const SecurityLockState({
    this.prefs = const SecurityPreferences(),
    this.isLoaded = false,
    this.isLocked = false,
    this.isAuthenticating = false,
    this.isBackgroundObscured = false,
    this.lastError,
  });

  final SecurityPreferences prefs;
  final bool isLoaded;
  final bool isLocked;
  final bool isAuthenticating;
  final bool isBackgroundObscured;
  final String? lastError;

  SecurityLockState copyWith({
    SecurityPreferences? prefs,
    bool? isLoaded,
    bool? isLocked,
    bool? isAuthenticating,
    bool? isBackgroundObscured,
    String? lastError,
    bool clearError = false,
  }) {
    return SecurityLockState(
      prefs: prefs ?? this.prefs,
      isLoaded: isLoaded ?? this.isLoaded,
      isLocked: isLocked ?? this.isLocked,
      isAuthenticating: isAuthenticating ?? this.isAuthenticating,
      isBackgroundObscured: isBackgroundObscured ?? this.isBackgroundObscured,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class SecurityLockController extends Notifier<SecurityLockState> {
  DateTime? _pausedAt;
  bool _initialLockEvaluated = false;

  @override
  SecurityLockState build() {
    unawaited(_load());
    return const SecurityLockState();
  }

  Future<void> _load() async {
    try {
      final loaded = await ref.read(securityPreferencesStoreProvider).read();
      final shouldLock = loaded.biometricLockEnabled && !_initialLockEvaluated;
      _initialLockEvaluated = true;
      state = state.copyWith(
        prefs: loaded,
        isLoaded: true,
        isLocked: shouldLock,
        clearError: true,
      );
    } catch (_) {
      _initialLockEvaluated = true;
      state = state.copyWith(isLoaded: true);
    }
  }

  Future<void> _persist(SecurityPreferences next) async {
    state = state.copyWith(prefs: next, clearError: true);
    try {
      await ref.read(securityPreferencesStoreProvider).write(next);
    } catch (_) {
      // Keep UI responsive; next load reconciles from storage.
    }
  }

  Future<BiometricAuthResult> setBiometricLockEnabled(
    bool enabled, {
    required AppLocalizations l10n,
  }) async {
    final platform = ref.read(biometricAuthPlatformProvider);
    if (!enabled) {
      await _persist(state.prefs.copyWith(biometricLockEnabled: false));
      state = state.copyWith(
        isLocked: false,
        isBackgroundObscured: false,
        clearError: true,
      );
      return const BiometricAuthResult(
        status: BiometricAuthStatus.authenticated,
      );
    }

    final capability = await platform.checkCapability();
    if (!capability.isAvailable || !capability.isEnrolled) {
      return const BiometricAuthResult(status: BiometricAuthStatus.notEnrolled);
    }

    state = state.copyWith(isAuthenticating: true, clearError: true);
    try {
      final result = await platform.authenticate(
        title: l10n.biometricPromptTitle,
        subtitle: l10n.biometricPromptConfirmEnable,
        negativeButtonLabel: l10n.cancel,
        confirmationMode: state.prefs.confirmationMode,
      );
      if (result.succeeded) {
        await _persist(state.prefs.copyWith(biometricLockEnabled: true));
        state = state.copyWith(isLocked: false, isBackgroundObscured: false);
      }
      return result;
    } finally {
      state = state.copyWith(isAuthenticating: false);
    }
  }

  Future<void> setConfirmationMode(BiometricConfirmationMode mode) async {
    await _persist(state.prefs.copyWith(confirmationMode: mode));
  }

  Future<void> setLockTimeoutSeconds(int seconds) async {
    await _persist(state.prefs.copyWith(lockTimeoutSeconds: seconds));
  }

  Future<void> setHideWidgetDetailsWhenLocked(bool hide) async {
    await _persist(state.prefs.copyWith(hideWidgetDetailsWhenLocked: hide));
  }

  Future<void> setSupporterBadgeEnabled(bool enabled) async {
    await _persist(state.prefs.copyWith(supporterBadgeEnabled: enabled));
  }

  void handleAppPaused() {
    if (state.isAuthenticating || !state.prefs.biometricLockEnabled) {
      return;
    }
    _pausedAt ??= DateTime.now();
    state = state.copyWith(isBackgroundObscured: true);
  }

  void handleAppResumed() {
    if (state.isAuthenticating) {
      return;
    }
    if (!state.prefs.biometricLockEnabled) {
      _pausedAt = null;
      if (state.isLocked || state.isBackgroundObscured) {
        state = state.copyWith(isLocked: false, isBackgroundObscured: false);
      }
      return;
    }

    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (state.isLocked) {
      state = state.copyWith(isBackgroundObscured: false);
      return;
    }

    if (pausedAt == null) {
      state = state.copyWith(isBackgroundObscured: false);
      return;
    }

    final elapsedSeconds = DateTime.now().difference(pausedAt).inSeconds;
    if (elapsedSeconds >= state.prefs.lockTimeoutSeconds) {
      state = state.copyWith(
        isLocked: true,
        isBackgroundObscured: false,
        clearError: true,
      );
    } else {
      state = state.copyWith(isBackgroundObscured: false);
    }
  }

  Future<bool> unlock({required AppLocalizations l10n}) async {
    if (state.isAuthenticating) {
      return false;
    }
    if (!state.prefs.biometricLockEnabled) {
      state = state.copyWith(isLocked: false, isBackgroundObscured: false);
      return true;
    }

    state = state.copyWith(isAuthenticating: true, clearError: true);
    try {
      final result = await ref
          .read(biometricAuthPlatformProvider)
          .authenticate(
            title: l10n.biometricPromptTitle,
            subtitle: l10n.biometricPromptSubtitle,
            negativeButtonLabel: l10n.cancel,
            confirmationMode: state.prefs.confirmationMode,
          );
      if (result.succeeded) {
        state = state.copyWith(
          isLocked: false,
          isBackgroundObscured: false,
          clearError: true,
        );
        return true;
      }
      state = state.copyWith(
        isLocked: true,
        lastError:
            result.status == BiometricAuthStatus.notEnrolled ||
                result.status == BiometricAuthStatus.unavailable
            ? l10n.biometricUnavailableError
            : null,
      );
      return false;
    } finally {
      state = state.copyWith(isAuthenticating: false);
    }
  }
}

final securityLockControllerProvider =
    NotifierProvider<SecurityLockController, SecurityLockState>(
      SecurityLockController.new,
    );
