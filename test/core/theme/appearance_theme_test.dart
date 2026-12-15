import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';

class _InMemoryAppearanceStore implements AppearancePreferencesStore {
  _InMemoryAppearanceStore([this.stored = const AppearancePreferences()]);

  AppearancePreferences stored;
  int writeCount = 0;

  @override
  Future<AppearancePreferences> read() async => stored;

  @override
  Future<void> write(AppearancePreferences prefs) async {
    stored = prefs;
    writeCount++;
  }
}

void main() {
  void mockPlatformHaptics() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall _) async => null,
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
  }

  group('AppTheme dynamic color, custom seed & AMOLED black surfaces', () {
    test(
      'uses dynamic scheme when supplied and custom seed color otherwise',
      () {
        const customSeed = Color(0xFF059669);
        final dynamicScheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFFE11D48),
          brightness: Brightness.light,
        );

        final withDynamic = AppTheme.buildTheme(
          brightness: Brightness.light,
          dynamicScheme: dynamicScheme,
          seedColor: customSeed,
        );
        expect(withDynamic.colorScheme.primary, dynamicScheme.primary);

        final withCustomSeed = AppTheme.buildTheme(
          brightness: Brightness.light,
          dynamicScheme: null,
          seedColor: customSeed,
        );
        expect(
          withCustomSeed.colorScheme.primary,
          ColorScheme.fromSeed(
            seedColor: customSeed,
            brightness: Brightness.light,
          ).primary,
        );
      },
    );

    test('applies true pitch-black surfaces only in dark mode when amoledBlack is enabled', () {
      final standardDark = AppTheme.buildTheme(
        brightness: Brightness.dark,
        amoledBlack: false,
      );
      expect(standardDark.colorScheme.surface, isNot(const Color(0xFF000000)));
      expect(
        standardDark.scaffoldBackgroundColor,
        isNot(const Color(0xFF000000)),
      );

      final amoledDark = AppTheme.buildTheme(
        brightness: Brightness.dark,
        amoledBlack: true,
      );
      expect(amoledDark.colorScheme.surface, const Color(0xFF000000));
      expect(amoledDark.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(amoledDark.appBarTheme.backgroundColor, const Color(0xFF000000));
      expect(amoledDark.cardTheme.color, const Color(0xFF121216));
      expect(
        amoledDark.bottomSheetTheme.backgroundColor,
        const Color(0xFF0A0A0D),
      );
      expect(amoledDark.dialogTheme.backgroundColor, const Color(0xFF1A1A20));

      final lightWithAmoledFlag = AppTheme.buildTheme(
        brightness: Brightness.light,
        amoledBlack: true,
      );
      expect(
        lightWithAmoledFlag.scaffoldBackgroundColor,
        isNot(const Color(0xFF000000)),
      );
      expect(lightWithAmoledFlag.colorScheme.brightness, Brightness.light);
    });
  });

  group('AppearanceController persistence', () {
    test('loads stored preferences and updates mode, dynamic color, seed swatch, and AMOLED black', () async {
      final store = _InMemoryAppearanceStore(
        const AppearancePreferences(
          themeMode: ThemeMode.dark,
          useDynamicColor: false,
          seedColorValue: 0xFF7C3AED,
          useAmoledBlack: true,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          appearancePreferencesStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      // Pump microtask initial load.
      container.read(appearanceControllerProvider);
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(appearanceControllerProvider),
        const AppearancePreferences(
          themeMode: ThemeMode.dark,
          useDynamicColor: false,
          seedColorValue: 0xFF7C3AED,
          useAmoledBlack: true,
        ),
      );

      final notifier = container.read(appearanceControllerProvider.notifier);
      await notifier.setThemeMode(ThemeMode.light);
      expect(
        container.read(appearanceControllerProvider).themeMode,
        ThemeMode.light,
      );

      await notifier.setUseDynamicColor(true);
      expect(
        container.read(appearanceControllerProvider).useDynamicColor,
        isTrue,
      );

      await notifier.selectSeedColor(0xFF059669);
      final updated = container.read(appearanceControllerProvider);
      expect(updated.useDynamicColor, isFalse);
      expect(updated.seedColorValue, 0xFF059669);

      await notifier.setUseAmoledBlack(false);
      expect(
        container.read(appearanceControllerProvider).useAmoledBlack,
        isFalse,
      );
      expect(store.stored, container.read(appearanceControllerProvider));
      expect(store.writeCount, 4);
    });
  });

  group('AppearanceCustomizationCard UI & live theme switching', () {
    testWidgets(
      'switches theme mode to dark + AMOLED pitch black and selects custom seed color live',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = _InMemoryAppearanceStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appearancePreferencesStoreProvider.overrideWithValue(store),
            ],
            child: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? _) {
                final appearance = ref.watch(appearanceControllerProvider);
                return MaterialApp(
                  locale: const Locale('es'),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      const <LocalizationsDelegate<dynamic>>[
                        AppLocalizations.delegate,
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                  themeMode: appearance.themeMode,
                  theme: AppTheme.buildTheme(
                    brightness: Brightness.light,
                    seedColor: appearance.seedColor,
                  ),
                  darkTheme: AppTheme.buildTheme(
                    brightness: Brightness.dark,
                    seedColor: appearance.seedColor,
                    amoledBlack: appearance.useAmoledBlack,
                  ),
                  home: Scaffold(
                    body: ListView(
                      padding: const EdgeInsets.all(16),
                      children: const <Widget>[AppearanceCustomizationCard()],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Personalización'), findsOneWidget);
        expect(find.text('Seguir colores del sistema'), findsOneWidget);
        expect(find.text('Negro puro (AMOLED)'), findsOneWidget);

        // Switch theme to Dark.
        await tester.tap(find.text('Oscuro'));
        await tester.pumpAndSettle();
        var activeTheme = Theme.of(
          tester.element(find.byType(AppearanceCustomizationCard)),
        );
        expect(activeTheme.brightness, Brightness.dark);
        expect(
          activeTheme.scaffoldBackgroundColor,
          isNot(const Color(0xFF000000)),
        );

        // Enable Pitch Black AMOLED.
        final amoledTile = find.widgetWithText(
          SwitchListTile,
          'Negro puro (AMOLED)',
        );
        await tester.ensureVisible(amoledTile);
        await tester.pumpAndSettle();
        await tester.tap(amoledTile);
        await tester.pumpAndSettle();
        activeTheme = Theme.of(
          tester.element(find.byType(AppearanceCustomizationCard)),
        );
        expect(activeTheme.scaffoldBackgroundColor, const Color(0xFF000000));
        expect(find.text('AMOLED'), findsOneWidget);

        // Tapping a color swatch disables system dynamic color and sets custom seed.
        final emeraldSwatch = find.bySemanticsLabel('Esmeralda');
        await tester.ensureVisible(emeraldSwatch);
        await tester.pumpAndSettle();
        await tester.tap(emeraldSwatch);
        await tester.pumpAndSettle();

        expect(store.stored.themeMode, ThemeMode.dark);
        expect(store.stored.useAmoledBlack, isTrue);
        expect(store.stored.useDynamicColor, isFalse);
        expect(store.stored.seedColorValue, 0xFF059669);
        expect(
          store.stored.seedColorValue,
          isNot(AppConstants.fallbackSeedColorValue),
        );
      },
    );

    testWidgets(
      'renders AppearanceCustomizationCard cleanly in English at 1.5x text scale without overflow',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appearancePreferencesStoreProvider.overrideWithValue(
                _InMemoryAppearanceStore(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.buildTheme(brightness: Brightness.light),
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: Scaffold(
                  body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: const <Widget>[AppearanceCustomizationCard()],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Personalization'), findsOneWidget);
        expect(find.text('Follow system colors'), findsOneWidget);
        expect(find.text('Pitch black (AMOLED)'), findsOneWidget);
        expect(find.bySemanticsLabel('Emerald'), findsOneWidget);
      },
    );
  });
}
