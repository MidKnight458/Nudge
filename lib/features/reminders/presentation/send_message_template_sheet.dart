import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';

/// Bottom sheet allowing the user to pick any WhatsApp template, edit the
/// rendered text before sending, choose whether to mark the appointment as
/// confirmed, copy the text, or launch WhatsApp immediately.
class SendMessageTemplateSheet extends ConsumerStatefulWidget {
  const SendMessageTemplateSheet({
    super.key,
    this.appointment,
    required this.clientName,
    required this.phoneE164,
    this.serviceTitle = '',
    this.appointmentStart,
    this.durationMinutes = 60,
    this.workerName = '',
    this.initialTemplateId,
  });

  final AppointmentEntity? appointment;
  final String clientName;
  final String phoneE164;
  final String serviceTitle;
  final DateTime? appointmentStart;
  final int durationMinutes;
  final String workerName;
  final String? initialTemplateId;

  static Future<bool> showForAppointment(
    BuildContext context, {
    required AppointmentEntity appointment,
    String workerName = '',
    String? initialTemplateId,
  }) async {
    final result = await showExpressiveGlassBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SendMessageTemplateSheet(
        appointment: appointment,
        clientName: appointment.clientName,
        phoneE164: appointment.clientPhoneE164,
        serviceTitle: appointment.title,
        appointmentStart: appointment.startTime,
        durationMinutes: appointment.endTime
            .difference(appointment.startTime)
            .inMinutes
            .clamp(0, 24 * 60),
        workerName: workerName,
        initialTemplateId: initialTemplateId,
      ),
    );
    return result ?? false;
  }

  static Future<bool> showForClient(
    BuildContext context, {
    required String clientName,
    required String phoneE164,
    String? initialTemplateId,
  }) async {
    final result = await showExpressiveGlassBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SendMessageTemplateSheet(
        clientName: clientName,
        phoneE164: phoneE164,
        initialTemplateId: initialTemplateId,
      ),
    );
    return result ?? false;
  }

  @override
  ConsumerState<SendMessageTemplateSheet> createState() =>
      _SendMessageTemplateSheetState();
}

class _SendMessageTemplateSheetState
    extends ConsumerState<SendMessageTemplateSheet> {
  final TextEditingController _messageController = TextEditingController();
  String? _selectedTemplateId;
  bool _markConfirmed = true;
  bool _isSending = false;
  bool _initialized = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _resolveWorkerName() {
    if (widget.workerName.trim().isNotEmpty) {
      return widget.workerName.trim();
    }
    final appt = widget.appointment;
    if (appt == null) {
      return '';
    }
    final prefs = ref.read(appPreferencesProvider).valueOrNull;
    if (prefs == null || !prefs.isMultiWorkerActive) {
      return '';
    }
    return prefs.workerById(appt.workerId)?.name ?? '';
  }

  String _renderTemplate(ReminderTemplateEntity template) {
    final start = widget.appointmentStart ?? DateTime.now();
    return ReminderTemplateEngine.render(
      templateBody: template.body,
      clientName: widget.clientName,
      appointmentStart: start,
      serviceTitle: widget.serviceTitle.isNotEmpty
          ? widget.serviceTitle
          : (context.l10n.isEnglish ? 'appointment' : 'cita'),
      workerName: _resolveWorkerName(),
      durationMinutes: widget.durationMinutes,
    );
  }

  void _selectTemplate(ReminderTemplateEntity tpl) {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedTemplateId = tpl.id;
      _messageController.text = _renderTemplate(tpl);
      if (widget.appointment != null) {
        _markConfirmed = ReminderTemplateEngine.shouldAutoConfirmByDefault(
          tpl.id,
        );
      }
    });
  }

  void _ensureInitialSelection(List<ReminderTemplateEntity> templates) {
    if (_initialized || templates.isEmpty) {
      return;
    }
    final initial =
        (widget.initialTemplateId != null
            ? templates
                  .where((t) => t.id == widget.initialTemplateId)
                  .firstOrNull
            : null) ??
        templates.where((t) => t.isDefault).firstOrNull ??
        templates.first;
    _selectedTemplateId = initial.id;
    _messageController.text = _renderTemplate(initial);
    _markConfirmed =
        widget.appointment != null &&
        ReminderTemplateEngine.shouldAutoConfirmByDefault(initial.id);
    _initialized = true;
  }

  String _displayNameFor(AppLocalizations l10n, ReminderTemplateEntity tpl) {
    if (!tpl.isBuiltIn) {
      return tpl.name;
    }
    return switch (tpl.id) {
      AppConstants.tomorrowTemplateId => l10n.builtInTemplateNameTomorrow,
      AppConstants.confirmationTemplateId =>
        l10n.builtInTemplateNameConfirmation,
      AppConstants.rescheduleTemplateId => l10n.builtInTemplateNameReschedule,
      AppConstants.followUpTemplateId => l10n.builtInTemplateNameFollowUp,
      AppConstants.thanksTemplateId => l10n.builtInTemplateNameThanks,
      AppConstants.cancellationPolicyTemplateId =>
        l10n.builtInTemplateNameCancellation,
      _ => tpl.name,
    };
  }

  Future<void> _copyMessage(AppLocalizations l10n) async {
    await Clipboard.setData(
      ClipboardData(text: _messageController.text.trim()),
    );
    await HapticFeedback.lightImpact();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.messageCopiedMessage)));
    }
  }

  Future<void> _send(AppLocalizations l10n) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() => _isSending = true);
    try {
      await HapticFeedback.lightImpact();
      final launched = await ref
          .read(whatsappLauncherServiceProvider)
          .launchMessage(phoneE164Digits: widget.phoneE164, message: text);
      if (launched && widget.appointment != null && _markConfirmed) {
        await ref
            .read(appointmentsControllerProvider.notifier)
            .markReminderSent(widget.appointment!.id, sent: true);
      }
      if (!mounted) {
        return;
      }
      if (!launched) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.whatsappOpenError)));
        return;
      }
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.whatsappOpenError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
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
    _ensureInitialSelection(templates);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.sendWithTemplateTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.clientName} · '
                          '${PhoneSanitizer.formatForDisplay(widget.phoneE164)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: l10n.manageTemplatesAction,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      TemplateEditorSheet.show(context);
                    },
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                l10n.chooseTemplateLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (templates.isEmpty)
                const Center(child: ExpressiveWavyCircularIndicator.compact())
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tpl in templates) ...[
                        ChoiceChip(
                          label: Text(_displayNameFor(l10n, tpl)),
                          selected: _selectedTemplateId == tpl.id,
                          onSelected: (_) => _selectTemplate(tpl),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _messageController,
                maxLines: 5,
                minLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.messagePreviewEditableLabel,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(
                    borderRadius: PixelShapes.inputBorderRadius,
                  ),
                ),
              ),
              if (widget.appointment != null) ...[
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _markConfirmed,
                  onChanged: (bool? value) {
                    HapticFeedback.lightImpact();
                    setState(() => _markConfirmed = value ?? false);
                  },
                  title: Text(
                    l10n.markConfirmedOnSendLabel,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSending ? null : () => _copyMessage(l10n),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(l10n.copyMessageAction),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSending ? null : () => _send(l10n),
                      icon: _isSending
                          ? const ExpressiveWavyCircularIndicator.compact(
                              size: 18,
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(l10n.sendWhatsAppNowAction),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
