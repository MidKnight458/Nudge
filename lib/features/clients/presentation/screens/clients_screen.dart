import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:nudge/features/clients/presentation/widgets/duplicates_review_sheet.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/contact_picker_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';

/// Directory of clients/patients with general notes, files, and appointment history.
class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearchAndUnfocus() {
    _searchFocusNode.unfocus();
    if (_searchController.text.isNotEmpty || _searchQuery.isNotEmpty) {
      _searchController.clear();
      setState(() => _searchQuery = '');
    }
  }

  Future<void> _refreshDirectory() async {
    await HapticFeedback.lightImpact();
    unawaited(
      ref
          .read(contactsControllerProvider.notifier)
          .refreshContacts(requestPermissionIfDenied: false),
    );
    unawaited(
      ref
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdate(silent: true),
    );
    await ref.read(syncControllerProvider.notifier).syncNow(silent: false);
  }

  Future<void> _addClientFromPicker() async {
    _searchFocusNode.unfocus();
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final contact = await ContactPickerSheet.show(context);
    if (contact == null || !mounted) {
      return;
    }
    final targetClientId = contact.clientId;
    if (targetClientId != null) {
      await ClientDetailScreen.push(context, targetClientId);
      return;
    }
    final saved = await ref
        .read(clientsRepositoryProvider)
        .createOrUpdateClient(
          name: contact.displayName,
          rawPhone: contact.rawPhone,
          phoneE164: contact.phoneE164,
          googleContactId: contact.id,
        );
    if (!mounted) {
      return;
    }
    await ClientDetailScreen.push(context, saved.id);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(activeShellTabIndexProvider, (int? previous, int next) {
      if (next != 2) {
        _clearSearchAndUnfocus();
      }
    });

    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    final pluralLabel =
        prefs?.clientLabelPlural ?? AppConstants.defaultClientLabelPlural;
    final singularLabel =
        prefs?.clientLabelSingular ?? AppConstants.defaultClientLabelSingular;
    final pluralLower = pluralLabel.toLowerCase();
    final singularLower = singularLabel.toLowerCase();
    final clientsAsync = ref.watch(clientsListProvider);
    final contactsState = ref.watch(contactsControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final currentClients = clientsAsync.valueOrNull ?? const <ClientEntity>[];
    final linkedIds = <String>{
      for (final client in currentClients)
        if (client.googleContactId != null &&
            client.googleContactId!.trim().isNotEmpty)
          client.googleContactId!.trim(),
    };
    final deviceDuplicates = ContactDuplicateFinder.findDuplicateDeviceContacts(
      contactsState.allContacts,
      linkedContactIds: linkedIds,
    );
    final clientDuplicates = ContactDuplicateFinder.findDuplicateClients(
      currentClients,
    );
    final duplicateCount = deviceDuplicates.length + clientDuplicates.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(pluralLabel),
        actions: [
          IconButton.filledTonal(
            tooltip: l10n.duplicatesActionTooltip,
            onPressed: () {
              _searchFocusNode.unfocus();
              HapticFeedback.lightImpact();
              DuplicatesReviewSheet.show(context);
            },
            icon: Badge(
              isLabelVisible: duplicateCount > 0,
              label: Text('$duplicateCount'),
              child: const Icon(Icons.cleaning_services_outlined),
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: l10n.syncDirectoryTooltip,
              onPressed: syncState.isSyncing ? null : _refreshDirectory,
              icon: syncState.isSyncing
                  ? const ExpressiveWavyCircularIndicator.compact(size: 18)
                  : const Icon(Icons.sync_rounded),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final horizontalPadding = PixelShapes.centeredHorizontalPadding(
            constraints.maxWidth,
          );
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  4,
                  horizontalPadding,
                  10,
                ),
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  onTapOutside: (_) => _searchFocusNode.unfocus(),
                  onChanged: (String value) {
                    setState(() => _searchQuery = value);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.searchEntityHint(pluralLower),
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHigh,
                    border: OutlineInputBorder(
                      borderRadius: PixelShapes.pillBorderRadius,
                      borderSide: BorderSide(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: PixelShapes.pillBorderRadius,
                      borderSide: BorderSide(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: PixelShapes.pillBorderRadius,
                      borderSide: BorderSide(
                        color: colorScheme.primary,
                        width: 2,
                      ),
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.trim().isNotEmpty
                        ? IconButton(
                            tooltip: l10n.clearSearchTooltip,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              if (duplicateCount > 0)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    0,
                    horizontalPadding,
                    10,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cleaning_services_outlined,
                          size: 18,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.duplicatesBannerTitle(duplicateCount),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                l10n.duplicatesBannerSubtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _searchFocusNode.unfocus();
                            HapticFeedback.lightImpact();
                            DuplicatesReviewSheet.show(context);
                          },
                          child: Text(l10n.reviewButton),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: ExpressiveRefreshIndicator(
                  onRefresh: _refreshDirectory,
                  child: clientsAsync.when(
                    loading: () =>
                        const Center(child: ExpressiveWavyCircularIndicator()),
                    error: (_, __) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(l10n.clientsLoadError(pluralLower)),
                          ),
                        ),
                      ],
                    ),
                    data: (List<ClientEntity> allClients) {
                      final normalizedQuery = TextNormalizer.normalizeForSearch(
                        _searchQuery,
                      );
                      final digitsQuery = normalizedQuery.replaceAll(
                        RegExp(r'[^0-9]'),
                        '',
                      );
                      final filtered = normalizedQuery.isEmpty
                          ? allClients
                          : allClients
                                .where((ClientEntity client) {
                                  return TextNormalizer.containsNormalized(
                                        client.name,
                                        normalizedQuery,
                                      ) ||
                                      TextNormalizer.containsNormalized(
                                        client.rawPhone,
                                        normalizedQuery,
                                      ) ||
                                      (digitsQuery.isNotEmpty &&
                                          client.phoneE164.contains(
                                            digitsQuery,
                                          ));
                                })
                                .toList(growable: false);

                      final clientKeys = <String>{
                        for (final c in allClients)
                          '${TextNormalizer.normalizeForSearch(c.name)}|${PhoneSanitizer.canonicalPhoneKey(c.phoneE164)}',
                      };
                      final matchingDeviceContacts = normalizedQuery.isEmpty
                          ? const <ContactEntity>[]
                          : contactsState.allContacts
                                .where((ContactEntity contact) {
                                  final key =
                                      '${TextNormalizer.normalizeForSearch(contact.displayName)}|${PhoneSanitizer.canonicalPhoneKey(contact.phoneE164)}';
                                  if (clientKeys.contains(key)) {
                                    return false;
                                  }
                                  return TextNormalizer.containsNormalized(
                                        contact.displayName,
                                        normalizedQuery,
                                      ) ||
                                      TextNormalizer.containsNormalized(
                                        contact.rawPhone,
                                        normalizedQuery,
                                      ) ||
                                      (digitsQuery.isNotEmpty &&
                                          contact.phoneE164.contains(
                                            digitsQuery,
                                          ));
                                })
                                .toList(growable: false);

                      if (filtered.isEmpty && matchingDeviceContacts.isEmpty) {
                        return ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            24,
                            24,
                            24,
                            96 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            const SizedBox(height: 32),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 30,
                                    backgroundColor:
                                        colorScheme.primaryContainer,
                                    foregroundColor:
                                        colorScheme.onPrimaryContainer,
                                    child: const Icon(
                                      Icons.people_outline_rounded,
                                      size: 30,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    allClients.isEmpty
                                        ? l10n.noRegisteredEntities(pluralLower)
                                        : l10n.noSearchResultsFor(_searchQuery),
                                    style: theme.textTheme.titleMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l10n.addEntityPrompt(singularLower),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (allClients.isEmpty) ...[
                                    const SizedBox(height: 16),
                                    FilledButton.tonalIcon(
                                      onPressed: _addClientFromPicker,
                                      icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                      ),
                                      label: Text(
                                        l10n.newEntityTitle(singularLower),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      }

                      final totalItems =
                          filtered.length +
                          (matchingDeviceContacts.isEmpty
                              ? 0
                              : matchingDeviceContacts.length + 1);
                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          4,
                          horizontalPadding,
                          96 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: totalItems,
                        separatorBuilder: (_, int index) => SizedBox(
                          height: index + 1 < filtered.length
                              ? PixelShapes.groupedGap
                              : 10,
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          if (index >= filtered.length) {
                            final deviceIndex = index - filtered.length;
                            if (deviceIndex == 0) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                                child: Text(
                                  l10n.deviceContactsMatchesHeading,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            }
                            final contact =
                                matchingDeviceContacts[deviceIndex - 1];
                            return _DeviceContactSearchCard(
                              contact: contact,
                              noPhoneLabel: l10n.noPhone,
                              onTap: () async {
                                _searchFocusNode.unfocus();
                                await HapticFeedback.lightImpact();
                                final saved = await ref
                                    .read(clientsRepositoryProvider)
                                    .createOrUpdateClient(
                                      name: contact.displayName,
                                      rawPhone: contact.rawPhone,
                                      phoneE164: contact.phoneE164,
                                      googleContactId: contact.id,
                                    );
                                if (context.mounted) {
                                  await ClientDetailScreen.push(
                                    context,
                                    saved.id,
                                  );
                                }
                              },
                            );
                          }
                          final client = filtered[index];
                          final initial = client.name.isNotEmpty
                              ? client.name[0].toUpperCase()
                              : '?';
                          final hasNotes =
                              client.generalNotes != null &&
                              client.generalNotes!.isNotEmpty;
                          final itemRadius = PixelShapes.segmentedItemRadius(
                            index,
                            filtered.length,
                          );

                          return Material(
                            color: AppTheme.cardSurfaceColor(colorScheme),
                            borderRadius: itemRadius,
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              borderRadius: itemRadius,
                              onTap: () {
                                _searchFocusNode.unfocus();
                                HapticFeedback.lightImpact();
                                ClientDetailScreen.push(context, client.id);
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: colorScheme.primaryContainer,
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(15),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initial,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: colorScheme
                                                  .onPrimaryContainer,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            client.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            client.hasValidWhatsAppPhone
                                                ? PhoneSanitizer.formatForDisplay(
                                                    client.phoneE164,
                                                  )
                                                : l10n.noPhone,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          if (hasNotes) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              client.generalNotes!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              _StatPill(
                                                icon: Icons.event_outlined,
                                                label: l10n.appointmentsCount(
                                                  client.appointmentCount,
                                                ),
                                              ),
                                              _StatPill(
                                                icon: Icons.attach_file_rounded,
                                                label: l10n.attachmentsCount(
                                                  client.attachmentCount,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: HomeShellScreen.floatingNavBarExtraBottomInset(context),
        ),
        child: FloatingActionButton.extended(
          onPressed: _addClientFromPicker,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: Text(l10n.newEntityTitle(singularLower)),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: PixelShapes.pillBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _DeviceContactSearchCard extends StatelessWidget {
  const _DeviceContactSearchCard({
    required this.contact,
    required this.noPhoneLabel,
    required this.onTap,
  });

  final ContactEntity contact;
  final String noPhoneLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final initial = contact.displayName.isNotEmpty
        ? contact.displayName[0].toUpperCase()
        : '?';

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
          child: Text(initial),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                contact.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (contact.isGoogleAccount) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: PixelShapes.pillBorderRadius,
                ),
                child: Text(
                  'Google',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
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
              : noPhoneLabel,
        ),
        trailing: const Icon(Icons.person_add_alt_1_rounded),
        onTap: onTap,
      ),
    );
  }
}
