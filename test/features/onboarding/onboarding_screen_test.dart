import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';

class _StubAuthController extends AuthController {
  @override
  AuthState build() => const AuthState();
}

class _StubAppearanceStore implements AppearancePreferencesStore {
  AppearancePreferences stored = const AppearancePreferences();

  @override
  Future<AppearancePreferences> read() async => stored;

  @override
  Future<void> write(AppearancePreferences prefs) async {
    stored = prefs;
  }
}

void main() {
  testWidgets(
    'OnboardingScreen includes 5 steps with dedicated vacations step reusing NonWorkingPeriodsCustomizationCard',
    (WidgetTester tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemChannels.platform,
            (MethodCall _) async => null,
          );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_StubAuthController.new),
            appPreferencesProvider.overrideWith(
              (Ref ref) => Stream<AppPreferencesEntity>.value(
                AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
              ),
            ),
            appearancePreferencesStoreProvider.overrideWithValue(
              _StubAppearanceStore(),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: OnboardingScreen(isReplay: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Paso 1 de 5'), findsOneWidget);
      expect(find.text('Vacaciones y días inhábiles'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de 5'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 3 de 5'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 4 de 5'), findsOneWidget);
      expect(find.text('Servicios y horarios'), findsOneWidget);
      expect(find.byType(NonWorkingPeriodsCustomizationCard), findsNothing);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 5 de 5'), findsOneWidget);
      expect(find.byType(NonWorkingPeriodsCustomizationCard), findsOneWidget);
      expect(
        find.text('Aún no hay vacaciones ni días inhábiles configurados.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byType(AppearanceCustomizationCard),
        200,
        scrollable: find
            .byWidgetPredicate(
              (Widget widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.byType(AppearanceCustomizationCard), findsOneWidget);
      expect(find.text('Negro puro (AMOLED)'), findsOneWidget);
    },
  );
}
