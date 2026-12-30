import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';

/// Full multi-template manager allowing users to browse built-in and custom
/// WhatsApp templates, choose the default template, duplicate, edit, restore,
/// create, and delete custom templates.
class TemplateEditorSheet extends ConsumerStatefulWidget {
  const TemplateEditorSheet({super.key, this.initialTemplateId});

  final String? initialTemplateId;

  static Future<void> show(BuildContext context, {String? initialTemplateId}) {
    return showExpressiveGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      wrapInContainer: false,
      builder: (_) => TemplateEditorSheet(initialTemplateId: initialTemplateId),
    );
  }

  @override
  ConsumerState<TemplateEditorSheet> createState() =>
      _TemplateEditorSheetState();
}

class _TemplateEditorSheetState extends ConsumerState<TemplateEditorSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool _isEditing = false;
  bool _isCreating = false;
  String? _editingTemplateId;
  bool _isDefaultFlag = false;
  bool _isSaving = false;
  bool _openedInitial = false;

  @override
  void dispose() {
    _nameController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  String _localizedBuiltInName(
    AppLocalizations l10n,
    ReminderTemplateEntity t,
  ) {
    if (!t.isBuiltIn) {
      return t.name;
    }
    return switch (t.id) {
      AppConstants.tomorrowTemplateId => l10n.builtInTemplateNameTomorrow,
      AppConstants.confirmationTemplateId =>
        l10n.builtInTemplateNameConfirmation,
      AppConstants.rescheduleTemplateId => l10n.builtInTemplateNameReschedule,
      AppConstants.followUpTemplateId => l10n.builtInTemplateNameFollowUp,
      AppConstants.thanksTemplateId => l10n.builtInTemplateNameThanks,
      AppConstants.cancellationPolicyTemplateId =>
        l10n.builtInTemplateNameCancellation,
      _ => t.name,
    };
  }

  void _startEdit(ReminderTemplateEntity tpl) {
    HapticFeedback.lightImpact();
    setState(() {
      _isEditing = true;
      _isCreating = false;
      _editingTemplateId = tpl.id;
      _nameController.text = tpl.name;
      _bodyController.text = tpl.body;
      _isDefaultFlag = tpl.isDefault;
    });
  }

  void _startCreate() {
    HapticFeedback.lightImpact();
    setState(() {
      _isEditing = true;
      _isCreating = true;
      _editingTemplateId = null;
      _nameController.clear();
      _bodyController.text = 'Hola {cliente}, ';
      _isDefaultFlag = false;
    });
  }

  void _exitEditor() {
    setState(() {
      _isEditing = false;
      _isCreating = false;
      _editingTemplateId = null;
    });
  }

  void _insertPlaceholder(String variable) {
    HapticFeedback.lightImpact();
    final text = _bodyController.text;
    final selection = _bodyController.selection;
    if (!selection.isValid) {
      _bodyController.text = '$text$variable';
      _bodyController.selection = TextSelection.collapsed(
        offset: _bodyController.text.length,
      );
      setState(() {});
      return;
    }
    final updated = text.replaceRange(selection.start, selection.end, variable);
    _bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(
        offset: selection.start + variable.length,
      ),
    );
    setState(() {});
  }

  Future<void> _restoreBuiltIn(AppLocalizations l10n) async {
    final id = _editingTemplateId;
    if (id == null || !ReminderTemplateEngine.isBuiltInId(id)) {
      return;
    }
    await HapticFeedback.lightImpact();
    setState(() {
      _nameController.text = ReminderTemplateEngine.defaultNameFor(id);
      _bodyController.text = ReminderTemplateEngine.defaultBodyFor(id);
    });
  }

  Future<void> _save(AppLocalizations l10n) async {
    final name = _nameController.text.trim();
    final body = _bodyController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.templateNameRequiredError)));
      return;
    }
    if (body.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.writeTemplateError)));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(reminderTemplatesRepositoryProvider);
      if (_isCreating) {
        await repo.createTemplate(
          name: name,
          body: body,
          isDefault: _isDefaultFlag,
        );
      } else if (_editingTemplateId != null) {
        await repo.saveTemplate(
          templateId: _editingTemplateId!,
          name: name,
          body: body,
          isDefault: _isDefaultFlag ? true : null,
        );
      }
      await HapticFeedback.lightImpact();
      if (mounted) {
        _exitEditor();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.templateSavedMessage)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _setDefault(
    AppLocalizations l10n,
    ReminderTemplateEntity tpl,
  ) async {
    await HapticFeedback.lightImpact();
    await ref
        .read(reminderTemplatesRepositoryProvider)
        .setDefaultTemplate(tpl.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.templateDefaultUpdatedMessage)),
      );
    }
  }

  Future<void> _duplicate(
    AppLocalizations l10n,
    ReminderTemplateEntity tpl,
  ) async {
    await HapticFeedback.lightImpact();
    final suffix = l10n.isEnglish ? 'copy' : 'copia';
    await ref
        .read(reminderTemplatesRepositoryProvider)
        .duplicateTemplate(tpl, copySuffix: suffix);
  }

  Future<void> _confirmDelete(
    AppLocalizations l10n,
    ReminderTemplateEntity tpl,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.deleteTemplateTitle),
          content: Text(l10n.deleteTemplateConfirm(tpl.name)),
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
    await ref.read(reminderTemplatesRepositoryProvider).deleteTemplate(tpl.id);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.templateDeletedMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final templatesAsync = ref.watch(reminderTemplatesProvider);
    final templates =
        templatesAsync.valueOrNull ?? const <ReminderTemplateEntity>[];

    if (!_openedInitial &&
        widget.initialTemplateId != null &&
        templates.isNotEmpty) {
      final target = templates
          .where((t) => t.id == widget.initialTemplateId)
          .firstOrNull;
      if (target != null) {
        _openedInitial = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _startEdit(target);
          }
        });
      }
    }

    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: _isEditing ? 0.85 : 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (BuildContext context, ScrollController scrollController) {
          return ExpressiveGlassSheetContainer(
            expand: true,
            child: SafeArea(
              top: false,
              child: _isEditing
                  ? _buildEditorView(l10n, theme, colorScheme, scrollController)
                  : _buildListView(
                      l10n,
                      theme,
                      colorScheme,
                      templatesAsync,
                      templates,
                      scrollController,
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    AsyncValue<List<ReminderTemplateEntity>> templatesAsync,
    List<ReminderTemplateEntity> templates,
    ScrollController scrollController,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.templatesTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.templatesSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _startCreate,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: templatesAsync.when(
            loading: () =>
                const Center(child: ExpressiveWavyCircularIndicator()),
            error: (_, __) => Center(child: Text(l10n.writeTemplateError)),
            data: (_) => ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (BuildContext context, int index) {
                final tpl = templates[index];
                final displayName = _localizedBuiltInName(l10n, tpl);
                return Material(
                  color: AppTheme.cardSurfaceColor(colorScheme),
                  borderRadius: PixelShapes.cardBorderRadius,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    borderRadius: PixelShapes.cardBorderRadius,
                    onTap: () => _startEdit(tpl),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (tpl.isDefault)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: PixelShapes.pillBorderRadius,
                                  ),
                                  child: Text(
                                    l10n.defaultTemplateBadge,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest,
                                    borderRadius: PixelShapes.pillBorderRadius,
                                  ),
                                  child: Text(
                                    tpl.isBuiltIn
                                        ? l10n.builtInTemplateBadge
                                        : l10n.customTemplateBadge,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tpl.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ActionChip(
                                avatar: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.edit),
                                onPressed: () => _startEdit(tpl),
                              ),
                              if (!tpl.isDefault)
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.star_outline_rounded,
                                    size: 16,
                                  ),
                                  label: Text(l10n.setAsDefaultAction),
                                  onPressed: () => _setDefault(l10n, tpl),
                                ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.copy_rounded,
                                  size: 16,
                                ),
                                label: Text(l10n.duplicateTemplateAction),
                                onPressed: () => _duplicate(l10n, tpl),
                              ),
                              if (!tpl.isBuiltIn)
                                ActionChip(
                                  avatar: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                    color: colorScheme.error,
                                  ),
                                  label: Text(
                                    l10n.delete,
                                    style: TextStyle(color: colorScheme.error),
                                  ),
                                  onPressed: () => _confirmDelete(l10n, tpl),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditorView(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    ScrollController scrollController,
  ) {
    final isBuiltIn =
        !_isCreating &&
        _editingTemplateId != null &&
        ReminderTemplateEngine.isBuiltInId(_editingTemplateId!);

    final previewText = ReminderTemplateEngine.render(
      templateBody: _bodyController.text,
      clientName: 'Ana López',
      appointmentStart: DateTime(2026, 11, 28, 10, 30),
      serviceTitle: l10n.isEnglish ? 'Haircut & styling' : 'Corte y diseño',
      workerName: 'Dra. Sofía',
      durationMinutes: 45,
    );

    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _exitEditor,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _isCreating ? l10n.newTemplateButton : l10n.editTemplateTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.templateNameLabel,
              hintText: l10n.templateNameHint,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ReminderTemplateVariables.all
                .map((String variable) {
                  return ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 16),
                    label: Text(variable),
                    onPressed: () => _insertPlaceholder(variable),
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyController,
            maxLines: 5,
            minLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.confirmationMessageLabel,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _isDefaultFlag,
            onChanged: (bool value) {
              HapticFeedback.lightImpact();
              setState(() => _isDefaultFlag = value);
            },
            title: Text(l10n.setAsDefaultAction),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: PixelShapes.cardBorderRadius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 16,
                      color: colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.previewLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  previewText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (isBuiltIn)
                TextButton.icon(
                  onPressed: _isSaving ? null : () => _restoreBuiltIn(l10n),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(l10n.restoreButton),
                ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _isSaving ? null : () => _save(l10n),
                icon: _isSaving
                    ? const ExpressiveWavyCircularIndicator.compact(size: 18)
                    : const Icon(Icons.save_outlined),
                label: Text(l10n.save),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
