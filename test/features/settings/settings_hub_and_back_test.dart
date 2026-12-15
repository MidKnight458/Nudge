import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/screens/settings_screen.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';

class _StubAppUpdateController extends AppUpdateController {
  @override
  AppUpdateState build() => AppUpdateState();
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

  testWidgets(
    'SettingsScreen renders uncluttered hub tiles and pushes dedicated section detail screens',
    (WidgetTester tester) async {
      mockPlatformHaptics();
      final prefs = AppPreferencesEntity(
        multiWorkerEnabled: true,
        workers: const <WorkerProfile>[
          WorkerProfile(id: 'w1', name: 'Dra. Ana', colorId: '7'),
        ],
        updatedAt: DateTime.utc(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPreferencesProvider.overrideWith(
              (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
            ),
            workerAttachmentCountsProvider.overrideWith(
              (Ref ref) =>
                  Stream<Map<String, int>>.value(const <String, int>{}),
            ),
            appUpdateControllerProvider.overrideWith(
              _StubAppUpdateController.new,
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
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hub shows compact category tiles rather than inline form cards.
      expect(find.byType(ClientLabelCustomizationCard), findsNothing);
      expect(find.byType(MultiWorkerCustomizationCard), findsNothing);
      expect(find.byType(ServicesCustomizationCard), findsNothing);
      expect(find.text('Modo multi-agente'), findsOneWidget);
      expect(find.text('Activo · 1 agente'), findsOneWidget);

      await tester.tap(find.text('Modo multi-agente'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsSectionDetailScreen), findsOneWidget);
      expect(find.byType(MultiWorkerCustomizationCard), findsOneWidget);
      expect(find.text('Dra. Ana'), findsOneWidget);

      await Navigator.of(
        tester.element(find.byType(SettingsSectionDetailScreen)),
      ).maybePop();
      await tester.pumpAndSettle();

      final personalizationTile = find.text('Personalización');
      await tester.scrollUntilVisible(
        personalizationTile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalizationTile);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsSectionDetailScreen), findsOneWidget);
      expect(find.byType(AppearanceCustomizationCard), findsOneWidget);
      expect(find.text('Negro puro (AMOLED)'), findsOneWidget);
    },
  );

  testWidgets(
    'HomeShellScreen system back returns Archive/Clients/Settings to Schedule/Agenda and pops submenus first',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      mockPlatformHaptics();
      final prefs = AppPreferencesEntity(updatedAt: DateTime.utc(2026));
      final agendaKey = GlobalKey();
      final settingsKey = GlobalKey();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPreferencesProvider.overrideWith(
              (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: HomeShellScreen(
              initialIndex: 3,
              tabsOverride: <Widget>[
                Container(
                  key: agendaKey,
                  alignment: Alignment.center,
                  child: const Text('MockScheduleBody'),
                ),
                const Center(child: Text('MockArchiveBody')),
                const Center(child: Text('MockClientsBody')),
                Builder(
                  key: settingsKey,
                  builder: (BuildContext context) {
                    return Center(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const Scaffold(
                                body: Center(child: Text('SettingsSubmenu')),
                              ),
                            ),
                          );
                        },
                        child: const Text('OpenSubmenu'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify English label changed from Agenda -> Schedule.
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Agenda'), findsNothing);

      // Push a submenu from Settings tab.
      await tester.tap(find.text('OpenSubmenu'));
      await tester.pumpAndSettle();
      expect(find.text('SettingsSubmenu'), findsOneWidget);

      // First system back pops the submenu and stays on Settings tab.
      final didPopSubmenu = await Navigator.of(
        tester.element(find.text('SettingsSubmenu')),
      ).maybePop();
      await tester.pumpAndSettle();
      expect(didPopSubmenu, isTrue);
      expect(find.text('SettingsSubmenu'), findsNothing);
      expect(find.text('OpenSubmenu'), findsOneWidget);

      // Second system back handles pop internally (Settings -> Schedule tab).
      final didPopRootFromTab3 = await Navigator.of(settingsKey.currentContext!)
          .maybePop();
      await tester.pumpAndSettle();
      expect(didPopRootFromTab3, isTrue);

      final navBar = tester.widget<ExpressiveFloatingNavBar>(
        find.byType(ExpressiveFloatingNavBar),
      );
      expect(navBar.selectedIndex, 0);
      expect(find.text('MockScheduleBody'), findsOneWidget);

      // Third system back on Schedule/Agenda bubbles out to the OS (canPop: true).
      final didPopFromTab0 = await Navigator.of(agendaKey.currentContext!)
          .maybePop();
      await tester.pumpAndSettle();
      expect(didPopFromTab0, isFalse);
    },
  );
}
