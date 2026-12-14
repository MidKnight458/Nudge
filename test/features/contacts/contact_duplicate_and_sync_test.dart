import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/data/local_contacts_repository_impl.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

class _InMemoryContactsRepository implements ContactsRepository {
  _InMemoryContactsRepository({List<ContactEntity>? initialContacts})
    : _contacts = List<ContactEntity>.of(
        initialContacts ?? const <ContactEntity>[],
      );

  final List<ContactEntity> _contacts;
  int _nextId = 100;

  @override
  Future<ContactsPermissionState> checkPermission() async =>
      ContactsPermissionState.granted;

  @override
  Future<ContactsPermissionState> requestPermission() async =>
      ContactsPermissionState.granted;

  @override
  Future<List<ContactEntity>> getContacts() async =>
      ContactEntity.sortPrioritizingGoogle(_contacts);

  @override
  Future<List<String>> getGoogleAccountNames() async => _contacts
      .where((ContactEntity c) => c.isGoogleAccount && c.accountName != null)
      .map((ContactEntity c) => c.accountName!)
      .toSet()
      .toList(growable: false);

  @override
  Future<ContactEntity> saveContactToDevice({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) async {
    final existing = ContactDuplicateFinder.findExactDeviceContactMatch(
      _contacts,
      displayName: displayName,
      phoneE164: phoneE164,
      preferredGoogleAccountName: googleAccountName,
    );
    if (existing != null) {
      return existing;
    }
    final created = ContactEntity(
      id: 'dev_${_nextId++}',
      displayName: displayName.trim(),
      rawPhone: rawPhone.trim(),
      phoneE164: phoneE164.trim(),
      isGoogleAccount:
          googleAccountName != null && googleAccountName.isNotEmpty,
      accountName: googleAccountName,
    );
    _contacts.add(created);
    return created;
  }

  @override
  Future<ContactEntity?> updateContactOnDevice({
    String? contactId,
    required String previousName,
    required String previousPhoneE164,
    required String newDisplayName,
    required String newRawPhone,
    required String newPhoneE164,
  }) async {
    var index = -1;
    if (contactId != null && contactId.isNotEmpty) {
      index = _contacts.indexWhere((ContactEntity c) => c.id == contactId);
    }
    if (index < 0) {
      final matched = ContactDuplicateFinder.findExactDeviceContactMatch(
        _contacts,
        displayName: previousName,
        phoneE164: previousPhoneE164,
      );
      if (matched != null) {
        index = _contacts.indexWhere((ContactEntity c) => c.id == matched.id);
      }
    }
    if (index < 0) {
      return null;
    }

    final prev = _contacts[index];
    final updated = ContactEntity(
      id: prev.id,
      displayName: newDisplayName.trim(),
      rawPhone: newRawPhone.trim(),
      phoneE164: newPhoneE164.trim(),
      isGoogleAccount: prev.isGoogleAccount,
      accountName: prev.accountName,
    );
    _contacts[index] = updated;
    return updated;
  }

  @override
  Future<int> deleteContactsFromDevice(List<String> contactIds) async {
    final idSet = contactIds.toSet();
    final before = _contacts.length;
    _contacts.removeWhere(
      (ContactEntity c) => c.id != null && idSet.contains(c.id),
    );
    return before - _contacts.length;
  }
}

void main() {
  group('ContactDuplicateFinder', () {
    test('groups exact name + canonical phone duplicates while keeping shared-family-phone people separate', () {
      const contacts = <ContactEntity>[
        ContactEntity(
          id: 'local_1',
          displayName: 'Maria Lopez',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          isGoogleAccount: false,
        ),
        ContactEntity(
          id: 'google_2',
          displayName: 'María López',
          rawPhone: '+52 1 461 123 4567',
          phoneE164: '5214611234567',
          isGoogleAccount: true,
          accountName: 'clinic@gmail.com',
        ),
        // Same phone number, DIFFERENT person (must NOT be flagged as duplicate).
        ContactEntity(
          id: 'google_3',
          displayName: 'Sofía López',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          isGoogleAccount: true,
          accountName: 'clinic@gmail.com',
        ),
      ];

      final groups = ContactDuplicateFinder.findDuplicateDeviceContacts(
        contacts,
        linkedContactIds: const <String>{'local_1'},
      );

      expect(groups, hasLength(1));
      expect(groups.single.recommendedKeep.id, 'google_2');
      expect(groups.single.duplicatesToRemove.map((c) => c.id), <String>[
        'local_1',
      ]);
    });

    test('findPhoneLessDeviceContactMatch matches normalized phone-less contacts and ignores contacts with phones', () {
      const contacts = <ContactEntity>[
        ContactEntity(
          id: 'has_phone',
          displayName: 'María López',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          isGoogleAccount: true,
        ),
        ContactEntity(
          id: 'local_phoneless',
          displayName: 'Maria Lopez',
          rawPhone: '',
          phoneE164: '',
          isGoogleAccount: false,
        ),
        ContactEntity(
          id: 'google_phoneless',
          displayName: 'María López',
          rawPhone: '',
          phoneE164: '',
          isGoogleAccount: true,
          accountName: 'clinic@gmail.com',
        ),
      ];

      final matched = ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
        contacts,
        displayName: 'maria lopez',
      );
      expect(matched?.id, 'google_phoneless');

      expect(
        ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
          const <ContactEntity>[
            ContactEntity(
              id: 'only_with_phone',
              displayName: 'Carlos Pérez',
              rawPhone: '5511122233',
              phoneE164: '525511122233',
              isGoogleAccount: true,
            ),
          ],
          displayName: 'Carlos Pérez',
        ),
        isNull,
      );
    });

    test(
      'ranks Nudge duplicate clients by appointments/attachments then notes',
      () {
        final now = DateTime(2026, 12, 8);
        final clients = <ClientEntity>[
          ClientEntity(
            id: 1,
            syncId: 'c1',
            name: 'Carlos Ruiz',
            rawPhone: '5511122233',
            phoneE164: '525511122233',
            generalNotes: 'Notas existentes',
            syncStatus: AppointmentSyncStatus.synced,
            lastModified: now,
            appointmentCount: 0,
          ),
          ClientEntity(
            id: 2,
            syncId: 'c2',
            name: 'Carlós Ruíz',
            rawPhone: '+52 55 1112 2233',
            phoneE164: '5215511122233',
            syncStatus: AppointmentSyncStatus.synced,
            lastModified: now,
            appointmentCount: 3,
            attachmentCount: 1,
          ),
          ClientEntity(
            id: 3,
            syncId: 'c3',
            name: 'Hermano Ruiz',
            rawPhone: '+52 55 1112 2233',
            phoneE164: '525511122233',
            syncStatus: AppointmentSyncStatus.synced,
            lastModified: now,
            appointmentCount: 1,
          ),
        ];

        final groups = ContactDuplicateFinder.findDuplicateClients(clients);
        expect(groups, hasLength(1));
        expect(groups.single.recommendedKeep.id, 2);
        expect(
          groups.single.duplicatesToRemove.map((ClientEntity c) => c.id),
          <int>[1],
        );
      },
    );
  });

  group('LocalContactsRepositoryImpl.applyContactEdit', () {
    test('prioritizes com.google rawId, updates matching phone, and keeps secondary numbers', () {
      final contact = Contact(
        id: '42',
        displayName: 'Juan Pérez',
        name: Name(first: 'Juan', middle: 'Carlos', last: 'Pérez'),
        phones: <Phone>[
          Phone('+52 461 100 0000', label: PhoneLabel.home),
          Phone('+52 461 200 0000', label: PhoneLabel.mobile, isPrimary: true),
        ],
        accounts: <Account>[
          Account('raw_wa', 'com.whatsapp', 'WhatsApp', const <String>[]),
          Account(
            'raw_google',
            'com.google',
            'clinic@gmail.com',
            const <String>[],
          ),
        ],
      );

      final edited = LocalContactsRepositoryImpl.applyContactEdit(
        contact,
        previousPhoneE164: '524612000000',
        newDisplayName: 'Juan P. Gómez',
        newRawPhone: '461 999 8877',
        newPhoneE164: '524619998877',
        callerCountry: IsoCode.MX,
      );

      expect(edited.accounts.first.type, 'com.google');
      expect(edited.accounts.first.rawId, 'raw_google');
      expect(edited.displayName, 'Juan P. Gómez');
      expect(edited.name.first, 'Juan');
      expect(edited.name.last, 'P. Gómez');
      expect(edited.name.middle, '');
      expect(edited.phones, hasLength(2));
      expect(edited.phones[0].number, '+52 461 100 0000');
      expect(edited.phones[1].number, contains('461 999 8877'));
      expect(edited.phones[1].isPrimary, isTrue);
    });

    test(
      'adds primary mobile phone when normalizing a phone-less device contact',
      () {
        final contact = Contact(
          id: '77',
          displayName: 'Elena Ruiz',
          name: Name(first: 'Elena', last: 'Ruiz'),
          phones: <Phone>[],
          accounts: <Account>[
            Account(
              'raw_google',
              'com.google',
              'clinic@gmail.com',
              const <String>[],
            ),
          ],
        );

        final edited = LocalContactsRepositoryImpl.applyContactEdit(
          contact,
          previousPhoneE164: '',
          newDisplayName: 'Elena Ruiz',
          newRawPhone: '461 555 0101',
          newPhoneE164: '524615550101',
          callerCountry: IsoCode.MX,
        );

        expect(edited.phones, hasLength(1));
        expect(edited.phones.single.label, PhoneLabel.mobile);
        expect(edited.phones.single.isPrimary, isTrue);
        expect(edited.phones.single.number, contains('461 555 0101'));
      },
    );

    test('mapFlutterContact & buildNewContact support named phone-less Google contacts', () {
      final builtPhoneLess = LocalContactsRepositoryImpl.buildNewContact(
        displayName: 'Sofía Castro',
        rawPhone: '',
        phoneE164: '',
        googleAccountName: 'clinic@gmail.com',
      );
      expect(builtPhoneLess.displayName, 'Sofía Castro');
      expect(builtPhoneLess.phones, isEmpty);
      expect(builtPhoneLess.accounts.single.type, 'com.google');
      expect(builtPhoneLess.accounts.single.name, 'clinic@gmail.com');

      builtPhoneLess.id = 'gc_99';
      final mapped = LocalContactsRepositoryImpl.mapFlutterContact(
        builtPhoneLess,
        callerCountry: IsoCode.MX,
      );
      expect(mapped, isNotNull);
      expect(mapped!.id, 'gc_99');
      expect(mapped.displayName, 'Sofía Castro');
      expect(mapped.rawPhone, isEmpty);
      expect(mapped.phoneE164, isEmpty);
      expect(mapped.hasValidWhatsAppPhone, isFalse);
      expect(mapped.isGoogleAccount, isTrue);

      final namelessPhoneLess = Contact(id: 'empty_1');
      expect(
        LocalContactsRepositoryImpl.mapFlutterContact(
          namelessPhoneLess,
          callerCountry: IsoCode.MX,
        ),
        isNull,
      );
    });
  });

  group('ContactsController update & duplicate prevention', () {
    test('updates device contact, avoids manual duplicates, and deletes duplicate copies', () async {
      final repo = _InMemoryContactsRepository(
        initialContacts: const <ContactEntity>[
          ContactEntity(
            id: 'dev_1',
            displayName: 'Ana Torres',
            rawPhone: '461 111 0000',
            phoneE164: '524611110000',
            isGoogleAccount: true,
            accountName: 'clinic@gmail.com',
          ),
          ContactEntity(
            id: 'dev_dup',
            displayName: 'Ana Torres',
            rawPhone: '461 111 0000',
            phoneE164: '5214611110000',
            isGoogleAccount: false,
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [contactsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(contactsControllerProvider.notifier);
      await notifier.loadContacts(requestPermissionIfDenied: false);
      expect(
        container.read(contactsControllerProvider).allContacts,
        hasLength(2),
      );

      // Removing the non-Google duplicate leaves one primary Google contact.
      final deletedCount = await notifier.deleteDeviceContacts(const <String>[
        'dev_dup',
      ]);
      expect(deletedCount, 1);
      expect(
        container.read(contactsControllerProvider).allContacts.map((c) => c.id),
        <String>['dev_1'],
      );

      // Attempting to save an existing contact returns it without duplicating.
      final reused = await notifier.saveManualContactToGoogle(
        displayName: 'Ana Torres',
        rawPhone: '461 111 0000',
        phoneE164: '524611110000',
        googleAccountName: 'clinic@gmail.com',
      );
      expect(reused.id, 'dev_1');
      expect(
        container.read(contactsControllerProvider).allContacts,
        hasLength(1),
      );

      // Updating patient info propagates into device Contacts and controller state.
      final updated = await notifier.updateDeviceContact(
        contactId: 'dev_1',
        previousName: 'Ana Torres',
        previousPhoneE164: '524611110000',
        newDisplayName: 'Ana Torres Vega',
        newRawPhone: '461 555 9999',
        newPhoneE164: '524615559999',
      );
      expect(updated?.displayName, 'Ana Torres Vega');
      expect(updated?.phoneE164, '524615559999');

      final reloaded = container.read(contactsControllerProvider).allContacts;
      expect(reloaded, hasLength(1));
      expect(reloaded.single.displayName, 'Ana Torres Vega');
      expect(reloaded.single.phoneE164, '524615559999');
    });

    test('keeps distinct phone-less contacts separate and normalizes one without affecting the other', () async {
      final repo = _InMemoryContactsRepository();
      final container = ProviderContainer(
        overrides: [contactsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(contactsControllerProvider.notifier);
      await notifier.loadContacts(requestPermissionIfDenied: false);

      final first = await notifier.saveManualContactToGoogle(
        displayName: 'Paciente Uno',
        rawPhone: '',
        phoneE164: '',
        googleAccountName: 'clinic@gmail.com',
      );
      final second = await notifier.saveManualContactToGoogle(
        displayName: 'Paciente Dos',
        rawPhone: '',
        phoneE164: '',
        googleAccountName: 'clinic@gmail.com',
      );

      expect(first.hasValidWhatsAppPhone, isFalse);
      expect(second.hasValidWhatsAppPhone, isFalse);
      expect(
        container.read(contactsControllerProvider).allContacts,
        hasLength(2),
      );

      final normalized = await notifier.updateDeviceContact(
        contactId: first.id,
        previousName: 'Paciente Uno',
        previousPhoneE164: '',
        newDisplayName: 'Paciente Uno',
        newRawPhone: '461 222 3344',
        newPhoneE164: '524612223344',
      );
      expect(normalized?.phoneE164, '524612223344');

      final list = container.read(contactsControllerProvider).allContacts;
      expect(list, hasLength(2));
      expect(
        list.firstWhere((c) => c.displayName == 'Paciente Uno').phoneE164,
        '524612223344',
      );
      expect(
        list.firstWhere((c) => c.displayName == 'Paciente Dos').phoneE164,
        isEmpty,
      );
    });
  });
}
