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
import 'package:nudge/features/appointments/domain/day_timeline.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/widgets/available_slot_card.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

AppointmentEntity _appt({
  required int id,
  required DateTime day,
  required int startHour,
  required int startMinute,
  int durationMinutes = 30,
  String? workerId,
}) {
  final start = DateTime(day.year, day.month, day.day, startHour, startMinute);
  final end = start.add(Duration(minutes: durationMinutes));
  return AppointmentEntity(
    id: id,
    syncId: 'sync_$id',
    workerId: workerId,
    clientId: id,
    clientSyncId: 'client_$id',
    clientName: 'Paciente $id',
    clientRawPhone: '461123456$id',
    clientPhoneE164: '52461123456$id',
    title: 'Consulta',
    startTime: start,
    endTime: end,
    reminderSent: false,
    syncStatus: AppointmentSyncStatus.synced,
    lastModified: DateTime(2026, 12, 1),
  );
}

void main() {
  final day = DateTime(2026, 12, 8);

  group('DayTimelineBuilder', () {
    test('returns empty list when day has no active appointments', () {
      const schedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        slotMinutesFromMidnight: <int>[9 * 60, 9 * 60 + 30],
      );
      final items = DayTimelineBuilder.build(
        day: day,
        dayAppointments: const <AppointmentEntity>[],
        schedule: schedule,
      );
      expect(items, isEmpty);
    });

    test('groups contiguous configured slots into gap cards while preserving lunch breaks', () {
      const schedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        // Morning: 09:00, 09:30, 10:00, 10:30 (until 11:00)
        // Lunch gap: 11:00 - 14:00 (not configured!)
        // Afternoon: 14:00, 14:30 (until 15:00)
        slotMinutesFromMidnight: <int>[
          9 * 60,
          9 * 60 + 30,
          10 * 60,
          10 * 60 + 30,
          14 * 60,
          14 * 60 + 30,
        ],
      );

      final items = DayTimelineBuilder.build(
        day: day,
        dayAppointments: <AppointmentEntity>[
          _appt(id: 1, day: day, startHour: 10, startMinute: 0),
        ],
        schedule: schedule,
      );

      expect(items, hasLength(4));
      expect(items[0], isA<DayAvailableGapItem>());
      expect(
        (items[0] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 9 * 60,
          endMinutes: 10 * 60,
          slotCount: 2,
        ),
      );

      expect(items[1], isA<DayAppointmentItem>());
      expect((items[1] as DayAppointmentItem).appointment.id, 1);

      expect(items[2], isA<DayAvailableGapItem>());
      expect(
        (items[2] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 10 * 60 + 30,
          endMinutes: 11 * 60,
          slotCount: 1,
        ),
      );

      expect(items[3], isA<DayAvailableGapItem>());
      expect(
        (items[3] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 14 * 60,
          endMinutes: 15 * 60,
          slotCount: 2,
        ),
      );
    });

    test('computes gaps strictly between appointments when no slots are configured', () {
      const schedule = ScheduleConfig(defaultSlotDurationMinutes: 30);
      final items = DayTimelineBuilder.build(
        day: day,
        dayAppointments: <AppointmentEntity>[
          _appt(
            id: 1,
            day: day,
            startHour: 9,
            startMinute: 0,
            durationMinutes: 60,
          ),
          // 30-min gap: 10:00 - 10:30 (no gap expected between 10:30-11:00 and 11:15-11:45 because 15 < 30).
          _appt(
            id: 2,
            day: day,
            startHour: 10,
            startMinute: 30,
            durationMinutes: 30,
          ),
          _appt(
            id: 3,
            day: day,
            startHour: 11,
            startMinute: 15,
            durationMinutes: 30,
          ),
        ],
        schedule: schedule,
      );

      expect(items, hasLength(4));
      expect(items[0], isA<DayAppointmentItem>());
      expect(items[1], isA<DayAvailableGapItem>());
      expect(
        (items[1] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 10 * 60,
          endMinutes: 10 * 60 + 30,
          slotCount: 0,
        ),
      );
      expect(items[2], isA<DayAppointmentItem>());
      expect(items[3], isA<DayAppointmentItem>());
    });

    test('filters available gap cards per worker in multi-worker mode', () {
      const schedule = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        slotMinutesFromMidnight: <int>[9 * 60, 9 * 60 + 30, 10 * 60],
      );
      final appts = <AppointmentEntity>[
        _appt(id: 1, day: day, startHour: 9, startMinute: 0, workerId: 'w1'),
        _appt(id: 2, day: day, startHour: 9, startMinute: 30, workerId: 'w2'),
      ];

      final w1Items = DayTimelineBuilder.build(
        day: day,
        dayAppointments: appts,
        schedule: schedule,
        multiWorkerEnabled: true,
        workerFilterId: 'w1',
      );
      expect(w1Items, hasLength(2));
      expect(w1Items[0], isA<DayAppointmentItem>());
      expect((w1Items[0] as DayAppointmentItem).appointment.id, 1);
      expect(w1Items[1], isA<DayAvailableGapItem>());
      expect(
        (w1Items[1] as DayAvailableGapItem).range,
        const AvailableTimeRange(
          startMinutes: 9 * 60 + 30,
          endMinutes: 10 * 60 + 30,
          slotCount: 2,
        ),
      );

      final unassignedItems = DayTimelineBuilder.build(
        day: day,
        dayAppointments: <AppointmentEntity>[
          _appt(id: 3, day: day, startHour: 9, startMinute: 0, workerId: null),
        ],
        schedule: schedule,
        multiWorkerEnabled: true,
        workerFilterId: AppConstants.unassignedWorkerFilterId,
      );
      expect(unassignedItems, hasLength(1));
      expect(unassignedItems.single, isA<DayAppointmentItem>());
    });
  });

  group('AvailableSlotCard & AppointmentFormSheet initialStartTime', () {
    testWidgets(
      'AvailableSlotCard displays time range, free label, and opens AppointmentFormSheet prefilled on tap',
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

        var tapped = false;
        const range = AvailableTimeRange(
          startMinutes: 11 * 60,
          endMinutes: 12 * 60 + 30,
          slotCount: 3,
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: AvailableSlotCard(
                  day: day,
                  range: range,
                  onTap: () => tapped = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('11:00 - 12:30'), findsOneWidget);
        expect(find.text('Horario disponible'), findsOneWidget);
        expect(
          find.text('1h 30m · 3 espacios disponibles · Toca para agendar'),
          findsOneWidget,
        );

        await tester.tap(find.byType(AvailableSlotCard));
        await tester.pumpAndSettle();
        expect(tapped, isTrue);

        // Verify AppointmentFormSheet honors initialStartTime even when earlier slots exist.
        final prefs = AppPreferencesEntity(
          schedule: const ScheduleConfig(
            defaultSlotDurationMinutes: 30,
            slotMinutesFromMidnight: <int>[9 * 60, 11 * 60],
          ),
          updatedAt: DateTime(2026, 12, 1),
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
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              home: Scaffold(
                body: AppointmentFormSheet(
                  initialDate: day,
                  initialStartTime: const TimeOfDay(hour: 11, minute: 0),
                  initialDurationMinutes: 30,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final chip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, '11:00'),
        );
        expect(chip.selected, isTrue);
      },
    );
  });
}
