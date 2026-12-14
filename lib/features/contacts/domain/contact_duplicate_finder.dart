import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';

/// Group of duplicate device/Google contacts sharing both normalized name and
/// canonical phone number.
class DuplicateContactGroup {
  const DuplicateContactGroup({
    required this.recommendedKeep,
    required this.duplicatesToRemove,
    required this.normalizedName,
    required this.canonicalPhone,
  });

  final ContactEntity recommendedKeep;
  final List<ContactEntity> duplicatesToRemove;
  final String normalizedName;
  final String canonicalPhone;

  int get totalCount => 1 + duplicatesToRemove.length;
}

/// Group of duplicate Nudge client/patient records sharing both normalized name
/// and canonical phone number.
class DuplicateClientGroup {
  const DuplicateClientGroup({
    required this.recommendedKeep,
    required this.duplicatesToRemove,
    required this.normalizedName,
    required this.canonicalPhone,
  });

  final ClientEntity recommendedKeep;
  final List<ClientEntity> duplicatesToRemove;
  final String normalizedName;
  final String canonicalPhone;

  int get totalCount => 1 + duplicatesToRemove.length;
}

/// Pure duplicate-detection and exact-match helpers for device contacts and
/// Nudge client records. Distinct people sharing a family phone number are never
/// grouped together because both normalized name and canonical phone must match.
abstract final class ContactDuplicateFinder {
  static String? _pairKey(String name, String phone) {
    final normName = TextNormalizer.normalizeForSearch(name);
    final phoneKey = PhoneSanitizer.canonicalPhoneKey(phone);
    if (normName.isEmpty || phoneKey.isEmpty) {
      return null;
    }
    return '$normName|$phoneKey';
  }

  static int _compareDeviceContacts(
    ContactEntity a,
    ContactEntity b, {
    required Set<String> linkedContactIds,
    String? preferredGoogleAccountName,
  }) {
    final prefAccount = preferredGoogleAccountName?.trim().toLowerCase();
    if (prefAccount != null && prefAccount.isNotEmpty) {
      final aPref = a.accountName?.trim().toLowerCase() == prefAccount;
      final bPref = b.accountName?.trim().toLowerCase() == prefAccount;
      if (aPref != bPref) {
        return aPref ? -1 : 1;
      }
    }
    if (a.isGoogleAccount != b.isGoogleAccount) {
      return a.isGoogleAccount ? -1 : 1;
    }
    final aLinked = a.id != null && linkedContactIds.contains(a.id);
    final bLinked = b.id != null && linkedContactIds.contains(b.id);
    if (aLinked != bLinked) {
      return aLinked ? -1 : 1;
    }
    final aHasAccount =
        a.accountName != null && a.accountName!.trim().isNotEmpty;
    final bHasAccount =
        b.accountName != null && b.accountName!.trim().isNotEmpty;
    if (aHasAccount != bHasAccount) {
      return aHasAccount ? -1 : 1;
    }
    final lenDiff = b.displayName.trim().length.compareTo(
      a.displayName.trim().length,
    );
    if (lenDiff != 0) {
      return lenDiff;
    }
    final aId = a.id?.trim() ?? '';
    final bId = b.id?.trim() ?? '';
    if (aId.isEmpty != bId.isEmpty) {
      return aId.isNotEmpty ? -1 : 1;
    }
    return aId.compareTo(bId);
  }

  /// Finds groups of duplicate device contacts (with removable device IDs)
  /// having both the same normalized name and canonical phone number.
  static List<DuplicateContactGroup> findDuplicateDeviceContacts(
    List<ContactEntity> contacts, {
    Set<String> linkedContactIds = const <String>{},
  }) {
    final grouped = <String, List<ContactEntity>>{};
    for (final contact in contacts) {
      final key = _pairKey(contact.displayName, contact.phoneE164);
      if (key == null) {
        continue;
      }
      grouped.putIfAbsent(key, () => <ContactEntity>[]).add(contact);
    }

    final result = <DuplicateContactGroup>[];
    for (final entry in grouped.entries) {
      final members = entry.value;
      if (members.length < 2) {
        continue;
      }
      final ranked = List<ContactEntity>.of(members)
        ..sort(
          (a, b) =>
              _compareDeviceContacts(a, b, linkedContactIds: linkedContactIds),
        );
      final keep = ranked.first;
      final keepId = keep.id?.trim();
      final removable = ranked
          .skip(1)
          .where((ContactEntity c) {
            final cid = c.id?.trim();
            return cid != null && cid.isNotEmpty && cid != keepId;
          })
          .toList(growable: false);
      if (removable.isEmpty) {
        continue;
      }
      result.add(
        DuplicateContactGroup(
          recommendedKeep: keep,
          duplicatesToRemove: removable,
          normalizedName: TextNormalizer.normalizeForSearch(keep.displayName),
          canonicalPhone: PhoneSanitizer.canonicalPhoneKey(keep.phoneE164),
        ),
      );
    }
    result.sort((a, b) => a.normalizedName.compareTo(b.normalizedName));
    return List<DuplicateContactGroup>.unmodifiable(result);
  }

