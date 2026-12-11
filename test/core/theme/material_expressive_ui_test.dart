import 'dart:async';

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
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/appointments/domain/archive_filter.dart';
import 'package:nudge/features/appointments/domain/day_timeline.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/archive_screen.dart';
import 'package:nudge/features/appointments/presentation/widgets/available_slot_card.dart';
import 'package:nudge/features/appointments/presentation/widgets/date_selector_strip.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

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

  group('AppTheme Material 3 Expressive configuration', () {
    test('enables M3 Expressive variants, tonal hierarchy, morphing shapes, and switch icons for light and dark', () {
      for (final brightness in Brightness.values) {
        final theme = AppTheme.buildTheme(brightness: brightness);

        expect(theme.useMaterial3, isTrue);
        expect(theme.iconButtonTheme.variant, StyleVariant.material3Expressive);
        expect(
          theme.elevatedButtonTheme.variant,
          StyleVariant.material3Expressive,
        );
        // ignore: deprecated_member_use
        expect(theme.progressIndicatorTheme.year2023, isFalse);
        // ignore: deprecated_member_use
        expect(theme.sliderTheme.year2023, isFalse);
        expect(theme.scaffoldBackgroundColor, isNot(theme.cardTheme.color));
        expect(
          theme.switchTheme.thumbIcon?.resolve(<WidgetState>{
            WidgetState.selected,
          }),
          isA<Icon>().having((Icon i) => i.icon, 'icon', Icons.check_rounded),
        );
        expect(
          theme.switchTheme.thumbIcon?.resolve(<WidgetState>{}),
          isA<Icon>().having((Icon i) => i.icon, 'icon', Icons.close_rounded),
        );
        expect(
          theme.filledButtonTheme.style?.shape?.resolve(<WidgetState>{}),
          isA<StadiumBorder>(),
        );
        expect(
          theme.filledButtonTheme.style?.shape?.resolve(<WidgetState>{
            WidgetState.pressed,
          }),
          isA<RoundedRectangleBorder>(),
        );
        expect(theme.navigationBarTheme.indicatorColor, isNotNull);
        expect(theme.navigationRailTheme.useIndicator, isTrue);
        expect(theme.navigationRailTheme.indicatorColor, isNotNull);
        expect(theme.segmentedButtonTheme.style, isNotNull);
      }
    });

    test(
      'PixelShapes.segmentedItemRadius produces Android 16 grouped corners',
      () {
        expect(
          PixelShapes.segmentedItemRadius(0, 1),
          PixelShapes.cardBorderRadius,
        );
        expect(
          PixelShapes.segmentedItemRadius(0, 3),
          const BorderRadius.vertical(
            top: Radius.circular(PixelShapes.cardRadius),
            bottom: Radius.circular(PixelShapes.groupedInnerRadius),
          ),
        );
        expect(
          PixelShapes.segmentedItemRadius(1, 3),
          const BorderRadius.all(
            Radius.circular(PixelShapes.groupedInnerRadius),
          ),
        );
        expect(
          PixelShapes.segmentedItemRadius(2, 3),
          const BorderRadius.vertical(
            top: Radius.circular(PixelShapes.groupedInnerRadius),
            bottom: Radius.circular(PixelShapes.cardRadius),
          ),
        );
      },
    );
  });

  group('ExpressiveGroupedSection & ExpressiveSpringScale', () {
    testWidgets(
      'pumps and settles across pulseKey updates and reduced motion',
      (WidgetTester tester) async {
        var selected = false;
        var disableAnimations = false;

        Widget buildSubject(StateSetter setState) {
          return MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: disableAnimations),
              child: Scaffold(
                body: Column(
                  children: [
                    ExpressiveGroupedSection(
                      children: [
                        ListTile(
                          leading: const ExpressiveIconBadge(
                            icon: Icons.event_rounded,
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                          ),
                          title: const Text('First'),
                          onTap: () => setState(() => selected = !selected),
                        ),
                        const ListTile(title: Text('Second')),
                      ],
                    ),
                    ExpressiveSpringScale(
                      pulseKey: selected,
                      child: Text(selected ? 'Active' : 'Idle'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(
          StatefulBuilder(builder: (_, setState) => buildSubject(setState)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ExpressiveIconBadge), findsOneWidget);
        expect(find.text('Idle'), findsOneWidget);

        await tester.tap(find.text('First'));
        await tester.pumpAndSettle();
        expect(find.text('Active'), findsOneWidget);

        disableAnimations = true;
        await tester.tap(find.text('First'));
        await tester.pumpAndSettle();
        expect(find.text('Idle'), findsOneWidget);
      },
    );
  });

  group('ExpressiveMotion', () {
    testWidgets('honors MediaQuery.disableAnimations for duration and curve', (
      WidgetTester tester,
    ) async {
      late bool reducedWhenTrue;
      late Duration durationWhenTrue;
      late Curve curveWhenTrue;
      late bool reducedWhenFalse;
      late Duration durationWhenFalse;
      late Curve curveWhenFalse;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Builder(
                  builder: (BuildContext context) {
                    reducedWhenTrue = ExpressiveMotion.isReduced(context);
                    durationWhenTrue = ExpressiveMotion.duration(context);
                    curveWhenTrue = ExpressiveMotion.curve(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
              MediaQuery(
                data: const MediaQueryData(disableAnimations: false),
                child: Builder(
                  builder: (BuildContext context) {
                    reducedWhenFalse = ExpressiveMotion.isReduced(context);
                    durationWhenFalse = ExpressiveMotion.duration(context);
                    curveWhenFalse = ExpressiveMotion.curve(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(reducedWhenTrue, isTrue);
      expect(durationWhenTrue, Duration.zero);
      expect(curveWhenTrue, Curves.linear);

      expect(reducedWhenFalse, isFalse);
      expect(durationWhenFalse, ExpressiveMotion.standardDuration);
      expect(curveWhenFalse, ExpressiveMotion.spatialCurve);
    });
  });

  group('HomeShellScreen adaptive navigation', () {
    Widget buildShell(AppPreferencesEntity prefs, List<Widget> tabs) {
      return ProviderScope(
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
          home: HomeShellScreen(tabsOverride: tabs),
        ),
      );
    }

    testWidgets(
      'uses ExpressiveFloatingNavBar with extendBody on compact width and NavigationRail on medium/expanded widths',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final prefs = AppPreferencesEntity(updatedAt: DateTime.utc(2026));
        double measuredCompactExtraInset = -1;
        double measuredMediumExtraInset = -1;

        final tabs = <Widget>[
          Builder(
            builder: (BuildContext context) {
              measuredCompactExtraInset =
                  HomeShellScreen.floatingNavBarExtraBottomInset(context);
              measuredMediumExtraInset =
                  HomeShellScreen.floatingNavBarExtraBottomInset(context);
              return const Center(child: Text('TabAgenda'));
            },
          ),
          const Center(child: Text('TabArchive')),
          const Center(child: Text('TabClients')),
          const Center(child: Text('TabSettings')),
        ];

        // Compact (412x915) -> frosted floating pill bar + extendBody: true
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(buildShell(prefs, tabs));
        await tester.pumpAndSettle();
        expect(find.byType(ExpressiveFloatingNavBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).extendBody,
          isTrue,
        );
        expect(measuredCompactExtraInset, greaterThan(40));

        // Switch tabs via floating pill & back to Schedule cleanly
        await tester.tap(find.text('Archive'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ExpressiveFloatingNavBar>(
                find.byType(ExpressiveFloatingNavBar),
              )
              .selectedIndex,
          1,
        );
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ExpressiveFloatingNavBar>(
                find.byType(ExpressiveFloatingNavBar),
              )
              .selectedIndex,
          0,
        );

        // Medium (700x900) -> compact NavigationRail + extendBody: false
        tester.view.physicalSize = const Size(700, 900);
        await tester.pumpAndSettle();
        expect(find.byType(ExpressiveFloatingNavBar), findsNothing);
        final mediumRail = tester.widget<NavigationRail>(
          find.byType(NavigationRail),
        );
        expect(mediumRail.extended, isFalse);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).extendBody,
          isFalse,
        );
        expect(measuredMediumExtraInset, 0.0);

        // Expanded (1024x900) -> extended NavigationRail + tab switch + system back
        tester.view.physicalSize = const Size(1024, 900);
        await tester.pumpAndSettle();
        final expandedRail = tester.widget<NavigationRail>(
          find.byType(NavigationRail),
        );
        expect(expandedRail.extended, isTrue);

        await tester.tap(find.text('Archive'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .selectedIndex,
          1,
        );

        final didPop = await Navigator.of(
          tester.element(find.text('TabArchive')),
        ).maybePop();
        await tester.pumpAndSettle();
        expect(didPop, isTrue);
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .selectedIndex,
          0,
        );
      },
    );

    testWidgets(
      'ExpressiveFloatingNavBar exposes BackdropFilter, Semantics, and handles light/dark themes at 1.5x text scale',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final brightness in Brightness.values) {
          var currentIndex = 0;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildTheme(brightness: brightness),
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: Scaffold(
                  extendBody: true,
                  body: const SizedBox.expand(),
                  bottomNavigationBar: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: ExpressiveFloatingNavBar(
                      selectedIndex: currentIndex,
                      onDestinationSelected: (int i) => currentIndex = i,
                      items: const <ExpressiveFloatingNavItem>[
                        ExpressiveFloatingNavItem(
                          icon: Icons.calendar_month_outlined,
                          selectedIcon: Icons.calendar_month_rounded,
                          label: 'Schedule',
                        ),
                        ExpressiveFloatingNavItem(
                          icon: Icons.history_outlined,
                          selectedIcon: Icons.history_rounded,
                          label: 'Archive',
                        ),
                        ExpressiveFloatingNavItem(
                          icon: Icons.people_outline_rounded,
                          selectedIcon: Icons.people_rounded,
                          label: 'Clients',
                        ),
                        ExpressiveFloatingNavItem(
                          icon: Icons.tune_outlined,
                          selectedIcon: Icons.tune_rounded,
                          label: 'Settings',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(BackdropFilter), findsOneWidget);
          expect(
            tester.getSemantics(find.bySemanticsLabel('Schedule')),
            matchesSemantics(
              isButton: true,
              isSelected: true,
              hasSelectedState: true,
              isFocusable: true,
              hasFocusAction: true,
              label: 'Schedule',
              hasTapAction: true,
            ),
          );
        }
      },
    );

    testWidgets(
      'floatingNavBarExtraBottomInset calculates padding minus viewPadding difference',
      (WidgetTester tester) async {
        late double extraWhenFloating;
        late double extraWhenStandard;

        await tester.pumpWidget(
          MaterialApp(
            home: Column(
              children: [
                MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(bottom: 84),
                    viewPadding: EdgeInsets.only(bottom: 24),
                  ),
                  child: Builder(
                    builder: (BuildContext context) {
                      extraWhenFloating =
                          HomeShellScreen.floatingNavBarExtraBottomInset(
                            context,
                          );
                      return const SizedBox.shrink();
                    },
                  ),
                ),
                MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(bottom: 24),
                    viewPadding: EdgeInsets.only(bottom: 24),
                  ),
                  child: Builder(
                    builder: (BuildContext context) {
                      extraWhenStandard =
                          HomeShellScreen.floatingNavBarExtraBottomInset(
                            context,
                          );
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ],
            ),
          ),
        );

        expect(extraWhenFloating, 60.0);
        expect(extraWhenStandard, 0.0);
      },
    );
  });

  group('Accessibility text scaling, semantics & SegmentedButton', () {
    testWidgets(
      'DateSelectorStrip and AvailableSlotCard handle 1.6x text scale and reduced motion without overflow',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final day = DateTime(2026, 12, 10);
        const range = AvailableTimeRange(
          startMinutes: 10 * 60,
          endMinutes: 11 * 60,
          slotCount: 2,
        );

        await tester.pumpWidget(
          MaterialApp(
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
              data: const MediaQueryData(
                textScaler: TextScaler.linear(1.6),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: ListView(
                  children: [
                    DateSelectorStrip(
                      selectedDate: day,
                      markedDates: <DateTime>{day},
                      onDateSelected: (_) {},
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AvailableSlotCard(
                        day: day,
                        range: range,
                        onTap: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(DateSelectorStrip), findsOneWidget);
        expect(find.byType(AvailableSlotCard), findsOneWidget);

        final dayContainers = find.descendant(
          of: find.byType(DateSelectorStrip),
          matching: find.byType(AnimatedContainer),
        );
        expect(dayContainers, findsNWidgets(7));
        final selectedDecoration =
            tester.widget<AnimatedContainer>(dayContainers.at(2)).decoration
                as BoxDecoration;
        final unselectedDecoration =
            tester.widget<AnimatedContainer>(dayContainers.at(3)).decoration
                as BoxDecoration;
        expect(
          selectedDecoration.borderRadius,
          PixelShapes.selectedDayBorderRadius,
        );
        expect(
          unselectedDecoration.borderRadius,
          PixelShapes.unselectedDayBorderRadius,
        );
      },
    );

    testWidgets(
      'ArchiveScreen renders SegmentedButton, switches period mode, and handles 1.5x text scale',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final prefs = AppPreferencesEntity(updatedAt: DateTime.utc(2026));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
              ),
              allActiveAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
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
              home: const MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: ArchiveScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final segmentedFinder = find.byType(SegmentedButton<ArchivePeriodMode>);
        expect(segmentedFinder, findsOneWidget);
        expect(
          tester
              .widget<SegmentedButton<ArchivePeriodMode>>(segmentedFinder)
              .selected,
          <ArchivePeriodMode>{ArchivePeriodMode.allCurrentYear},
        );

        await tester.ensureVisible(find.text('Month'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<SegmentedButton<ArchivePeriodMode>>(segmentedFinder)
              .selected,
          <ArchivePeriodMode>{ArchivePeriodMode.month},
        );
      },
    );
  });

  group('ExpressiveWavyCircularIndicator, ExpressiveRefreshIndicator & ExpressiveWavyProgressIndicator', () {
    testWidgets(
      'ExpressiveWavyCircularIndicator renders indeterminate and determinate wavy rings without throwing and respects reduced motion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ExpressiveWavyCircularIndicator(),
                  SizedBox(height: 16),
                  ExpressiveWavyCircularIndicator.compact(),
                  SizedBox(height: 16),
                  ExpressiveWavyCircularIndicator(value: 0.0),
                  SizedBox(height: 16),
                  ExpressiveWavyCircularIndicator(value: 0.55),
                  SizedBox(height: 16),
                  ExpressiveWavyCircularIndicator(value: 1.0),
                ],
              ),
            ),
          ),
        );

        await tester.pump();
        expect(find.byType(ExpressiveWavyCircularIndicator), findsNWidgets(5));
        expect(find.bySemanticsLabel('Cargando'), findsNWidgets(5));
        expect(tester.takeException(), isNull);

        // Step across the full 2400ms wavy circular animation loop.
        for (var step = 0; step < 12; step++) {
          await tester.pump(const Duration(milliseconds: 220));
          expect(tester.takeException(), isNull);
        }

        // Verify reduced motion stops looping animation without errors.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.dark),
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Center(child: ExpressiveWavyCircularIndicator()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Loading'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ExpressiveRefreshIndicator reveals wavy circular floating badge on pull and clears it when complete',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final refreshCompleter = Completer<void>();
        var refreshCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ExpressiveRefreshIndicator(
                onRefresh: () {
                  refreshCalls++;
                  return refreshCompleter.future;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const <Widget>[
                    ListTile(title: Text('Cita 1')),
                    ListTile(title: Text('Cita 2')),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('expressive_refresh_badge')),
          findsNothing,
        );

        await tester.fling(find.byType(ListView), const Offset(0, 320), 800);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(refreshCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('expressive_refresh_badge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('expressive_refresh_badge')),
            matching: find.byType(ExpressiveWavyCircularIndicator),
          ),
          findsOneWidget,
        );

        refreshCompleter.complete();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('expressive_refresh_badge')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ExpressiveWavyProgressIndicator supports determinate settle, continuous animateWave, indeterminate, RTL, and reduced motion',
      (WidgetTester tester) async {
        // 1. Discrete determinate bar settles cleanly via pumpAndSettle.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    ExpressiveWavyProgressIndicator(value: 0.0),
                    SizedBox(height: 12),
                    ExpressiveWavyProgressIndicator(value: 0.55),
                    SizedBox(height: 12),
                    ExpressiveWavyProgressIndicator(value: 1.0),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ExpressiveWavyProgressIndicator), findsNWidgets(3));
        expect(tester.takeException(), isNull);

        // Update discrete value triggers finite wave-glide and settles.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    ExpressiveWavyProgressIndicator(value: 0.25),
                    SizedBox(height: 12),
                    ExpressiveWavyProgressIndicator(value: 0.8),
                    SizedBox(height: 12),
                    ExpressiveWavyProgressIndicator(value: 1.0),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. Continuous animateWave + indeterminate + RTL render smoothly across frames.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.dark),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      ExpressiveWavyProgressIndicator(
                        value: 0.45,
                        animateWave: true,
                      ),
                      SizedBox(height: 16),
                      ExpressiveWavyProgressIndicator(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 180));
          expect(tester.takeException(), isNull);
        }

        // 3. Reduced motion settles even for animateWave: true and indeterminate.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      ExpressiveWavyProgressIndicator(
                        value: 0.45,
                        animateWave: true,
                      ),
                      SizedBox(height: 16),
                      ExpressiveWavyProgressIndicator(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
