import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';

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

      expect(es.navArchive, 'Archivo');
      expect(en.navArchive, 'Archive');
      expect(es.readyLabel, 'Listo');
      expect(en.readyLabel, 'Ready');
      expect(es.syncContactsTooltip, 'Sincronizar contactos');
      expect(en.syncContactsTooltip, 'Sync contacts');
      expect(es.markAsUnconfirmed, 'Marcar como no confirmada');
      expect(en.markAsUnconfirmed, 'Mark as unconfirmed');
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
