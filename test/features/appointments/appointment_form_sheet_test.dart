import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

AppointmentEntity _buildAppointment({
  required int id,
  required DateTime day,
  required int startHour,
  required int startMinute,
  String? workerId,
}) {
  final start = DateTime(day.year, day.month, day.day, startHour, startMinute);
  final end = start.add(const Duration(minutes: 30));
  return AppointmentEntity(
    id: id,
    syncId: 'sync-$id',
    workerId: workerId,
    clientId: id,
    clientSyncId: 'client-$id',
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
  final testDay = DateTime(2026, 12, 8);
  const slotSchedule = ScheduleConfig(
    defaultSlotDurationMinutes: 30,
    slotMinutesFromMidnight: <int>[16 * 60 + 30, 17 * 60, 17 * 60 + 30],
  );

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

  Future<void> pumpFormSheet(
    WidgetTester tester, {
    required AppPreferencesEntity prefs,
    required List<AppointmentEntity> dayAppointments,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWith(
            (Ref ref) => Stream<AppPreferencesEntity>.value(prefs),
          ),
          appointmentsForDateProvider(testDay).overrideWith(
            (Ref ref) => Stream<List<AppointmentEntity>>.value(dayAppointments),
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
          home: Scaffold(body: AppointmentFormSheet(initialDate: testDay)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ChoiceChip chipForTime(WidgetTester tester, String label) {
    final finder = find.ancestor(
      of: find.text(label),
      matching: find.byType(ChoiceChip),
    );
    expect(finder, findsOneWidget);
    return tester.widget<ChoiceChip>(finder);
  }

  testWidgets(
    'displays all configured time slots with occupied slots grayed out and disabled',
    (WidgetTester tester) async {
      mockPlatformHaptics();
      final prefs = AppPreferencesEntity(
        schedule: slotSchedule,
        updatedAt: DateTime.utc(2026),
      );
      final booked1630 = _buildAppointment(
        id: 1,
        day: testDay,
        startHour: 16,
        startMinute: 30,
      );

      await pumpFormSheet(
        tester,
        prefs: prefs,
        dayAppointments: <AppointmentEntity>[booked1630],
      );

      final chip1630 = chipForTime(tester, '16:30');
      final chip1700 = chipForTime(tester, '17:00');
      final chip1730 = chipForTime(tester, '17:30');

      expect(chip1630.onSelected, isNull);
      expect(chip1630.selected, isFalse);
      final text1630 = tester.widget<Text>(find.text('16:30'));
      expect(text1630.style?.decoration, TextDecoration.lineThrough);

      expect(chip1700.onSelected, isNotNull);
      expect(chip1700.selected, isTrue);
      expect(chip1730.onSelected, isNotNull);
    },
  );

  testWidgets(
    'keeps all configured time slots visible and disabled when entire day is booked',
    (WidgetTester tester) async {
      mockPlatformHaptics();
      final prefs = AppPreferencesEntity(
        schedule: slotSchedule,
        updatedAt: DateTime.utc(2026),
      );

      await pumpFormSheet(
        tester,
        prefs: prefs,
        dayAppointments: <AppointmentEntity>[
          _buildAppointment(
            id: 1,
            day: testDay,
            startHour: 16,
            startMinute: 30,
          ),
          _buildAppointment(id: 2, day: testDay, startHour: 17, startMinute: 0),
          _buildAppointment(
            id: 3,
            day: testDay,
            startHour: 17,
            startMinute: 30,
          ),
        ],
      );

      expect(chipForTime(tester, '16:30').onSelected, isNull);
      expect(chipForTime(tester, '17:00').onSelected, isNull);
      expect(chipForTime(tester, '17:30').onSelected, isNull);
      expect(
        find.text(
          'Todos los horarios configurados ya están ocupados este día.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'updates occupied grayed-out slots per worker when switching workers',
    (WidgetTester tester) async {
      mockPlatformHaptics();
      final prefs = AppPreferencesEntity(
        schedule: slotSchedule,
        multiWorkerEnabled: true,
        workers: const <WorkerProfile>[
          WorkerProfile(id: 'w1', name: 'Dra. Ana', colorId: '7'),
          WorkerProfile(id: 'w2', name: 'Dr. Luis', colorId: '2'),
        ],
        updatedAt: DateTime.utc(2026),
      );

      await pumpFormSheet(
        tester,
        prefs: prefs,
        dayAppointments: <AppointmentEntity>[
          _buildAppointment(
            id: 1,
            day: testDay,
            startHour: 16,
            startMinute: 30,
            workerId: 'w1',
          ),
        ],
      );

      expect(chipForTime(tester, '16:30').onSelected, isNull);
      expect(chipForTime(tester, '17:00').onSelected, isNotNull);

      await tester.ensureVisible(find.text('Dr. Luis'));
      await tester.tap(find.text('Dr. Luis'));
      await tester.pumpAndSettle();

      expect(chipForTime(tester, '16:30').onSelected, isNotNull);
    },
  );
}
