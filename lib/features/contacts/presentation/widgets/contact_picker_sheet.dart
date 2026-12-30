import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/country_code_picker_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Expressive modal bottom sheet for picking a device contact or entering a
/// client manually with automatic/selectable country calling code.
class ContactPickerSheet extends ConsumerStatefulWidget {
  const ContactPickerSheet({super.key});

  static Future<ContactEntity?> show(BuildContext context) {
    return showExpressiveGlassBottomSheet<ContactEntity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      wrapInContainer: false,
      builder: (_) => const ContactPickerSheet(),
    );
  }

  @override
  ConsumerState<ContactPickerSheet> createState() => _ContactPickerSheetState();
}

class _ContactPickerSheetState extends ConsumerState<ContactPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _manualNameController = TextEditingController();
  final TextEditingController _manualPhoneController = TextEditingController();
  final GlobalKey<FormState> _manualFormKey = GlobalKey<FormState>();

  bool _manualMode = false;
  bool _saveToGoogleContacts = true;
  bool _isSavingManual = false;
  String? _selectedGoogleAccount;
  IsoCode? _manualCountryOverride;
  String? _manualPhonePreview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final notifier = ref.read(contactsControllerProvider.notifier);
      notifier.setSearchQuery('');
      unawaited(notifier.refreshContacts(requestPermissionIfDenied: true));
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _manualNameController.dispose();
    _manualPhoneController.dispose();
    super.dispose();
  }

  void _updateManualPreview(String value, IsoCode fallbackCountry) {
    final currentCountry = _manualCountryOverride ?? fallbackCountry;
    final detected = PhoneSanitizer.detectCountryFromInput(
      value,
      currentCountry: currentCountry,
    );
    final effectiveCountry = detected ?? currentCountry;
    setState(() {
      if (detected != null) {
        _manualCountryOverride = detected;
      }
      _manualPhonePreview = PhoneSanitizer.sanitizeToE164Digits(
        value,
        callerCountry: effectiveCountry,
      );
    });
  }

  Future<void> _pickCountryCode(IsoCode activeCountry) async {
    HapticFeedback.lightImpact();
    final picked = await CountryCodePickerSheet.show(
      context,
      selectedCountry: activeCountry,
    );
    if (picked != null && mounted) {
      setState(() {
        _manualCountryOverride = picked;
        _manualPhonePreview = PhoneSanitizer.sanitizeToE164Digits(
          _manualPhoneController.text,
          callerCountry: picked,
        );
      });
    }
  }

  List<String> _resolveAvailableGoogleAccounts(ContactsState contactsState) {
    final signedInEmail = ref.read(authControllerProvider).user?.email.trim();
    final merged = <String>{
      if (signedInEmail != null && signedInEmail.isNotEmpty) signedInEmail,
      ...contactsState.deviceGoogleAccounts,
    };
    return merged.toList(growable: false);
  }

  Future<void> _submitManualContact(
    ContactsState contactsState,
    IsoCode activeCountry,
  ) async {
    final l10n = context.l10n;
    if (!(_manualFormKey.currentState?.validate() ?? false)) {
      return;
    }
    final displayName = _manualNameController.text.trim();
    final rawPhone = _manualPhoneController.text.trim();
    final hasPhone = rawPhone.isNotEmpty;
    final e164 = hasPhone
        ? PhoneSanitizer.sanitizeToE164Digits(
            rawPhone,
            callerCountry: activeCountry,
          )
        : '';
    if (hasPhone && e164 == null) {
      return;
    }
    final resolvedE164 = e164 ?? '';

    final availableAccounts = _resolveAvailableGoogleAccounts(contactsState);
    final targetAccount =
        _selectedGoogleAccount ??
        (availableAccounts.isNotEmpty ? availableAccounts.first : null);

    setState(() => _isSavingManual = true);
    try {
      late final ContactEntity result;
      if (_saveToGoogleContacts) {
        try {
          result = await ref
              .read(contactsControllerProvider.notifier)
              .saveManualContactToGoogle(
                displayName: displayName,
                rawPhone: rawPhone,
                phoneE164: resolvedE164,
                googleAccountName: targetAccount,
              );
        } on StateError catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(error.message)));
          }
          result = ContactEntity(
            displayName: displayName,
            rawPhone: rawPhone,
            phoneE164: resolvedE164,
            isGoogleAccount: false,
          );
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.fallbackSaveToNudgeWarning)),
            );
          }
          result = ContactEntity(
            displayName: displayName,
            rawPhone: rawPhone,
            phoneE164: resolvedE164,
            isGoogleAccount: false,
          );
        }
      } else {
        result = ContactEntity(
          displayName: displayName,
          rawPhone: rawPhone,
          phoneE164: resolvedE164,
          isGoogleAccount: false,
        );
      }

      await HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingManual = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = ref.watch(contactsControllerProvider);
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    final pluralLabel =
        prefs?.clientLabelPlural ?? AppConstants.defaultClientLabelPlural;
    final singularLabel =
        prefs?.clientLabelSingular ?? AppConstants.defaultClientLabelSingular;
    final singularLower = singularLabel.toLowerCase();
    final savedClients =
        ref.watch(clientsListProvider).valueOrNull ?? const <ClientEntity>[];
    final normalizedQuery = TextNormalizer.normalizeForSearch(
      state.searchQuery,
    );
    final digitsQuery = normalizedQuery.replaceAll(RegExp(r'[^0-9]'), '');
    final matchingSaved = savedClients
        .where((ClientEntity client) {
          if (normalizedQuery.isEmpty) {
            return true;
          }
          return TextNormalizer.containsNormalized(
                client.name,
                normalizedQuery,
              ) ||
              TextNormalizer.containsNormalized(
                client.rawPhone,
                normalizedQuery,
              ) ||
              (digitsQuery.isNotEmpty &&
                  client.phoneE164.contains(digitsQuery));
        })
        .toList(growable: false);
    final savedContacts = matchingSaved
        .map(
          (ClientEntity c) => ContactEntity(
            id: c.googleContactId,
            clientId: c.id,
            clientSyncId: c.syncId,
            displayName: c.name,
            rawPhone: c.rawPhone,
            phoneE164: c.phoneE164,
            isGoogleAccount: c.googleContactId != null,
          ),
        )
        .toList(growable: false);
    final savedKeys = <String>{
      for (final c in savedContacts)
        '${TextNormalizer.normalizeForSearch(c.displayName)}|${PhoneSanitizer.canonicalPhoneKey(c.phoneE164)}',
    };
    final filtered = state.filteredContacts
        .where(
          (ContactEntity c) => !savedKeys.contains(
            '${TextNormalizer.normalizeForSearch(c.displayName)}|${PhoneSanitizer.canonicalPhoneKey(c.phoneE164)}',
          ),
        )
        .toList(growable: false);
    final activeCountry =
        _manualCountryOverride ?? state.inferredDefaultCountry;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: _manualMode ? 0.68 : 0.84,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (BuildContext context, ScrollController scrollController) {
          return ExpressiveGlassSheetContainer(
            expand: true,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _manualMode
                                    ? l10n.newEntityTitle(singularLower)
                                    : l10n.selectEntityTitle(singularLower),
                                style: theme.textTheme.titleLarge,
                              ),
                              if (_manualMode) ...[
                                const SizedBox(height: 2),
                                Text(
                                  l10n.manualContactSubtitle,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!_manualMode)
                          IconButton(
                            tooltip: l10n.syncContactsTooltip,
                            onPressed: state.isLoading || state.isRefreshing
                                ? null
                                : () {
                                    HapticFeedback.lightImpact();
                                    ref
                                        .read(
                                          contactsControllerProvider.notifier,
                                        )
                                        .refreshContacts(
                                          requestPermissionIfDenied: true,
                                        );
                                  },
                            icon: state.isRefreshing
                                ? const ExpressiveWavyCircularIndicator.compact(
                                    size: 18,
                                  )
                                : const Icon(Icons.sync_rounded),
                          ),
                        TextButton.icon(
                          onPressed: _isSavingManual
                              ? null
                              : () {
                                  HapticFeedback.lightImpact();
                                  setState(() {
                                    _manualMode = !_manualMode;
                                    if (_manualMode &&
                                        _manualNameController.text.isEmpty &&
                                        _searchController.text
                                            .trim()
                                            .isNotEmpty) {
                                      _manualNameController.text =
                                          _searchController.text.trim();
                                    }
                                  });
                                },
                          icon: Icon(
                            _manualMode
                                ? Icons.contacts_outlined
                                : Icons.person_add_alt_1_rounded,
                          ),
                          label: Text(
                            _manualMode
                                ? l10n.contactsButton
                                : l10n.manualButton,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_manualMode)
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        child: _buildManualForm(
                          l10n: l10n,
                          theme: theme,
                          colorScheme: colorScheme,
                          state: state,
                          savedClients: savedClients,
                          singularLower: singularLower,
                          activeCountry: activeCountry,
                        ),
                      ),
                    )
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onChanged: (String value) {
                          ref
                              .read(contactsControllerProvider.notifier)
                              .setSearchQuery(value);
                        },
                        decoration: InputDecoration(
                          hintText: l10n.searchContactsHint,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: state.searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: l10n.clearSearchTooltip,
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(
                                          contactsControllerProvider.notifier,
                                        )
                                        .setSearchQuery('');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _buildContactsBody(
                        context: context,
                        l10n: l10n,
                        theme: theme,
                        colorScheme: colorScheme,
                        state: state,
                        savedContacts: savedContacts,
                        filteredDeviceContacts: filtered,
                        scrollController: scrollController,
                        pluralLabel: pluralLabel,
                        singularLabel: singularLabel,
                        singularLower: singularLower,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildManualForm({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required ContactsState state,
    required List<ClientEntity> savedClients,
    required String singularLower,
    required IsoCode activeCountry,
  }) {
    final googleAccounts = _resolveAvailableGoogleAccounts(state);
    final activeAccount =
        _selectedGoogleAccount != null &&
            googleAccounts.contains(_selectedGoogleAccount)
        ? _selectedGoogleAccount
        : (googleAccounts.isNotEmpty ? googleAccounts.first : null);
    final dialCode = PhoneSanitizer.dialCodeFor(activeCountry);
    final flag = PhoneSanitizer.flagEmojiFor(activeCountry);
    final previewKey =
        (_manualPhonePreview == null || _manualPhonePreview!.isEmpty)
        ? ''
        : PhoneSanitizer.canonicalPhoneKey(_manualPhonePreview!);
    final normTypedName = TextNormalizer.normalizeForSearch(
      _manualNameController.text,
    );

    ClientEntity? exactSavedClient;
    ContactEntity? exactDeviceContact;
    if (normTypedName.isNotEmpty) {
      if (previewKey.isNotEmpty) {
        for (final c in savedClients) {
          if (TextNormalizer.normalizeForSearch(c.name) == normTypedName &&
              PhoneSanitizer.canonicalPhoneKey(c.phoneE164) == previewKey) {
            exactSavedClient = c;
            break;
          }
        }
        if (exactSavedClient == null) {
          exactDeviceContact =
              ContactDuplicateFinder.findExactDeviceContactMatch(
                state.allContacts,
                displayName: _manualNameController.text,
                phoneE164: _manualPhonePreview!,
              );
        }
      } else if (_manualPhoneController.text.trim().isEmpty) {
        for (final c in savedClients) {
          if (TextNormalizer.normalizeForSearch(c.name) == normTypedName &&
              PhoneSanitizer.canonicalPhoneKey(c.phoneE164).isEmpty) {
            exactSavedClient = c;
            break;
          }
        }
        if (exactSavedClient == null) {
          exactDeviceContact =
              ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
                state.allContacts,
                displayName: _manualNameController.text,
              );
        }
      }
    }

    final exactExistingContact = exactSavedClient != null
        ? ContactEntity(
            id: exactSavedClient.googleContactId,
            clientId: exactSavedClient.id,
            clientSyncId: exactSavedClient.syncId,
            displayName: exactSavedClient.name,
            rawPhone: exactSavedClient.rawPhone,
            phoneE164: exactSavedClient.phoneE164,
            isGoogleAccount: exactSavedClient.googleContactId != null,
          )
        : exactDeviceContact;

    final sharedPhoneMatches = previewKey.isEmpty
        ? const <ClientEntity>[]
        : savedClients
              .where(
                (ClientEntity c) =>
                    PhoneSanitizer.canonicalPhoneKey(c.phoneE164) ==
                        previewKey &&
                    c.id != exactSavedClient?.id,
              )
              .toList(growable: false);

    return Form(
      key: _manualFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _manualNameController,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.contactNameFieldLabel(singularLower),
              prefixIcon: const Icon(Icons.person_outline_rounded),
            ),
            validator: (String? value) {
              if (value == null || value.trim().isEmpty) {
                return l10n.contactNameRequired(singularLower);
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tooltip(
                message: l10n.countryCodeTooltip,
                child: OutlinedButton(
                  onPressed: _isSavingManual
                      ? null
                      : () => _pickCountryCode(activeCountry),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const RoundedRectangleBorder(
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(flag, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Text(
                        dialCode,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_drop_down_rounded, size: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _manualPhoneController,
                  keyboardType: TextInputType.phone,
                  onChanged: (String value) =>
                      _updateManualPreview(value, state.inferredDefaultCountry),
                  decoration: InputDecoration(
                    labelText: l10n.whatsappPhoneOptionalFieldLabel,
                    hintText: '461 123 4567',
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return null;
                    }
                    if (PhoneSanitizer.sanitizeToE164Digits(
                          value,
                          callerCountry: activeCountry,
                        ) ==
                        null) {
                      return l10n.invalidPhoneWithCodeError;
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: ExpressiveMotion.duration(
              context,
              ExpressiveMotion.fastDuration,
            ),
            child: _manualPhonePreview != null
                ? Container(
                    key: ValueKey<String>(_manualPhonePreview!),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${l10n.readyLabel} · ${PhoneSanitizer.formatForDisplay(_manualPhonePreview!, callerCountry: activeCountry)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : (_manualPhoneController.text.trim().isEmpty
                      ? Container(
                          key: const ValueKey<String>('manual_no_phone_info'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.65),
                            borderRadius: PixelShapes.inputBorderRadius,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.noPhoneOptionalInfo,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink()),
          ),
          if (exactExistingContact != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer.withValues(alpha: 0.7),
                borderRadius: PixelShapes.inputBorderRadius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.person_search_rounded,
                        size: 18,
                        color: colorScheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.exactContactAlreadyExistsNotice(
                            exactSavedClient != null
                                ? l10n.sourceDirectory
                                : l10n.sourceDeviceContacts,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: _isSavingManual
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).pop(exactExistingContact);
                          },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(l10n.useExistingContactButton),
                  ),
                ],
              ),
            ),
          ],
          if (sharedPhoneMatches.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.65),
                borderRadius: PixelShapes.inputBorderRadius,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.group_outlined,
                    size: 18,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.sharedPhoneNotice(
                        sharedPhoneMatches
                            .map((ClientEntity c) => c.name)
                            .join(', '),
                        singularLower,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: _saveToGoogleContacts,
                  onChanged: _isSavingManual
                      ? null
                      : (bool value) {
                          HapticFeedback.lightImpact();
                          setState(() => _saveToGoogleContacts = value);
                        },
                  title: Text(l10n.saveToGoogleContactsTitle),
                  subtitle: Text(
                    _saveToGoogleContacts
                        ? (activeAccount != null
                              ? l10n.saveToGoogleAccountSubtitle(activeAccount)
                              : l10n.saveToDeviceContactsSubtitle)
                        : l10n.saveOnlyInNudgeSubtitle,
                  ),
                ),
                if (_saveToGoogleContacts && googleAccounts.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: activeAccount,
                      decoration: InputDecoration(
                        labelText: l10n.googleAccountLabel,
                        prefixIcon: const Icon(Icons.account_circle_outlined),
                      ),
                      items: googleAccounts
                          .map(
                            (String email) => DropdownMenuItem<String>(
                              value: email,
                              child: Text(
                                email,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _isSavingManual
                          ? null
                          : (String? value) {
                              setState(() => _selectedGoogleAccount = value);
                            },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isSavingManual
                ? null
                : () => _submitManualContact(state, activeCountry),
            icon: _isSavingManual
                ? const ExpressiveWavyCircularIndicator.compact(size: 18)
                : const Icon(Icons.check_rounded),
            label: Text(
              _saveToGoogleContacts
                  ? l10n.saveAndUseButton(singularLower)
                  : l10n.useThisButton(singularLower),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionCard({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required ContactsState state,
    required String singularLower,
  }) {
    final isPermanent =
        state.permissionState == ContactsPermissionState.permanentlyDenied;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.contacts_outlined, size: 44, color: colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              l10n.contactsPermissionTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.contactsPermissionBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                if (isPermanent) {
                  openAppSettings();
                } else {
                  ref
                      .read(contactsControllerProvider.notifier)
                      .requestPermissionAndLoad();
                }
              },
              icon: Icon(
                isPermanent
                    ? Icons.settings_outlined
                    : Icons.verified_user_outlined,
              ),
              label: Text(
                isPermanent ? l10n.openSettings : l10n.grantPermission,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() => _manualMode = true),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(l10n.enterEntityManually(singularLower)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactTileCard({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required ContactEntity contact,
    String? badgeLabel,
  }) {
    final initial = contact.displayName.isNotEmpty
        ? contact.displayName[0].toUpperCase()
        : '?';
    final effectiveBadge =
        badgeLabel ?? (contact.isGoogleAccount ? 'Google' : null);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: (contact.clientId != null || contact.isGoogleAccount)
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest,
          foregroundColor: (contact.clientId != null || contact.isGoogleAccount)
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
          child: Text(initial, style: theme.textTheme.titleMedium),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                contact.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (effectiveBadge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: contact.clientId != null
                      ? colorScheme.tertiaryContainer
                      : colorScheme.secondaryContainer,
                  borderRadius: PixelShapes.pillBorderRadius,
                ),
                child: Text(
                  effectiveBadge,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: contact.clientId != null
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          contact.phoneE164.isNotEmpty
              ? PhoneSanitizer.formatForDisplay(contact.phoneE164)
              : l10n.noPhone,
          style: theme.textTheme.bodyMedium,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop(contact);
        },
      ),
    );
  }

  Widget _buildContactsBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required ContactsState state,
    required List<ContactEntity> savedContacts,
    required List<ContactEntity> filteredDeviceContacts,
    required ScrollController scrollController,
    required String pluralLabel,
    required String singularLabel,
    required String singularLower,
  }) {
    if (savedContacts.isEmpty) {
      if (state.isLoading) {
        return const Center(child: ExpressiveWavyCircularIndicator());
      }

      if (state.permissionState != ContactsPermissionState.granted) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          children: [
            _buildPermissionCard(
              l10n: l10n,
              theme: theme,
              colorScheme: colorScheme,
              state: state,
              singularLower: singularLower,
            ),
          ],
        );
      }

      if (state.errorMessage != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(state.errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref
                      .read(contactsControllerProvider.notifier)
                      .loadContacts(),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        );
      }

      if (filteredDeviceContacts.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_search_rounded,
                  size: 44,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.noValidContactsFound,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: () => setState(() => _manualMode = true),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(l10n.createManualEntity(singularLower)),
                ),
              ],
            ),
          ),
        );
      }
    }

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (savedContacts.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Text(
              pluralLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final contact in savedContacts) ...[
            _buildContactTileCard(
              l10n: l10n,
              theme: theme,
              colorScheme: colorScheme,
              contact: contact,
              badgeLabel: singularLabel,
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (state.permissionState == ContactsPermissionState.granted &&
            filteredDeviceContacts.isNotEmpty) ...[
          if (savedContacts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(
                l10n.deviceContactsSectionTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          for (final contact in filteredDeviceContacts) ...[
            _buildContactTileCard(
              l10n: l10n,
              theme: theme,
              colorScheme: colorScheme,
              contact: contact,
            ),
            const SizedBox(height: 8),
          ],
        ] else if (savedContacts.isNotEmpty &&
            state.permissionState != ContactsPermissionState.granted) ...[
          const SizedBox(height: 8),
          _buildPermissionCard(
            l10n: l10n,
            theme: theme,
            colorScheme: colorScheme,
            state: state,
            singularLower: singularLower,
          ),
        ],
      ],
    );
  }
}
