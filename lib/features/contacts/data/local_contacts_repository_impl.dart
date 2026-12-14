import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Reads, creates, updates, and deduplicates device contacts, prioritizing and
/// targeting `com.google`.
class LocalContactsRepositoryImpl implements ContactsRepository {
  const LocalContactsRepositoryImpl();

  void _configurePlugin() {
    // Contacts inserted via Android ContactsContract without explicit group
    // memberships have `IN_VISIBLE_GROUP = 0` until the Contacts app syncs;
    // keep them visible inside Nudge so newly saved contacts never vanish.
    FlutterContacts.config.includeNonVisibleOnAndroid = true;
  }

  @override
  Future<ContactsPermissionState> checkPermission() async {
    final status = await Permission.contacts.status;
    return _mapPermissionStatus(status);
  }

  @override
  Future<ContactsPermissionState> requestPermission() async {
    final status = await Permission.contacts.request();
    return _mapPermissionStatus(status);
  }

  @override
  Future<List<ContactEntity>> getContacts() async {
    _configurePlugin();
    final contacts = await FlutterContacts.getContacts(
      withProperties: true,
      withAccounts: true,
    );

    final rawNumbers = <String>[
      for (final contact in contacts)
        for (final phone in contact.phones) phone.number,
    ];
    final callerCountry = PhoneSanitizer.inferDominantCountry(
      rawNumbers,
      fallback: PhoneSanitizer.deviceCallerCountry(),
    );
    final mapped = <ContactEntity>[];

    for (final contact in contacts) {
      final entity = _mapFlutterContact(contact, callerCountry: callerCountry);
      if (entity != null) {
        mapped.add(entity);
      }
    }

    return ContactEntity.sortPrioritizingGoogle(mapped);
  }

  @override
  Future<List<String>> getGoogleAccountNames() async {
    _configurePlugin();
    final permission = await checkPermission();
    if (permission != ContactsPermissionState.granted) {
      return const <String>[];
    }

    final contacts = await FlutterContacts.getContacts(
      withProperties: false,
      withAccounts: true,
    );
    final accounts = <String>{};
    for (final contact in contacts) {
      for (final account in contact.accounts) {
        final name = account.name.trim();
        if (account.type == AppConstants.googleAccountType && name.isNotEmpty) {
          accounts.add(name);
        }
      }
    }
    return accounts.toList(growable: false)..sort();
  }

  @override
  Future<ContactEntity> saveContactToDevice({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) async {
    _configurePlugin();
    final granted = await FlutterContacts.requestPermission(readonly: false);
    if (!granted) {
      throw StateError(
        AppLocalizations.current.contactsWritePermissionRequired,
      );
    }

    final trimmedName = displayName.trim();
    final cleanRawPhone = rawPhone.trim();
    final cleanPhoneE164 = phoneE164.trim();
    final cleanAccount = googleAccountName?.trim();
    final hasGoogleAccount = cleanAccount != null && cleanAccount.isNotEmpty;

    try {
      final existingContacts = await getContacts();
      final exactMatch = cleanPhoneE164.isNotEmpty
          ? ContactDuplicateFinder.findExactDeviceContactMatch(
              existingContacts,
              displayName: trimmedName,
              phoneE164: cleanPhoneE164,
              preferredGoogleAccountName: cleanAccount,
            )
          : ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
              existingContacts,
              displayName: trimmedName,
              preferredGoogleAccountName: cleanAccount,
            );
      if (exactMatch != null) {
        return exactMatch;
      }
    } catch (_) {
      // Proceed with insertion if lookup fails transiently.
    }

    final newContact = buildNewContact(
      displayName: trimmedName,
      rawPhone: cleanRawPhone,
      phoneE164: cleanPhoneE164,
      googleAccountName: cleanAccount,
    );

    final inserted = await FlutterContacts.insertContact(newContact);
    final insertedGoogle = inserted.accounts
        .where((Account a) => a.type == AppConstants.googleAccountType)
        .firstOrNull;

    return ContactEntity(
      id: inserted.id.trim().isEmpty ? null : inserted.id.trim(),
      displayName: inserted.displayName.trim().isNotEmpty
          ? inserted.displayName.trim()
          : trimmedName,
      rawPhone: cleanRawPhone,
      phoneE164: cleanPhoneE164,
      isGoogleAccount: hasGoogleAccount || insertedGoogle != null,
      accountName: insertedGoogle?.name.isNotEmpty == true
          ? insertedGoogle!.name
          : (hasGoogleAccount ? cleanAccount : null),
    );
  }

