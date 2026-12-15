import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/screens/archive_screen.dart';
import 'package:nudge/features/appointments/presentation/widgets/appointment_detail_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
  });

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

  Widget buildSubject({
    required List<AppointmentEntity> appointments,
    AppPreferencesEntity? prefs,
    Locale locale = const Locale('es'),
    double textScale = 1.0,
  }) {
    final resolvedPrefs =
        prefs ?? AppPreferencesEntity(updatedAt: DateTime.utc(2026));
    return ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWith(
          (Ref ref) => Stream<AppPreferencesEntity>.value(resolvedPrefs),
        ),
        allActiveAppointmentsProvider.overrideWith(
          (Ref ref) => Stream<List<AppointmentEntity>>.value(appointments),
        ),
        for (final appt in appointments)
          appointmentsForDateProvider(DateFormatters.startOfDay(appt.startTime))
              .overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  appointments
                      .where(
                        (AppointmentEntity item) => DateFormatters.isSameDay(
                          item.startTime,
                          appt.startTime,
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(brightness: Brightness.light),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: const ArchiveScreen(),
        ),
      ),
    );
  }

  group('ArchiveScreen booking archive section & AppointmentDetailSheet', () {
    testWidgets(
      'displays booked appointments ordered most-recent-first with booked and scheduled legends, search & worker filters',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime.now();
        const workerA = WorkerProfile(
          id: 'w1',
          name: 'Dra. Sofía',
          colorId: '9',
        );
        const workerB = WorkerProfile(
          id: 'w2',
          name: 'Dr. Mateo',
          colorId: '7',
        );
        final prefs = AppPreferencesEntity(
          multiWorkerEnabled: true,
          workers: <WorkerProfile>[workerA, workerB],
          updatedAt: DateTime.utc(2026),
        );

        final olderBookedPast = AppointmentEntity(
          id: 1,
          syncId: 'sync-1',
          workerId: 'w2',
          clientId: 101,
          clientName: 'Carlos Méndez',
          clientRawPhone: '5510001111',
          clientPhoneE164: '5215510001111',
          title: 'Primera Limpieza',
          notes: 'Sin alergias',
          startTime: now.subtract(const Duration(days: 5, hours: 2)),
          endTime: now.subtract(const Duration(days: 5, hours: 1)),
          reminderSent: true,
          syncStatus: AppointmentSyncStatus.synced,
          createdAt: DateTime(2026, 11, 1, 9, 15),
          lastModified: DateTime(2026, 11, 2, 10, 0),
        );

        final newestBookedUpcoming = AppointmentEntity(
          id: 2,
          syncId: 'sync-2',
          workerId: 'w1',
          clientId: 102,
          clientName: 'Ana Valencia',
          clientRawPhone: '5522223333',
          clientPhoneE164: '5215522223333',
          title: 'Consulta Reciente',
          notes: 'Paciente nueva de seguimiento',
          startTime: now.add(const Duration(days: 3, hours: 2)),
          endTime: now.add(const Duration(days: 3, hours: 3)),
          reminderSent: false,
          syncStatus: AppointmentSyncStatus.synced,
          createdAt: DateTime(2026, 12, 10, 17, 40),
          lastModified: DateTime(2026, 12, 10, 17, 40),
        );

        await tester.pumpWidget(
          buildSubject(
            appointments: <AppointmentEntity>[
              olderBookedPast,
              newestBookedUpcoming,
            ],
            prefs: prefs,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pasadas'), findsOneWidget);
        expect(find.text('Archivo de citas'), findsOneWidget);

        await tester.tap(find.text('Archivo de citas'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('2 citas'), findsOneWidget);
        expect(find.textContaining('Agendada:'), findsNWidgets(2));
        expect(find.textContaining('Para:'), findsNWidgets(2));

        // Verify most recently booked appointment appears above older one.
        final yNewest = tester.getTopLeft(find.text('Consulta Reciente')).dy;
        final yOlder = tester.getTopLeft(find.text('Primera Limpieza')).dy;
        expect(yNewest, lessThan(yOlder));

        // Filter by worker chip.
        final mateoChip = find.widgetWithText(ChoiceChip, 'Dr. Mateo');
        await tester.ensureVisible(mateoChip);
        await tester.pumpAndSettle();
        await tester.tap(mateoChip);
        await tester.pumpAndSettle();
        expect(find.text('1 cita'), findsOneWidget);
        expect(find.text('Primera Limpieza'), findsOneWidget);
        expect(find.text('Consulta Reciente'), findsNothing);

        final allChip = find.widgetWithText(ChoiceChip, 'Todos');
        await tester.ensureVisible(allChip);
        await tester.pumpAndSettle();
        await tester.tap(allChip);
        await tester.pumpAndSettle();
        expect(find.text('2 citas'), findsOneWidget);

        // Search filters both client and notes.
        await tester.enterText(find.byType(TextField), 'valencia');
        await tester.pumpAndSettle();
        expect(find.text('1 cita'), findsOneWidget);
        expect(find.text('Consulta Reciente'), findsOneWidget);

        // Tap card -> opens AppointmentDetailSheet with details and Edit CTA.
        await tester.tap(find.text('Consulta Reciente'));
        await tester.pumpAndSettle();
        expect(find.byType(AppointmentDetailSheet), findsOneWidget);
        expect(find.text('Detalles de la cita'), findsOneWidget);
        expect(find.text('Paciente nueva de seguimiento'), findsOneWidget);
        expect(find.textContaining('Ana Valencia'), findsWidgets);

        await tester.ensureVisible(find.text('Editar cita'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar cita'));
        await tester.pumpAndSettle();
        expect(find.byType(AppointmentFormSheet), findsOneWidget);
      },
    );

    testWidgets(
      'handles 1.5x text scale in booking archive and AppointmentDetailSheet without overflow',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime.now();
        final sample = AppointmentEntity(
          id: 5,
          syncId: 'sync-5',
          clientId: 105,
          clientName: 'Valeria Gómez',
          clientRawPhone: '5544445555',
          clientPhoneE164: '5215544445555',
          title: 'Valoración Integral',
          notes: 'Traer estudios previos de laboratorio',
          startTime: now.add(const Duration(days: 4, hours: 1)),
          endTime: now.add(const Duration(days: 4, hours: 2)),
          reminderSent: true,
          syncStatus: AppointmentSyncStatus.synced,
          createdAt: DateTime(2026, 12, 12, 16, 20),
          lastModified: DateTime(2026, 12, 12, 16, 20),
        );

        await tester.pumpWidget(
          buildSubject(
            appointments: <AppointmentEntity>[sample],
            textScale: 1.5,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Archivo de citas'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Agendada:'), findsOneWidget);
        expect(find.textContaining('Para:'), findsOneWidget);

        await tester.tap(find.text('Valoración Integral'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AppointmentDetailSheet), findsOneWidget);
        expect(find.text('Detalles de la cita'), findsOneWidget);
      },
    );

    testWidgets(
      'renders English legends and normalize-phone button inside AppointmentDetailSheet for phone-less clients',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final futureStart = DateTime.now().add(const Duration(days: 2));
        final phoneLess = AppointmentEntity(
          id: 9,
          syncId: 'sync-phoneless',
          clientId: 201,
          clientName: 'John Without Phone',
          clientRawPhone: '',
          clientPhoneE164: '',
          title: 'Initial Checkup',
          startTime: futureStart,
          endTime: futureStart.add(const Duration(minutes: 45)),
          reminderSent: false,
          syncStatus: AppointmentSyncStatus.pendingCreate,
          createdAt: DateTime(2026, 12, 11, 14, 5),
          lastModified: DateTime(2026, 12, 11, 14, 5),
        );

        await tester.pumpWidget(
          buildSubject(
            appointments: <AppointmentEntity>[phoneLess],
            locale: const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Booking archive'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Booked:'), findsOneWidget);
        expect(find.textContaining('For:'), findsOneWidget);

        await tester.tap(find.text('Initial Checkup'));
        await tester.pumpAndSettle();

        expect(find.byType(AppointmentDetailSheet), findsOneWidget);
        expect(find.text('Appointment details'), findsOneWidget);
        expect(find.text('Add phone'), findsOneWidget);
        expect(find.textContaining('45 min'), findsOneWidget);
      },
    );
  });
}
