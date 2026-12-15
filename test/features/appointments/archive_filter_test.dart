import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nudge/features/appointments/domain/archive_filter.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';

AppointmentEntity _appt({
  required int id,
  required String client,
  required String title,
  String? notes,
  String rawPhone = '5512345678',
  String phoneE164 = '5215512345678',
  required DateTime start,
  DateTime? end,
  DateTime? createdAt,
  DateTime? lastModified,
  AppointmentSyncStatus status = AppointmentSyncStatus.synced,
}) {
  return AppointmentEntity(
    id: id,
    syncId: 'sync-$id',
    clientId: id,
    clientName: client,
    clientRawPhone: rawPhone,
    clientPhoneE164: phoneE164,
    title: title,
    notes: notes,
    startTime: start,
    endTime: end ?? start.add(const Duration(hours: 1)),
    reminderSent: true,
    syncStatus: status,
    createdAt: createdAt,
    lastModified: lastModified ?? start,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('ArchiveFilter', () {
    // Saturday 2026-11-28 15:00
    final now = DateTime(2026, 11, 28, 15, 0);

    final sampleAppointments = <AppointmentEntity>[
      _appt(
        id: 1,
        client: 'Ana López',
        title: 'Terapia',
        notes: 'Primera sesión del año anterior',
        start: DateTime(2025, 11, 10, 10, 0),
      ),
      _appt(
        id: 2,
        client: 'Carlos Ruiz',
        title: 'Control mensual',
        start: DateTime(2026, 10, 15, 12, 0),
      ),
      _appt(
        id: 3,
        client: 'Beatriz Gómez',
        title: 'Limpieza',
        notes: 'Requiere seguimiento',
        start: DateTime(2026, 11, 23, 9, 0), // Monday of current week
      ),
      _appt(
        id: 4,
        client: 'David Torres',
        title: 'Consulta',
        start: DateTime(2026, 11, 28, 13, 0), // Ended 14:00 (< 15:00)
      ),
      _appt(
        id: 5,
        client: 'Elena Soto',
        title: 'Sesión activa',
        start: DateTime(2026, 11, 28, 14, 30),
        end: DateTime(2026, 11, 28, 15, 30), // Not finished yet
      ),
      _appt(
        id: 6,
        client: 'Fabián Ortiz',
        title: 'Cita futura',
        start: DateTime(2026, 11, 29, 10, 0),
      ),
      _appt(
        id: 7,
        client: 'Gabriela Núñez',
        title: 'Borrada',
        start: DateTime(2026, 11, 20, 10, 0),
        status: AppointmentSyncStatus.pendingDelete,
      ),
    ];

    test('allCurrentYear returns only concluded non-deleted appointments from current year sorted newest first', () {
      final result = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.allCurrentYear,
        anchorDate: now,
        now: now,
      );

      expect(result.map((e) => e.id).toList(), <int>[4, 3, 2]);
    });

    test('week mode filters Monday-Sunday cleanly and prevents stepping into future week', () {
      final currentWeek = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.week,
        anchorDate: now,
        now: now,
      );
      expect(currentWeek.map((e) => e.id).toList(), <int>[4, 3]);
      expect(
        ArchiveFilter.canStepForward(
          mode: ArchivePeriodMode.week,
          anchorDate: now,
          now: now,
        ),
        isFalse,
      );

      final prevWeekAnchor = ArchiveFilter.stepPeriod(
        mode: ArchivePeriodMode.week,
        anchorDate: now,
        delta: -1,
      );
      expect(
        ArchiveFilter.canStepForward(
          mode: ArchivePeriodMode.week,
          anchorDate: prevWeekAnchor,
          now: now,
        ),
        isTrue,
      );
    });

    test('month and year modes filter and step across boundaries cleanly', () {
      final octAnchor = ArchiveFilter.stepPeriod(
        mode: ArchivePeriodMode.month,
        anchorDate: now,
        delta: -1,
      );
      final octResult = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.month,
        anchorDate: octAnchor,
        now: now,
      );
      expect(octResult.map((e) => e.id).toList(), <int>[2]);

      final prevYearAnchor = ArchiveFilter.stepPeriod(
        mode: ArchivePeriodMode.year,
        anchorDate: now,
        delta: -1,
      );
      final year2025 = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.year,
        anchorDate: prevYearAnchor,
        now: now,
      );
      expect(year2025.map((e) => e.id).toList(), <int>[1]);

      final groupedByMonth = ArchiveFilter.groupAppointments(
        ArchiveFilter.filterPast(
          allAppointments: sampleAppointments,
          mode: ArchivePeriodMode.year,
          anchorDate: now,
          now: now,
        ),
        ArchivePeriodMode.year,
      );
      expect(groupedByMonth, hasLength(2));
      expect(groupedByMonth[0].date, DateTime(2026, 11));
      expect(groupedByMonth[1].date, DateTime(2026, 10));
    });

    test('searchQuery matches client name, service title, and notes case-insensitively', () {
      final byNotes = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.allCurrentYear,
        anchorDate: now,
        now: now,
        searchQuery: 'SEGUIMIENTO',
      );
      expect(byNotes.map((e) => e.id).toList(), <int>[3]);

      final byTitle = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.allCurrentYear,
        anchorDate: now,
        now: now,
        searchQuery: 'mensual',
      );
      expect(byTitle.map((e) => e.id).toList(), <int>[2]);

      final accentClient = ArchiveFilter.filterPast(
        allAppointments: sampleAppointments,
        mode: ArchivePeriodMode.allCurrentYear,
        anchorDate: now,
        now: now,
        searchQuery: 'gomez',
      );
      expect(accentClient.map((e) => e.id).toList(), <int>[3]);
    });

    test('filterBookedArchive includes upcoming and past active appointments sorted by most recently booked', () {
      final bookedLogItems = <AppointmentEntity>[
        _appt(
          id: 1,
          client: 'Ana López',
          title: 'Cita pasada',
          start: DateTime(2026, 11, 20, 10, 0),
          createdAt: DateTime(2026, 11, 10, 9, 0),
          lastModified: DateTime(2026, 11, 20, 11, 0),
        ),
        _appt(
          id: 2,
          client: 'Sofía Gómez',
          title: 'Cita próxima reservada al último',
          start: DateTime(2026, 12, 15, 16, 0),
          createdAt: DateTime(2026, 11, 28, 18, 45),
        ),
        _appt(
          id: 3,
          client: 'Marco Díaz',
          title: 'Registro legado sin createdAt',
          start: DateTime(2026, 12, 5, 11, 0),
          createdAt: null,
          lastModified: DateTime(2026, 11, 25, 12, 30),
        ),
        _appt(
          id: 4,
          client: 'Borrada',
          title: 'Pendiente de borrar',
          start: DateTime(2026, 12, 18, 10, 0),
          createdAt: DateTime(2026, 11, 29, 8, 0),
          status: AppointmentSyncStatus.pendingDelete,
        ),
      ];

      final allBooked = ArchiveFilter.filterBookedArchive(
        allAppointments: bookedLogItems,
      );
      expect(allBooked.map((e) => e.id).toList(), <int>[2, 3, 1]);

      final byPhoneDigits = ArchiveFilter.filterBookedArchive(
        allAppointments: <AppointmentEntity>[
          ...bookedLogItems,
          _appt(
            id: 5,
            client: 'Elena Ruiz',
            title: 'Valoración',
            rawPhone: '461 888 9900',
            phoneE164: '524618889900',
            start: DateTime(2026, 12, 20, 12, 0),
            createdAt: DateTime(2026, 11, 27, 14, 0),
          ),
        ],
        searchQuery: '888 9900',
      );
      expect(byPhoneDigits.map((e) => e.id).toList(), <int>[5]);

      final tiedA = _appt(
        id: 10,
        client: 'Uno',
        title: 'Empate temprano',
        start: DateTime(2026, 12, 1, 9, 0),
        createdAt: DateTime(2026, 11, 20, 10, 0),
      );
      final tiedB = _appt(
        id: 11,
        client: 'Dos',
        title: 'Empate tarde',
        start: DateTime(2026, 12, 2, 9, 0),
        createdAt: DateTime(2026, 11, 20, 10, 0),
      );
      final tiedC = _appt(
        id: 12,
        client: 'Tres',
        title: 'Empate mismo horario mayor id',
        start: DateTime(2026, 12, 2, 9, 0),
        createdAt: DateTime(2026, 11, 20, 10, 0),
      );
      final sortedTies = ArchiveFilter.filterBookedArchive(
        allAppointments: <AppointmentEntity>[tiedA, tiedB, tiedC],
      );
      expect(sortedTies.map((e) => e.id).toList(), <int>[12, 11, 10]);
    });
  });
}
