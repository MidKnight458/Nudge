import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Bilingual (`es` & `en`) UI localizations driven by the device locale.
/// User-customized domain fields (labels, services, schedules, notes, saved
/// templates) are never translated or altered.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  bool get isEnglish => locale.languageCode == 'en';
  bool get isSpanish => !isEnglish;

  static const Locale esLocale = Locale('es');
  static const Locale enLocale = Locale('en');

  static const AppLocalizations es = AppLocalizations(esLocale);
  static const AppLocalizations en = AppLocalizations(enLocale);

  static const List<Locale> supportedLocales = <Locale>[esLocale, enLocale];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations _current = es;

  /// Active instance for non-BuildContext layers (controllers & repositories).
  /// Defaults to [es] until the running app resolves the system locale.
  static AppLocalizations get current => _current;

  /// Resolves [deviceLocale] to `'es'` or `'en'` (defaults to `'en'` for
  /// non-Spanish system languages).
  static Locale resolveSupportedLocale(Locale? deviceLocale) {
    if (deviceLocale != null &&
        deviceLocale.languageCode.toLowerCase().startsWith('es')) {
      return esLocale;
    }
    return enLocale;
  }

  /// Updates [current] and [DateFormatters] to match [locale].
  static void setActiveLocale(Locale locale) {
    final resolved = resolveSupportedLocale(locale);
    _current = resolved.languageCode == 'en' ? en : es;
    DateFormatters.setLocale(resolved.languageCode);
  }

  static AppLocalizations forLocale(Locale locale) {
    return locale.languageCode.toLowerCase().startsWith('en') ? en : es;
  }

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        _current;
  }

  // Navigation & shell
  String get navAgenda => isEnglish ? 'Schedule' : 'Agenda';
  String get navArchive => isEnglish ? 'Archive' : 'Archivo';
  String get navSettings => isEnglish ? 'Settings' : 'Ajustes';

  // Common actions & labels
  String get cancel => isEnglish ? 'Cancel' : 'Cancelar';
  String get delete => isEnglish ? 'Delete' : 'Eliminar';
  String get save => isEnglish ? 'Save' : 'Guardar';
  String get edit => isEnglish ? 'Edit' : 'Editar';
  String get share => isEnglish ? 'Share' : 'Compartir';
  String get undo => isEnglish ? 'Undo' : 'Deshacer';
  String get retry => isEnglish ? 'Retry' : 'Reintentar';
  String get clear => isEnglish ? 'Clear' : 'Limpiar';
  String get add => isEnglish ? 'Add' : 'Agregar';
  String get today => isEnglish ? 'Today' : 'Hoy';
  String get pickDateTooltip => isEnglish ? 'Pick date' : 'Elegir fecha';
  String get clearSearchTooltip =>
      isEnglish ? 'Clear search' : 'Limpiar búsqueda';
  String get dismissTooltip => isEnglish ? 'Dismiss' : 'Ocultar';
  String get readyLabel => isEnglish ? 'Ready' : 'Listo';
  String get noPhone => isEnglish ? 'No phone' : 'Sin teléfono';
  String get noValidPhone =>
      isEnglish ? 'No valid phone number' : 'Sin teléfono válido';

  String appointmentsCount(int count) {
    if (isEnglish) {
      return count == 1 ? '1 appointment' : '$count appointments';
    }
    return count == 1 ? '1 cita' : '$count citas';
  }

  String attachmentsCount(int count) {
    if (isEnglish) {
      return count == 1 ? '1 file' : '$count files';
    }
    return count == 1 ? '1 archivo' : '$count archivos';
  }

  // Agenda screen & cards
  String get responseTemplateTooltip =>
      isEnglish ? 'Response Template' : 'Plantilla de Respuesta';
  String get syncTooltip => isEnglish ? 'Sync' : 'Sincronizar';
  String get googleAccountTitle =>
      isEnglish ? 'Google Account' : 'Cuenta de Google';
  String get localAppointmentsLoadError => isEnglish
      ? 'Could not load local appointments.'
      : 'Ocurrió un error al cargar las citas locales.';
  String get newAppointmentButton => isEnglish ? 'New event' : 'Nueva cita';
  String get whatsappOpenError => isEnglish
      ? 'Could not open WhatsApp on this device.'
      : 'No se pudo abrir WhatsApp en este dispositivo.';

  String syncSummaryMessage({
    required int pushed,
    required int pulled,
    required int calendarBackfilled,
  }) {
    if (pushed == 0 && pulled == 0 && calendarBackfilled == 0) {
      return isEnglish ? 'Schedule up to date.' : 'Agenda al día.';
    }
    if (pushed == 0 && pulled == 0 && calendarBackfilled > 0) {
      if (isEnglish) {
        return calendarBackfilled == 1
            ? '1 appointment restored to Google Calendar.'
            : '$calendarBackfilled appointments restored to Google Calendar.';
      }
      return calendarBackfilled == 1
          ? '1 cita restaurada en Google Calendar.'
          : '$calendarBackfilled citas restauradas en Google Calendar.';
    }
    if (isEnglish) {
      final calendarNote = calendarBackfilled > 0
          ? ' ($calendarBackfilled in calendar)'
          : '';
      return 'Synced: $pushed sent, $pulled updated$calendarNote.';
    }
    final calendarNote = calendarBackfilled > 0
        ? ' ($calendarBackfilled en calendario)'
        : '';
    return 'Sincronizado: $pushed enviadas, $pulled actualizadas$calendarNote.';
  }

  String get pendingSyncTooltip =>
      isEnglish ? 'Pending sync' : 'Pendiente de sincronizar';
  String get confirmedBadge => isEnglish ? 'Confirmed' : 'Confirmado';
  String get markAsUnconfirmed =>
      isEnglish ? 'Mark as unconfirmed' : 'Marcar como no confirmada';
  String get markedAsUnconfirmedMessage => isEnglish
      ? 'Appointment marked as unconfirmed.'
      : 'Cita marcada como no confirmada.';
  String get sendWhatsAppTooltip => isEnglish
      ? 'Send WhatsApp confirmation'
      : 'Enviar confirmación por WhatsApp';
  String get addPhoneForWhatsAppTooltip => isEnglish
      ? 'Add a phone number to send WhatsApp'
      : 'Agrega un teléfono para enviar WhatsApp';

  // Account & sync banners
  String get noAccountLinked =>
      isEnglish ? 'No account linked' : 'Sin cuenta vinculada';
  String lastSyncLabel(String formatted) =>
      isEnglish ? 'Last sync: $formatted' : 'Última sincronización: $formatted';
  String get syncActive => isEnglish ? 'Sync active' : 'Sincronización activa';
  String pendingSuffix(int count) =>
      isEnglish ? ' · $count pending' : ' · $count pendientes';
  String get connectAccountSubtitle => isEnglish
      ? 'Connect your Google account to back up and sync your data.'
      : 'Conecta tu cuenta de Google para respaldar y sincronizar tus datos.';
  String get syncNow => isEnglish ? 'Sync now' : 'Sincronizar ahora';
  String get switchAccount => isEnglish ? 'Switch account' : 'Cambiar cuenta';
  String get disconnectAccount =>
      isEnglish ? 'Disconnect account' : 'Desconectar cuenta';
  String get connectWithGoogle =>
      isEnglish ? 'Connect with Google' : 'Conectar con Google';

  String pendingChangesBanner(int count) {
    if (isEnglish) {
      return count == 1
          ? '1 pending change to sync'
          : '$count pending changes to sync';
    }
    return count == 1
        ? '1 cambio pendiente por sincronizar'
        : '$count cambios pendientes por sincronizar';
  }

  String offlineBanner(int pending) {
    final suffix = pending > 0 ? ' ($pending)' : '';
    return isEnglish
        ? 'Offline · Changes are saved locally$suffix'
        : 'Sin conexión · Los cambios se guardan localmente$suffix';
  }

  String get uploadAction => isEnglish ? 'Upload' : 'Subir';

  String tomorrowConfirmationsTitle(int total) => isEnglish
      ? "Tomorrow's confirmations ($total)"
      : 'Confirmaciones de mañana ($total)';
  String tomorrowConfirmationsPending(int pending) => isEnglish
      ? '$pending awaiting WhatsApp confirmation in one tap'
      : '$pending por confirmar por WhatsApp con un toque';
  String get tomorrowConfirmationsAllSent => isEnglish
      ? "All tomorrow's confirmations have been sent"
      : 'Todas las confirmaciones de mañana fueron enviadas';
  String get tomorrowConfirmationsEmpty => isEnglish
      ? 'No appointments scheduled for tomorrow'
      : 'No hay citas programadas para mañana';

  String get freeDayTitle => isEnglish ? 'Free day' : 'Día libre';
  String freeDaySubtitle(String date) => isEnglish
      ? 'You have no appointments scheduled for $date.'
      : 'No tienes citas agendadas para el $date.';
  String pastFreeDaySubtitle(String date) => isEnglish
      ? 'You had no appointments scheduled for $date.'
      : 'No tuviste citas agendadas para el $date.';
  String get scheduleFirstAppointment =>
      isEnglish ? 'Schedule first appointment' : 'Agendar primera cita';
  String get upcomingAppointments =>
      isEnglish ? 'Upcoming Appointments' : 'Próximas Citas';

  // Appointment form sheet
  String get editAppointmentTitle =>
      isEnglish ? 'Edit appointment' : 'Editar cita';
  String get newAppointmentTitle =>
      isEnglish ? 'New appointment' : 'Nueva cita';
  String get deleteAppointmentTooltip =>
      isEnglish ? 'Delete appointment' : 'Eliminar cita';
  String get deleteAppointmentTitle =>
      isEnglish ? 'Delete appointment' : 'Eliminar cita';
  String deleteAppointmentConfirmMessage(String title, String clientName) =>
      isEnglish
      ? 'Do you want to delete "$title" with $clientName? It will also be removed from Google Calendar on next sync.'
      : '¿Deseas eliminar "$title" con $clientName? También se eliminará de Google Calendar al sincronizar.';
  String selectContactPrompt(String singularLower) => isEnglish
      ? 'Select a $singularLower before saving the appointment.'
      : 'Selecciona un $singularLower antes de guardar la cita.';
  String get endAfterStartError => isEnglish
      ? 'End time must be after start time.'
      : 'La hora de fin debe ser posterior a la de inicio.';
  String selectEntityLabel(String singularLower) =>
      isEnglish ? 'Select $singularLower' : 'Seleccionar $singularLower';
  String get pickOrCreateContactHint => isEnglish
      ? 'Choose a contact or create one manually'
      : 'Elige un contacto o crea uno manual';
  String get noWhatsAppPhoneHint => isEnglish
      ? 'No WhatsApp phone (tap to add)'
      : 'Sin teléfono WhatsApp (toca para agregar)';
  String get servicesOrReasons =>
      isEnglish ? 'Services or reasons' : 'Servicios o motivos';
  String get customizeServicesOrReasons => isEnglish
      ? 'Customize services or reasons'
      : 'Personalizar servicios o motivos';
  String get serviceOrReasonLabel => isEnglish
      ? 'Service or appointment reason'
      : 'Servicio o motivo de la cita';
  String get serviceOrReasonHint => isEnglish
      ? 'E.g. Haircut, consultation, session...'
      : 'Ej. Corte, consulta, sesión...';
  String get serviceOrReasonRequired => isEnglish
      ? 'Enter the service or appointment reason.'
      : 'Ingresa el servicio o motivo de la cita.';
  String get customTimeChip =>
      isEnglish ? 'Custom time' : 'Horario personalizado';
  String get configureSchedulesChip =>
      isEnglish ? 'Set schedules' : 'Configurar horarios';
  String get availableTimeSlots =>
      isEnglish ? 'Available time slots' : 'Horarios disponibles';
  String occupiedSlotsSuffix(int count) =>
      isEnglish ? '($count booked)' : '($count ocupados)';
  String get allConfiguredSlotsBooked => isEnglish
      ? 'All configured time slots are already booked for this day.'
      : 'Todos los horarios configurados ya están ocupados este día.';
  String get chooseCustomTime =>
      isEnglish ? 'Choose custom time' : 'Elegir horario personalizado';
  String selectedTimeRangeLabel(String range) =>
      isEnglish ? 'Selected time: $range' : 'Horario seleccionado: $range';
  String startTimeChip(String time) =>
      isEnglish ? 'Start: $time' : 'Inicio: $time';
  String endTimeChip(String time) => isEnglish ? 'End: $time' : 'Fin: $time';
  String get appointmentNotesOptional => isEnglish
      ? 'Appointment notes (optional)'
      : 'Notas de la cita (opcional)';
  String get appointmentConfirmedLabel =>
      isEnglish ? 'Appointment confirmed' : 'Cita confirmada';
  String get confirmedStatusSubtitle => isEnglish
      ? 'Confirmation is marked as sent. Turn off if marked by mistake.'
      : 'Confirmación marcada como enviada. Desactívala si se marcó por error.';
  String get unconfirmedStatusSubtitle => isEnglish
      ? 'Pending client confirmation.'
      : 'Pendiente de confirmar con el cliente.';
  String get sendWhatsAppConfirmationButton => isEnglish
      ? 'Send confirmation via WhatsApp'
      : 'Enviar confirmación por WhatsApp';
  String get saveChangesButton =>
      isEnglish ? 'Save changes' : 'Guardar cambios';
  String get scheduleAppointmentButton =>
      isEnglish ? 'Schedule appointment' : 'Agendar cita';

  // Tomorrow confirmations sheet
  String get tomorrowSheetTitle =>
      isEnglish ? "Tomorrow's confirmations" : 'Confirmaciones de mañana';
  String get editResponseTemplateTooltip =>
      isEnglish ? 'Edit response template' : 'Editar plantilla de respuesta';
  String get tomorrowLoadError => isEnglish
      ? "Could not load tomorrow's appointments."
      : 'No se pudieron cargar las citas de mañana.';
  String get noAppointmentsTomorrowTitle =>
      isEnglish ? 'No appointments for tomorrow' : 'Sin citas para mañana';
  String get noAppointmentsTomorrowBody => isEnglish
      ? 'When you schedule appointments for tomorrow, they will appear here ready to send confirmation.'
      : 'Cuando agendes citas para mañana aparecerán aquí listas para enviar su confirmación.';
  String confirmationsProgress(int sent, int total) => isEnglish
      ? '$sent of $total confirmations sent'
      : '$sent de $total confirmaciones enviadas';
  String get sentButton => isEnglish ? 'Sent' : 'Enviado';
  String get sendButton => isEnglish ? 'Send' : 'Enviar';

  // Archive screen
  String get archiveTitle => isEnglish ? 'Archive' : 'Archivo';
  String get searchArchiveHint =>
      isEnglish ? 'Search archive...' : 'Buscar en archivo...';
  String allCurrentYearFilter(int year) =>
      isEnglish ? 'All ($year)' : 'Todas ($year)';
  String get weekFilter => isEnglish ? 'Week' : 'Semana';
  String get monthFilter => isEnglish ? 'Month' : 'Mes';
  String get yearFilter => isEnglish ? 'Year' : 'Año';
  String yearHeading(int year) => isEnglish ? 'Year $year' : 'Año $year';
  String get previousPeriodTooltip =>
      isEnglish ? 'Previous period' : 'Periodo anterior';
  String get nextPeriodTooltip =>
      isEnglish ? 'Next period' : 'Periodo siguiente';
  String get archiveLoadError => isEnglish
      ? 'Could not load the appointments archive.'
      : 'No se pudo cargar el archivo de citas.';
  String get noPastAppointmentsTitle => isEnglish
      ? 'No past appointments in this period'
      : 'Sin citas pasadas en este periodo';
  String get noPastAppointmentsSubtitle => isEnglish
      ? 'Completed appointments will appear here sorted from newest to oldest.'
      : 'Las citas concluidas aparecerán aquí ordenadas del más reciente al más antiguo.';
  String get archivePastTab => isEnglish ? 'Past' : 'Pasadas';
  String get archiveBookedTab =>
      isEnglish ? 'Booking archive' : 'Archivo de citas';
  String bookedOnLegend(String dateTime) =>
      isEnglish ? 'Booked: $dateTime' : 'Agendada: $dateTime';
  String scheduledForLegend(String dateTimeRange) =>
      isEnglish ? 'For: $dateTimeRange' : 'Para: $dateTimeRange';
  String get noBookedAppointmentsTitle =>
      isEnglish ? 'No scheduled appointments found' : 'Sin citas registradas';
  String get noBookedAppointmentsSubtitle => isEnglish
      ? 'Every appointment you schedule will appear here from most recently booked to oldest.'
      : 'Todas las citas que agendes aparecerán aquí de la más reciente a la más antigua.';
  String get upcomingStatusBadge => isEnglish ? 'Upcoming' : 'Próxima';
  String get completedStatusBadge => isEnglish ? 'Completed' : 'Concluida';
  String get pendingConfirmationBadge =>
      isEnglish ? 'Pending' : 'Sin confirmar';
  String get appointmentDetailsTitle =>
      isEnglish ? 'Appointment details' : 'Detalles de la cita';
  String get scheduledForLabel => isEnglish ? 'Scheduled for' : 'Agendada para';
  String get bookedOnLabel =>
      isEnglish ? 'Booked on' : 'Fecha en que se agendó';
  String lastEditedLegend(String dateTime) =>
      isEnglish ? 'Last edited: $dateTime' : 'Última edición: $dateTime';
  String get notesSectionLabel => isEnglish ? 'Notes' : 'Notas';
  String get editAppointmentAction =>
      isEnglish ? 'Edit appointment' : 'Editar cita';
  String get confirmAppointmentAction =>
      isEnglish ? 'Mark confirmed' : 'Marcar confirmada';
  String viewClientProfileAction(String singularLower) =>
      isEnglish ? 'View $singularLower' : 'Ver $singularLower';
  String durationSummary(int minutes) {
    if (minutes < 60) {
      return '$minutes min';
    }
    if (minutes % 60 == 0) {
      return '${minutes ~/ 60} h';
    }
    return '${minutes ~/ 60} h ${minutes % 60} min';
  }

  // Contacts picker & manual entry
  String newEntityTitle(String singularLower) =>
      isEnglish ? 'New $singularLower' : 'Nuevo $singularLower';
  String selectEntityTitle(String singularLower) =>
      isEnglish ? 'Select $singularLower' : 'Seleccionar $singularLower';
  String get manualContactSubtitle => isEnglish
      ? 'Save directly to Google or use only here'
      : 'Guárdalo directo en Google o úsalo solo aquí';
  String get syncContactsTooltip =>
      isEnglish ? 'Sync contacts' : 'Sincronizar contactos';
  String get contactsButton => isEnglish ? 'Contacts' : 'Contactos';
  String get manualButton => isEnglish ? 'Manual' : 'Manual';
  String get searchContactsHint => isEnglish
      ? 'Search by name or phone...'
      : 'Buscar por nombre o teléfono...';
  String contactNameFieldLabel(String singularLower) =>
      isEnglish ? 'Name ($singularLower)' : 'Nombre del $singularLower';
  String contactNameRequired(String singularLower) => isEnglish
      ? 'Enter the $singularLower name.'
      : 'Ingresa el nombre del $singularLower.';
  String get whatsappPhoneFieldLabel =>
      isEnglish ? 'Phone / WhatsApp' : 'Teléfono / WhatsApp';
  String get phoneRequiredError =>
      isEnglish ? 'Enter a phone number.' : 'Ingresa un número telefónico.';
  String get invalidPhoneWithCodeError => isEnglish
      ? 'Enter a valid phone number with area or country code.'
      : 'Ingresa un número telefónico válido con lada o código de país.';
  String get countryCodeTooltip =>
      isEnglish ? 'Select country code' : 'Elegir código de país';
  String get selectCountryTitle =>
      isEnglish ? 'Country code' : 'Código de país';
  String get searchCountryHint => isEnglish
      ? 'Search country or code (+52, US...)'
      : 'Buscar país o código (+52, MX...)';
  String get noCountriesFound =>
      isEnglish ? 'No countries matched.' : 'No se encontraron países.';
  String get saveToGoogleContactsTitle =>
      isEnglish ? 'Save to Google Contacts' : 'Guardar en Contactos de Google';
  String saveToGoogleAccountSubtitle(String email) =>
      isEnglish ? 'Will be saved to $email' : 'Se guardará en $email';
  String get saveToDeviceContactsSubtitle => isEnglish
      ? 'Will be saved to your contacts list'
      : 'Se guardará en tu agenda de contactos';
  String get saveOnlyInNudgeSubtitle => isEnglish
      ? 'Will only be saved inside Nudge'
      : 'Solo se guardará dentro de Nudge';
  String get googleAccountLabel =>
      isEnglish ? 'Google account' : 'Cuenta de Google';
  String saveAndUseButton(String singularLower) => isEnglish
      ? 'Save and use $singularLower'
      : 'Guardar y usar $singularLower';
  String useThisButton(String singularLower) =>
      isEnglish ? 'Use this $singularLower' : 'Usar este $singularLower';
  String get fallbackSaveToNudgeWarning => isEnglish
      ? 'Will be used in Nudge; could not save to Google Contacts.'
      : 'Se usará en Nudge; no se pudo guardar en Contactos de Google.';
  String get contactsPermissionTitle => isEnglish
      ? 'Contacts permission required'
      : 'Permiso de contactos requerido';
  String get contactsPermissionBody => isEnglish
      ? 'Grant access to read your device contacts and prepare their numbers for WhatsApp.'
      : 'Autoriza el acceso para leer tus contactos y preparar sus números automáticamente para WhatsApp.';
  String get openSettings => isEnglish ? 'Open settings' : 'Abrir ajustes';
  String get grantPermission =>
      isEnglish ? 'Grant permission' : 'Conceder permiso';
  String enterEntityManually(String singularLower) => isEnglish
      ? 'Enter $singularLower manually'
      : 'Ingresar $singularLower manualmente';
  String get noValidContactsFound =>
      isEnglish ? 'No contacts were found.' : 'No se encontraron contactos.';
  String get whatsappPhoneOptionalFieldLabel => isEnglish
      ? 'Phone / WhatsApp (optional)'
      : 'Teléfono / WhatsApp (opcional)';
  String get noPhoneOptionalInfo => isEnglish
      ? 'No phone: you can save and schedule now; WhatsApp reminders stay disabled until you add a number.'
      : 'Sin teléfono: puedes guardarlo y agendar citas; los recordatorios por WhatsApp quedarán deshabilitados hasta agregar su número.';
  String createManualEntity(String singularLower) => isEnglish
      ? 'Create manual $singularLower'
      : 'Crear $singularLower manual';
  String get contactsLoadError => isEnglish
      ? 'Could not read device contacts.'
      : 'No se pudieron leer los contactos del dispositivo.';
  String get contactsWritePermissionRequired => isEnglish
      ? 'Grant contacts permission to save to your Google contacts.'
      : 'Concede permiso de contactos para guardar en tu agenda de Google.';

  // Clients screen & detail
  String searchEntityHint(String pluralLower) =>
      isEnglish ? 'Search $pluralLower...' : 'Buscar $pluralLower...';
  String clientsLoadError(String pluralLower) => isEnglish
      ? 'Could not load $pluralLower list.'
      : 'No se pudo cargar el listado de $pluralLower.';
  String noRegisteredEntities(String pluralLower) =>
      isEnglish ? 'No $pluralLower registered' : 'Sin $pluralLower registrados';
  String noSearchResultsFor(String query) => isEnglish
      ? 'No results for "$query"'
      : 'Sin resultados para "$_cleanSearch(query)"';
  String addEntityPrompt(String singularLower) => isEnglish
      ? 'Add a $singularLower to keep general notes and file attachments.'
      : 'Agrega un $singularLower para guardar sus notas generales y archivos adjuntos.';
  String get syncDirectoryTooltip =>
      isEnglish ? 'Sync contacts and cloud' : 'Sincronizar contactos y nube';
  String clientProfileTitle(String singularLower) => isEnglish
      ? '${_capitalize(singularLower)} profile'
      : 'Perfil del $singularLower';
  String get profileLoadError =>
      isEnglish ? 'Error loading profile.' : 'Error al cargar el perfil.';
  String get contactNotFound =>
      isEnglish ? 'Contact not found.' : 'Contacto no encontrado.';
  String get notesSavedMessage =>
      isEnglish ? 'General notes saved.' : 'Notas generales guardadas.';
  String editEntityTitle(String singular) =>
      isEnglish ? 'Edit $singular' : 'Editar $singular';
  String get nameFieldLabel => isEnglish ? 'Name' : 'Nombre';
  String get enterNameError =>
      isEnglish ? 'Enter a name.' : 'Ingresa el nombre.';
  String get invalidPhoneError =>
      isEnglish ? 'Invalid phone number.' : 'Número telefónico no válido.';
  String deleteEntityTitle(String singular) =>
      isEnglish ? 'Delete $singular' : 'Eliminar $singular';
  String deleteEntityConfirmMessage(String name) => isEnglish
      ? 'Do you want to delete $name, along with their notes, attachments, and associated appointments?'
      : '¿Deseas eliminar a $name, sus notas, archivos adjuntos y citas asociadas?';
  String attachmentSavedMessage(String fileName) => isEnglish
      ? 'File "$fileName" saved and backed up to Drive.'
      : 'Archivo "$fileName" guardado y respaldado en Drive.';
  String get attachmentAttachError => isEnglish
      ? 'Could not attach the selected file.'
      : 'No se pudo adjuntar el archivo seleccionado.';
  String cannotOpenFileMessage(String detail) =>
      isEnglish ? 'Could not open: $detail' : 'No se pudo abrir: $detail';
  String get attachmentOpenError => isEnglish
      ? 'Could not open the attached file.'
      : 'No se pudo abrir el archivo adjunto.';
  String get deleteFileTitle => isEnglish ? 'Delete file' : 'Eliminar archivo';
  String deleteFileConfirmMessage(String fileName) => isEnglish
      ? 'Do you want to delete "$fileName"?'
      : '¿Deseas eliminar "$fileName"?';
  String get noPhoneRegistered =>
      isEnglish ? 'No phone registered' : 'Sin teléfono registrado';
  String get scheduleAppointmentAction =>
      isEnglish ? 'Schedule appointment' : 'Agendar cita';
  String get whatsappAction => 'WhatsApp';
  String whatsappGreeting(String name) =>
      isEnglish ? 'Hi $name,' : 'Hola $name,';
  String get generalNotesTitle =>
      isEnglish ? 'General notes' : 'Notas generales';
  String notesPlaceholder(String singularLower) => isEnglish
      ? 'History, preferences, or details for this $singularLower...'
      : 'Antecedentes, preferencias o detalles del $singularLower...';
  String get saveNotesButton => isEnglish ? 'Save notes' : 'Guardar notas';
  String attachedFilesTitle(int count) =>
      isEnglish ? 'Attached files ($count)' : 'Archivos adjuntos ($count)';
  String get attachedFilesSubtitle => isEnglish
      ? 'Photos, PDFs, or documents stored on this device and organized in Google Drive subfolders.'
      : 'Fotos, PDFs o documentos guardados aquí y organizados por subcarpetas en Google Drive.';
  String get cameraButton => isEnglish ? 'Camera' : 'Cámara';
  String get galleryButton => isEnglish ? 'Gallery' : 'Galería';
  String get pdfFileButton => isEnglish ? 'PDF / File' : 'PDF / Archivo';
  String get noAttachmentsYet =>
      isEnglish ? 'No files attached yet.' : 'Sin archivos adjuntos todavía.';
  String get inDriveBadge => isEnglish ? 'In Drive' : 'En Drive';
  String get pendingDriveBadge =>
      isEnglish ? 'Drive pending' : 'Pendiente Drive';
  String get deleteFileTooltip =>
      isEnglish ? 'Delete file' : 'Eliminar archivo';
  String appointmentHistoryTitle(int count) => isEnglish
      ? 'Appointment history ($count)'
      : 'Historial de citas ($count)';
  String get noAppointmentsRecordedYet => isEnglish
      ? 'No appointments recorded yet.'
      : 'Aún no hay citas registradas.';

  // Response template editor
  String get responseTemplateTitle =>
      isEnglish ? 'Response Template' : 'Plantilla de Respuesta';
  String get confirmationChip => isEnglish ? 'Confirmation' : 'Confirmación';
  String get responseTemplateSubtitle => isEnglish
      ? 'Customize the confirmation message that will be sent via WhatsApp.'
      : 'Personaliza el mensaje de confirmación que se enviará por WhatsApp.';
  String get confirmationMessageLabel =>
      isEnglish ? 'Confirmation message' : 'Mensaje de confirmación';
  String get previewLabel => isEnglish ? 'Preview' : 'Vista previa';
  String get restoreButton => isEnglish ? 'Restore' : 'Restaurar';
  String get writeTemplateError => isEnglish
      ? 'Write a message for the template.'
      : 'Escribe un mensaje para la plantilla.';
  String get templateSavedMessage => isEnglish
      ? 'Response template saved.'
      : 'Plantilla de Respuesta guardada.';
  String get defaultTomorrowReminderBody => isEnglish
      ? 'Hi {cliente}, this is a reminder for your {servicio} appointment tomorrow at {hora}. Please let us know if you can attend.'
      : 'Hola {cliente}, te recordamos tu cita de {servicio} mañana a las {hora}. Por favor confírmanos si podrás asistir.';

  // Settings screen
  String get settingsTitle => isEnglish ? 'Settings' : 'Ajustes';
  String get contactTypeSectionTitle =>
      isEnglish ? 'Contact terminology' : 'Tipo de contactos';
  String get contactTypeSectionSubtitle => isEnglish
      ? 'Adapt the directory name to your business (e.g. Patients, Clients, Students).'
      : 'Adapta el nombre del apartado según tu negocio (ej. Pacientes, Clientes, Alumnos).';
  List<(String, String)> get clientLabelPresets => isEnglish
      ? const <(String, String)>[
          ('Clients', 'Client'),
          ('Patients', 'Patient'),
          ('Students', 'Student'),
          ('Members', 'Member'),
          ('Guests', 'Guest'),
        ]
      : const <(String, String)>[
          ('Clientes', 'Cliente'),
          ('Pacientes', 'Paciente'),
          ('Alumnos', 'Alumno'),
          ('Estudiantes', 'Estudiante'),
          ('Socios', 'Socio'),
        ];
  String get customOption => isEnglish ? 'Custom' : 'Personalizado';
  String get pluralFieldLabel => isEnglish ? 'Plural' : 'Plural';
  String get singularFieldLabel => isEnglish ? 'Singular' : 'Singular';
  String get pluralFieldHint =>
      isEnglish ? 'Clients / Patients' : 'Clientes / Pacientes';
  String get singularFieldHint =>
      isEnglish ? 'Client / Patient' : 'Cliente / Paciente';
  String get saveNameButton => isEnglish ? 'Save name' : 'Guardar nombre';
  String get enterSingularAndPluralError => isEnglish
      ? 'Enter both singular and plural names.'
      : 'Ingresa el nombre en singular y en plural.';
  String sectionUpdatedMessage(String plural) => isEnglish
      ? 'Section updated to "$plural".'
      : 'Apartado actualizado a "$plural".';

  String get servicesSectionTitle =>
      isEnglish ? 'Services or reasons' : 'Servicios o motivos';
  String get servicesSectionSubtitle => isEnglish
      ? 'Create quick presets with default durations to fill appointments in one tap.'
      : 'Crea accesos rápidos con duración predefinida para llenar tus citas con un toque.';
  String get noServicesAddedMessage => isEnglish
      ? 'You have not added any custom services or reasons yet.'
      : 'Aún no has agregado servicios o motivos personalizados.';
  String get newServiceDialogTitle =>
      isEnglish ? 'New service or reason' : 'Nuevo servicio o motivo';
  String get editServiceDialogTitle =>
      isEnglish ? 'Edit service' : 'Editar servicio';
  String get serviceNameFieldLabel =>
      isEnglish ? 'Service or reason name' : 'Nombre del servicio o motivo';
  String get serviceNameFieldHint => isEnglish
      ? 'E.g. Consultation, Haircut, Therapy...'
      : 'Ej. Consulta, Corte, Terapia...';
  String get estimatedDurationLabel =>
      isEnglish ? 'Estimated duration' : 'Duración estimada';
  String get schedulesSectionTitle =>
      isEnglish ? 'Custom schedules' : 'Horarios personalizados';
  String get schedulesSectionSubtitle => isEnglish
      ? 'Configure available slots (e.g. 16:30, 17:00, 17:30). Booked slots disappear automatically.'
      : 'Configura los bloques disponibles (ej. 16:30, 17:00, 17:30). Al ocupar uno, desaparece de los disponibles.';
  String get quickGeneratorTitle =>
      isEnglish ? 'Quick generator' : 'Generador rápido';
  String fromTimeChip(String time) => isEnglish ? 'From $time' : 'Desde $time';
  String toTimeChip(String time) => isEnglish ? 'To $time' : 'Hasta $time';
  String get endTimeAfterOrEqualError => isEnglish
      ? 'End time must be the same as or after start time.'
      : 'La hora de fin debe ser igual o posterior al inicio.';
  String get slotDurationLabel => isEnglish
      ? 'Interval / duration per appointment'
      : 'Lapso / duración por cita';
  String applyRangeButton(int count) =>
      isEnglish ? 'Apply range ($count)' : 'Aplicar rango ($count)';
  String get addToCurrentButton =>
      isEnglish ? 'Add to current' : 'Sumar al actual';
  String configuredHoursTitle(int count) =>
      isEnglish ? 'Configured hours ($count)' : 'Horas configuradas ($count)';
  String get addSingleSlotButton => isEnglish ? 'Single time' : 'Hora puntual';
  String get noFixedSlotsMessage => isEnglish
      ? 'No fixed slots yet. You can book any time freely or generate a range above.'
      : 'Sin horarios fijos. Puedes agendar cualquier hora libremente o generar un rango arriba.';
  String get nudgeCalendarSectionTitle =>
      isEnglish ? '"Nudge" Calendar' : 'Calendario "Nudge"';
  String get nudgeCalendarSectionSubtitle => isEnglish
      ? 'Appointments are saved to a dedicated "Nudge" calendar. Share it with your personal account to use its Google Calendar widget.'
      : 'Tus citas se guardan en un calendario dedicado llamado "Nudge". Compártelo con tu cuenta personal para verlo en el widget de Google Calendar.';
  String get shareWithAnotherAccountButton =>
      isEnglish ? 'Share with another account' : 'Compartir con otra cuenta';
  String get verifyCalendarButton =>
      isEnglish ? 'Verify calendar' : 'Verificar calendario';
  String get responseTemplateCardSubtitle => isEnglish
      ? 'Edit the confirmation message sent via WhatsApp.'
      : 'Edita el mensaje de confirmación que se enviará por WhatsApp.';

  String get connectAccountToVerifyCalendar => isEnglish
      ? 'Connect your Google account in Schedule to verify the calendar.'
      : 'Conecta tu cuenta de Google en Agenda para verificar el calendario.';
  String calendarVerifiedBackfilled(int count) {
    if (isEnglish) {
      return count == 1
          ? '"Nudge" calendar verified: 1 appointment restored.'
          : '"Nudge" calendar verified: $count appointments restored.';
    }
    return count == 1
        ? 'Calendario "Nudge" verificado: 1 cita restaurada.'
        : 'Calendario "Nudge" verificado: $count citas restauradas.';
  }

  String get calendarVerifiedAllUpToDate => isEnglish
      ? '"Nudge" calendar verified and all your appointments are up to date.'
      : 'Calendario "Nudge" verificado y todas tus citas están al día.';
  String get calendarPermissionNeededToVerify => isEnglish
      ? 'Grant Google Calendar access to create or verify the calendar.'
      : 'Concede acceso a Google Calendar para crear o verificar el calendario.';
  String calendarVerifyHttpError(int? status) => isEnglish
      ? 'Could not verify the calendar (HTTP $status).'
      : 'No se pudo verificar el calendario (HTTP $status).';
  String get calendarVerifyError => isEnglish
      ? 'Could not verify the "Nudge" calendar.'
      : 'No se pudo verificar el calendario "Nudge".';
  String get connectAccountToShareCalendar => isEnglish
      ? 'Connect your Google account in Schedule to share the calendar.'
      : 'Conecta tu cuenta de Google en Agenda para compartir el calendario.';
  String get shareCalendarDialogTitle =>
      isEnglish ? 'Share "Nudge" calendar' : 'Compartir calendario "Nudge"';
  String get shareCalendarDialogBody => isEnglish
      ? 'A read-only invitation will be sent to your personal account so you can add it and use its Google Calendar widget.'
      : 'Se enviará una invitación de solo lectura a tu cuenta personal para que puedas agregarlo y usar su widget en Google Calendar.';
  String get recipientEmailLabel =>
      isEnglish ? 'Recipient Google email' : 'Correo de Google receptor';
  String get recipientEmailHint =>
      isEnglish ? 'youraccount@gmail.com' : 'tucuenta@gmail.com';
  String get invalidEmailError => isEnglish
      ? 'Enter a valid email address.'
      : 'Ingresa un correo electrónico válido.';
  String calendarSharedSuccess(String email) => isEnglish
      ? '"Nudge" calendar shared with $email. Check that inbox to add it in Google Calendar.'
      : 'Calendario "Nudge" compartido con $email. Revisa tu correo para agregarlo a Google Calendar.';
  String get calendarPermissionNeededToShare => isEnglish
      ? 'Google Calendar permission is required to share the calendar.'
      : 'Permiso de Google Calendar requerido para compartir el calendario.';
  String get calendarSharingForbiddenError => isEnglish
      ? 'Your account or workspace administrator does not allow sharing this calendar.'
      : 'Tu cuenta o administrador no permite compartir este calendario.';
  String calendarShareHttpError(int? status) => isEnglish
      ? 'Could not share calendar (HTTP $status).'
      : 'No se pudo compartir el calendario (HTTP $status).';
  String get calendarShareGenericError => isEnglish
      ? 'Could not share the "Nudge" calendar.'
      : 'No se pudo compartir el calendario "Nudge".';

  // Sync / Repository / Auth / Drive messages
  String get offlineSyncSkipped =>
      isEnglish ? 'No internet connection.' : 'Sin conexión a internet.';
  String get signInToSyncSkipped => isEnglish
      ? 'Sign in with Google to synchronize.'
      : 'Inicia sesión con Google para sincronizar.';
  String get cloudSyncFailed => isEnglish
      ? 'Could not complete cloud synchronization.'
      : 'No se pudo completar la sincronización con la nube.';
  String get calendarAuthMissingWarning => isEnglish
      ? 'Firestore synced, but Google Calendar permission is missing.'
      : 'Firestore sincronizado, pero falta permiso de Google Calendar.';
  String get calendarApiDisabledWarning => isEnglish
      ? 'Firestore synced; Google Calendar API missing permissions (HTTP 403).'
      : 'Firestore sincronizado; Google Calendar API sin permisos (HTTP 403).';
  String get calendarSessionExpiredWarning => isEnglish
      ? 'Firestore synced; Google Calendar session expired (HTTP 401).'
      : 'Firestore sincronizado; sesión de Google Calendar expirada (HTTP 401).';
  String calendarVerifyStatusWarning(int? status) => isEnglish
      ? 'Firestore synced, but could not verify Google Calendar (HTTP $status).'
      : 'Firestore sincronizado, pero no se pudo verificar Google Calendar (HTTP $status).';
  String get calendarVerifyGenericWarning => isEnglish
      ? 'Firestore synced, but could not verify Google Calendar.'
      : 'Firestore sincronizado, pero no se pudo verificar Google Calendar.';
  String calendarDeleteStatusWarning(int? status) => isEnglish
      ? 'Firestore synced; Google Calendar permission error (HTTP $status).'
      : 'Firestore sincronizado; error de permisos en Google Calendar (HTTP $status).';

  String get firebaseNotConfiguredError => isEnglish
      ? 'Firebase is not configured in this build (missing google-services.json).'
      : 'Firebase no está configurado en esta compilación (falta google-services.json).';
  String get googleTokensUnavailableError => isEnglish
      ? 'Could not obtain Google tokens for Firebase Auth. Check SHA-1 and google-services.json in Firebase Console.'
      : 'No se pudieron obtener tokens de Google para Firebase Auth. Verifica el SHA-1 y google-services.json en Firebase Console.';
  String get authNetworkFailed => isEnglish
      ? 'No connection to Firebase Auth. Check your internet.'
      : 'Sin conexión con Firebase Auth. Verifica tu internet.';
  String get authInvalidCredential => isEnglish
      ? 'Google credentials were not accepted by Firebase Auth. Check OAuth configuration and SHA-1 in Firebase Console.'
      : 'Las credenciales de Google no fueron aceptadas por Firebase Auth. Verifica la configuración OAuth y el SHA-1 en Firebase Console.';
  String get authAccountExistsWithDifferentCredential => isEnglish
      ? 'This account already exists with another sign-in method.'
      : 'Esta cuenta ya existe con otro método de acceso.';
  String get authUserDisabled => isEnglish
      ? 'This account is disabled in Firebase Auth.'
      : 'Esta cuenta está deshabilitada en Firebase Auth.';
  String get authOperationNotAllowed => isEnglish
      ? 'Google sign-in is not enabled in Firebase Authentication.'
      : 'El acceso con Google no está habilitado en Firebase Authentication.';
  String get authAppNotAuthorized => isEnglish
      ? 'This build is not authorized in Firebase Console. Check SHA-1 and google-services.json.'
      : 'Esta compilación no está autorizada en Firebase Console. Verifica el SHA-1 y google-services.json.';
  String authFirebaseGeneric(String code) => code.isEmpty
      ? (isEnglish
            ? 'Could not authenticate with Firebase.'
            : 'No fue posible autenticar con Firebase.')
      : (isEnglish
            ? 'Could not authenticate with Firebase ($code).'
            : 'No fue posible autenticar con Firebase ($code).');
  String authAndroidOAuthCode10(String packageId) => isEnglish
      ? 'Android OAuth client ($packageId and SHA-1 fingerprint) is missing in Google Cloud Console (code 10).'
      : 'Falta configurar el cliente OAuth Android ($packageId y huella SHA-1) en Google Cloud Console (código 10).';
  String get authOAuthConsent12500 => isEnglish
      ? 'Configure the OAuth consent screen and add your account as a test user in Google Cloud (code 12500).'
      : 'Configura la pantalla de consentimiento OAuth y agrega tu cuenta como usuario de prueba en Google Cloud (código 12500).';
  String get authSignInCanceled =>
      isEnglish ? 'Sign-in canceled.' : 'Inicio de sesión cancelado.';
  String get authNetworkError => isEnglish
      ? 'No connection to Google services. Check your internet.'
      : 'Sin conexión con los servicios de Google. Verifica tu internet.';
  String authPlatformGeneric(String code) => isEnglish
      ? 'Could not sign in with Google ($code).'
      : 'No fue posible iniciar sesión con Google ($code).';
  String get authGenericFailed => isEnglish
      ? 'Could not sign in with Google.'
      : 'No fue posible iniciar sesión con Google.';
  String get signInMissingCalendarPermission => isEnglish
      ? 'Sign-in canceled or missing Calendar permissions.'
      : 'Inicio de sesión cancelado o sin permisos de Calendar.';
  String get signOutFailed =>
      isEnglish ? 'Could not sign out.' : 'No se pudo cerrar la sesión.';

  String get driveFolderCreateError => isEnglish
      ? 'Could not create the Nudge folder in Google Drive.'
      : 'No se pudo crear la carpeta Nudge en Google Drive.';
  String get drivePermissionUnavailable => isEnglish
      ? 'Google Drive permission unavailable.'
      : 'Permiso de Google Drive no disponible.';
  String get driveMissingFileIdError => isEnglish
      ? 'Google Drive did not return a file ID.'
      : 'Google Drive no devolvió el identificador del archivo.';
  String get driveApiDisabled403 => isEnglish
      ? 'Enable Google Drive API in Google Cloud Console (HTTP 403).'
      : 'Habilita Google Drive API en Google Cloud Console (HTTP 403).';
  String get driveSessionExpired401 => isEnglish
      ? 'Google Drive session expired (HTTP 401).'
      : 'Sesión de Google Drive expirada (HTTP 401).';
  String driveUploadHttpError(int? status) => isEnglish
      ? 'Error uploading file to Google Drive (HTTP $status).'
      : 'Error al subir archivo a Google Drive (HTTP $status).';
  String get driveConnectToDownload => isEnglish
      ? 'Connect your Google account to download files from Drive.'
      : 'Conecta tu cuenta de Google para descargar archivos desde Drive.';
  String get driveMissingContentError => isEnglish
      ? 'Google Drive did not return the file contents.'
      : 'Google Drive no devolvió el contenido del archivo.';
  String get driveFileNotFound404 => isEnglish
      ? 'The file no longer exists in Google Drive.'
      : 'El archivo ya no existe en Google Drive.';
  String driveDownloadHttpError(int? status) => isEnglish
      ? 'Error downloading from Google Drive (HTTP $status).'
      : 'Error al descargar desde Google Drive (HTTP $status).';
  String get invalidFileNameError =>
      isEnglish ? 'Invalid file name.' : 'Nombre de archivo inválido.';
  String get invalidDestinationPathError =>
      isEnglish ? 'Invalid destination path.' : 'Ruta de destino inválida.';
  String get attachmentNotUploadedYet => isEnglish
      ? 'This file has not been uploaded to Google Drive from the other device yet.'
      : 'Este archivo aún no se ha subido a Google Drive desde el otro dispositivo.';
  String get attachmentSavedLocallyPendingSync => isEnglish
      ? 'File saved on this device; will upload on next sync.'
      : 'Archivo guardado en el dispositivo; se subirá al sincronizar.';

  // Vacations & non-working days
  String get nonWorkingSectionTitle => isEnglish
      ? 'Vacations & non-working days'
      : 'Vacaciones y días inhábiles';
  String get nonWorkingSectionSubtitle => isEnglish
      ? 'Mark holidays or vacation ranges. Those dates look grayed out in the calendar, though you can still schedule appointments.'
      : 'Marca festivos o periodos vacacionales. Esos días aparecerán atenuados en el calendario, aunque podrás seguir agendando citas.';
  String get noNonWorkingPeriodsMessage => isEnglish
      ? 'No vacations or non-working days configured yet.'
      : 'Aún no hay vacaciones ni días inhábiles configurados.';
  String get addNonWorkingPeriodTitle =>
      isEnglish ? 'Add non-working period' : 'Agregar periodo inhábil';
  String get editNonWorkingPeriodTitle =>
      isEnglish ? 'Edit non-working period' : 'Editar periodo inhábil';
  String get singleDayOption => isEnglish ? 'Single day' : 'Un día';
  String get dateRangeOption =>
      isEnglish ? 'Range / Vacation' : 'Rango / Vacaciones';
  String get nonWorkingLabelField =>
      isEnglish ? 'Label (optional)' : 'Etiqueta (opcional)';
  String get nonWorkingLabelHint =>
      isEnglish ? 'e.g. Vacation, Holiday' : 'Ej. Vacaciones, Festivo';
  String get dateFieldLabel => isEnglish ? 'Date' : 'Fecha';
  String fromDateChip(String date) =>
      isEnglish ? 'From: $date' : 'Desde: $date';
  String toDateChip(String date) => isEnglish ? 'To: $date' : 'Hasta: $date';
  String get pickDateRangeButton =>
      isEnglish ? 'Pick date range' : 'Elegir rango en calendario';
  String get nonWorkingDefaultLabel =>
      isEnglish ? 'Non-working day' : 'Día inhábil';
  String nonWorkingBannerTitle(String label) => label.trim().isNotEmpty
      ? '$nonWorkingDefaultLabel · ${label.trim()}'
      : nonWorkingDefaultLabel;
  String get nonWorkingBannerSubtitle => isEnglish
      ? 'Grayed out as non-working, yet you can still schedule appointments if needed.'
      : 'Día marcado como inhábil, aunque aún puedes agendar citas si lo deseas.';
  String get nonWorkingFormNotice => isEnglish
      ? 'Non-working day — appointments can still be scheduled.'
      : 'Día inhábil — aún puedes agendar citas.';
  String get nonWorkingDayLegend => isEnglish
      ? 'Non-working / vacation (still schedulable)'
      : 'Día inhábil / vacaciones (se puede agendar)';

  // Multi-worker scheduling
  String get multiWorkerSectionTitle =>
      isEnglish ? 'Multi-worker mode' : 'Modo multi-agente';
  String get multiWorkerSectionSubtitle => isEnglish
      ? 'Manage several workers/specialists with different calendar colors. Appointments for different workers can overlap at the same time.'
      : 'Gestiona varios agentes o especialistas con distinto color en calendario. Sus horarios pueden empalmarse entre sí, pero no en el mismo agente.';
  String get enableMultiWorkerTitle =>
      isEnglish ? 'Enable multiple workers' : 'Activar varios agentes';
  String get enableMultiWorkerSubtitle => isEnglish
      ? 'Assign appointments per worker and filter the schedule by worker'
      : 'Asigna citas por agente y filtra la agenda y colores en Google Calendar';
  String get workerCountLabel =>
      isEnglish ? 'Number of workers' : 'Cantidad de agentes';
  String get addWorkerButton => isEnglish ? 'Add worker' : 'Agregar agente';
  String get newWorkerDialogTitle => isEnglish ? 'New worker' : 'Nuevo agente';
  String get editWorkerDialogTitle =>
      isEnglish ? 'Edit worker' : 'Editar agente';
  String get workerNameFieldLabel =>
      isEnglish ? 'Worker name' : 'Nombre del agente';
  String get workerNameFieldHint =>
      isEnglish ? 'e.g. Dr. Anna, Chair 2' : 'Ej. Dra. Ana, Estación 2';
  String get workerColorPickerTitle => isEnglish
      ? 'Calendar & Google Calendar color'
      : 'Color en calendario y Google Calendar';
  String get deleteWorkerDialogTitle =>
      isEnglish ? 'Delete worker' : 'Eliminar agente';
  String deleteWorkerConfirmMessage(String name) => isEnglish
      ? 'Remove $name from the worker list? Existing appointments will remain saved.'
      : '¿Eliminar a $name de la lista de agentes? Las citas ya agendadas seguirán guardadas.';
  String get decreaseWorkerCountTooltip =>
      isEnglish ? 'Remove last worker' : 'Reducir agentes';
  String get increaseWorkerCountTooltip =>
      isEnglish ? 'Add worker' : 'Aumentar agentes';
  String workerDefaultName(int index) =>
      isEnglish ? 'Worker $index' : 'Agente $index';
  String workerColorName(WorkerColorOption option) =>
      isEnglish ? option.nameEn : option.nameEs;
  String get allWorkersFilter => isEnglish ? 'All' : 'Todos';
  String get manageWorkersTooltip =>
      isEnglish ? 'Manage workers' : 'Gestionar agentes';
  String get assignedWorkerLabel =>
      isEnglish ? 'Assigned worker' : 'Agente asignado';
  String workerOverlapError(String workerName, String timeRange) => isEnglish
      ? '$workerName already has an appointment during this time ($timeRange). Choose another time or worker.'
      : '$workerName ya tiene una cita en ese horario ($timeRange). Elige otro horario u otro agente.';
  String workerOverlapInlineWarning(
    String workerName,
    String title,
    String timeRange,
  ) => isEnglish
      ? 'Schedule conflict: $workerName already has "$title" ($timeRange).'
      : 'Horario ocupado: $workerName ya tiene "$title" ($timeRange).';

  // Unassigned worker labels
  String get unassignedWorkerLabel => isEnglish ? 'Unassigned' : 'Sin asignar';
  String get unassignedFormHint => isEnglish
      ? 'Unassigned — tap a worker above to assign it.'
      : 'Sin asignar — toca un agente arriba para asignarla.';

  // Account switching safety warning
  String get switchAccountPendingTitle => isEnglish
      ? 'Pending changes on this account'
      : 'Cambios pendientes en esta cuenta';
  String switchAccountPendingBody(int count) => isEnglish
      ? 'You have $count unsynced local change(s). Switching Google accounts clears local data on this device to load the new account.'
      : 'Tienes $count cambio(s) local(es) sin subir. Cambiar de cuenta borrará los datos locales de este dispositivo para cargar la nueva cuenta.';
  String get syncFirstAndSwitch =>
      isEnglish ? 'Sync & switch' : 'Sincronizar y cambiar';
  String get switchWithoutSyncing =>
      isEnglish ? 'Switch anyway' : 'Cambiar sin subir';

  // In-app GitHub updates
  String get appUpdatesSectionTitle =>
      isEnglish ? 'App updates' : 'Actualizaciones de la app';
  String get appUpdatesSectionSubtitle => isEnglish
      ? 'Check for new releases published directly on Nudge GitHub Releases.'
      : 'Busca nuevas versiones publicadas directamente en GitHub Releases de Nudge.';
  String currentVersionLabel(String version) =>
      isEnglish ? 'Installed version: $version' : 'Versión instalada: $version';
  String get checkForUpdatesButton =>
      isEnglish ? 'Check for updates' : 'Buscar actualizaciones';
  String get checkingForUpdates =>
      isEnglish ? 'Checking updates...' : 'Buscando actualizaciones...';
  String get appUpToDateMessage => isEnglish
      ? 'You are on the latest version.'
      : 'Ya tienes la última versión.';
  String updateAvailableBannerTitle(String version) => isEnglish
      ? 'Update $version available'
      : 'Actualización $version disponible';
  String get updateAvailableBannerSubtitle => isEnglish
      ? 'Tap to see release notes and download APK from GitHub.'
      : 'Toca para ver novedades y descargar el APK desde GitHub.';
  String get updateActionButton => isEnglish ? 'Update' : 'Actualizar';
  String updateDialogTitle(String version) =>
      isEnglish ? 'Update to $version' : 'Actualizar a $version';
  String get releaseNotesHeading =>
      isEnglish ? 'What is new' : 'Novedades de esta versión';
  String get noReleaseNotesFallback => isEnglish
      ? 'Includes improvements and bug fixes from GitHub Releases.'
      : 'Incluye mejoras y correcciones publicadas en GitHub Releases.';
  String get downloadAndInstallButton =>
      isEnglish ? 'Download & install' : 'Descargar e instalar';
  String downloadingUpdateProgress(
    int percent,
    String downloadedMb,
    String totalMb,
  ) => isEnglish
      ? 'Downloading APK… $percent% ($downloadedMb / $totalMb MB)'
      : 'Descargando APK… $percent% ($downloadedMb / $totalMb MB)';
  String get installNowButton =>
      isEnglish ? 'Install APK now' : 'Instalar APK ahora';
  String get installPermissionRequiredMessage => isEnglish
      ? 'Allow installing unknown apps for Nudge in Android settings, then return and tap "Install APK now".'
      : 'Habilita el permiso "Instalar apps desconocidas" para Nudge en Ajustes de Android y luego regresa para tocar "Instalar APK ahora".';
  String get openInstallPermissionSettingsButton =>
      isEnglish ? 'Open Android permission' : 'Abrir permiso en Android';
  String get openOnGitHubButton =>
      isEnglish ? 'Open on GitHub' : 'Abrir en GitHub';
  String get updateCheckFailedError => isEnglish
      ? 'Could not check GitHub Releases. Verify your internet connection.'
      : 'No se pudo consultar GitHub Releases. Verifica tu conexión.';
  String get updateDownloadFailedError => isEnglish
      ? 'Could not download the APK installer from GitHub.'
      : 'No se pudo descargar el APK desde GitHub.';
  String get updateInstallLaunchError => isEnglish
      ? 'Could not open the Android package installer.'
      : 'No se pudo abrir el instalador de Android.';
  String get updatesAndroidOnlyMessage => isEnglish
      ? 'Automatic APK updates are only available on Android.'
      : 'Las actualizaciones automáticas por APK solo están disponibles en Android.';
  String get autoUpdatesToggleTitle =>
      isEnglish ? 'Automatic updates' : 'Actualizaciones automáticas';
  String get autoUpdatesToggleSubtitle => isEnglish
      ? 'Downloads new releases in the background and only prompts you when ready to install.'
      : 'Descarga nuevas versiones en segundo plano y solo te avisa cuando estén listas para instalar.';
  String get autoUpdatesShortLabel => isEnglish ? 'Auto' : 'Automáticas';
  String get apkStorageAutoCleanNote => isEnglish
      ? 'Downloaded installers are automatically deleted after updating so they do not waste storage.'
      : 'Los instaladores descargados se eliminan automáticamente tras actualizar para no ocupar espacio.';
  String downloadingUpdateBannerTitle(String version, int percent) => isEnglish
      ? 'Downloading $version… $percent%'
      : 'Descargando $version… $percent%';
  String downloadingUpdateBannerSubtitle(String downloadedMb, String totalMb) =>
      isEnglish
      ? 'In background · $downloadedMb / $totalMb MB'
      : 'En segundo plano · $downloadedMb / $totalMb MB';
  String updateReadyBannerTitle(String version) =>
      isEnglish ? 'Update $version ready' : 'Actualización $version lista';
  String get updateReadyBannerSubtitle => isEnglish
      ? 'Downloaded in background. Tap to install.'
      : 'Descargada en segundo plano. Toca para instalar.';
  String settingsUpdateReadySummary(String version) =>
      isEnglish ? 'Ready to install $version' : 'Lista para instalar $version';
  String updateReadyDialogTitle(String version) => isEnglish
      ? 'Update $version ready to install'
      : 'Actualización $version lista para instalar';
  String get updateDownloadedReadyMessage => isEnglish
      ? 'Download complete. You can install the update now without losing your data.'
      : 'Descarga completada. Ya puedes instalar la actualización sin perder tus datos.';
  String get downloadContinuesInBackgroundHint => isEnglish
      ? 'You can close this window and keep using Nudge while the download finishes.'
      : 'Puedes cerrar esta ventana y seguir usando Nudge mientras termina la descarga.';
  String get continueInBackgroundButton =>
      isEnglish ? 'Continue in background' : 'Seguir en segundo plano';
  String get cancelDownloadButton =>
      isEnglish ? 'Cancel download' : 'Cancelar descarga';
  String get laterActionButton => isEnglish ? 'Later' : 'Más tarde';
  String get installActionButton => isEnglish ? 'Install' : 'Instalar';
  String get viewProgressButton => isEnglish ? 'View progress' : 'Ver progreso';
  String get loadingSemanticsLabel => isEnglish ? 'Loading' : 'Cargando';
  String get expandAppointmentsPanel =>
      isEnglish ? 'Expand appointments' : 'Expandir citas';
  String get collapseAppointmentsPanel =>
      isEnglish ? 'Show calendar and filters' : 'Mostrar calendario y filtros';

  // Initial onboarding wizard
  String onboardingStepCounter(int current, int total) =>
      isEnglish ? 'Step $current of $total' : 'Paso $current de $total';
  String get onboardingSkip => isEnglish ? 'Skip' : 'Omitir';
  String get onboardingNext => isEnglish ? 'Next' : 'Siguiente';
  String get onboardingBack => isEnglish ? 'Back' : 'Atrás';
  String get onboardingFinish =>
      isEnglish ? 'Start using Nudge' : 'Comenzar a usar Nudge';
  String get onboardingWelcomeTitle =>
      isEnglish ? 'Welcome to Nudge' : 'Te damos la bienvenida a Nudge';
  String get onboardingWelcomeSubtitle => isEnglish
      ? 'Organize your appointments offline-first, sync across devices, and send WhatsApp confirmations in one tap.'
      : 'Organiza tus citas incluso sin internet, sincroniza entre dispositivos y envía confirmaciones por WhatsApp en un toque.';
  String get onboardingFeatureAgendaTitle =>
      isEnglish ? 'Clear visual schedule & archive' : 'Agenda visual y archivo';
  String get onboardingFeatureAgendaBody => isEnglish
      ? 'Custom schedules, slot availability, and full appointment history.'
      : 'Horarios personalizados, disponibilidad e historial completo de citas.';
  String get onboardingFeatureVacationsTitle => isEnglish
      ? 'Vacations & non-working days'
      : 'Vacaciones y días inhábiles';
  String get onboardingFeatureVacationsBody => isEnglish
      ? 'Mark holidays or vacation ranges in your calendar while keeping scheduling flexible.'
      : 'Marca festivos o vacaciones en el calendario sin perder flexibilidad para agendar.';
  String get onboardingFeatureWhatsAppTitle => isEnglish
      ? 'One-tap WhatsApp confirmations'
      : 'Confirmaciones por WhatsApp';
  String get onboardingFeatureWhatsAppBody => isEnglish
      ? 'Send editable templates for tomorrow or individual appointments.'
      : 'Envía plantillas editables para mañana o citas individuales sin APIs externas.';
  String get onboardingFeatureWorkersTitle => isEnglish
      ? 'Solo or multi-worker mode'
      : 'Modo individual o multi-agente';
  String get onboardingFeatureWorkersBody => isEnglish
      ? 'Work solo or coordinate multiple workers with colors, notes, and files in Drive.'
      : 'Trabaja individual o con varios agentes, colores en Calendar, notas y archivos en Drive.';
  String get onboardingFeatureSyncTitle => isEnglish
      ? 'Your data stays in your Google account'
      : 'Tus datos en tu cuenta de Google';
  String get onboardingFeatureSyncBody => isEnglish
      ? 'Syncs with Cloud Firestore, Google Calendar ("Nudge"), Contacts, and organized Google Drive folders.'
      : 'Sincroniza con Firestore, Google Calendar ("Nudge"), Contactos y carpetas organizadas en Google Drive.';
  String get onboardingFeatureThemeTitle =>
      isEnglish ? 'Themes & AMOLED pitch black' : 'Temas y negro puro AMOLED';
  String get onboardingFeatureThemeBody => isEnglish
      ? 'Follow system colors, pick a custom palette, or enable true pitch-black dark mode.'
      : 'Sigue los colores del sistema, elige tu color favorito o activa el modo oscuro negro puro.';
  String get onboardingAccountTitle =>
      isEnglish ? 'Connect your Google account' : 'Conecta tu cuenta de Google';
  String get onboardingAccountSubtitle => isEnglish
      ? 'Link your account to sync across devices and back up appointments, client files, and settings.'
      : 'Vincula tu cuenta para sincronizar entre dispositivos y respaldar citas, archivos de clientes y ajustes.';
  String get onboardingAccountConnectedTitle =>
      isEnglish ? 'Google account connected' : 'Cuenta de Google conectada';
  String get onboardingAccountConnectedSubtitle => isEnglish
      ? 'Your schedule and settings will sync automatically.'
      : 'Tu agenda y ajustes se sincronizarán automáticamente.';
  String get onboardingContinueOffline => isEnglish
      ? 'You can also skip this for now and connect a Google account later from the top-right avatar.'
      : 'También puedes continuar sin cuenta por ahora y conectarla después desde el avatar superior derecho.';
  String get onboardingWorkspaceTitle =>
      isEnglish ? 'Adapt Nudge to your business' : 'Adapta Nudge a tu negocio';
  String get onboardingWorkspaceSubtitle => isEnglish
      ? 'Choose how you call your contacts and whether you work solo or with several workers.'
      : 'Elige cómo llamar a tus contactos y si trabajas solo o con varios agentes.';
  String get onboardingSetupMoreTitle =>
      isEnglish ? 'Services & schedules' : 'Servicios y horarios';
  String get onboardingSetupMoreSubtitle => isEnglish
      ? 'Define recurring services and available time slots. Everything can be adjusted anytime in Settings.'
      : 'Configura servicios frecuentes y horarios disponibles. Todo se puede ajustar luego en Ajustes.';
  String get onboardingVacationsTitle => isEnglish
      ? 'Vacations & non-working days'
      : 'Vacaciones y días inhábiles';
  String get onboardingVacationsSubtitle => isEnglish
      ? 'Add upcoming vacations or holidays now so they appear dimmed on your calendar. You can update them anytime in Settings.'
      : 'Agrega tus próximas vacaciones o días inhábiles para verlos atenuados en el calendario. Puedes cambiarlos luego en Ajustes.';
  String get replayOnboardingTitle =>
      isEnglish ? 'Initial setup guide' : 'Guía de configuración inicial';
  String get replayOnboardingSubtitle => isEnglish
      ? 'Review the welcome tour and initial customization steps'
      : 'Volver a ver el recorrido de bienvenida y configuración inicial';

  // Shared-phone contacts & booked slot indicators
  String get deviceContactsSectionTitle =>
      isEnglish ? 'Device contacts' : 'Contactos del teléfono';
  String sharedPhoneNotice(String names, String singularLower) => isEnglish
      ? 'Shared phone with $names. It will be saved as a separate $singularLower.'
      : 'Teléfono compartido con $names. Se guardará como $singularLower independiente.';
  String get slotOccupiedBadge => isEnglish ? 'Booked' : 'Ocupado';

  // Organized Drive subfolders & manual Drive sync
  String get syncDriveFolderButton =>
      isEnglish ? 'Sync Drive' : 'Sincronizar Drive';
  String get openDriveFolderButton =>
      isEnglish ? 'Open folder' : 'Abrir carpeta';
  String driveFolderPathLabel(String path) => 'Drive: $path';
  String driveFilesSyncedMessage(int count) {
    if (isEnglish) {
      return count == 1
          ? '1 file synced with Google Drive.'
          : '$count files synced with Google Drive.';
    }
    return count == 1
        ? '1 archivo sincronizado con Google Drive.'
        : '$count archivos sincronizados con Google Drive.';
  }

  String get openingAttachmentSubtitle =>
      isEnglish ? 'Loading file...' : 'Cargando archivo...';

  String get driveAlreadyUpToDateMessage => isEnglish
      ? 'Google Drive folder is already up to date.'
      : 'La carpeta de Google Drive ya está al día.';
  String get driveOpenFolderError => isEnglish
      ? 'Could not open the folder in Google Drive.'
      : 'No se pudo abrir la carpeta en Google Drive.';
  String get driveFolderSyncError => isEnglish
      ? 'Could not sync with Google Drive.'
      : 'No se pudo sincronizar con Google Drive.';
  String get driveIntegrationsSectionTitle =>
      isEnglish ? 'Google Drive storage' : 'Almacenamiento en Google Drive';
  String get driveIntegrationsSectionSubtitle => isEnglish
      ? 'Organizes files into subfolders so anything you upload manually in Drive also appears in Nudge.'
      : 'Organiza los archivos en subcarpetas para que también puedas subir archivos directo desde Drive y verlos en la app.';
  String get openNudgeDriveRootButton =>
      isEnglish ? 'Open Nudge in Drive' : 'Abrir Nudge en Drive';
  String get syncAllDriveFoldersButton =>
      isEnglish ? 'Sync Drive folders' : 'Sincronizar carpetas Drive';
  String driveHierarchyHint(String clientsFolder, String workersFolder) =>
      'Nudge / $clientsFolder / <Nombre>  ·  Nudge / $workersFolder / <Nombre>';

  // Settings hub groups & concise summaries
  String get settingsGroupWorkspace =>
      isEnglish ? 'Workspace setup' : 'Configuración del espacio';
  String get settingsGroupIntegrations =>
      isEnglish ? 'Integrations & messaging' : 'Integraciones y mensajería';
  String get settingsGroupApp => isEnglish ? 'Application' : 'Aplicación';
  String settingsServicesCountSummary(int count) {
    if (isEnglish) {
      return count == 1 ? '1 configured service' : '$count configured services';
    }
    return count == 1
        ? '1 servicio configurado'
        : '$count servicios configurados';
  }

  String get settingsNoServicesSummary =>
      isEnglish ? 'Optional — tap to add' : 'Opcional — toca para configurar';
  String settingsScheduleSummary(int count, int minutes) {
    if (isEnglish) {
      return '$count fixed slots · $minutes min';
    }
    return '$count horarios fijos · $minutes min';
  }

  String get settingsFreeScheduleSummary =>
      isEnglish ? 'Open times · any hour' : 'Horario libre · cualquier hora';
  String settingsMultiWorkerActiveSummary(int count) {
    if (isEnglish) {
      return count == 1 ? 'Active · 1 worker' : 'Active · $count workers';
    }
    return count == 1 ? 'Activo · 1 agente' : 'Activo · $count agentes';
  }

  String get settingsSoloModeSummary =>
      isEnglish ? 'Solo mode' : 'Modo individual';
  String settingsNonWorkingCountSummary(int count) {
    if (isEnglish) {
      return count == 1 ? '1 blocked period' : '$count blocked periods';
    }
    return count == 1 ? '1 periodo registrado' : '$count periodos registrados';
  }

  String get settingsNoNonWorkingSummary =>
      isEnglish ? 'No vacations configured' : 'Sin vacaciones registradas';
  String get settingsIntegrationsTileTitle =>
      isEnglish ? 'Google Calendar & Drive' : 'Google Calendar y Google Drive';
  String get settingsIntegrationsTileSubtitle => isEnglish
      ? 'Dedicated calendar sharing, Drive subfolders & sync'
      : 'Calendario compartido, subcarpetas en Drive y sincronización';
  String settingsUpdateAvailableSummary(String version) =>
      isEnglish ? 'Update $version available' : 'Disponible $version';

  // Worker notes & files detail screen
  String get workerFolderLabel => isEnglish
      ? AppConstants.driveWorkersFolderNameEn
      : AppConstants.driveWorkersFolderNameEs;
  String get workerProfileTitle =>
      isEnglish ? 'Worker profile' : 'Perfil del agente';
  String workerNotesPlaceholder(String workerName) => isEnglish
      ? 'Schedules, specialty, commissions, or notes for $workerName...'
      : 'Horarios, especialidad, comisiones o notas de $workerName...';
  String get workerNotesAndFilesTooltip =>
      isEnglish ? 'Notes & files' : 'Notas y archivos';
  String get workerHasNotesBadge => isEnglish ? 'Notes' : 'Notas';
  String get workerNotFoundMessage => isEnglish
      ? 'This worker is no longer in your list.'
      : 'Este agente ya no está en la lista.';

  // Contacts edit sync & duplicate review
  String get alsoUpdateContactsTitle =>
      isEnglish ? 'Also update in Contacts' : 'Actualizar también en Contactos';
  String get alsoUpdateContactsSubtitle => isEnglish
      ? 'Sync name and phone changes to your device Contacts'
      : 'Refleja el nombre y teléfono en tus contactos';
  String get sharedPhoneContactsNote => isEnglish
      ? 'Another record shares this phone; enable only if this is the linked contact'
      : 'Otro registro comparte este número; activa solo si corresponde al contacto';
  String get contactUpdatedEverywhereMessage => isEnglish
      ? 'Changes saved and updated in Contacts.'
      : 'Cambios guardados y actualizados en Contactos.';
  String get savedNudgeDeviceNotFoundMessage => isEnglish
      ? 'Saved in Nudge (no matching device contact was found).'
      : 'Guardado en Nudge (no se encontró ese contacto en el dispositivo).';
  String get savedNudgeContactsDeniedMessage => isEnglish
      ? 'Saved in Nudge; contacts write permission was denied.'
      : 'Guardado en Nudge; falta permiso para editar Contactos.';
  String exactContactAlreadyExistsNotice(String sourceLabel) => isEnglish
      ? 'This contact already exists in $sourceLabel.'
      : 'Este contacto ya existe en $sourceLabel.';
  String get useExistingContactButton =>
      isEnglish ? 'Use existing contact' : 'Usar contacto existente';
  String get sourceDirectory => isEnglish ? 'your directory' : 'tu directorio';
  String get sourceDeviceContacts =>
      isEnglish ? 'your contacts' : 'tus contactos';
  String get deviceContactsMatchesHeading => isEnglish
      ? 'In your device contacts'
      : 'En tus contactos del dispositivo';
  String get duplicatesActionTooltip =>
      isEnglish ? 'Review duplicates' : 'Revisar duplicados';
  String duplicatesBannerTitle(int count) {
    if (isEnglish) {
      return count == 1
          ? '1 duplicate group detected'
          : '$count duplicate groups detected';
    }
    return count == 1
        ? '1 contacto duplicado detectado'
        : '$count grupos duplicados detectados';
  }

  String get duplicatesBannerSubtitle => isEnglish
      ? 'Merge records or clean duplicate entries without losing appointments'
      : 'Fusiona registros o elimina copias repetidas sin perder citas';
  String get reviewButton => isEnglish ? 'Review' : 'Revisar';
  String get duplicatesSheetTitle =>
      isEnglish ? 'Review duplicates' : 'Revisar duplicados';
  String get duplicatesSheetSubtitle => isEnglish
      ? 'Only exact name and phone matches are grouped. Contacts sharing a family phone stay separate.'
      : 'Solo se agrupan coincidencias de nombre y teléfono. Familiares con el mismo teléfono no se mezclan.';
  String get noDuplicatesFoundTitle =>
      isEnglish ? 'No duplicates detected' : 'Sin duplicados detectados';
  String get noDuplicatesFoundSubtitle => isEnglish
      ? 'Your directory and device contacts look clean.'
      : 'Tu directorio y tus contactos están limpios.';
  String get deviceContactsSectionLabel =>
      isEnglish ? 'Device / Google Contacts' : 'Contactos del dispositivo';
  String get directorySectionLabel =>
      isEnglish ? 'Nudge directory' : 'Directorio de Nudge';
  String get keepContactLabel => isEnglish ? 'Keep' : 'Conservar';
  String copiesToRemoveLabel(int count) {
    if (isEnglish) {
      return count == 1 ? '1 duplicate copy' : '$count duplicate copies';
    }
    return count == 1 ? '1 copia duplicada' : '$count copias duplicadas';
  }

  String get cleanAction => isEnglish ? 'Clean' : 'Limpiar';
  String get mergeAction => isEnglish ? 'Merge' : 'Fusionar';
  String get cleanAllButton => isEnglish ? 'Clean all' : 'Limpiar todo';
  String get confirmCleanDuplicatesTitle =>
      isEnglish ? 'Confirm cleanup' : 'Confirmar limpieza';
  String confirmDeleteContactCopyMessage(String name, int copies) => isEnglish
      ? 'Delete $copies duplicate copy(ies) of $name from your device contacts? The primary contact will be kept.'
      : '¿Eliminar $copies copia(s) duplicada(s) de $name en tus contactos del dispositivo? Se conservará el contacto principal.';
  String confirmMergeClientMessage(String name, int copies) => isEnglish
      ? 'Merge $copies duplicate record(s) of $name into one primary entry preserving all appointments and files?'
      : '¿Fusionar $copies registro(s) duplicado(s) de $name en un solo registro conservando citas, notas y archivos?';
  String confirmCleanAllMessage(int totalGroups) => isEnglish
      ? 'Clean and merge all $totalGroups duplicate groups? Appointments, notes, and files will be preserved.'
      : '¿Limpiar y fusionar los $totalGroups grupos duplicados? Se conservarán citas, notas y archivos.';
  String duplicatesCleanedMessage(int count) {
    if (isEnglish) {
      return count == 1
          ? '1 duplicate group cleaned.'
          : '$count duplicate groups cleaned.';
    }
    return count == 1
        ? '1 grupo duplicado limpiado.'
        : '$count grupos duplicados limpiados.';
  }

  String get duplicatesCleanError => isEnglish
      ? 'Could not clean duplicates. Check contacts permissions.'
      : 'No se pudieron limpiar los duplicados. Verifica los permisos de contactos.';

  // Available time gap cards in Agenda
  String get availableTimeLabel =>
      isEnglish ? 'Available time' : 'Horario disponible';
  String formatGapDuration(int totalMinutes) {
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (hours > 0 && mins > 0) {
      return '${hours}h ${mins}m';
    }
    if (hours > 0) {
      return '${hours}h';
    }
    return '$mins min';
  }

  String availableSlotsHint(int slotCount, int durationMinutes) {
    final dur = formatGapDuration(durationMinutes);
    if (slotCount <= 0) {
      return isEnglish
          ? '$dur free · Tap to book'
          : '$dur libres · Toca para agendar';
    }
    if (isEnglish) {
      return slotCount == 1
          ? '$dur · 1 open slot · Tap to book'
          : '$dur · $slotCount open slots · Tap to book';
    }
    return slotCount == 1
        ? '$dur · 1 espacio disponible · Toca para agendar'
        : '$dur · $slotCount espacios disponibles · Toca para agendar';
  }

  // Worker breaks ("descansos")
  String get breaksSectionTitle => isEnglish ? 'Breaks' : 'Descansos';
  String get breaksSectionSubtitle => isEnglish
      ? 'Block lunch or rest windows so they do not appear as bookable slots.'
      : 'Bloquea horarios de comida o pausa para no mostrarlos como disponibles.';
  String get addBreakTitle => isEnglish ? 'New break' : 'Nuevo descanso';
  String get editBreakTitle => isEnglish ? 'Edit break' : 'Editar descanso';
  String get addBreakTooltip => isEnglish ? 'Add break' : 'Agregar descanso';
  String get defaultBreakLabel => isEnglish ? 'Break' : 'Descanso';
  String get breakLabelField =>
      isEnglish ? 'Label (optional)' : 'Etiqueta (opcional)';
  String get breakLabelHint => isEnglish
      ? 'e.g. Lunch, Rest, Midday break'
      : 'Ej. Comida, Pausa, Receso';
  String get breakRecurrenceLabel => isEnglish ? 'Frequency' : 'Frecuencia';
  String get breakRecurrenceDaily => isEnglish ? 'Daily' : 'Diario';
  String get breakRecurrenceWeekdays => isEnglish ? 'Weekdays' : 'Días';
  String get breakRecurrenceSpecificDate => isEnglish ? 'Single date' : 'Fecha';
  String get breakWorkerScopeLabel => isEnglish ? 'Applies to' : 'Aplica para';
  String get allWorkersBreakOption =>
      isEnglish ? 'All workers' : 'Todos los agentes';
  String get selectAtLeastOneWeekdayError => isEnglish
      ? 'Select at least one day of the week.'
      : 'Selecciona al menos un día de la semana.';
  String get noBreaksConfiguredMessage => isEnglish
      ? 'No breaks configured yet.'
      : 'Aún no hay descansos configurados.';
  String get deleteBreakConfirmTitle =>
      isEnglish ? 'Delete break' : 'Eliminar descanso';
  String deleteBreakConfirmBody(String label) => isEnglish
      ? 'Remove "$label" from your schedule?'
      : '¿Eliminar "$label" de tus horarios?';
  String breaksCountSummary(int count) {
    if (isEnglish) {
      return count == 1 ? '1 break' : '$count breaks';
    }
    return count == 1 ? '1 descanso' : '$count descansos';
  }

  String slotBreakTooltip(String label) =>
      isEnglish ? 'Break: $label' : 'Descanso: $label';
  String breakOverlapInlineNotice(String label, String range) => isEnglish
      ? 'Overlaps with break "$label" ($range).'
      : 'Coincide con el descanso "$label" ($range).';
  String get scheduleDuringBreakTitle =>
      isEnglish ? 'Schedule during break?' : '¿Agendar en horario de descanso?';
  String scheduleDuringBreakBody(String label, String range) => isEnglish
      ? 'This appointment overlaps with "$label" ($range). Do you want to book it anyway?'
      : 'Esta cita se empalma con el descanso "$label" ($range). ¿Quieres agendarla de todas formas?';
  String get scheduleAnywayButton =>
      isEnglish ? 'Book anyway' : 'Agendar igual';
  String get breaksTodayHeading =>
      isEnglish ? 'Scheduled breaks' : 'Descansos del día';

  String breakDisplayLabel(ScheduleBreak item) =>
      item.label.trim().isNotEmpty ? item.label.trim() : defaultBreakLabel;

  String weekdayShortChipLabel(int isoWeekday) {
    if (isEnglish) {
      return const <int, String>{
            1: 'Mon',
            2: 'Tue',
            3: 'Wed',
            4: 'Thu',
            5: 'Fri',
            6: 'Sat',
            7: 'Sun',
          }[isoWeekday] ??
          '';
    }
    return const <int, String>{
          1: 'Lun',
          2: 'Mar',
          3: 'Mié',
          4: 'Jue',
          5: 'Vie',
          6: 'Sáb',
          7: 'Dom',
        }[isoWeekday] ??
        '';
  }

  String formatBreakRecurrence(ScheduleBreak item) {
    if (item.isSpecificDate && item.specificDateTime != null) {
      return DateFormatters.formatShortDate(item.specificDateTime!);
    }
    if (item.isDaily) {
      return breakRecurrenceDaily;
    }
    return item.weekdays.map(weekdayShortChipLabel).join(', ');
  }

  // Phone-less contacts & normalize contact dialog
  String get normalizeContactTitle =>
      isEnglish ? 'Normalize contact' : 'Normalizar contacto';
  String normalizeContactBody(String name) => isEnglish
      ? '$name does not have a phone number yet. Add one to enable WhatsApp reminders.'
      : '$name aún no tiene un número telefónico. Agrégalo para habilitar los recordatorios por WhatsApp.';
  String get addPhoneAction => isEnglish ? 'Add phone' : 'Agregar teléfono';
  String get savePhoneButton => isEnglish ? 'Save number' : 'Guardar número';
  String get sendReminderAfterSavingTitle => isEnglish
      ? 'Send reminder after saving'
      : 'Enviar recordatorio al guardar';
  String get sendReminderAfterSavingSubtitle => isEnglish
      ? 'Open WhatsApp immediately with the confirmation message'
      : 'Abrir WhatsApp enseguida con el mensaje de confirmación';
  String get alsoSaveToGoogleContactsTitle => isEnglish
      ? 'Also save to Google Contacts'
      : 'Guardar también en Contactos de Google';
  String get alsoSaveToGoogleContactsSubtitle => isEnglish
      ? 'Creates or updates the contact on your device'
      : 'Crea o actualiza el contacto en tu dispositivo';
  String get phoneNormalizedSavedMessage => isEnglish
      ? 'Phone saved. WhatsApp reminders are now enabled.'
      : 'Teléfono guardado. Los recordatorios por WhatsApp ya están habilitados.';
  String get reminderDisabledNoPhoneHint => isEnglish
      ? 'Reminders disabled — tap to add phone'
      : 'Recordatorio deshabilitado — toca para agregar teléfono';

  // Personalization, theme & AMOLED pitch black
  String get personalizationSectionTitle =>
      isEnglish ? 'Personalization' : 'Personalización';
  String get personalizationSectionSubtitle => isEnglish
      ? 'Choose theme mode, system colors, accent palette, and AMOLED pitch black.'
      : 'Elige el tema, colores del sistema, paleta de color y modo negro puro AMOLED.';
  String get themeModeLabel => isEnglish ? 'Theme' : 'Tema';
  String get themeModeSystem => isEnglish ? 'System' : 'Sistema';
  String get themeModeLight => isEnglish ? 'Light' : 'Claro';
  String get themeModeDark => isEnglish ? 'Dark' : 'Oscuro';
  String get dynamicColorTitle =>
      isEnglish ? 'Follow system colors' : 'Seguir colores del sistema';
  String get dynamicColorSubtitle => isEnglish
      ? 'Use Material You wallpaper colors when supported (Android 12+).'
      : 'Adapta los colores al fondo de pantalla con Material You (Android 12+).';
  String get accentColorPaletteLabel =>
      isEnglish ? 'Theme color' : 'Color del tema';
  String get accentColorDynamicHint => isEnglish
      ? 'System colors are active. Tap any color below to switch to a fixed theme.'
      : 'Los colores del sistema están activos. Toca cualquier color para usar un tema fijo.';
  String get accentColorCustomHint => isEnglish
      ? 'Active accent color for buttons, badges, and highlights.'
      : 'Color activo para botones, insignias y acentos en la app.';
  String get amoledBlackTitle =>
      isEnglish ? 'Pitch black (AMOLED)' : 'Negro puro (AMOLED)';
  String get amoledBlackSubtitle => isEnglish
      ? 'Use true black (#000000) instead of dark gray when dark mode is active.'
      : 'Usa negro absoluto (#000000) en lugar de gris cuando el modo oscuro esté activo.';
  String get amoledBlackLightModeNote => isEnglish
      ? 'Enabled — applies automatically whenever dark mode turns on.'
      : 'Activado — se aplicará automáticamente cuando se active el modo oscuro.';
  String get personalizationPreviewTitle =>
      isEnglish ? 'Live preview' : 'Vista previa';
  String get personalizationPreviewSampleAppointment =>
      isEnglish ? 'Sample appointment' : 'Cita de ejemplo';
  String get amoledActiveBadge => 'AMOLED';
  String get systemColorsShortLabel =>
      isEnglish ? 'System colors' : 'Colores del sistema';

  String personalizationSummary(AppearancePreferences prefs) {
    final modeLabel = switch (prefs.themeMode) {
      ThemeMode.system => themeModeSystem,
      ThemeMode.light => themeModeLight,
      ThemeMode.dark => themeModeDark,
    };
    final colorLabel = prefs.useDynamicColor
        ? systemColorsShortLabel
        : AppearancePreferences.presetForColor(prefs.seedColorValue)
              .labelFor(isEnglish: isEnglish);
    final amoledSuffix = prefs.useAmoledBlack ? ' · $amoledActiveBadge' : '';
    return '$modeLabel · $colorLabel$amoledSuffix';
  }

  // Export reports (PDF & CSV)
  String get exportReportTooltip =>
      isEnglish ? 'Export report' : 'Exportar reporte';
  String get exportReportTitle =>
      isEnglish ? 'Export report' : 'Exportar reporte';
  String get exportPdfOption => isEnglish ? 'Export as PDF' : 'Exportar en PDF';
  String get exportPdfSubtitle => isEnglish
      ? 'Formatted document with summary and full table.'
      : 'Documento con resumen ejecutivo y tabla completa.';
  String get exportCsvOption => isEnglish ? 'Export as CSV' : 'Exportar en CSV';
  String get exportCsvSubtitle => isEnglish
      ? 'Spreadsheet-ready file for Excel or Google Sheets.'
      : 'Compatible con Excel y Hojas de cálculo de Google.';
  String get exportEmptyError => isEnglish
      ? 'There are no records to export with the current filters.'
      : 'No hay registros para exportar con los filtros actuales.';
  String get exportSuccessTitle => isEnglish ? 'Report ready' : 'Reporte listo';
  String exportSuccessBody(String fileName) => isEnglish
      ? 'Generated $fileName successfully.'
      : 'Se generó $fileName correctamente.';
  String get exportOpenAction => isEnglish ? 'Open' : 'Abrir';
  String get exportShareAction => isEnglish ? 'Share' : 'Compartir';
  String get exportGenericError => isEnglish
      ? 'Could not export the report. Please try again.'
      : 'No se pudo exportar el reporte. Intenta de nuevo.';
  String get exportClientHistoryTooltip =>
      isEnglish ? 'Export history' : 'Exportar historial';

  // Multi-templates & send manager
  String get templatesTitle =>
      isEnglish ? 'WhatsApp Templates' : 'Plantillas de WhatsApp';
  String get templatesSubtitle => isEnglish
      ? 'Manage built-in and custom messages, set your default, and pick one when sending.'
      : 'Administra mensajes integrados y personalizados, define tu predeterminada y elige cuál enviar.';
  String get newTemplateButton =>
      isEnglish ? 'New template' : 'Nueva plantilla';
  String get editTemplateTitle =>
      isEnglish ? 'Edit template' : 'Editar plantilla';
  String get templateNameLabel =>
      isEnglish ? 'Template name' : 'Nombre de la plantilla';
  String get templateNameHint =>
      isEnglish ? 'e.g. Location & parking' : 'Ej. Ubicación y estacionamiento';
  String get templateNameRequiredError => isEnglish
      ? 'Enter a name for the template.'
      : 'Escribe un nombre para la plantilla.';
  String get defaultTemplateBadge => isEnglish ? 'Default' : 'Predeterminada';
  String get setAsDefaultAction =>
      isEnglish ? 'Set as default' : 'Hacer predeterminada';
  String get duplicateTemplateAction => isEnglish ? 'Duplicate' : 'Duplicar';
  String get templateDeletedMessage =>
      isEnglish ? 'Template deleted.' : 'Plantilla eliminada.';
  String get templateDefaultUpdatedMessage => isEnglish
      ? 'Default template updated.'
      : 'Plantilla predeterminada actualizada.';
  String get deleteTemplateTitle =>
      isEnglish ? 'Delete template' : 'Eliminar plantilla';
  String deleteTemplateConfirm(String name) => isEnglish
      ? 'Delete "$name"? This removes it from your synced devices.'
      : '¿Eliminar "$name"? Se quitará de tus dispositivos sincronizados.';
  String get builtInTemplateBadge => isEnglish ? 'Built-in' : 'Integrada';
  String get customTemplateBadge => isEnglish ? 'Custom' : 'Personalizada';
  String get sendWithTemplateTitle =>
      isEnglish ? 'Send WhatsApp message' : 'Enviar mensaje por WhatsApp';
  String get chooseTemplateLabel => isEnglish ? 'Template' : 'Plantilla';
  String get messagePreviewEditableLabel =>
      isEnglish ? 'Message to send (editable)' : 'Mensaje a enviar (editable)';
  String get markConfirmedOnSendLabel => isEnglish
      ? 'Mark appointment as confirmed after sending'
      : 'Marcar cita como confirmada al enviar';
  String get copyMessageAction => isEnglish ? 'Copy' : 'Copiar';
  String get messageCopiedMessage => isEnglish
      ? 'Message copied to clipboard.'
      : 'Mensaje copiado al portapapeles.';
  String get sendWhatsAppNowAction =>
      isEnglish ? 'Send on WhatsApp' : 'Enviar por WhatsApp';
  String get manageTemplatesAction =>
      isEnglish ? 'Manage templates' : 'Gestionar plantillas';
  String get quickSendTooltip => isEnglish ? 'Quick send' : 'Envío rápido';
  String get builtInTemplateNameTomorrow =>
      isEnglish ? 'Reminder / Confirmation' : 'Confirmación';
  String get builtInTemplateNameConfirmation =>
      isEnglish ? 'Appointment booked' : 'Cita agendada';
  String get builtInTemplateNameReschedule =>
      isEnglish ? 'Reschedule' : 'Reagendar cita';
  String get builtInTemplateNameFollowUp =>
      isEnglish ? 'Post-visit follow-up' : 'Seguimiento post-cita';
  String get builtInTemplateNameThanks =>
      isEnglish ? 'Thank you' : 'Agradecimiento';
  String get builtInTemplateNameCancellation =>
      isEnglish ? 'Cancellation policy' : 'Política de cancelación';

  // Biometric Security Lock
  String get securitySectionTitle =>
      isEnglish ? 'Security & lock' : 'Seguridad y bloqueo';
  String get securitySectionSubtitle => isEnglish
      ? 'Protect your schedule and client records with Face Unlock, fingerprint, or device PIN.'
      : 'Protege tu agenda y expedientes con reconocimiento facial, huella o PIN del dispositivo.';
  String get biometricLockToggleTitle =>
      isEnglish ? 'Biometric app lock' : 'Bloqueo biométrico';
  String get biometricLockToggleSubtitle => isEnglish
      ? 'Ask for Face Unlock, fingerprint, or PIN when opening Nudge.'
      : 'Pide reconocimiento facial, huella o PIN al abrir Nudge.';
  String get biometricModeLabel =>
      isEnglish ? 'Unlock behavior' : 'Comportamiento al desbloquear';
  String get biometricModeInstantTitle => isEnglish
      ? 'Instant (Face auto-unlock)'
      : 'Automático (estilo Mercado Pago)';
  String get biometricModeInstantSubtitle => isEnglish
      ? 'Unlocks right after face recognition with fingerprint/PIN as fallback.'
      : 'Desbloquea directo con reconocimiento facial, usando huella o PIN como respaldo.';
  String get biometricModeConfirmTitle =>
      isEnglish ? 'Require tap confirmation' : 'Pedir confirmación al tocar';
  String get biometricModeConfirmSubtitle => isEnglish
      ? 'Shows an explicit confirm button after recognizing your face or fingerprint.'
      : 'Espera un toque de confirmación después de reconocer tu rostro o huella.';
  String get biometricTimeoutLabel =>
      isEnglish ? 'Re-lock delay' : 'Tiempo para volver a bloquear';
  String get biometricTimeoutImmediate =>
      isEnglish ? 'Immediately' : 'Inmediato';
  String biometricTimeoutSecondsLabel(int seconds) {
    if (seconds <= 0) {
      return biometricTimeoutImmediate;
    }
    if (seconds < 60) {
      return '$seconds s';
    }
    final mins = seconds ~/ 60;
    return isEnglish ? '$mins min' : '$mins min';
  }

  String get hideWidgetsWhenLockedTitle => isEnglish
      ? 'Hide widget details when locked'
      : 'Ocultar nombres en widgets';
  String get hideWidgetsWhenLockedSubtitle => isEnglish
      ? 'Show appointment counts only on home screen widgets while app lock is enabled.'
      : 'Muestra solo contadores en los widgets mientras el bloqueo esté activo.';
  String get biometricUnavailableError => isEnglish
      ? 'No biometrics or screen lock are configured on this device.'
      : 'No hay biometría ni bloqueo de pantalla configurados en este dispositivo.';
  String get biometricAuthFailedMessage => isEnglish
      ? 'Authentication canceled or failed. App lock was not changed.'
      : 'Autenticación cancelada o fallida. No se modificó el bloqueo.';
  String get biometricLockEnabledMessage =>
      isEnglish ? 'Biometric lock enabled.' : 'Bloqueo biométrico activado.';
  String get biometricLockDisabledMessage => isEnglish
      ? 'Biometric lock disabled.'
      : 'Bloqueo biométrico desactivado.';
  String get biometricPromptTitle =>
      isEnglish ? 'Unlock Nudge' : 'Desbloquear Nudge';
  String get biometricPromptSubtitle => isEnglish
      ? 'Verify your identity to access your schedule.'
      : 'Verifica tu identidad para acceder a tu agenda.';
  String get biometricPromptConfirmEnable => isEnglish
      ? 'Confirm your identity to enable app lock.'
      : 'Confirma tu identidad para activar el bloqueo.';
  String get biometricPromptConfirmDisable => isEnglish
      ? 'Confirm your identity to disable app lock.'
      : 'Confirma tu identidad para desactivar el bloqueo.';
  String get biometricPromptConfirmChange => isEnglish
      ? 'Confirm your identity to update security settings.'
      : 'Confirma tu identidad para cambiar la configuración de seguridad.';
  String get biometricUsePinButton => isEnglish ? 'Use PIN' : 'Usar PIN';
  String get biometricSettingUnchangedMessage => isEnglish
      ? 'Authentication canceled. Security setting was not changed.'
      : 'Autenticación cancelada. No se modificó el ajuste de seguridad.';
  String get biometricCapabilityBiometricAndPin => isEnglish
      ? 'Biometrics ready (Face / Fingerprint) with PIN fallback.'
      : 'Biometría disponible (rostro / huella) con PIN de respaldo.';
  String get biometricCapabilityPinOnly => isEnglish
      ? 'Only device PIN detected. Check Face Unlock "Verify in apps" or enroll biometrics in system settings.'
      : 'Solo se detectó PIN. Revisa "Verificar que eres tú en apps" en Desbloqueo facial o agrega tu huella/rostro.';
  String get biometricLockScreenTitle =>
      isEnglish ? 'Nudge is locked' : 'Nudge está bloqueado';
  String get biometricLockScreenSubtitle => isEnglish
      ? 'Use Face Unlock, fingerprint, or your device PIN to continue.'
      : 'Usa reconocimiento facial, huella o tu PIN para continuar.';
  String get biometricUnlockButton => isEnglish ? 'Unlock' : 'Desbloquear';
  String get securityEnabledShort => isEnglish ? 'Protected' : 'Protegida';
  String get securityDisabledShort => isEnglish ? 'Off' : 'Desactivado';
  String get biometricInstantShort => isEnglish ? 'Instant' : 'Automático';
  String get biometricConfirmShort =>
      isEnglish ? 'Tap to confirm' : 'Con toque';

  // Home Screen Widgets
  String get widgetsSectionTitle =>
      isEnglish ? 'Home screen widgets' : 'Widgets de inicio';
  String get widgetsSectionSubtitle => isEnglish
      ? 'Add Nudge widgets to your Android home screen for instant access.'
      : 'Agrega widgets de Nudge a tu pantalla de inicio en Android para ver tu día al instante.';
  String get widgetNextTitle =>
      isEnglish ? 'Next appointment' : 'Siguiente cita';
  String get widgetNextSubtitle => isEnglish
      ? 'Shows your next appointment today with a quick + button.'
      : 'Muestra tu próxima cita de hoy y botón rápido +.';
  String get widgetTodayTitle => isEnglish ? "Today's agenda" : 'Agenda de hoy';
  String get widgetTodaySubtitle => isEnglish
      ? 'Up to 5 appointments for today with shortcuts to New and Reminders.'
      : 'Hasta 5 citas de hoy con accesos a Nueva cita y Recordatorios.';
  String get widgetSummaryTitle =>
      isEnglish ? 'Summary & reminders' : 'Resumen y recordatorios';
  String get widgetSummarySubtitle => isEnglish
      ? 'Counts for today and tomorrow pending confirmations.'
      : 'Contadores de hoy y recordatorios pendientes de mañana.';
  String get addWidgetButton => isEnglish ? 'Add' : 'Añadir';
  String get widgetPinRequestedMessage => isEnglish
      ? 'Confirm the widget placement on your home screen.'
      : 'Confirma la ubicación del widget en tu pantalla de inicio.';
  String get widgetPinUnsupportedMessage => isEnglish
      ? 'Long-press your home screen and choose Widgets -> Nudge.'
      : 'Mantén presionada tu pantalla de inicio y elige Widgets -> Nudge.';
  String get widgetPrivateLabel => isEnglish ? 'Protected' : 'Protegido';
  String get widgetNoAppointmentsToday =>
      isEnglish ? 'No pending appointments today' : 'Sin citas pendientes hoy';
  String get widgetNextBadge => isEnglish ? 'NEXT' : 'SIGUIENTE';
  String get widgetRemindersButton => isEnglish ? 'Reminders' : 'Recordatorios';
  String get widgetNewButton => isEnglish ? 'New' : 'Nueva';
  String get widgetPendingTomorrowLabel =>
      isEnglish ? 'Pending tomorrow' : 'Pendientes mañana';
  String get widgetConfirmedTodayLabel =>
      isEnglish ? 'Confirmed today' : 'Confirmadas hoy';
  String get widgetTodayLabel => isEnglish ? 'Today' : 'Hoy';

  // Supporter badge (PayPal)
  String get supporterSectionTitle =>
      isEnglish ? 'Support Nudge' : 'Apoyar a Nudge';
  String get supporterSectionSubtitle => isEnglish
      ? 'Nudge stays free with no ads or forced subscriptions. You can leave an optional tip via PayPal.'
      : 'Nudge es gratis, sin anuncios ni suscripciones obligatorias. Puedes apoyar el proyecto de forma opcional por PayPal.';
  String get supporterBadgeLabel => isEnglish ? 'Supporter' : 'Apoyo';
  String get supporterPayPalButton =>
      isEnglish ? 'Support via PayPal' : 'Apoyar con PayPal';
  String get supporterToggleTitle =>
      isEnglish ? 'Show supporter badge' : 'Mostrar insignia de apoyo';
  String get supporterToggleSubtitle => isEnglish
      ? 'Displays a subtle Supporter badge in Nudge as a thank-you.'
      : 'Muestra una insignia discreta de apoyo dentro de Nudge.';
  String get supporterOpenError => isEnglish
      ? 'Could not open PayPal link.'
      : 'No se pudo abrir el enlace de PayPal.';
  String get supporterActiveSummary =>
      isEnglish ? 'Supporter badge active' : 'Insignia de apoyo activa';
  String get supporterOptionalSummary =>
      isEnglish ? 'Optional PayPal support' : 'Apoyo opcional por PayPal';

  // Web Companion info card
  String get webCompanionSectionTitle =>
      isEnglish ? 'Web Companion' : 'Companion Web';
  String get webCompanionSectionSubtitle => isEnglish
      ? 'Access your synced Nudge schedule, archive, clients, templates, and PDF/CSV exports from any desktop browser.'
      : 'Accede a tu agenda, archivo, clientes, plantillas y reportes PDF/CSV desde el navegador de tu PC.';
  String get webCompanionHowItWorks => isEnglish
      ? 'Sign in with the same Google account used in Nudge. All data stays isolated per user in Cloud Firestore.'
      : 'Inicia sesión con la misma cuenta de Google que usas en Nudge. Tus datos permanecen aislados en Cloud Firestore.';
  String get webCompanionFolderHint => isEnglish
      ? 'Source folder in repository: web_companion/ (Vite + React + TypeScript + Firebase).'
      : 'Carpeta en el repositorio: web_companion/ (Vite + React + TypeScript + Firebase).';

  // Onboarding highlights for new features
  String get onboardingFeatureSecurityTitle =>
      isEnglish ? 'Optional biometric lock' : 'Bloqueo biométrico opcional';
  String get onboardingFeatureSecurityBody => isEnglish
      ? 'Instant face unlock (Mercado Pago style) with fingerprint or PIN fallback, configurable anytime.'
      : 'Desbloqueo facial inmediato (estilo Mercado Pago) con huella o PIN de respaldo, configurable en Ajustes.';
  String get onboardingFeatureTemplatesExportsTitle => isEnglish
      ? 'Multiple templates & PDF/CSV exports'
      : 'Plantillas múltiples y reportes PDF/CSV';
  String get onboardingFeatureTemplatesExportsBody => isEnglish
      ? 'Choose from multiple WhatsApp templates when sending and export archive or client histories.'
      : 'Elige entre varias plantillas al enviar por WhatsApp y exporta reportes o historiales en PDF y CSV.';
  String get onboardingFeatureWidgetsWebTitle => isEnglish
      ? 'Home widgets & Web Companion'
      : 'Widgets de inicio y Companion Web';
  String get onboardingFeatureWidgetsWebBody => isEnglish
      ? 'Pin agenda widgets on Android and manage your synced schedule from your computer.'
      : 'Fija widgets de agenda en Android y consulta tu agenda sincronizada desde tu PC.';

  static String _capitalize(String value) {
    if (value.isEmpty) {
      return value;
    }
    return value[0].toUpperCase() + value.substring(1);
  }

  static String _cleanSearch(String query) => query.trim();
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) {
    AppLocalizations.setActiveLocale(locale);
    return SynchronousFuture<AppLocalizations>(
      AppLocalizations.forLocale(
        AppLocalizations.resolveSupportedLocale(locale),
      ),
    );
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}