  /// Builds a [Contact] payload ready for insertion into Android/Google Contacts.
  /// Leaves [Contact.phones] empty when neither [phoneE164] nor [rawPhone] is
  /// provided so Google Contacts stores a clean phone-less contact.
  static Contact buildNewContact({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) {
    final trimmedName = displayName.trim();
    final cleanRaw = rawPhone.trim();
    final cleanE164 = phoneE164.trim();
    final cleanAccount = googleAccountName?.trim();
    final hasGoogleAccount = cleanAccount != null && cleanAccount.isNotEmpty;
    final hasPhone = cleanE164.isNotEmpty || cleanRaw.isNotEmpty;

    final nameParts = trimmedName
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList(growable: false);
    final firstName = nameParts.isNotEmpty ? nameParts.first : trimmedName;
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

    final formattedPhone = cleanE164.isNotEmpty
        ? PhoneSanitizer.formatForDisplay(cleanE164)
        : '';

    return Contact(
      displayName: trimmedName,
      name: Name(first: firstName, last: lastName),
      phones: hasPhone
          ? <Phone>[
              Phone(
                formattedPhone.isNotEmpty ? formattedPhone : cleanRaw,
                label: PhoneLabel.mobile,
              ),
            ]
          : <Phone>[],
      accounts: hasGoogleAccount
          ? <Account>[
              Account(
                '',
                AppConstants.googleAccountType,
                cleanAccount,
                const <String>[],
              ),
            ]
          : <Account>[],
    );
  }

  /// Mutates [existing] in place with updated name and phone while preserving
  /// unrelated phone entries and placing `com.google` raw contacts first so
  /// Android `FlutterContacts.updateContact` writes to the Google raw contact.
  static Contact applyContactEdit(
    Contact existing, {
    required String previousPhoneE164,
    required String newDisplayName,
    required String newRawPhone,
    required String newPhoneE164,
    IsoCode? callerCountry,
  }) {
    existing.accounts.sort((Account a, Account b) {
      final aHasRaw = a.rawId.trim().isNotEmpty;
      final bHasRaw = b.rawId.trim().isNotEmpty;
      if (aHasRaw != bHasRaw) {
        return aHasRaw ? -1 : 1;
      }
      final aIsGoogle = a.type == AppConstants.googleAccountType;
      final bIsGoogle = b.type == AppConstants.googleAccountType;
      if (aIsGoogle != bIsGoogle) {
        return aIsGoogle ? -1 : 1;
      }
      return 0;
    });

    final trimmedName = newDisplayName.trim();
    if (trimmedName.isNotEmpty) {
      final nameChanged =
          TextNormalizer.normalizeForSearch(existing.displayName) !=
          TextNormalizer.normalizeForSearch(trimmedName);
      final nameParts = trimmedName
          .split(RegExp(r'\s+'))
          .where((String part) => part.isNotEmpty)
          .toList(growable: false);
      existing.displayName = trimmedName;
      existing.name.first = nameParts.isNotEmpty
          ? nameParts.first
          : trimmedName;
      existing.name.last = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';
      if (nameChanged) {
        existing.name.middle = '';
      }
    }

    final cleanE164 = newPhoneE164.trim();
    final cleanRaw = newRawPhone.trim();
    if (cleanE164.isNotEmpty || cleanRaw.isNotEmpty) {
      final formatted = cleanE164.isNotEmpty
          ? PhoneSanitizer.formatForDisplay(
              cleanE164,
              callerCountry: callerCountry,
            )
          : cleanRaw;
      final replacementNumber = formatted.isNotEmpty ? formatted : cleanRaw;
      final prevKey = PhoneSanitizer.canonicalPhoneKey(previousPhoneE164);

      var matchedIndex = -1;
      if (prevKey.isNotEmpty) {
        for (var i = 0; i < existing.phones.length; i++) {
          final parsedE164 = PhoneSanitizer.sanitizeToE164Digits(
            existing.phones[i].number,
            callerCountry: callerCountry,
          );
          final candidateKey = PhoneSanitizer.canonicalPhoneKey(
            parsedE164 ?? existing.phones[i].number,
          );
          if (candidateKey == prevKey) {
            matchedIndex = i;
            break;
          }
        }
      }

      if (matchedIndex >= 0) {
        final prev = existing.phones[matchedIndex];
        existing.phones[matchedIndex] = Phone(
          replacementNumber,
          label: prev.label,
          customLabel: prev.customLabel,
          isPrimary: prev.isPrimary,
        );
      } else if (existing.phones.isNotEmpty) {
        final first = existing.phones.first;
        existing.phones[0] = Phone(
          replacementNumber,
          label: first.label,
          customLabel: first.customLabel,
          isPrimary: first.isPrimary,
        );
      } else {
        existing.phones = <Phone>[
          Phone(replacementNumber, label: PhoneLabel.mobile, isPrimary: true),
        ];
      }
    }

    return existing;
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
    _configurePlugin();
    final granted = await FlutterContacts.requestPermission(readonly: false);
    if (!granted) {
      throw StateError(
        AppLocalizations.current.contactsWritePermissionRequired,
      );
    }

    Contact? target;
    final cleanId = contactId?.trim();
    if (cleanId != null && cleanId.isNotEmpty) {
      target = await FlutterContacts.getContact(
        cleanId,
        withProperties: true,
        withThumbnail: true,
        withPhoto: true,
        withGroups: false,
        withAccounts: true,
      );
    }

    if (target == null) {
      final deviceContacts = await getContacts();
      final matched = previousPhoneE164.trim().isNotEmpty
          ? ContactDuplicateFinder.findExactDeviceContactMatch(
              deviceContacts,
              displayName: previousName,
              phoneE164: previousPhoneE164,
            )
          : ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
              deviceContacts,
              displayName: previousName,
            );
      final matchedId = matched?.id?.trim();
      if (matchedId != null && matchedId.isNotEmpty) {
        target = await FlutterContacts.getContact(
          matchedId,
          withProperties: true,
          withThumbnail: true,
          withPhoto: true,
          withGroups: false,
          withAccounts: true,
        );
      }
    }

    if (target == null ||
        target.id.trim().isEmpty ||
        !target.accounts.any((Account a) => a.rawId.trim().isNotEmpty)) {
      return null;
    }

    final callerCountry = PhoneSanitizer.inferDominantCountry(
      target.phones.map((Phone p) => p.number),
      fallback: PhoneSanitizer.deviceCallerCountry(),
    );
    applyContactEdit(
      target,
      previousPhoneE164: previousPhoneE164,
      newDisplayName: newDisplayName,
      newRawPhone: newRawPhone,
      newPhoneE164: newPhoneE164,
      callerCountry: callerCountry,
    );

    final updated = await FlutterContacts.updateContact(
      target,
      withGroups: false,
    );
    final updatedGoogle = updated.accounts
        .where((Account a) => a.type == AppConstants.googleAccountType)
        .firstOrNull;
    final cleanE164 = newPhoneE164.trim();

    return _mapFlutterContact(updated, callerCountry: callerCountry) ??
        ContactEntity(
          id: updated.id.trim().isEmpty ? target.id.trim() : updated.id.trim(),
          displayName: updated.displayName.trim().isNotEmpty
              ? updated.displayName.trim()
              : newDisplayName.trim(),
          rawPhone: newRawPhone.trim(),
          phoneE164: cleanE164,
          isGoogleAccount: updatedGoogle != null,
          accountName: updatedGoogle?.name.isNotEmpty == true
              ? updatedGoogle!.name
              : null,
        );
  }

