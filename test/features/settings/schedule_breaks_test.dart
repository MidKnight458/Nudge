import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/domain/day_timeline.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/widgets/break_card.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';

class _StubAuthController extends AuthController {
  @override
  AuthState build() => const AuthState();
}

AppointmentEntity _appt({
  required int id,
  required DateTime day,
  required int startHour,
  required int startMinute,
  int durationMinutes = 60,
  String? workerId,
}) {
  final start = DateTime(day.year, day.month, day.day, startHour, startMinute);
  return AppointmentEntity(
    id: id,
    syncId: 'sync-$id',
    workerId: workerId,
    clientId: id,
    clientSyncId: 'client-$id',
    clientName: 'Cliente $id',
    clientRawPhone: '461123456$id',
    clientPhoneE164: '52461123456$id',
    title: 'Consulta',
    startTime: start,
    endTime: start.add(Duration(minutes: durationMinutes)),
    reminderSent: false,
    syncStatus: AppointmentSyncStatus.synced,
    lastModified: DateTime(2026, 12, 1),
  );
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

  group('ScheduleBreak & ScheduleConfig domain behavior', () {
    test('serializes and deserializes breaks while remaining backward compatible when missing', () {
      const legacyJson =
          '{"defaultSlotDurationMinutes":30,"slotMinutesFromMidnight":[540,600]}';
      final parsedLegacy = ScheduleConfig.fromJson(legacyJson);
      expect(parsedLegacy.breaks, isEmpty);
      expect(parsedLegacy.slotMinutesFromMidnight, const <int>[540, 600]);

      const lunchBreak = ScheduleBreak(
        id: 'b1',
        label: 'Comida',
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
        weekdays: <int>[1, 3, 5],
      );
      const workerBreak = ScheduleBreak(
        id: 'b2',
        label: 'Café',
        startMinutes: 11 * 60,
        endMinutes: 11 * 60 + 30,
        workerId: 'w1',
        specificDate: '2026-12-10',
      );
      const schedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        slotMinutesFromMidnight: <int>[540, 660, 840],
        breaks: <ScheduleBreak>[workerBreak, lunchBreak],
      );

      final roundTripped = ScheduleConfig.fromJson(schedule.toJson());
      expect(roundTripped, schedule);
      expect(
        roundTripped,
        schedule.copyWith(breaks: <ScheduleBreak>[lunchBreak, workerBreak]),
      );
      expect(roundTripped.breaks.length, 2);
      expect(roundTripped.breaks.first.id, 'b2');
      expect(roundTripped.breaks.last.id, 'b1');
    });

    test('matches daily, weekday, and specificDate recurrences and blocks slots in solo and multi-worker modes', () {
      // 2026-12-10 is a Thursday (weekday 4); 2026-12-11 is Friday (weekday 5)
      final thursday = DateTime(2026, 12, 10);
      final friday = DateTime(2026, 12, 11);

      const globalDailyBreak = ScheduleBreak(
        id: 'global',
        label: 'Comida',
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
      );
      const anaFridayBreak = ScheduleBreak(
        id: 'ana-fri',
        label: 'Pausa',
        startMinutes: 11 * 60,
        endMinutes: 11 * 60 + 30,
        workerId: 'w1',
        weekdays: <int>[DateTime.friday],
      );
      const dateBreak = ScheduleBreak(
        id: 'special',
        label: 'Curso',
        startMinutes: 16 * 60,
        endMinutes: 16 * 60 + 30,
        workerId: 'w2',
        specificDate: '2026-12-10',
      );

      const schedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        slotMinutesFromMidnight: <int>[
          10 * 60,
          11 * 60,
          14 * 60,
          14 * 60 + 30,
          16 * 60,
        ],
        breaks: <ScheduleBreak>[globalDailyBreak, anaFridayBreak, dateBreak],
      );

      // Solo mode ignores worker-specific breaks and applies global breaks
      final soloSlotsFri = schedule.availableSlotsForDay(
        day: friday,
        dayAppointments: const <AppointmentEntity>[],
      );
      expect(soloSlotsFri, const <int>[10 * 60, 11 * 60, 16 * 60]);

      // Multi-worker mode on Friday: w1 is blocked at 11:00 and 14:00-15:00
      final w1SlotsFri = schedule.availableSlotsForDay(
        day: friday,
        dayAppointments: const <AppointmentEntity>[],
        multiWorkerEnabled: true,
        workerId: 'w1',
      );
      expect(w1SlotsFri, const <int>[10 * 60, 16 * 60]);

      // Multi-worker mode on Friday: w2 keeps 11:00 open and only loses global break
      final w2SlotsFri = schedule.availableSlotsForDay(
        day: friday,
        dayAppointments: const <AppointmentEntity>[],
        multiWorkerEnabled: true,
        workerId: 'w2',
      );
      expect(w2SlotsFri, const <int>[10 * 60, 11 * 60, 16 * 60]);

      // Multi-worker mode on Thursday: w2 loses specificDate break at 16:00
      final w2SlotsThu = schedule.availableSlotsForDay(
        day: thursday,
        dayAppointments: const <AppointmentEntity>[],
        multiWorkerEnabled: true,
        workerId: 'w2',
      );
      expect(w2SlotsThu, const <int>[10 * 60, 11 * 60]);
    });
  });

  group('DayTimelineBuilder with breaks', () {
    test('interleaves DayBreakItem and splits AvailableTimeRange gaps for configured and unconfigured schedules', () {
      final day = DateTime(2026, 12, 10);
      const breakItem = ScheduleBreak(
        id: 'lunch',
        label: 'Comida',
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
      );
      final appts = <AppointmentEntity>[
        _appt(id: 1, day: day, startHour: 10, startMinute: 0),
        _appt(id: 2, day: day, startHour: 16, startMinute: 0),
      ];

      // Configured schedule: 10:00..17:00 every 60m -> gap 11:00-14:00, break 14:00-15:00, gap 15:00-16:00
      final configuredSchedule = ScheduleConfig(
        defaultSlotDurationMinutes: 60,
        slotMinutesFromMidnight: ScheduleConfig.generateSlots(
          startMinutes: 10 * 60,
          endMinutes: 16 * 60,
          intervalMinutes: 60,
        ),
        breaks: const <ScheduleBreak>[breakItem],
      );

      final configuredItems = DayTimelineBuilder.build(
        day: day,
        dayAppointments: appts,
        schedule: configuredSchedule,
      );
      expect(configuredItems.length, 5);
      expect(configuredItems[0], isA<DayAppointmentItem>());
      expect(configuredItems[1], isA<DayAvailableGapItem>());
      expect(
        (configuredItems[1] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 11 * 60,
          endMinutes: 14 * 60,
          slotCount: 3,
        ),
      );
      expect(configuredItems[2], isA<DayBreakItem>());
      expect((configuredItems[2] as DayBreakItem).scheduleBreak.id, 'lunch');
      expect(configuredItems[3], isA<DayAvailableGapItem>());
      expect(
        (configuredItems[3] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 15 * 60,
          endMinutes: 16 * 60,
          slotCount: 1,
        ),
      );
      expect(configuredItems[4], isA<DayAppointmentItem>());

      // Unconfigured free schedule also splits gaps around the break cleanly
      const unconfiguredSchedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        breaks: <ScheduleBreak>[breakItem],
      );
      final unconfiguredItems = DayTimelineBuilder.build(
        day: day,
        dayAppointments: appts,
        schedule: unconfiguredSchedule,
      );
      expect(unconfiguredItems.length, 5);
      expect(
        (unconfiguredItems[1] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 11 * 60,
          endMinutes: 14 * 60,
          slotCount: 0,
        ),
      );
      expect(unconfiguredItems[2], isA<DayBreakItem>());
      expect(
        (unconfiguredItems[3] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 15 * 60,
          endMinutes: 16 * 60,
          slotCount: 0,
        ),
      );
    });
  });

  group('Breaks widgets in FormSheet, Agenda, Settings & Onboarding', () {
    testWidgets(
      'AppointmentFormSheet disables break slots and updates availability when switching workers',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final day = DateTime(2026, 12, 11);
        final prefs = AppPreferencesEntity(
          multiWorkerEnabled: true,
          workers: const <WorkerProfile>[
            WorkerProfile(id: 'w1', name: 'Dra. Ana', colorId: '7'),
            WorkerProfile(id: 'w2', name: 'Dr. Luis', colorId: '2'),
          ],
          schedule: const ScheduleConfig(
            defaultSlotDurationMinutes: 30,
            slotMinutesFromMidnight: <int>[14 * 60, 14 * 60 + 30],
            breaks: <ScheduleBreak>[
              ScheduleBreak(
                id: 'b-ana',
                label: 'Comida Ana',
                startMinutes: 14 * 60,
                endMinutes: 14 * 60 + 30,
                workerId: 'w1',
              ),
            ],
          ),
          updatedAt: DateTime.utc(2026),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
              ),
              appointmentsForDateProvider(day).overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: AppointmentFormSheet(initialDate: day)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        ChoiceChip chipFor(String label) => tester.widget<ChoiceChip>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(ChoiceChip),
          ),
        );

        // Dra. Ana has a break at 14:00 -> disabled + break coffee icon tooltip
        expect(chipFor('14:00').onSelected, isNull);
        expect(find.byIcon(Icons.free_breakfast_outlined), findsOneWidget);
        expect(find.byTooltip('Descanso: Comida Ana'), findsOneWidget);
        expect(chipFor('14:30').onSelected, isNotNull);

        // Switch to Dr. Luis -> 14:00 is free!
        await tester.tap(find.text('Dr. Luis'));
        await tester.pumpAndSettle();

        expect(chipFor('14:00').onSelected, isNotNull);
        expect(find.byTooltip('Descanso: Comida Ana'), findsNothing);
      },
    );

    testWidgets(
      'ScheduleCustomizationCard renders configured breaks cleanly inside Onboarding Step 4',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final prefs = AppPreferencesEntity(
          schedule: const ScheduleConfig(
            defaultSlotDurationMinutes: 30,
            breaks: <ScheduleBreak>[
              ScheduleBreak(
                id: 'b-lunch',
                label: 'Comida',
                startMinutes: 14 * 60,
                endMinutes: 15 * 60,
              ),
            ],
          ),
          updatedAt: DateTime.utc(2026),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(_StubAuthController.new),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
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

        // Advance to Step 4 (Services & Schedules)
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();

        expect(find.byType(ScheduleCustomizationCard), findsOneWidget);
        await tester.ensureVisible(find.text('Descansos (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Descansos (1)'), findsOneWidget);
        expect(find.text('14:00 - 15:00 · Comida'), findsOneWidget);
      },
    );

    testWidgets(
      'BreakCard renders time range, label, recurrence, and responds to tap',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        var tapped = false;
        const item = ScheduleBreak(
          id: 'b1',
          label: 'Comida',
          startMinutes: 14 * 60,
          endMinutes: 15 * 60,
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: BreakCard(
                scheduleBreak: item,
                showAllWorkersBadge: true,
                onTap: () => tapped = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('14:00 - 15:00'), findsOneWidget);
        expect(find.text('Comida'), findsOneWidget);
        expect(find.text('Diario'), findsOneWidget);
        expect(find.text('Todos los agentes'), findsOneWidget);

        await tester.tap(find.byType(BreakCard));
        await tester.pumpAndSettle();
        expect(tapped, isTrue);
      },
    );
  });
}
