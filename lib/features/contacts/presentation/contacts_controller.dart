import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/contacts/data/local_contacts_repository_impl.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Provides the [ContactsRepository] implementation.
final contactsRepositoryProvider = Provider<ContactsRepository>((Ref ref) {
  return const LocalContactsRepositoryImpl();
});

/// Reactive UI state for the contacts picker and inferred phone defaults.
class ContactsState {
  const ContactsState({
    this.permissionState = ContactsPermissionState.denied,
    this.allContacts = const <ContactEntity>[],
    this.deviceGoogleAccounts = const <String>[],
    this.inferredDefaultCountry = PhoneSanitizer.defaultFallbackCountry,
    this.searchQuery = '',
    this.isLoading = false,
    this.isRefreshing = false,
    this.hasLoadedOnce = false,
    this.errorMessage,
  });

  final ContactsPermissionState permissionState;
  final List<ContactEntity> allContacts;
  final List<String> deviceGoogleAccounts;
  final IsoCode inferredDefaultCountry;
  final String searchQuery;
  final bool isLoading;
  final bool isRefreshing;
  final bool hasLoadedOnce;
  final String? errorMessage;

  List<ContactEntity> get filteredContacts {
    final normalizedQuery = TextNormalizer.normalizeForSearch(searchQuery);
    if (normalizedQuery.isEmpty) {
      return allContacts;
    }
    final digitsQuery = normalizedQuery.replaceAll(RegExp(r'[^0-9]'), '');
    return allContacts
        .where((ContactEntity contact) {
          final matchesName = TextNormalizer.normalizeForSearch(
            contact.displayName,
          ).contains(normalizedQuery);
          final matchesRawPhone = TextNormalizer.normalizeForSearch(
            contact.rawPhone,
          ).contains(normalizedQuery);
          final matchesDigits =
              digitsQuery.isNotEmpty && contact.phoneE164.contains(digitsQuery);
          return matchesName || matchesRawPhone || matchesDigits;
        })
        .toList(growable: false);
  }

  ContactsState copyWith({
    ContactsPermissionState? permissionState,
    List<ContactEntity>? allContacts,
    List<String>? deviceGoogleAccounts,
    IsoCode? inferredDefaultCountry,
    String? searchQuery,
    bool? isLoading,
    bool? isRefreshing,
    bool? hasLoadedOnce,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ContactsState(
      permissionState: permissionState ?? this.permissionState,
      allContacts: allContacts ?? this.allContacts,
      deviceGoogleAccounts: deviceGoogleAccounts ?? this.deviceGoogleAccounts,
      inferredDefaultCountry:
          inferredDefaultCountry ?? this.inferredDefaultCountry,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages contact permissions, loading/refreshing, dominant country inference,
/// Google account discovery, and normalized search.
class ContactsController extends Notifier<ContactsState> {
  Future<void>? _inFlightLoad;

  @override
  ContactsState build() {
    Future<void>.microtask(
      () => loadContacts(requestPermissionIfDenied: false),
    );
    return ContactsState(
      inferredDefaultCountry: PhoneSanitizer.deviceCallerCountry(),
      isLoading: true,
    );
  }

  ContactsRepository get _repository => ref.read(contactsRepositoryProvider);

  Future<void> loadContacts({bool requestPermissionIfDenied = true}) {
    final existing = _inFlightLoad;
    if (existing != null) {
      return existing;
    }

    final future = _performLoad(
      requestPermissionIfDenied: requestPermissionIfDenied,
    );
    _inFlightLoad = future;
    future.whenComplete(() {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    });
    return future;
  }

  /// Refreshes device contacts without blocking visible results if already loaded.
  Future<void> refreshContacts({bool requestPermissionIfDenied = false}) {
    return loadContacts(requestPermissionIfDenied: requestPermissionIfDenied);
  }

  Future<void> _performLoad({required bool requestPermissionIfDenied}) async {
    final showFullSpinner = !state.hasLoadedOnce;
    state = state.copyWith(
      isLoading: showFullSpinner,
      isRefreshing: !showFullSpinner,
      clearError: true,
    );

    try {
      var permission = await _repository.checkPermission();
      if (permission == ContactsPermissionState.denied &&
          requestPermissionIfDenied) {
        permission = await _repository.requestPermission();
      }
      if (permission != ContactsPermissionState.granted) {
        state = state.copyWith(
          permissionState: permission,
          allContacts: const <ContactEntity>[],
          inferredDefaultCountry: PhoneSanitizer.deviceCallerCountry(),
          isLoading: false,
          isRefreshing: false,
          hasLoadedOnce: true,
        );
        return;
      }

      final contacts = await _repository.getContacts();
      final accounts =
          contacts
              .where(
                (ContactEntity c) => c.isGoogleAccount && c.accountName != null,
              )
              .map((ContactEntity c) => c.accountName!)
              .toSet()
              .toList(growable: false)
            ..sort();

      final dominantCountry = PhoneSanitizer.inferDominantCountry(
        contacts.map((ContactEntity c) => c.rawPhone),
        fallback: PhoneSanitizer.deviceCallerCountry(),
      );

      state = state.copyWith(
        permissionState: ContactsPermissionState.granted,
        allContacts: contacts,
        deviceGoogleAccounts: accounts,
        inferredDefaultCountry: dominantCountry,
        isLoading: false,
        isRefreshing: false,
        hasLoadedOnce: true,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        hasLoadedOnce: true,
        errorMessage: AppLocalizations.current.contactsLoadError,
      );
    }
  }

  Future<void> requestPermissionAndLoad() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final permission = await _repository.requestPermission();
    if (permission == ContactsPermissionState.granted) {
      await _performLoad(requestPermissionIfDenied: false);
    } else {
      state = state.copyWith(
        permissionState: permission,
        isLoading: false,
        isRefreshing: false,
      );
    }
  }

  Future<ContactEntity> saveManualContactToGoogle({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) async {
    final created = await _repository.saveContactToDevice(
      displayName: displayName,
      rawPhone: rawPhone,
      phoneE164: phoneE164,
      googleAccountName: googleAccountName,
    );

    final updated = ContactEntity.sortPrioritizingGoogle(<ContactEntity>[
      created,
      ...state.allContacts.where(
        (ContactEntity c) =>
            c.phoneE164 != created.phoneE164 ||
            c.displayName != created.displayName,
      ),
    ]);
    final accounts = <String>{
      ...state.deviceGoogleAccounts,
      if (created.accountName != null && created.accountName!.isNotEmpty)
        created.accountName!,
    }.toList(growable: false)..sort();

    state = state.copyWith(
      permissionState: ContactsPermissionState.granted,
      allContacts: updated,
      deviceGoogleAccounts: accounts,
    );
    return created;
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}

final contactsControllerProvider =
    NotifierProvider<ContactsController, ContactsState>(ContactsController.new);