  @override
  Future<int> deleteContactsFromDevice(List<String> contactIds) async {
    _configurePlugin();
    final uniqueIds = contactIds
        .map((String id) => id.trim())
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (uniqueIds.isEmpty) {
      return 0;
    }

    final granted = await FlutterContacts.requestPermission(readonly: false);
    if (!granted) {
      throw StateError(
        AppLocalizations.current.contactsWritePermissionRequired,
      );
    }

    final toDelete = <Contact>[];
    for (final id in uniqueIds) {
      final fetched = await FlutterContacts.getContact(
        id,
        withProperties: false,
        withThumbnail: false,
        withPhoto: false,
        withGroups: false,
        withAccounts: false,
      );
      if (fetched != null && fetched.id.trim().isNotEmpty) {
        toDelete.add(fetched);
      }
    }
    if (toDelete.isEmpty) {
      return 0;
    }

    await FlutterContacts.deleteContacts(toDelete);
    return toDelete.length;
  }

  ContactEntity? _mapFlutterContact(
    Contact contact, {
    required IsoCode callerCountry,
  }) => mapFlutterContact(contact, callerCountry: callerCountry);

  /// Converts a device [Contact] into a [ContactEntity], keeping named contacts
  /// without a valid phone number so users can schedule them and normalize later.
  static ContactEntity? mapFlutterContact(
    Contact contact, {
    required IsoCode callerCountry,
  }) {
    final googleAccount = contact.accounts
        .where((Account a) => a.type == AppConstants.googleAccountType)
        .firstOrNull;
    final contactId = contact.id.trim().isEmpty ? null : contact.id.trim();

    if (contact.phones.isNotEmpty) {
      final candidates = contact.phones
          .map(
            (Phone phone) =>
                PhoneCandidate(number: phone.number, label: phone.label),
          )
          .toList(growable: false);
      final selectedPhone = PhoneSanitizer.selectPreferredPhone(
        candidates,
        callerCountry: callerCountry,
      );
      if (selectedPhone != null) {
        final displayName = contact.displayName.trim().isNotEmpty
            ? contact.displayName.trim()
            : PhoneSanitizer.formatForDisplay(
                selectedPhone.phoneE164,
                callerCountry: callerCountry,
              );

        return ContactEntity(
          id: contactId,
          displayName: displayName,
          rawPhone: selectedPhone.rawPhone,
          phoneE164: selectedPhone.phoneE164,
          isGoogleAccount: googleAccount != null,
          accountName: googleAccount?.name.isNotEmpty == true
              ? googleAccount!.name
              : null,
        );
      }
    }

    final trimmedName = contact.displayName.trim();
    if (trimmedName.isEmpty) {
      return null;
    }

    return ContactEntity(
      id: contactId,
      displayName: trimmedName,
      rawPhone: contact.phones.isNotEmpty
          ? contact.phones.first.number.trim()
          : '',
      phoneE164: '',
      isGoogleAccount: googleAccount != null,
      accountName: googleAccount?.name.isNotEmpty == true
          ? googleAccount!.name
          : null,
    );
  }

  ContactsPermissionState _mapPermissionStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return ContactsPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return ContactsPermissionState.permanentlyDenied;
    }
    return ContactsPermissionState.denied;
  }
}
