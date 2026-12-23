/// Application-wide constants for Nudge.
abstract final class AppConstants {
  static const String appName = 'Nudge';
  static const String packageId = 'com.midknight.nudge';

  /// Material You fallback seed color (Google Pixel Blue).
  static const int fallbackSeedColorValue = 0xFF1A73E8;

  /// Android contact account type used to prioritize Google Contacts.
  static const String googleAccountType = 'com.google';

  /// Google Calendar API v3 full calendar scope (allows creating, syncing,
  /// and sharing the dedicated secondary "Nudge" calendar).
  static const String calendarScope =
      'https://www.googleapis.com/auth/calendar';

  /// Google Drive scope restricted to files created/opened by Nudge.
  static const String driveFileScope =
      'https://www.googleapis.com/auth/drive.file';

  /// Read-only Google Drive scope so files manually placed inside Nudge folders
  /// can be listed and downloaded inside the app.
  static const String driveReadonlyScope =
      'https://www.googleapis.com/auth/drive.readonly';

  /// Root folder created in the user's Google Drive for organized files.
  static const String driveFolderName = 'Nudge';
  static const String driveWorkersFolderNameEs = 'Agentes';
  static const String driveWorkersFolderNameEn = 'Workers';

  /// Dedicated secondary Google Calendar name & description.
  static const String nudgeCalendarName = 'Nudge';
  static const String nudgeCalendarDescription =
      'Citas agendadas y sincronizadas desde Nudge.';

  /// Primary Google Calendar identifier.
  static const String primaryCalendarId = 'primary';

  /// Sync status values persisted in Drift's `Appointments.syncStatus` column.
  static const String syncStatusSynced = 'synced';
  static const String syncStatusPendingCreate = 'pending_create';
  static const String syncStatusPendingUpdate = 'pending_update';
  static const String syncStatusPendingDelete = 'pending_delete';

  /// Structured metadata header injected into Google Calendar event descriptions.
  static const String metadataHeader = '[Nudge]';
  static const String metadataClientKey = 'cliente:';
  static const String metadataPhoneKey = 'telefono:';

  /// Default WhatsApp template identifiers and bodies.
  static const String tomorrowTemplateId = 'tomorrow_reminder';
  static const String tomorrowTemplateName = 'Confirmación';
  static const String defaultTomorrowReminderBody =
      'Hola {cliente}, te recordamos tu cita de {servicio} mañana a las {hora}. '
      'Por favor confírmanos si podrás asistir.';

  static const String confirmationTemplateId = 'confirmation';
  static const String confirmationTemplateName = 'Cita agendada';
  static const String defaultConfirmationBody =
      'Hola {cliente}, tu cita de {servicio} quedó agendada para el {fecha} '
      'a las {hora} ({duracion}). ¡Te esperamos!';

  static const String rescheduleTemplateId = 'reschedule';
  static const String rescheduleTemplateName = 'Reagendar cita';
  static const String defaultRescheduleBody =
      'Hola {cliente}, necesitamos reprogramar tu cita de {servicio} del '
      '{fecha} a las {hora}. ¿Qué otro horario te funciona mejor?';

  static const String followUpTemplateId = 'follow_up';
  static const String followUpTemplateName = 'Seguimiento post-cita';
  static const String defaultFollowUpBody =
      'Hola {cliente}, ¿cómo te sentiste después de tu cita de {servicio}? '
      'Quedo al pendiente para cualquier duda o para agendar tu próxima visita.';

  static const String thanksTemplateId = 'thanks';
  static const String thanksTemplateName = 'Agradecimiento';
  static const String defaultThanksBody =
      '¡Gracias por tu visita, {cliente}! Fue un gusto atenderte en tu cita de '
      '{servicio}. Cuando gustes volver, aquí estoy.';

  static const String cancellationPolicyTemplateId = 'cancellation_policy';
  static const String cancellationPolicyTemplateName =
      'Política de cancelación';
  static const String defaultCancellationPolicyBody =
      'Hola {cliente}, te comparto el aviso para tu cita de {servicio} el '
      '{fecha} a las {hora}: si necesitas cancelar o cambiar el horario, '
      'por favor avísanos con al menos 24 horas de anticipación.';

  static const List<String> builtInTemplateIds = <String>[
    tomorrowTemplateId,
    confirmationTemplateId,
    rescheduleTemplateId,
    followUpTemplateId,
    thanksTemplateId,
    cancellationPolicyTemplateId,
  ];

  /// Optional voluntary PayPal supporter link shown in Settings / Onboarding.
  static const String supportPayPalUrl =
      'https://www.paypal.com/qrcodes/p2pqrc/3FGSKN683SWL8';

  /// Configurable labels & slot defaults.
  static const String defaultClientLabelPlural = 'Clientes';
  static const String defaultClientLabelSingular = 'Cliente';
  static const int defaultSlotDurationMinutes = 30;

  /// Sentinel filter ID representing appointments without an assigned/active worker.
  static const String unassignedWorkerFilterId = '__unassigned__';

  /// GitHub Releases metadata used by the in-app Android self-updater.
  static const String githubRepoOwner = 'MidKnight458';
  static const String githubRepoName = 'Nudge';
  static const String githubLatestReleaseApiUrl =
      'https://api.github.com/repos/MidKnight458/Nudge/releases/latest';
  static const String fallbackAppVersion = '1.20.0';

  /// Default initial sync lookback window when no `syncToken` is stored.
  static const Duration initialSyncLookback = Duration(days: 30);

  /// Default appointment duration when creating a new entry.
  static const Duration defaultAppointmentDuration = Duration(hours: 1);
}
