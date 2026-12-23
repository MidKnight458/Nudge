import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/features/security/domain/security_preferences.dart';

/// Result returned from a native Android `BiometricPrompt` attempt.
enum BiometricAuthStatus {
  authenticated,
  canceled,
  unavailable,
  notEnrolled,
  lockout,
  error,
}

/// Capability report for biometric / device credential lock on the device.
class BiometricCapability {
  const BiometricCapability({
    required this.isAvailable,
    this.isEnrolled = false,
    this.hasFace = false,
    this.hasFingerprint = false,
    this.hasDeviceCredential = false,
    this.strongReady = false,
    this.weakReady = false,
  });

  final bool isAvailable;
  final bool isEnrolled;
  final bool hasFace;
  final bool hasFingerprint;
  final bool hasDeviceCredential;
  final bool strongReady;
  final bool weakReady;

  bool get hasBiometricReady => strongReady || weakReady;
}

class BiometricAuthResult {
  const BiometricAuthResult({required this.status, this.message});

  final BiometricAuthStatus status;
  final String? message;

  bool get succeeded => status == BiometricAuthStatus.authenticated;
}

/// Platform abstraction for Android `BiometricPrompt` (supports
/// `setConfirmationRequired(false)` for instant Mercado Pago-style face unlock
/// with fingerprint and device PIN/pattern fallback).
abstract interface class BiometricAuthPlatform {
  Future<BiometricCapability> checkCapability();

  Future<BiometricAuthResult> authenticate({
    required String title,
    required String subtitle,
    required String negativeButtonLabel,
    String usePinButtonLabel = 'Use PIN',
    required BiometricConfirmationMode confirmationMode,
  });
}

class MethodChannelBiometricAuthPlatform implements BiometricAuthPlatform {
  const MethodChannelBiometricAuthPlatform();

  static const MethodChannel _channel = MethodChannel(
    'com.midknight.nudge/biometric_lock',
  );

  @override
  Future<BiometricCapability> checkCapability() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const BiometricCapability(isAvailable: false);
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'checkCapability',
      );
      if (raw == null) {
        return const BiometricCapability(isAvailable: false);
      }
      return BiometricCapability(
        isAvailable: (raw['isAvailable'] as bool?) ?? false,
        isEnrolled: (raw['isEnrolled'] as bool?) ?? false,
        hasFace: (raw['hasFace'] as bool?) ?? false,
        hasFingerprint: (raw['hasFingerprint'] as bool?) ?? false,
        hasDeviceCredential: (raw['hasDeviceCredential'] as bool?) ?? false,
        strongReady: (raw['strongReady'] as bool?) ?? false,
        weakReady: (raw['weakReady'] as bool?) ?? false,
      );
    } on MissingPluginException {
      return const BiometricCapability(isAvailable: false);
    } on PlatformException {
      return const BiometricCapability(isAvailable: false);
    }
  }

  @override
  Future<BiometricAuthResult> authenticate({
    required String title,
    required String subtitle,
    required String negativeButtonLabel,
    String usePinButtonLabel = 'Use PIN',
    required BiometricConfirmationMode confirmationMode,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const BiometricAuthResult(status: BiometricAuthStatus.unavailable);
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'authenticate',
        <String, dynamic>{
          'title': title,
          'subtitle': subtitle,
          'negativeButtonText': negativeButtonLabel,
          'usePinButtonText': usePinButtonLabel,
          'requireConfirmation': confirmationMode.requiresConfirmation,
        },
      );
      final statusRaw = (raw?['status'] as String?) ?? 'error';
      final message = raw?['message'] as String?;
      final status = switch (statusRaw) {
        'authenticated' => BiometricAuthStatus.authenticated,
        'canceled' => BiometricAuthStatus.canceled,
        'unavailable' => BiometricAuthStatus.unavailable,
        'not_enrolled' => BiometricAuthStatus.notEnrolled,
        'lockout' => BiometricAuthStatus.lockout,
        _ => BiometricAuthStatus.error,
      };
      return BiometricAuthResult(status: status, message: message);
    } on MissingPluginException {
      return const BiometricAuthResult(status: BiometricAuthStatus.unavailable);
    } on PlatformException catch (error) {
      return BiometricAuthResult(
        status: BiometricAuthStatus.error,
        message: error.message,
      );
    }
  }
}

final biometricAuthPlatformProvider = Provider<BiometricAuthPlatform>((
  Ref ref,
) {
  return const MethodChannelBiometricAuthPlatform();
});
