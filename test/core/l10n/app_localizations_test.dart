import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
  });

  tearDown(() {
    AppLocalizations.setActiveLocale(AppLocalizations.esLocale);
  });

  group('AppLocalizations & DateFormatters', () {
    test('resolves Spanish for es locales and English otherwise', () {
      expect(
        AppLocalizations.resolveSupportedLocale(const Locale('es', 'MX')),
        const Locale('es'),
      );
      expect(
        AppLocalizations.resolveSupportedLocale(const Locale('en', 'US')),
        const Locale('en'),
      );
      expect(
        AppLocalizations.resolveSupportedLocale(const Locale('fr', 'FR')),
        const Locale('en'),
      );
    });

    test('exposes complete Spanish and English translations without altering user data semantics', () {
      final es = AppLocalizations.forLocale(const Locale('es'));
      final en = AppLocalizations.forLocale(const Locale('en'));

      expect(es.navAgenda, 'Agenda');
      expect(en.navAgenda, 'Schedule');
      expect(
        es.syncSummaryMessage(pushed: 0, pulled: 0, calendarBackfilled: 0),
        'Agenda al día.',
      );
      expect(
        en.syncSummaryMessage(pushed: 0, pulled: 0, calendarBackfilled: 0),
        'Schedule up to date.',
      );
      expect(es.navArchive, 'Archivo');
      expect(en.navArchive, 'Archive');
      expect(
        es.driveIntegrationsSectionTitle,
        'Almacenamiento en Google Drive',
      );
      expect(en.driveIntegrationsSectionTitle, 'Google Drive storage');
      expect(es.syncDriveFolderButton, 'Sincronizar Drive');
      expect(en.syncDriveFolderButton, 'Sync Drive');
      expect(es.workerProfileTitle, 'Perfil del agente');
      expect(en.workerProfileTitle, 'Worker profile');
      expect(
        es.settingsIntegrationsTileTitle,
        'Google Calendar y Google Drive',
      );
      expect(en.settingsIntegrationsTileTitle, 'Google Calendar & Drive');
      expect(es.readyLabel, 'Listo');
      expect(en.readyLabel, 'Ready');
      expect(es.syncContactsTooltip, 'Sincronizar contactos');
      expect(en.syncContactsTooltip, 'Sync contacts');
      expect(es.markAsUnconfirmed, 'Marcar como no confirmada');
      expect(en.markAsUnconfirmed, 'Mark as unconfirmed');
      expect(es.nonWorkingSectionTitle, 'Vacaciones y días inhábiles');
      expect(en.nonWorkingSectionTitle, 'Vacations & non-working days');
      expect(es.multiWorkerSectionTitle, 'Modo multi-agente');
      expect(en.multiWorkerSectionTitle, 'Multi-worker mode');
      expect(
        es.workerColorName(WorkerColorPalette.byColorId('7')),
        'Azul cielo',
      );
      expect(en.workerColorName(WorkerColorPalette.byColorId('7')), 'Peacock');
      expect(
        es.workerOverlapError('Dra. Ana', '16:30 - 17:00'),
        contains('Dra. Ana'),
      );
      expect(
        en.workerOverlapError('Dr. Anna', '16:30 - 17:00'),
        contains('already has an appointment'),
      );
      expect(es.unassignedWorkerLabel, 'Sin asignar');
      expect(en.unassignedWorkerLabel, 'Unassigned');
      expect(es.switchAccountPendingTitle, 'Cambios pendientes en esta cuenta');
      expect(en.switchAccountPendingTitle, 'Pending changes on this account');
      expect(es.appUpdatesSectionTitle, 'Actualizaciones de la app');
      expect(en.appUpdatesSectionTitle, 'App updates');
      expect(es.onboardingWelcomeTitle, 'Te damos la bienvenida a Nudge');
      expect(en.onboardingWelcomeTitle, 'Welcome to Nudge');
      expect(es.onboardingFeatureVacationsTitle, 'Vacaciones y días inhábiles');
      expect(
        en.onboardingFeatureVacationsTitle,
        'Vacations & non-working days',
      );
      expect(es.onboardingVacationsTitle, 'Vacaciones y días inhábiles');
      expect(en.onboardingVacationsTitle, 'Vacations & non-working days');
      expect(es.deviceContactsSectionTitle, 'Contactos del teléfono');
      expect(en.deviceContactsSectionTitle, 'Device contacts');
      expect(es.sharedPhoneNotice('Sofía', 'paciente'), contains('Sofía'));
      expect(
        en.sharedPhoneNotice('Sophia', 'patient'),
        contains('separate patient'),
      );
      expect(es.slotOccupiedBadge, 'Ocupado');
      expect(en.slotOccupiedBadge, 'Booked');
    });

    test('formats dates in Spanish and English depending on active locale', () {
      final date = DateTime(2026, 11, 28, 14, 30);

      AppLocalizations.setActiveLocale(const Locale('es'));
      expect(DateFormatters.formatShortDate(date), contains('nov'));

      AppLocalizations.setActiveLocale(const Locale('en'));
      expect(DateFormatters.formatShortDate(date), 'Nov 28, 2026');
      expect(DateFormatters.formatFullDate(date), 'Saturday, November 28');
    });

    test(
      'maps Firebase Auth errors in English when English locale is active',
      () {
        final msg = mapSignInErrorMessage(
          FirebaseAuthException(code: 'network-request-failed'),
          l10n: AppLocalizations.en,
        );
        expect(msg, 'No connection to Firebase Auth. Check your internet.');
      },
    );
  });
}
