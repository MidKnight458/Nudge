import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';

/// Modal bottom sheet showing exact duplicate entries across the Nudge
/// directory and device/Google Contacts with safe merge/cleanup actions.
class DuplicatesReviewSheet extends ConsumerStatefulWidget {
  const DuplicatesReviewSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showExpressiveGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      wrapInContainer: false,
      builder: (_) => const DuplicatesReviewSheet(),
    );
  }

  @override
  ConsumerState<DuplicatesReviewSheet> createState() =>
      _DuplicatesReviewSheetState();
}

class _DuplicatesReviewSheetState extends ConsumerState<DuplicatesReviewSheet> {
  bool _isBusy = false;

  Future<bool> _confirmAction(String message) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.confirmCleanDuplicatesTitle),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.cleanAction),
            ),
          ],
        );
      },
    );
    return confirmed == true && mounted;
  }

  Future<void> _mergeClientGroup(DuplicateClientGroup group) async {
    final l10n = context.l10n;
    if (_isBusy) {
      return;
    }
    final ok = await _confirmAction(
      l10n.confirmMergeClientMessage(
        group.recommendedKeep.name,
        group.duplicatesToRemove.length,
      ),
    );
    if (!ok) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      await ref
          .read(clientsRepositoryProvider)
          .mergeDuplicateClients(
            keepClientId: group.recommendedKeep.id,
            duplicateClientIds: group.duplicatesToRemove
                .map((ClientEntity c) => c.id)
                .toList(growable: false),
          );
      await HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.duplicatesCleanedMessage(1))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.duplicatesCleanError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _cleanDeviceGroup(DuplicateContactGroup group) async {
    final l10n = context.l10n;
    if (_isBusy) {
      return;
    }
    final ok = await _confirmAction(
      l10n.confirmDeleteContactCopyMessage(
        group.recommendedKeep.displayName,
        group.duplicatesToRemove.length,
      ),
    );
    if (!ok) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      await _deleteDeviceGroupInternal(group);
      await HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.duplicatesCleanedMessage(1))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.duplicatesCleanError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _deleteDeviceGroupInternal(DuplicateContactGroup group) async {
    final idsToDelete = group.duplicatesToRemove
        .map((c) => c.id?.trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (idsToDelete.isEmpty) {
      return;
    }
    await ref
        .read(contactsControllerProvider.notifier)
        .deleteDeviceContacts(idsToDelete);

    final keptId = group.recommendedKeep.id?.trim();
    if (keptId != null && keptId.isNotEmpty) {
      final clientsRepo = ref.read(clientsRepositoryProvider);
      for (final deletedId in idsToDelete) {
        await clientsRepo.relinkGoogleContactId(
          deletedContactId: deletedId,
          keptContactId: keptId,
        );
      }
    }
  }

  Future<void> _cleanAll(
    List<DuplicateClientGroup> clientGroups,
    List<DuplicateContactGroup> deviceGroups,
  ) async {
    final l10n = context.l10n;
    final total = clientGroups.length + deviceGroups.length;
    if (_isBusy || total == 0) {
      return;
    }
    final ok = await _confirmAction(l10n.confirmCleanAllMessage(total));
    if (!ok) {
      return;
    }

    setState(() => _isBusy = true);
    var cleaned = 0;
    try {
      final clientsRepo = ref.read(clientsRepositoryProvider);
      for (final group in clientGroups) {
        await clientsRepo.mergeDuplicateClients(
          keepClientId: group.recommendedKeep.id,
          duplicateClientIds: group.duplicatesToRemove
              .map((ClientEntity c) => c.id)
              .toList(growable: false),
        );
        cleaned++;
      }
      for (final group in deviceGroups) {
        await _deleteDeviceGroupInternal(group);
        cleaned++;
      }
      await HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.duplicatesCleanedMessage(cleaned))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.duplicatesCleanError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final clients =
        ref.watch(clientsListProvider).valueOrNull ?? const <ClientEntity>[];
    final contactsState = ref.watch(contactsControllerProvider);

    final linkedContactIds = <String>{
      for (final c in clients)
        if (c.googleContactId != null && c.googleContactId!.trim().isNotEmpty)
          c.googleContactId!.trim(),
    };
    final clientGroups = ContactDuplicateFinder.findDuplicateClients(clients);
    final deviceGroups = ContactDuplicateFinder.findDuplicateDeviceContacts(
      contactsState.allContacts,
      linkedContactIds: linkedContactIds,
    );
    final totalGroups = clientGroups.length + deviceGroups.length;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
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
                  padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.duplicatesSheetTitle,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          if (totalGroups > 0)
                            FilledButton.tonalIcon(
                              onPressed: _isBusy
                                  ? null
                                  : () => _cleanAll(clientGroups, deviceGroups),
                              icon: _isBusy
                                  ? const ExpressiveWavyCircularIndicator.compact(
                                      size: 18,
                                    )
                                  : const Icon(
                                      Icons.cleaning_services_outlined,
                                    ),
                              label: Text(l10n.cleanAllButton),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.duplicatesSheetSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: totalGroups == 0
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: colorScheme.primaryContainer,
                                  foregroundColor:
                                      colorScheme.onPrimaryContainer,
                                  child: const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  l10n.noDuplicatesFoundTitle,
                                  style: theme.textTheme.titleMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  l10n.noDuplicatesFoundSubtitle,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          children: [
                            if (clientGroups.isNotEmpty) ...[
                              _SectionHeader(label: l10n.directorySectionLabel),
                              for (final group in clientGroups) ...[
                                _DuplicateGroupCard(
                                  title: group.recommendedKeep.name,
                                  phoneLabel: PhoneSanitizer.formatForDisplay(
                                    group.recommendedKeep.phoneE164,
                                  ),
                                  subtitle:
                                      '${l10n.appointmentsCount(group.recommendedKeep.appointmentCount)} · ${l10n.attachmentsCount(group.recommendedKeep.attachmentCount)}',
                                  copiesCount: group.duplicatesToRemove.length,
                                  keepLabel: l10n.keepContactLabel,
                                  copiesLabel: l10n.copiesToRemoveLabel(
                                    group.duplicatesToRemove.length,
                                  ),
                                  actionLabel: l10n.mergeAction,
                                  actionIcon: Icons.merge_type_rounded,
                                  onAction: _isBusy
                                      ? null
                                      : () => _mergeClientGroup(group),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                            if (deviceGroups.isNotEmpty) ...[
                              if (clientGroups.isNotEmpty)
                                const SizedBox(height: 6),
                              _SectionHeader(
                                label: l10n.deviceContactsSectionLabel,
                              ),
                              for (final group in deviceGroups) ...[
                                _DuplicateGroupCard(
                                  title: group.recommendedKeep.displayName,
                                  phoneLabel: PhoneSanitizer.formatForDisplay(
                                    group.recommendedKeep.phoneE164,
                                  ),
                                  subtitle:
                                      group.recommendedKeep.accountName ??
                                      (group.recommendedKeep.isGoogleAccount
                                          ? 'Google'
                                          : null),
                                  copiesCount: group.duplicatesToRemove.length,
                                  keepLabel: l10n.keepContactLabel,
                                  copiesLabel: l10n.copiesToRemoveLabel(
                                    group.duplicatesToRemove.length,
                                  ),
                                  actionLabel: l10n.cleanAction,
                                  actionIcon: Icons.delete_sweep_outlined,
                                  onAction: _isBusy
                                      ? null
                                      : () => _cleanDeviceGroup(group),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DuplicateGroupCard extends StatelessWidget {
  const _DuplicateGroupCard({
    required this.title,
    required this.phoneLabel,
    required this.subtitle,
    required this.copiesCount,
    required this.keepLabel,
    required this.copiesLabel,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  final String title;
  final String phoneLabel;
  final String? subtitle;
  final int copiesCount;
  final String keepLabel;
  final String copiesLabel;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: Text(title.isNotEmpty ? title[0].toUpperCase() : '?'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: PixelShapes.pillBorderRadius,
                        ),
                        child: Text(
                          keepLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    phoneLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    copiesLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 18),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
