/// User preference controlling how Android `BiometricPrompt` behaves after
/// face recognition succeeds.
enum BiometricConfirmationMode {
  /// Immediately unlocks once face/fingerprint succeeds
  /// (`setConfirmationRequired(false)`, matching Mercado Pago / Pixel Class 3).
  instant('instant'),

  /// Waits for an explicit touch/button confirmation after face recognition
  /// (`setConfirmationRequired(true)`).
  confirmButton('confirm_button');

  const BiometricConfirmationMode(this.dbValue);

  final String dbValue;

  bool get requiresConfirmation =>
      this == BiometricConfirmationMode.confirmButton;

  static BiometricConfirmationMode parse(String? raw) {
    return raw == confirmButton.dbValue ? confirmButton : instant;
  }
}

/// Device-local security and supporter preferences persisted in `SyncMetadata`
/// so they survive Google account switches.
class SecurityPreferences {
  const SecurityPreferences({
    this.biometricLockEnabled = false,
    this.confirmationMode = BiometricConfirmationMode.instant,
    this.lockTimeoutSeconds = 0,
    this.hideWidgetDetailsWhenLocked = true,
    this.supporterBadgeEnabled = false,
  });

  /// Preset grace delays before re-locking after leaving the app.
  static const List<int> timeoutOptionsSeconds = <int>[0, 30, 60, 300];

  final bool biometricLockEnabled;
  final BiometricConfirmationMode confirmationMode;
  final int lockTimeoutSeconds;
  final bool hideWidgetDetailsWhenLocked;
  final bool supporterBadgeEnabled;

  SecurityPreferences copyWith({
    bool? biometricLockEnabled,
    BiometricConfirmationMode? confirmationMode,
    int? lockTimeoutSeconds,
    bool? hideWidgetDetailsWhenLocked,
    bool? supporterBadgeEnabled,
  }) {
    return SecurityPreferences(
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      confirmationMode: confirmationMode ?? this.confirmationMode,
      lockTimeoutSeconds: lockTimeoutSeconds ?? this.lockTimeoutSeconds,
      hideWidgetDetailsWhenLocked:
          hideWidgetDetailsWhenLocked ?? this.hideWidgetDetailsWhenLocked,
      supporterBadgeEnabled:
          supporterBadgeEnabled ?? this.supporterBadgeEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SecurityPreferences &&
            other.biometricLockEnabled == biometricLockEnabled &&
            other.confirmationMode == confirmationMode &&
            other.lockTimeoutSeconds == lockTimeoutSeconds &&
            other.hideWidgetDetailsWhenLocked == hideWidgetDetailsWhenLocked &&
            other.supporterBadgeEnabled == supporterBadgeEnabled);
  }

  @override
  int get hashCode => Object.hash(
    biometricLockEnabled,
    confirmationMode,
    lockTimeoutSeconds,
    hideWidgetDetailsWhenLocked,
    supporterBadgeEnabled,
  );
}
