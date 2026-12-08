import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

void main() {
  group('PhoneSanitizer', () {
    test(
      'normalizes international numbers with country prefix to E.164 digits',
      () {
        expect(
          PhoneSanitizer.sanitizeToE164Digits(
            '+52 461 123 4567',
            callerCountry: IsoCode.MX,
          ),
          '524611234567',
        );
        expect(
          PhoneSanitizer.sanitizeToE164Digits(
            '+1 (650) 555-0199',
            callerCountry: IsoCode.US,
          ),
          '16505550199',
        );
        expect(
          PhoneSanitizer.sanitizeToE164Digits(
            '00 34 612 34 56 78',
            callerCountry: IsoCode.ES,
          ),
          '34612345678',
        );
      },
    );

    test('infers caller country code when local number lacks prefix', () {
      expect(
        PhoneSanitizer.sanitizeToE164Digits(
          '461 123 4567',
          callerCountry: IsoCode.MX,
        ),
        '524611234567',
      );
      expect(
        PhoneSanitizer.sanitizeToE164Digits(
          '(650) 555-0199',
          callerCountry: IsoCode.US,
        ),
        '16505550199',
      );
    });

    test('returns null for empty, alphabetic, or too-short inputs', () {
      expect(PhoneSanitizer.sanitizeToE164Digits(''), isNull);
      expect(PhoneSanitizer.sanitizeToE164Digits('   '), isNull);
      expect(PhoneSanitizer.sanitizeToE164Digits('12345'), isNull);
      expect(PhoneSanitizer.sanitizeToE164Digits('tel 4611234567'), isNull);
    });

    test(
      'resolves ISO codes with MX fallback for missing or unknown codes',
      () {
        expect(PhoneSanitizer.resolveIsoCode('us'), IsoCode.US);
        expect(PhoneSanitizer.resolveIsoCode('ES'), IsoCode.ES);
        expect(PhoneSanitizer.resolveIsoCode(null), IsoCode.MX);
        expect(PhoneSanitizer.resolveIsoCode('ZZ'), IsoCode.MX);
      },
    );

    test(
      'selectPreferredPhone prioritizes mobile labels over landline/other',
      () {
        final selected = PhoneSanitizer.selectPreferredPhone(
          const <PhoneCandidate>[
            PhoneCandidate(number: '461 200 0000', label: PhoneLabel.home),
            PhoneCandidate(number: '461 999 8888', label: PhoneLabel.mobile),
          ],
          callerCountry: IsoCode.MX,
        );

        expect(selected, isNotNull);
        expect(selected!.rawPhone, '461 999 8888');
        expect(selected.phoneE164, '524619998888');
      },
    );
  });

  group('ContactEntity.sortPrioritizingGoogle', () {
    test('places com.google contacts first and sorts alphabetically', () {
      const localZ = ContactEntity(
        id: '1',
        displayName: 'Ana Local',
        rawPhone: '4611111111',
        phoneE164: '524611111111',
        isGoogleAccount: false,
      );
      const googleB = ContactEntity(
        id: '2',
        displayName: 'Carlos Google',
        rawPhone: '4612222222',
        phoneE164: '524612222222',
        isGoogleAccount: true,
        accountName: 'pro@gmail.com',
      );
      const googleA = ContactEntity(
        id: '3',
        displayName: 'Beatriz Google',
        rawPhone: '4613333333',
        phoneE164: '524613333333',
        isGoogleAccount: true,
        accountName: 'pro@gmail.com',
      );

      final sorted = ContactEntity.sortPrioritizingGoogle(const <ContactEntity>[
        localZ,
        googleB,
        googleA,
      ]);

      expect(sorted.map((ContactEntity c) => c.displayName).toList(), <String>[
        'Beatriz Google',
        'Carlos Google',
        'Ana Local',
      ]);
    });
  });

  group('TextNormalizer & accent-insensitive ContactsState search', () {
    test(
      'normalizes uppercase, lowercase, accents, ñ, ü, and NFD combining marks',
      () {
        expect(
          TextNormalizer.normalizeForSearch('  José LÓPEZ  '),
          'jose lopez',
        );
        expect(
          TextNormalizer.normalizeForSearch('Gabriela Núñez'),
          'gabriela nunez',
        );
        expect(
          TextNormalizer.normalizeForSearch('Mónica Agüero'),
          'monica aguero',
        );
        expect(
          TextNormalizer.normalizeForSearch('Mari\u0301a Jose\u0301'),
          'maria jose',
        );
        expect(
          TextNormalizer.containsNormalized('Sofía Ramí­rez', 'sofia'),
          isTrue,
        );
      },
    );

    test(
      'ContactsState.filteredContacts matches ignoring case and accents',
      () {
        const state = ContactsState(
          allContacts: <ContactEntity>[
            ContactEntity(
              id: '1',
              displayName: 'José López',
              rawPhone: '+52 461 123 4567',
              phoneE164: '524611234567',
              isGoogleAccount: true,
            ),
            ContactEntity(
              id: '2',
              displayName: 'Gabriela Núñez',
              rawPhone: '+52 55 9876 5432',
              phoneE164: '525598765432',
              isGoogleAccount: true,
            ),
            ContactEntity(
              id: '3',
              displayName: 'Mónica Peña',
              rawPhone: '+34 612 345 678',
              phoneE164: '34612345678',
              isGoogleAccount: false,
            ),
          ],
          searchQuery: 'jose',
        );

        expect(
          state.filteredContacts
              .map((ContactEntity c) => c.displayName)
              .toList(),
          <String>['José López'],
        );
        expect(
          state
              .copyWith(searchQuery: 'NUNEZ')
              .filteredContacts
              .single
              .displayName,
          'Gabriela Núñez',
        );
        expect(
          state
              .copyWith(searchQuery: 'MONICA')
              .filteredContacts
              .single
              .displayName,
          'Mónica Peña',
        );
        expect(
          state
              .copyWith(searchQuery: 'pena')
              .filteredContacts
              .single
              .displayName,
          'Mónica Peña',
        );
      },
    );
  });

  group('PhoneSanitizer smart country inference and detection', () {
    test('inferDominantCountry detects predominant international country instead of defaulting to +1', () {
      final inferred = PhoneSanitizer.inferDominantCountry(const <String>[
        '+52 461 111 2233',
        '+52 55 4444 5555',
        '+1 650 555 0100',
        '4619998877',
      ], fallback: IsoCode.US);
      expect(inferred, IsoCode.MX);
      expect(PhoneSanitizer.dialCodeFor(inferred), '+52');
      expect(PhoneSanitizer.flagEmojiFor(IsoCode.MX), '🇲🇽');
    });

    test('detectCountryFromInput and sanitizeToE164Digits detect explicit or 11-15 digit international codes', () {
      expect(
        PhoneSanitizer.detectCountryFromInput(
          '+34 612 34 56 78',
          currentCountry: IsoCode.MX,
        ),
        IsoCode.ES,
      );
      expect(
        PhoneSanitizer.detectCountryFromInput(
          '524611234567',
          currentCountry: IsoCode.US,
        ),
        IsoCode.MX,
      );
      expect(
        PhoneSanitizer.sanitizeToE164Digits(
          '524611234567',
          callerCountry: IsoCode.US,
        ),
        '524611234567',
      );
    });

    test(
      'canonicalPhoneKey normalizes legacy MX 521 mobile prefix and formatting',
      () {
        expect(
          PhoneSanitizer.canonicalPhoneKey('+52 1 461 123 4567'),
          '524611234567',
        );
        expect(
          PhoneSanitizer.canonicalPhoneKey('524611234567'),
          '524611234567',
        );
        expect(
          PhoneSanitizer.canonicalPhoneKey('+1 (650) 555-0199'),
          '16505550199',
        );
      },
    );
  });
}
