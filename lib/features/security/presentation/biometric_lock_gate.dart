import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';

/// Wraps the main workspace shell and enforces optional biometric / device PIN
/// lock on cold start and resume from background, obscuring sensitive patient
/// views in the Android Recents switcher while locked or backgrounded.
class BiometricLockGate extends ConsumerStatefulWidget {
  const BiometricLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<BiometricLockGate> createState() => _BiometricLockGateState();
}

class _BiometricLockGateState extends ConsumerState<BiometricLockGate>
    with WidgetsBindingObserver {
  bool _promptedForCurrentLock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(securityLockControllerProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _promptedForCurrentLock = false;
        notifier.handleAppPaused();
        break;
      case AppLifecycleState.resumed:
        notifier.handleAppResumed();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  void _triggerPromptIfNeeded(SecurityLockState lockState) {
    if (!lockState.isLocked ||
        lockState.isAuthenticating ||
        _promptedForCurrentLock) {
      return;
    }
    _promptedForCurrentLock = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      unawaited(
        ref.read(securityLockControllerProvider.notifier).unlock(l10n: l10n),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(securityLockControllerProvider);
    ref.listen<SecurityLockState>(securityLockControllerProvider, (
      SecurityLockState? previous,
      SecurityLockState next,
    ) {
      if (!next.isLocked) {
        _promptedForCurrentLock = false;
      } else if (previous?.isLocked != true && next.isLocked) {
        _triggerPromptIfNeeded(next);
      }
    });

    if (lockState.isLocked && !_promptedForCurrentLock) {
      _triggerPromptIfNeeded(lockState);
    }

    final showCurtain = lockState.isLocked || lockState.isBackgroundObscured;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(excluding: showCurtain, child: widget.child),
        if (showCurtain)
          _LockScreenOverlay(
            lockState: lockState,
            onUnlockTap: () {
              HapticFeedback.lightImpact();
              unawaited(
                ref
                    .read(securityLockControllerProvider.notifier)
                    .unlock(l10n: context.l10n),
              );
            },
          ),
      ],
    );
  }
}

class _LockScreenOverlay extends StatelessWidget {
  const _LockScreenOverlay({
    required this.lockState,
    required this.onUnlockTap,
  });

  final SecurityLockState lockState;
  final VoidCallback onUnlockTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return ExpressiveGlassSurface(
      preset: ExpressiveGlassPreset.privacy,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: ExpressiveGlassSurface(
                  preset: ExpressiveGlassPreset.overlay,
                  borderRadius: PixelShapes.dialogBorderRadius,
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: colorScheme.shadow.withValues(
                        alpha: isDark ? 0.42 : 0.14,
                      ),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          borderRadius: PixelShapes.dialogBorderRadius,
                          color: colorScheme.primaryContainer,
                        ),
                        child: Icon(
                          Icons.lock_rounded,
                          size: 38,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        l10n.biometricLockScreenTitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.biometricLockScreenSubtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (lockState.lastError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          lockState.lastError!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: lockState.isAuthenticating
                            ? null
                            : onUnlockTap,
                        icon: lockState.isAuthenticating
                            ? const ExpressiveWavyCircularIndicator.compact(
                                size: 18,
                              )
                            : const Icon(Icons.fingerprint_rounded),
                        label: Text(l10n.biometricUnlockButton),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
