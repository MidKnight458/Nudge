import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/security/presentation/biometric_lock_gate.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';

/// Root application widget with Monet dynamic color theming, user-configurable
/// appearance/AMOLED dark mode, system-driven EN/ES localization, and
/// edge-to-edge system bar contrast handling.
class NudgeApp extends ConsumerWidget {
  const NudgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceControllerProvider);

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final effectiveLightDynamic = appearance.useDynamicColor
            ? lightDynamic
            : null;
        final effectiveDarkDynamic = appearance.useDynamicColor
            ? darkDynamic
            : null;

        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          themeMode: appearance.themeMode,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          localeResolutionCallback:
              (Locale? deviceLocale, Iterable<Locale> supported) {
                final resolved = AppLocalizations.resolveSupportedLocale(
                  deviceLocale,
                );
                AppLocalizations.setActiveLocale(resolved);
                return resolved;
              },
          theme: AppTheme.buildTheme(
            brightness: Brightness.light,
            dynamicScheme: effectiveLightDynamic,
            seedColor: appearance.seedColor,
          ),
          darkTheme: AppTheme.buildTheme(
            brightness: Brightness.dark,
            dynamicScheme: effectiveDarkDynamic,
            seedColor: appearance.seedColor,
            amoledBlack: appearance.useAmoledBlack,
          ),
          builder: (BuildContext context, Widget? child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final overlayStyle = SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemStatusBarContrastEnforced: false,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            );
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const _AppEntryGate(),
        );
      },
    );
  }
}

class _AppEntryGate extends ConsumerStatefulWidget {
  const _AppEntryGate();

  @override
  ConsumerState<_AppEntryGate> createState() => _AppEntryGateState();
}

class _AppEntryGateState extends ConsumerState<_AppEntryGate> {
  bool _updateCheckScheduled = false;

  @override
  Widget build(BuildContext context) {
    final onboardingAsync = ref.watch(onboardingCompletedProvider);

    return onboardingAsync.when(
      loading: () => const Scaffold(
        body: Center(child: ExpressiveWavyCircularIndicator()),
      ),
      error: (_, __) => const BiometricLockGate(child: HomeShellScreen()),
      data: (bool completed) {
        if (!completed) {
          return const OnboardingScreen();
        }
        if (!_updateCheckScheduled) {
          _updateCheckScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(
                ref
                    .read(appUpdateControllerProvider.notifier)
                    .checkOnceSilently(),
              );
            }
          });
        }
        return const BiometricLockGate(child: HomeShellScreen());
      },
    );
  }
}
