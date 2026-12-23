import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/security/data/biometric_auth_service.dart';
import 'package:nudge/features/security/domain/security_preferences.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';

class _FakeBiometricPlatform implements BiometricAuthPlatform {
  BiometricCapability capability = const BiometricCapability(
    isAvailable: true,
    isEnrolled: true,
    hasFace: true,
    hasFingerprint: true,
    hasDeviceCredential: true,
  );
  BiometricAuthResult nextResult = const BiometricAuthResult(
    status: BiometricAuthStatus.authenticated,
  );
  BiometricConfirmationMode? lastConfirmationMode;

  @override
  Future<BiometricCapability> checkCapability() async => capability;

  @override
  Future<BiometricAuthResult> authenticate({
    required String title,
    required String subtitle,
    required String negativeButtonLabel,
    required BiometricConfirmationMode confirmationMode,
  }) async {
    lastConfirmationMode = confirmationMode;
    return nextResult;
  }
}

class _InMemorySecurityStore implements SecurityPreferencesStore {
  SecurityPreferences prefs = const SecurityPreferences();

  @override
  Future<SecurityPreferences> read() async => prefs;

  @override
  Future<void> write(SecurityPreferences next) async {
    prefs = next;
  }
}

void main() {
  test(
    'enabling biometric lock uses Mercado Pago instant mode by default',
    () async {
      final fakeAuth = _FakeBiometricPlatform();
      final store = _InMemorySecurityStore();
      final container = ProviderContainer(
        overrides: [
          biometricAuthPlatformProvider.overrideWithValue(fakeAuth),
          securityPreferencesStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      // Trigger initial load.
      container.read(securityLockControllerProvider);
      await Future<void>.delayed(Duration.zero);

      final controller = container.read(
        securityLockControllerProvider.notifier,
      );
      final result = await controller.setBiometricLockEnabled(
        true,
        l10n: AppLocalizations.es,
      );

      expect(result.succeeded, isTrue);
      expect(fakeAuth.lastConfirmationMode, BiometricConfirmationMode.instant);
      expect(store.prefs.biometricLockEnabled, isTrue);

      await controller.setConfirmationMode(
        BiometricConfirmationMode.confirmButton,
      );
      expect(
        container.read(securityLockControllerProvider).prefs.confirmationMode,
        BiometricConfirmationMode.confirmButton,
      );

      controller.handleAppPaused();
      expect(
        container.read(securityLockControllerProvider).isBackgroundObscured,
        isTrue,
      );
      controller.handleAppResumed();
      expect(container.read(securityLockControllerProvider).isLocked, isTrue);

      final unlocked = await controller.unlock(l10n: AppLocalizations.es);
      expect(unlocked, isTrue);
      expect(
        fakeAuth.lastConfirmationMode,
        BiometricConfirmationMode.confirmButton,
      );
      expect(container.read(securityLockControllerProvider).isLocked, isFalse);
    },
  );

  test(
    'refuses to enable biometric lock when device has no credentials',
    () async {
      final fakeAuth = _FakeBiometricPlatform()
        ..capability = const BiometricCapability(
          isAvailable: false,
          isEnrolled: false,
        );
      final store = _InMemorySecurityStore();
      final container = ProviderContainer(
        overrides: [
          biometricAuthPlatformProvider.overrideWithValue(fakeAuth),
          securityPreferencesStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      container.read(securityLockControllerProvider);
      await Future<void>.delayed(Duration.zero);

      final result = await container
          .read(securityLockControllerProvider.notifier)
          .setBiometricLockEnabled(true, l10n: AppLocalizations.es);

      expect(result.status, BiometricAuthStatus.notEnrolled);
      expect(store.prefs.biometricLockEnabled, isFalse);
    },
  );

  test(
    'clearAllLocalUserData preserves biometric and supporter preferences',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalAppointmentsDatasource(db);

      await local.saveSecurityPreferences(
        const SecurityPreferences(
          biometricLockEnabled: true,
          confirmationMode: BiometricConfirmationMode.confirmButton,
          lockTimeoutSeconds: 60,
          hideWidgetDetailsWhenLocked: true,
          supporterBadgeEnabled: true,
        ),
      );

      await local.clearAllLocalUserData();

      final restored = await local.getSecurityPreferences();
      expect(restored.biometricLockEnabled, isTrue);
      expect(
        restored.confirmationMode,
        BiometricConfirmationMode.confirmButton,
      );
      expect(restored.lockTimeoutSeconds, 60);
      expect(restored.hideWidgetDetailsWhenLocked, isTrue);
      expect(restored.supporterBadgeEnabled, isTrue);
    },
  );
}