  /// Finds groups of duplicate Nudge directory clients sharing both normalized
  /// name and canonical phone number.
  static List<DuplicateClientGroup> findDuplicateClients(
    List<ClientEntity> clients,
  ) {
    final grouped = <String, List<ClientEntity>>{};
    for (final client in clients) {
      final key = _pairKey(client.name, client.phoneE164);
      if (key == null) {
        continue;
      }
      grouped.putIfAbsent(key, () => <ClientEntity>[]).add(client);
    }

    final result = <DuplicateClientGroup>[];
    for (final entry in grouped.entries) {
      final members = entry.value;
      if (members.length < 2) {
        continue;
      }
      final ranked = List<ClientEntity>.of(members)
        ..sort((ClientEntity a, ClientEntity b) {
          final activityDiff = (b.appointmentCount + b.attachmentCount)
              .compareTo(a.appointmentCount + a.attachmentCount);
          if (activityDiff != 0) {
            return activityDiff;
          }
          final aHasNotes =
              a.generalNotes != null && a.generalNotes!.trim().isNotEmpty;
          final bHasNotes =
              b.generalNotes != null && b.generalNotes!.trim().isNotEmpty;
          if (aHasNotes != bHasNotes) {
            return aHasNotes ? -1 : 1;
          }
          final aHasContact =
              a.googleContactId != null && a.googleContactId!.trim().isNotEmpty;
          final bHasContact =
              b.googleContactId != null && b.googleContactId!.trim().isNotEmpty;
          if (aHasContact != bHasContact) {
            return aHasContact ? -1 : 1;
          }
          return a.id.compareTo(b.id);
        });
      final keep = ranked.first;
      result.add(
        DuplicateClientGroup(
          recommendedKeep: keep,
          duplicatesToRemove: ranked.skip(1).toList(growable: false),
          normalizedName: TextNormalizer.normalizeForSearch(keep.name),
          canonicalPhone: PhoneSanitizer.canonicalPhoneKey(keep.phoneE164),
        ),
      );
    }
    result.sort((a, b) => a.normalizedName.compareTo(b.normalizedName));
    return List<DuplicateClientGroup>.unmodifiable(result);
  }

  /// Finds the best existing device contact matching both [displayName] and
  /// [phoneE164] (ignoring case, accents, and `521`/`52` prefix variation).
  static ContactEntity? findExactDeviceContactMatch(
    List<ContactEntity> contacts, {
    required String displayName,
    required String phoneE164,
    String? preferredGoogleAccountName,
  }) {
    final targetKey = _pairKey(displayName, phoneE164);
    if (targetKey == null) {
      return null;
    }
    final matches = contacts
        .where(
          (ContactEntity c) =>
              _pairKey(c.displayName, c.phoneE164) == targetKey,
        )
        .toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    final ranked = List<ContactEntity>.of(matches)
      ..sort(
        (a, b) => _compareDeviceContacts(
          a,
          b,
          linkedContactIds: const <String>{},
          preferredGoogleAccountName: preferredGoogleAccountName,
        ),
      );
    return ranked.first;
  }

  /// Finds the best existing phone-less device contact matching [displayName]
  /// (case- and accent-insensitive). Contacts that already have a phone number
  /// are ignored.
  static ContactEntity? findPhoneLessDeviceContactMatch(
    List<ContactEntity> contacts, {
    required String displayName,
    String? preferredGoogleAccountName,
  }) {
    final targetNorm = TextNormalizer.normalizeForSearch(displayName);
    if (targetNorm.isEmpty) {
      return null;
    }
    final matches = contacts
        .where(
          (ContactEntity c) =>
              PhoneSanitizer.canonicalPhoneKey(c.phoneE164).isEmpty &&
              TextNormalizer.normalizeForSearch(c.displayName) == targetNorm,
        )
        .toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    final ranked = List<ContactEntity>.of(matches)
      ..sort(
        (a, b) => _compareDeviceContacts(
          a,
          b,
          linkedContactIds: const <String>{},
          preferredGoogleAccountName: preferredGoogleAccountName,
        ),
      );
    return ranked.first;
  }
}
