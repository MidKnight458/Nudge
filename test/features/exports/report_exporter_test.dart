import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/exports/data/report_exporter_service.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
    AppLocalizations.setActiveLocale(AppLocalizations.esLocale);
  });

  AppointmentEntity sampleAppointment({
    int id = 1,
    String clientName = 'Ana López',
    String title = 'Consulta dental',
    String? notes = 'Control trimestral',
    bool confirmed = true,
  }) {
    final start = DateTime(2026, 6, 15, 10, 0);
    return AppointmentEntity(
      id: id,
      syncId: 'sync-$id',
      clientId: 10,
      clientSyncId: 'client-10',
      clientName: clientName,
      clientRawPhone: '+524611234567',
      clientPhoneE164: '524611234567',
      title: title,
      notes: notes,
      startTime: start,
      endTime: start.add(const Duration(minutes: 45)),
      reminderSent: confirmed,
      syncStatus: AppointmentSyncStatus.synced,
      createdAt: DateTime(2026, 6, 1, 9, 0),
      lastModified: DateTime(2026, 6, 1, 9, 0),
    );
  }

  test('sanitizeCsvCell neutralizes formulas and quotes RFC 4180 values', () {
    expect(
      ReportExporterService.sanitizeCsvCell('=SUM(A1:A2)'),
      "'=SUM(A1:A2)",
    );
    expect(
      ReportExporterService.sanitizeCsvCell('+524611234567'),
      "'+524611234567",
    );
    expect(ReportExporterService.sanitizeCsvCell('@HYPERLINK'), "'@HYPERLINK");
    expect(
      ReportExporterService.sanitizeCsvCell('Corte, barba "VIP"'),
      '"Corte, barba ""VIP"""',
    );
  });

  test('buildAppointmentsCsv emits UTF-8 BOM and safe client notes', () {
    final prefs = AppPreferencesEntity(
      clientLabelPlural: 'Pacientes',
      clientLabelSingular: 'Paciente',
      updatedAt: DateTime.utc(2026),
    );
    final client = ClientEntity(
      id: 10,
      syncId: 'client-10',
      name: 'Ana López',
      rawPhone: '+524611234567',
      phoneE164: '524611234567',
      generalNotes: '=cmd|calc',
      syncStatus: AppointmentSyncStatus.synced,
      lastModified: DateTime.utc(2026),
    );

    final bytes = ReportExporterService.buildAppointmentsCsv(
      appointments: <AppointmentEntity>[
        sampleAppointment(clientName: '=EVIL()', notes: 'Línea 1\nLínea 2'),
      ],
      preferences: prefs,
      l10n: AppLocalizations.es,
      now: DateTime(2026, 6, 20),
      client: client,
    );

    expect(bytes.sublist(0, 3), <int>[0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(bytes);
    expect(text, contains("'=EVIL()"));
    expect(text, contains("'=cmd|calc"));
    expect(text, contains('Línea 1 Línea 2'));
    expect(text, contains('Paciente'));
  });

  test(
    'buildAppointmentsPdf produces valid PDF document with Spanish text',
    () async {
      final prefs = AppPreferencesEntity(
        clientLabelPlural: 'Pacientes',
        clientLabelSingular: 'Paciente',
        multiWorkerEnabled: true,
        workers: const <WorkerProfile>[
          WorkerProfile(id: 'w1', name: 'Dra. Sofía', colorId: '7'),
        ],
        updatedAt: DateTime.utc(2026),
      );

      final pdfBytes = await ReportExporterService.buildAppointmentsPdf(
        reportTitle: 'Archivo de citas',
        reportSubtitle: 'Junio 2026',
        appointments: <AppointmentEntity>[
          sampleAppointment(notes: 'Revisión con emojis 😀 y acentos áéíóúñ'),
        ],
        preferences: prefs,
        l10n: AppLocalizations.es,
        now: DateTime(2026, 6, 20, 12, 0),
      );

      expect(pdfBytes.length, greaterThan(500));
      final header = ascii.decode(pdfBytes.sublist(0, 5));
      expect(header, '%PDF-');
    },
  );

  test('sanitizePdfText strips emojis while keeping Spanish accents', () {
    expect(
      ReportExporterService.sanitizePdfText('Cita de José 🎉 — 10:30 • OK'),
      'Cita de José - 10:30 - OK',
    );
  });
}
