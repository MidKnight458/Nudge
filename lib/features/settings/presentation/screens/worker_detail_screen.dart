import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/domain/worker_attachment_entity.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

/// Worker/agent detail screen with notes, organized Google Drive files,
/// and quick profile editing.
class WorkerDetailScreen extends ConsumerStatefulWidget {
  const WorkerDetailScreen({super.key, required this.workerId});

  final String workerId;

  static Future<void> push(BuildContext context, String workerId) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => WorkerDetailScreen(workerId: workerId),
      ),
    );
  }

  @override
  ConsumerState<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends ConsumerState<WorkerDetailScreen> {
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  String? _lastSyncedNotes;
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

  void _syncNotesIfNeeded(WorkerProfile worker) {
    if (_lastSyncedNotes == worker.notes) {
      return;
    }
    if (_lastSyncedNotes == null || _notesController.text == _lastSyncedNotes) {
      _notesController.text = worker.notes;
    }
    _lastSyncedNotes = worker.notes;
  }

  Future<void> _saveNotes(
    AppPreferencesEntity prefs,
    WorkerProfile worker,
  ) async {
    final l10n = context.l10n;
    final cleanNotes = _notesController.text.trim();
    setState(() => _isSavingNotes = true);
    try {
      final updated = prefs.workers
          .map(
            (WorkerProfile w) =>
                w.id == worker.id ? w.copyWith(notes: cleanNotes) : w,
          )
          .toList(growable: false);
      await ref
          .read(settingsRepositoryProvider)
          .saveMultiWorkerSettings(
            enabled: prefs.multiWorkerEnabled,
            workers: updated,
          );
      _lastSyncedNotes = cleanNotes;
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

  Future<void> _editWorkerDialog(
    AppPreferencesEntity prefs,
    WorkerProfile worker,
  ) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: worker.name);
    var selectedColorId = worker.colorId;

    final saved = await showDialog<WorkerProfile>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final theme = Theme.of(context);
            final selectedOption = WorkerColorPalette.byColorId(
              selectedColorId,
            );
            return AlertDialog(
              title: Text(l10n.editWorkerDialogTitle),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.workerNameFieldLabel,
                        hintText: l10n.workerNameFieldHint,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.workerColorPickerTitle,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.workerColorName(selectedOption),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Color(selectedOption.colorValue),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: WorkerColorPalette.options
                          .map((WorkerColorOption option) {
                            final selected = option.colorId == selectedColorId;
                            return Semantics(
                              label: l10n.workerColorName(option),
                              selected: selected,
                              button: true,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setDialogState(
                                    () => selectedColorId = option.colorId,
                                  );
                                },
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: AnimatedContainer(
                                      duration: ExpressiveMotion.duration(
                                        dialogContext,
                                        const Duration(milliseconds: 160),
                                      ),
                                      curve: ExpressiveMotion.curve(
                                        dialogContext,
                                      ),
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(option.colorValue),
                                        border: Border.all(
                                          color: selected
                                              ? theme.colorScheme.onSurface
                                              : Colors.transparent,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: selected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 18,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(growable: false),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () {
                    final trimmed = nameController.text.trim();
                    if (trimmed.isEmpty) {
                      return;
                    }
                    Navigator.of(dialogContext).pop(
                      worker.copyWith(name: trimmed, colorId: selectedColorId),
                    );
                  },
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    if (saved == null) {
      return;
    }

    final updated = prefs.workers
        .map((WorkerProfile item) => item.id == saved.id ? saved : item)
        .toList(growable: false);
    await HapticFeedback.lightImpact();
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(
          enabled: prefs.multiWorkerEnabled,
          workers: updated,
        );
  }

  Future<void> _attachImage(WorkerProfile worker, ImageSource source) async {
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
      worker: worker,
      file: File(picked.path),
      fileName: name,
      mimeType: mime,
    );
  }

  Future<void> _attachDocument(WorkerProfile worker) async {
    if (_isPickingAttachment || _isUploadingAttachment) {
      return;
    }
    setState(() => _isPickingAttachment = true);
    List<PlatformFile> files = const <PlatformFile>[];
    try {
      await HapticFeedback.lightImpact();
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>[
          'pdf',
          'jpg',
          'jpeg',
          'png',
          'webp',
          'doc',
          'docx',
        ],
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

    final name = selected.name;
    final lower = name.toLowerCase();
    final mime = switch (p.extension(lower)) {
      '.pdf' => 'application/pdf',
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.jpg' || '.jpeg' => 'image/jpeg',
      _ => 'application/octet-stream',
    };
    await _saveAttachmentFile(
      worker: worker,
      file: File(path),
      fileName: name,
      mimeType: mime,
    );
  }

  Future<void> _saveAttachmentFile({
    required WorkerProfile worker,
    required File file,
    required String fileName,
    required String mimeType,
  }) async {
    final l10n = context.l10n;
    setState(() => _isUploadingAttachment = true);
    try {
      final result = await ref
          .read(workerAttachmentsRepositoryProvider)
          .addAttachment(
            worker: worker,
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

  Future<void> _syncDriveFolder(WorkerProfile worker) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    setState(() => _isSyncingDrive = true);
    try {
      final count = await ref
          .read(workerAttachmentsRepositoryProvider)
          .syncDriveForWorker(worker);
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

  Future<void> _openDriveFolder(WorkerProfile worker) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    try {
      final folderId = await ref
          .read(workerAttachmentsRepositoryProvider)
          .ensureDriveFolderForWorker(worker);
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

  Future<void> _openAttachment(WorkerAttachmentEntity attachment) async {
    if (_openingAttachmentId != null) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _openingAttachmentId = attachment.id);
    await HapticFeedback.lightImpact();
    try {
      final file = await ref
          .read(workerAttachmentsRepositoryProvider)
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

  Future<void> _deleteAttachment(WorkerAttachmentEntity attachment) async {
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
    await ref
        .read(workerAttachmentsRepositoryProvider)
        .deleteAttachment(attachment);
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
    final prefsAsync = ref.watch(appPreferencesProvider);
    final prefs =
        prefsAsync.valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final worker = prefs.workerById(widget.workerId);
    final attachments =
        ref.watch(workerAttachmentsProvider(widget.workerId)).valueOrNull ??
        const <WorkerAttachmentEntity>[];

    if (worker != null) {
      _syncNotesIfNeeded(worker);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.workerProfileTitle),
        actions: [
          if (worker != null)
            IconButton(
              tooltip: l10n.edit,
              onPressed: () => _editWorkerDialog(prefs, worker),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: prefsAsync.isLoading && worker == null
          ? const Center(child: ExpressiveWavyCircularIndicator())
          : (worker == null
                ? Center(child: Text(l10n.workerNotFoundMessage))
                : ListView(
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
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 26,
                                backgroundColor: Color(worker.colorValue),
                                foregroundColor: Colors.white,
                                child: Text(
                                  worker.name.isNotEmpty
                                      ? worker.name[0].toUpperCase()
                                      : 'A',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      worker.name,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l10n.workerColorName(
                                        WorkerColorPalette.byColorId(
                                          worker.colorId,
                                        ),
                                      ),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: Color(worker.colorValue),
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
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
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  hintText: l10n.workerNotesPlaceholder(
                                    worker.name,
                                  ),
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonalIcon(
                                  onPressed: _isSavingNotes
                                      ? null
                                      : () => _saveNotes(prefs, worker),
                                  icon: const Icon(
                                    Icons.save_outlined,
                                    size: 18,
                                  ),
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
                                      l10n.attachedFilesTitle(
                                        attachments.length,
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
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
                                  '${AppConstants.driveFolderName} / ${l10n.workerFolderLabel} / '
                                  '${GoogleDriveFilesDatasourceImpl.sanitizeFolderName(worker.name)}',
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
                                        (_isPickingAttachment ||
                                            _isUploadingAttachment)
                                        ? null
                                        : () => _attachImage(
                                            worker,
                                            ImageSource.camera,
                                          ),
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 18,
                                    ),
                                    label: Text(l10n.cameraButton),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed:
                                        (_isPickingAttachment ||
                                            _isUploadingAttachment)
                                        ? null
                                        : () => _attachImage(
                                            worker,
                                            ImageSource.gallery,
                                          ),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                    ),
                                    label: Text(l10n.galleryButton),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed:
                                        (_isPickingAttachment ||
                                            _isUploadingAttachment)
                                        ? null
                                        : () => _attachDocument(worker),
                                    icon: const Icon(
                                      Icons.picture_as_pdf_outlined,
                                      size: 18,
                                    ),
                                    label: Text(l10n.pdfFileButton),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _isSyncingDrive
                                        ? null
                                        : () => _syncDriveFolder(worker),
                                    icon: const Icon(
                                      Icons.sync_rounded,
                                      size: 18,
                                    ),
                                    label: Text(l10n.syncDriveFolderButton),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _openDriveFolder(worker),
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
                                      .map((WorkerAttachmentEntity att) {
                                        final sizeText = _formatSize(
                                          att.sizeBytes,
                                        );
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
                                                : colorScheme
                                                      .secondaryContainer,
                                            foregroundColor: att.isPdf
                                                ? colorScheme.onErrorContainer
                                                : colorScheme
                                                      .onSecondaryContainer,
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
                                                ? theme.textTheme.bodySmall
                                                      ?.copyWith(
                                                        color:
                                                            colorScheme.primary,
                                                        fontWeight:
                                                            FontWeight.w600,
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
                                                  tooltip:
                                                      l10n.deleteFileTooltip,
                                                  onPressed: isAnyOpening
                                                      ? null
                                                      : () => _deleteAttachment(
                                                          att,
                                                        ),
                                                  icon: Icon(
                                                    Icons
                                                        .delete_outline_rounded,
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
                    ],
                  )),
    );
  }
}
