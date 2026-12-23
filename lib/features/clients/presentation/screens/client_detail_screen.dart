import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/country_code_picker_sheet.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/exports/presentation/export_report_sheet.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

/// Client/patient detail screen with general notes, Drive-synced files (photos
/// and PDFs), and full appointment history.
class ClientDetailScreen extends ConsumerStatefulWidget {
  const ClientDetailScreen({super.key, required this.clientId});

  final int clientId;

  static Future<void> push(BuildContext context, int clientId) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ClientDetailScreen(clientId: clientId),
      ),
    );
  }

  @override
  ConsumerState<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends ConsumerState<ClientDetailScreen> {
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _notesInitialized = false;
  bool _isSavingNotes = false;
  bool _isPickingAttachment = false;
  bool _isUploadingAttachment = false;
  bool _isSyncingDrive = false;
  int? _openingAttachmentId;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _syncNotesController(ClientEntity client) {
    if (_notesInitialized) {
      return;
    }
    _notesController.text = client.generalNotes ?? '';
    _notesInitialized = true;
  }

  Future<void> _saveNotes(ClientEntity client) async {
    final l10n = context.l10n;
    setState(() => _isSavingNotes = true);
    try {
      await ref
          .read(clientsRepositoryProvider)
          .updateGeneralNotes(client.id, _notesController.text);
      await HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.notesSavedMessage)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingNotes = false);
      }
    }
  }

  Future<void> _editClientDialog(
    ClientEntity client,
    String singularLabel,
  ) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: client.name);
    final initialPhone = client.rawPhone.isNotEmpty
        ? client.rawPhone
        : (client.phoneE164.isNotEmpty ? '+${client.phoneE164}' : '');
    final phoneController = TextEditingController(text: initialPhone);
    final formKey = GlobalKey<FormState>();

    final contactsState = ref.read(contactsControllerProvider);
    final allClients =
        ref.read(clientsListProvider).valueOrNull ?? const <ClientEntity>[];
    final clientPhoneKey = PhoneSanitizer.canonicalPhoneKey(client.phoneE164);
    final sharesPhoneWithOther =
        clientPhoneKey.isNotEmpty &&
        allClients.any(
          (ClientEntity other) =>
              other.id != client.id &&
              PhoneSanitizer.canonicalPhoneKey(other.phoneE164) ==
                  clientPhoneKey,
        );
    final hasDirectLink =
        client.googleContactId != null &&
        client.googleContactId!.trim().isNotEmpty;
    final matchedDeviceContact = client.phoneE164.trim().isNotEmpty
        ? ContactDuplicateFinder.findExactDeviceContactMatch(
            contactsState.allContacts,
            displayName: client.name,
            phoneE164: client.phoneE164,
          )
        : ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
            contactsState.allContacts,
            displayName: client.name,
          );
    var updateDeviceContact =
        hasDirectLink ||
        (!sharesPhoneWithOther && matchedDeviceContact != null);

    final fallbackCountry = contactsState.inferredDefaultCountry;
    var selectedCountry =
        PhoneSanitizer.detectCountryFromInput(
          client.phoneE164.isNotEmpty ? '+${client.phoneE164}' : initialPhone,
          currentCountry: fallbackCountry,
        ) ??
        fallbackCountry;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final dialCode = PhoneSanitizer.dialCodeFor(selectedCountry);
            final flag = PhoneSanitizer.flagEmojiFor(selectedCountry);

            return AlertDialog(
              title: Text(l10n.editEntityTitle(singularLabel)),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: l10n.nameFieldLabel,
                        ),
                        validator: (String? v) {
                          if (v == null || v.trim().isEmpty) {
                            return l10n.enterNameError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              final picked = await CountryCodePickerSheet.show(
                                dialogContext,
                                selectedCountry: selectedCountry,
                              );
                              if (picked != null) {
                                setDialogState(() => selectedCountry = picked);
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: PixelShapes.inputBorderRadius,
                              ),
                            ),
                            child: Text('$flag $dialCode'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: phoneController,
                              keyboardType: TextInputType.phone,
                              onChanged: (String value) {
                                final detected =
                                    PhoneSanitizer.detectCountryFromInput(
                                      value,
                                      currentCountry: selectedCountry,
                                    );
                                if (detected != null &&
                                    detected != selectedCountry) {
                                  setDialogState(
                                    () => selectedCountry = detected,
                                  );
                                }
                              },
                              decoration: InputDecoration(
                                labelText: l10n.whatsappPhoneOptionalFieldLabel,
                              ),
                              validator: (String? v) {
                                if (v == null || v.trim().isEmpty) {
                                  return null;
                                }
                                if (PhoneSanitizer.sanitizeToE164Digits(
                                      v,
                                      callerCountry: selectedCountry,
                                    ) ==
                                    null) {
                                  return l10n.invalidPhoneError;
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: updateDeviceContact,
                        onChanged: (bool value) {
                          setDialogState(() => updateDeviceContact = value);
                        },
                        title: Text(l10n.alsoUpdateContactsTitle),
                        subtitle: Text(
                          sharesPhoneWithOther && !hasDirectLink
                              ? l10n.sharedPhoneContactsNote
                              : l10n.alsoUpdateContactsSubtitle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );

    final newName = nameController.text.trim();
    final newRawPhone = phoneController.text.trim();
    nameController.dispose();
    phoneController.dispose();

    if (confirmed != true || !mounted) {
      return;
    }

    final e164 = newRawPhone.isEmpty
        ? ''
        : (PhoneSanitizer.sanitizeToE164Digits(
                newRawPhone,
                callerCountry: selectedCountry,
              ) ??
              '');
    await HapticFeedback.lightImpact();

    var resolvedGoogleContactId = client.googleContactId;
    String? contactsFeedback;
    if (updateDeviceContact) {
      try {
        final updatedDevice = await ref
            .read(contactsControllerProvider.notifier)
            .updateDeviceContact(
              contactId: client.googleContactId,
              previousName: client.name,
              previousPhoneE164: client.phoneE164,
              newDisplayName: newName,
              newRawPhone: newRawPhone,
              newPhoneE164: e164,
            );
        if (updatedDevice != null) {
          resolvedGoogleContactId = updatedDevice.id ?? resolvedGoogleContactId;
          contactsFeedback = l10n.contactUpdatedEverywhereMessage;
        } else {
          contactsFeedback = l10n.savedNudgeDeviceNotFoundMessage;
        }
      } on StateError {
        contactsFeedback = l10n.savedNudgeContactsDeniedMessage;
      } catch (_) {
        contactsFeedback = l10n.savedNudgeDeviceNotFoundMessage;
      }
    }

    await ref
        .read(clientsRepositoryProvider)
        .createOrUpdateClient(
          existingClientId: client.id,
          name: newName,
          rawPhone: newRawPhone,
          phoneE164: e164,
          googleContactId: resolvedGoogleContactId,
        );

    if (mounted && contactsFeedback != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(contactsFeedback)));
    }
  }

  Future<void> _confirmDeleteClient(
    ClientEntity client,
    String singularLabel,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.deleteEntityTitle(singularLabel)),
          content: Text(l10n.deleteEntityConfirmMessage(client.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }
    await HapticFeedback.lightImpact();
    await ref.read(clientsRepositoryProvider).deleteClient(client);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _attachImage(ClientEntity client, ImageSource source) async {
    if (_isPickingAttachment || _isUploadingAttachment) {
      return;
    }
    setState(() => _isPickingAttachment = true);
    XFile? picked;
    try {
      await HapticFeedback.lightImpact();
      picked = await _imagePicker.pickImage(source: source, imageQuality: 88);
    } finally {
      if (mounted) {
        setState(() => _isPickingAttachment = false);
      }
    }
    if (picked == null || !mounted) {
      return;
    }
    final name = p.basename(picked.path);
    final mime = name.toLowerCase().endsWith('.png')
        ? 'image/png'
        : 'image/jpeg';
    await _saveAttachmentFile(
      client: client,
      file: File(picked.path),
      fileName: name,
      mimeType: mime,
    );
  }

  Future<void> _attachDocument(ClientEntity client) async {
    if (_isPickingAttachment || _isUploadingAttachment) {
      return;
    }
    setState(() => _isPickingAttachment = true);
    List<PlatformFile> files = const <PlatformFile>[];
    try {
      await HapticFeedback.lightImpact();
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingAttachment = false);
      }
    }
    final selected = files.firstOrNull;
    final path = selected?.path;
    if (selected == null || path == null || !mounted) {
      return;
    }

    final fileName = selected.name;
    final lower = fileName.toLowerCase();
    final mime = switch (p.extension(lower)) {
      '.pdf' => 'application/pdf',
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    await _saveAttachmentFile(
      client: client,
      file: File(path),
      fileName: fileName,
      mimeType: mime,
    );
  }

  Future<void> _saveAttachmentFile({
    required ClientEntity client,
    required File file,
    required String fileName,
    required String mimeType,
  }) async {
    final l10n = context.l10n;
    setState(() => _isUploadingAttachment = true);
    try {
      final result = await ref
          .read(clientsRepositoryProvider)
          .addAttachment(
            client: client,
            sourceFile: file,
            originalFileName: fileName,
            mimeType: mimeType,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.warning ??
                l10n.attachmentSavedMessage(result.attachment.fileName),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.attachmentAttachError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingAttachment = false);
      }
    }
  }

  Future<void> _syncDriveFolder(ClientEntity client) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    setState(() => _isSyncingDrive = true);
    try {
      final count = await ref
          .read(clientsRepositoryProvider)
          .syncDriveForClient(client);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? l10n.driveFilesSyncedMessage(count)
                : l10n.driveAlreadyUpToDateMessage,
          ),
        ),
      );
    } on DriveSyncUnavailableException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveFolderSyncError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingDrive = false);
      }
    }
  }

  Future<void> _openDriveFolder(ClientEntity client) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    try {
      final folderId = await ref
          .read(clientsRepositoryProvider)
          .ensureDriveFolderForClient(client);
      final uri = Uri.https('drive.google.com', '/drive/folders/$folderId');
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveOpenFolderError)));
      }
    } on DriveSyncUnavailableException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveOpenFolderError)));
      }
    }
  }

  Future<void> _openAttachment(ClientAttachmentEntity attachment) async {
    if (_openingAttachmentId != null) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _openingAttachmentId = attachment.id);
    await HapticFeedback.lightImpact();
    try {
      final file = await ref
          .read(clientsRepositoryProvider)
          .ensureLocalAttachmentFile(attachment);
      if (!mounted) {
        return;
      }
      if (attachment.isImage) {
        if (_openingAttachmentId == attachment.id) {
          setState(() => _openingAttachmentId = null);
        }
        await showDialog<void>(
          context: context,
          builder: (BuildContext dialogContext) {
            return Dialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(title: Text(attachment.fileName)),
                body: SafeArea(
                  child: Center(
                    child: InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 4,
                      child: Image.file(file),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      } else {
        final effectiveMime =
            GoogleDriveFilesDatasourceImpl.isExportableGoogleDocMime(
              attachment.mimeType,
            )
            ? 'application/pdf'
            : attachment.mimeType;
        final result = await OpenFilex.open(file.path, type: effectiveMime);
        if (result.type != ResultType.done && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.cannotOpenFileMessage(result.message))),
          );
        }
      }
    } on DriveSyncUnavailableException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.attachmentOpenError)));
      }
    } finally {
      if (mounted && _openingAttachmentId == attachment.id) {
        setState(() => _openingAttachmentId = null);
      }
    }
  }

  Future<void> _deleteAttachment(ClientAttachmentEntity attachment) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.deleteFileTitle),
          content: Text(l10n.deleteFileConfirmMessage(attachment.fileName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await HapticFeedback.lightImpact();
    await ref.read(clientsRepositoryProvider).deleteAttachment(attachment);
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) {
      return '';
    }
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    final singularLabel =
        prefs?.clientLabelSingular ?? AppConstants.defaultClientLabelSingular;
    final singularLower = singularLabel.toLowerCase();
    final clientAsync = ref.watch(clientDetailProvider(widget.clientId));
    final appointmentsAsync = ref.watch(
      clientAppointmentsProvider(widget.clientId),
    );
    final attachmentsAsync = ref.watch(
      clientAttachmentsProvider(widget.clientId),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.clientProfileTitle(singularLower)),
        actions: [
          if (clientAsync.valueOrNull != null) ...[
            IconButton(
              tooltip: l10n.exportClientHistoryTooltip,
              onPressed: () {
                final client = clientAsync.valueOrNull!;
                final appts =
                    appointmentsAsync.valueOrNull ??
                    const <AppointmentEntity>[];
                HapticFeedback.lightImpact();
                ExportReportSheet.show(
                  context,
                  fileSlug: 'cliente-${client.name}',
                  reportTitle: client.name,
                  reportSubtitle: l10n.appointmentHistoryTitle(appts.length),
                  appointments: appts,
                  preferences:
                      prefs ??
                      AppPreferencesEntity(
                        updatedAt: DateTime.fromMillisecondsSinceEpoch(
                          0,
                          isUtc: true,
                        ),
                      ),
                  client: client,
                );
              },
              icon: const Icon(Icons.file_download_outlined),
            ),
            IconButton(
              tooltip: l10n.edit,
              onPressed: () =>
                  _editClientDialog(clientAsync.valueOrNull!, singularLabel),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: () =>
                  _confirmDeleteClient(clientAsync.valueOrNull!, singularLabel),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colorScheme.error,
              ),
            ),
          ],
        ],
      ),
      body: clientAsync.when(
        loading: () => const Center(child: ExpressiveWavyCircularIndicator()),
        error: (_, __) => Center(child: Text(l10n.profileLoadError)),
        data: (ClientEntity? client) {
          if (client == null) {
            return Center(child: Text(l10n.contactNotFound));
          }
          _syncNotesController(client);

          final appointments =
              appointmentsAsync.valueOrNull ?? const <AppointmentEntity>[];
          final attachments =
              attachmentsAsync.valueOrNull ?? const <ClientAttachmentEntity>[];

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: colorScheme.primaryContainer,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            child: Text(
                              client.name.isNotEmpty
                                  ? client.name[0].toUpperCase()
                                  : '?',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  client.name,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  client.hasValidWhatsAppPhone
                                      ? PhoneSanitizer.formatForDisplay(
                                          client.phoneE164,
                                        )
                                      : l10n.noPhoneRegistered,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              AppointmentFormSheet.show(
                                context,
                                initialDate: DateFormatters.startOfDay(
                                  DateTime.now(),
                                ),
                                initialContact: ContactEntity(
                                  id: client.googleContactId,
                                  clientId: client.id,
                                  clientSyncId: client.syncId,
                                  displayName: client.name,
                                  rawPhone: client.rawPhone,
                                  phoneE164: client.phoneE164,
                                  isGoogleAccount:
                                      client.googleContactId != null,
                                ),
                              );
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(l10n.scheduleAppointmentAction),
                          ),
                          if (client.hasValidWhatsAppPhone)
                            OutlinedButton.icon(
                              onPressed: () async {
                                HapticFeedback.lightImpact();
                                await SendMessageTemplateSheet.showForClient(
                                  context,
                                  clientName: client.name,
                                  phoneE164: client.phoneE164,
                                );
                              },
                              icon: const Icon(Icons.chat_outlined, size: 18),
                              label: Text(l10n.whatsappAction),
                            )
                          else
                            OutlinedButton.icon(
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                NormalizeContactPhoneDialog.show(
                                  context,
                                  clientId: client.id,
                                  clientName: client.name,
                                  clientGoogleContactId: client.googleContactId,
                                  initialRawPhone: client.rawPhone,
                                  initialPhoneE164: client.phoneE164,
                                );
                              },
                              icon: const Icon(Icons.add_call, size: 18),
                              label: Text(l10n.addPhoneAction),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.generalNotesTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesController,
                        maxLines: 4,
                        minLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: l10n.notesPlaceholder(singularLower),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          onPressed: _isSavingNotes
                              ? null
                              : () => _saveNotes(client),
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(l10n.saveNotesButton),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.attachedFilesTitle(attachments.length),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (_isUploadingAttachment ||
                              _isSyncingDrive ||
                              _openingAttachmentId != null)
                            const ExpressiveWavyCircularIndicator.compact(
                              size: 18,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.attachedFilesSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.driveFolderPathLabel(
                          '${AppConstants.driveFolderName} / '
                          '${prefs?.clientLabelPlural ?? AppConstants.defaultClientLabelPlural} / '
                          '${GoogleDriveFilesDatasourceImpl.sanitizeFolderName(client.name)}',
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed:
                                (_isPickingAttachment || _isUploadingAttachment)
                                ? null
                                : () =>
                                      _attachImage(client, ImageSource.camera),
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.cameraButton),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                (_isPickingAttachment || _isUploadingAttachment)
                                ? null
                                : () =>
                                      _attachImage(client, ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.galleryButton),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                (_isPickingAttachment || _isUploadingAttachment)
                                ? null
                                : () => _attachDocument(client),
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.pdfFileButton),
                          ),
                          OutlinedButton.icon(
                            onPressed: _isSyncingDrive
                                ? null
                                : () => _syncDriveFolder(client),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: Text(l10n.syncDriveFolderButton),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openDriveFolder(client),
                            icon: const Icon(
                              Icons.folder_open_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.openDriveFolderButton),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (attachments.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: PixelShapes.inputBorderRadius,
                          ),
                          child: Text(
                            l10n.noAttachmentsYet,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        Column(
                          children: attachments
                              .map((ClientAttachmentEntity att) {
                                final sizeText = _formatSize(att.sizeBytes);
                                final subtitleParts = <String>[
                                  if (sizeText.isNotEmpty) sizeText,
                                  DateFormatters.formatCompactDateTime(
                                    att.createdAt,
                                  ),
                                  if (att.isSyncedToDrive)
                                    l10n.inDriveBadge
                                  else
                                    l10n.pendingDriveBadge,
                                ];
                                final isOpening =
                                    _openingAttachmentId == att.id;
                                final isAnyOpening =
                                    _openingAttachmentId != null;
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: att.isPdf
                                        ? colorScheme.errorContainer
                                        : colorScheme.secondaryContainer,
                                    foregroundColor: att.isPdf
                                        ? colorScheme.onErrorContainer
                                        : colorScheme.onSecondaryContainer,
                                    child: Icon(
                                      att.isPdf
                                          ? Icons.picture_as_pdf_rounded
                                          : (att.isImage
                                                ? Icons.image_outlined
                                                : Icons
                                                      .insert_drive_file_outlined),
                                    ),
                                  ),
                                  title: Text(
                                    att.fileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    isOpening
                                        ? l10n.openingAttachmentSubtitle
                                        : subtitleParts.join(' · '),
                                    style: isOpening
                                        ? theme.textTheme.bodySmall?.copyWith(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          )
                                        : null,
                                  ),
                                  onTap: isAnyOpening
                                      ? null
                                      : () => _openAttachment(att),
                                  trailing: isOpening
                                      ? SizedBox(
                                          key: ValueKey<String>(
                                            'attachment_opening_indicator_${att.id}',
                                          ),
                                          width: 48,
                                          height: 48,
                                          child: const Center(
                                            child:
                                                ExpressiveWavyCircularIndicator.compact(
                                                  size: 22,
                                                ),
                                          ),
                                        )
                                      : IconButton(
                                          tooltip: l10n.deleteFileTooltip,
                                          onPressed: isAnyOpening
                                              ? null
                                              : () => _deleteAttachment(att),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            color: colorScheme.error,
                                          ),
                                        ),
                                );
                              })
                              .toList(growable: false),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.appointmentHistoryTitle(appointments.length),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (appointments.isEmpty)
                        Text(
                          l10n.noAppointmentsRecordedYet,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        )
                      else
                        Column(
                          children: appointments
                              .map((AppointmentEntity appt) {
                                final worker =
                                    (prefs != null && prefs.isMultiWorkerActive)
                                    ? prefs.workerById(appt.workerId)
                                    : null;
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    appt.reminderSent
                                        ? Icons.done_all_rounded
                                        : Icons.event_note_outlined,
                                    color: worker != null
                                        ? Color(worker.colorValue)
                                        : (appt.reminderSent
                                              ? colorScheme.tertiary
                                              : colorScheme.primary),
                                  ),
                                  title: Text(appt.title),
                                  subtitle: Text(
                                    worker != null
                                        ? '${DateFormatters.formatShortDate(appt.startTime)} · '
                                              '${DateFormatters.formatTimeRange(appt.startTime, appt.endTime)} · '
                                              '${worker.name}'
                                        : '${DateFormatters.formatShortDate(appt.startTime)} · '
                                              '${DateFormatters.formatTimeRange(appt.startTime, appt.endTime)}',
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => AppointmentFormSheet.show(
                                    context,
                                    initialDate: DateFormatters.startOfDay(
                                      appt.startTime,
                                    ),
                                    existing: appt,
                                  ),
                                );
                              })
                              .toList(growable: false),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
