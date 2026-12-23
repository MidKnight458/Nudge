import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/widgets/home_widget_sync_service.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    AppLocalizations.setActiveLocale(AppLocalizations.esLocale);
  });

  test('multi-template repository creates, switches default, and deletes custom template', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ReminderTemplatesRepository(db);

    final initial = await repo.watchTemplates().first;
    expect(initial.length, AppConstants.builtInTemplateIds.length);
    expect(
      initial.firstWhere((t) => t.isDefault).id,
      AppConstants.tomorrowTemplateId,
    );

    final created = await repo.createTemplate(
      name: 'Ubicación',
      body: 'Hola {cliente}, te esperamos en Av. Central ({duracion}).',
      isDefault: true,
    );

    var afterCreate = await repo.watchTemplates().first;
    expect(afterCreate.first.id, created.id);
    expect(afterCreate.first.isDefault, isTrue);
    expect(afterCreate.where((t) => t.isDefault).length, 1);

    await repo.deleteTemplate(created.id);
    final afterDelete = await repo.watchTemplates().first;
    expect(afterDelete.any((t) => t.id == created.id), isFalse);
    expect(afterDelete.where((t) => t.isDefault).length, 1);
  });

  test('ReminderTemplateEngine renders worker and duration placeholders', () {
    final rendered = ReminderTemplateEngine.render(
      templateBody:
          'Hola {cliente}, {servicio} con {agente} ({duracion}) a las {hora}.',
      clientName: 'Carlos',
      appointmentStart: DateTime(2026, 12, 10, 15, 0),
      serviceTitle: 'Valoración',
      workerName: 'Dr. León',
      durationMinutes: 90,
    );
    expect(rendered, contains('Dr. León'));
    expect(rendered, contains('1 h 30 min'));
    expect(rendered, isNot(contains('{agente}')));
    expect(rendered, isNot(contains('{duracion}')));
  });

  test('HomeWidgetSyncService respects privacy mode when lock is active', () {
    final now = DateTime(2026, 6, 15, 9, 0);
    final appt = AppointmentEntity(
      id: 1,
      syncId: 's1',
      clientId: 1,
      clientName: 'Paciente Secreto',
      clientRawPhone: '+524611234567',
      clientPhoneE164: '524611234567',
      title: 'Terapia Privada',
      startTime: DateTime(2026, 6, 15, 11, 0),
      endTime: DateTime(2026, 6, 15, 12, 0),
      reminderSent: false,
      syncStatus: AppointmentSyncStatus.synced,
      lastModified: now,
    );
    final prefs = AppPreferencesEntity(updatedAt: now);

    final normalPayload = HomeWidgetSyncService.buildPayload(
      allAppointments: <AppointmentEntity>[appt],
      preferences: prefs,
      privacyMode: false,
      l10n: AppLocalizations.es,
      now: now,
    );
    expect(
      (normalPayload['next'] as Map<String, dynamic>)['client'],
      'Paciente Secreto',
    );

    final privatePayload = HomeWidgetSyncService.buildPayload(
      allAppointments: <AppointmentEntity>[appt],
      preferences: prefs,
      privacyMode: true,
      l10n: AppLocalizations.es,
      now: now,
    );
    expect(
      (privatePayload['next'] as Map<String, dynamic>)['client'],
      AppLocalizations.es.widgetPrivateLabel,
    );
    expect(
      (privatePayload['next'] as Map<String, dynamic>)['title'],
      AppLocalizations.es.widgetPrivateLabel,
    );
  });
}
