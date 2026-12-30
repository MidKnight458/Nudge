import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/country_code_picker_sheet.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Popup dialog allowing the user to add and normalize a phone number for a
/// phone-less client/patient so WhatsApp reminders become enabled everywhere.
class NormalizeContactPhoneDialog extends ConsumerStatefulWidget {
  const NormalizeContactPhoneDialog({
    super.key,
    required this.clientId,
    required this.clientName,
    this.clientGoogleContactId,
    this.initialRawPhone = '',
    this.initialPhoneE164 = '',
    this.appointment,
    this.reminderTemplateBody,
  });

  final int clientId;
  final String clientName;
  final String? clientGoogleContactId;
  final String initialRawPhone;
  final String initialPhoneE164;
  final AppointmentEntity? appointment;
  final String? reminderTemplateBody;

  static Future<ClientEntity?> show(
    BuildContext context, {
    required int clientId,
    required String clientName,
    String? clientGoogleContactId,
    String initialRawPhone = '',
    String initialPhoneE164 = '',
    AppointmentEntity? appointment,
    String? reminderTemplateBody,
  }) {
    return showExpressiveGlassDialog<ClientEntity>(
      context: context,
      builder: (_) => NormalizeContactPhoneDialog(
        clientId: clientId,
        clientName: clientName,
        clientGoogleContactId: clientGoogleContactId,
        initialRawPhone: initialRawPhone,
        initialPhoneE164: initialPhoneE164,
        appointment: appointment,
        reminderTemplateBody: reminderTemplateBody,
      ),
    );
  }

  @override
  ConsumerState<NormalizeContactPhoneDialog> createState() =>
      _NormalizeContactPhoneDialogState();
}

class _NormalizeContactPhoneDialogState
    extends ConsumerState<NormalizeContactPhoneDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;

  IsoCode? _selectedCountry;
  String? _phonePreview;
  bool _syncToContacts = true;
  bool _contactsSwitchInitialized = false;
  bool _hasLinkedOrMatchedDeviceContact = false;
  bool _sendReminderAfterSaving = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final initialText = widget.initialRawPhone.trim().isNotEmpty
        ? widget.initialRawPhone.trim()
        : (widget.initialPhoneE164.trim().isNotEmpty
              ? '+${widget.initialPhoneE164.trim()}'
              : '');
    _phoneController = TextEditingController(text: initialText);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_contactsSwitchInitialized) {
      return;
    }
    _contactsSwitchInitialized = true;
    final contactsState = ref.read(contactsControllerProvider);
    final fallbackCountry = contactsState.inferredDefaultCountry;
    final initialInput = _phoneController.text.trim();
    _selectedCountry =
        PhoneSanitizer.detectCountryFromInput(
          widget.initialPhoneE164.trim().isNotEmpty
              ? '+${widget.initialPhoneE164.trim()}'
              : initialInput,
          currentCountry: fallbackCountry,
        ) ??
        fallbackCountry;
    _phonePreview = initialInput.isEmpty
        ? null
        : PhoneSanitizer.sanitizeToE164Digits(
            initialInput,
            callerCountry: _selectedCountry!,
          );

    final hasDirectLink =
        widget.clientGoogleContactId != null &&
        widget.clientGoogleContactId!.trim().isNotEmpty;
    final matchedDevice = widget.initialPhoneE164.trim().isNotEmpty
        ? ContactDuplicateFinder.findExactDeviceContactMatch(
            contactsState.allContacts,
            displayName: widget.clientName,
            phoneE164: widget.initialPhoneE164,
          )
        : ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
            contactsState.allContacts,
            displayName: widget.clientName,
          );
    _hasLinkedOrMatchedDeviceContact = hasDirectLink || matchedDevice != null;
    _syncToContacts =
        _hasLinkedOrMatchedDeviceContact ||
        contactsState.permissionState == ContactsPermissionState.granted;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String value, IsoCode fallbackCountry) {
    final currentCountry = _selectedCountry ?? fallbackCountry;
    final detected = PhoneSanitizer.detectCountryFromInput(
      value,
      currentCountry: currentCountry,
    );
    final effectiveCountry = detected ?? currentCountry;
    setState(() {
      if (detected != null) {
        _selectedCountry = detected;
      }
      _phonePreview = PhoneSanitizer.sanitizeToE164Digits(
        value,
        callerCountry: effectiveCountry,
      );
    });
  }

  Future<void> _pickCountry(IsoCode activeCountry) async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final picked = await CountryCodePickerSheet.show(
      context,
      selectedCountry: activeCountry,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCountry = picked;
        _phonePreview = PhoneSanitizer.sanitizeToE164Digits(
          _phoneController.text,
          callerCountry: picked,
        );
      });
    }
  }

  String? _resolveTargetGoogleAccount(ContactsState contactsState) {
    try {
      final email = ref.read(authControllerProvider).user?.email.trim();
      if (email != null && email.isNotEmpty) {
        return email;
      }
    } catch (_) {
      // Ignore if AuthController is unavailable in isolated tests.
    }
    if (contactsState.deviceGoogleAccounts.isNotEmpty) {
      return contactsState.deviceGoogleAccounts.first;
    }
    return null;
  }

  Future<void> _save(IsoCode activeCountry) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final l10n = context.l10n;
    final rawPhone = _phoneController.text.trim();
    final e164 = PhoneSanitizer.sanitizeToE164Digits(
      rawPhone,
      callerCountry: activeCountry,
    );
    if (e164 == null || e164.isEmpty) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await HapticFeedback.lightImpact();
      final contactsState = ref.read(contactsControllerProvider);
      var resolvedGoogleContactId = widget.clientGoogleContactId;
      String? contactsFeedback;

      if (_syncToContacts) {
        try {
          final contactsNotifier = ref.read(
            contactsControllerProvider.notifier,
          );
          ContactEntity? syncedDevice = await contactsNotifier
              .updateDeviceContact(
                contactId: widget.clientGoogleContactId,
                previousName: widget.clientName,
                previousPhoneE164: widget.initialPhoneE164,
                newDisplayName: widget.clientName,
                newRawPhone: rawPhone,
                newPhoneE164: e164,
              );
          syncedDevice ??= await contactsNotifier.saveManualContactToGoogle(
            displayName: widget.clientName,
            rawPhone: rawPhone,
            phoneE164: e164,
            googleAccountName: _resolveTargetGoogleAccount(contactsState),
          );
          resolvedGoogleContactId = syncedDevice.id ?? resolvedGoogleContactId;
          contactsFeedback = l10n.contactUpdatedEverywhereMessage;
        } on StateError {
          contactsFeedback = l10n.savedNudgeContactsDeniedMessage;
        } catch (_) {
          contactsFeedback = l10n.savedNudgeDeviceNotFoundMessage;
        }
      }

      final updatedClient = await ref
          .read(clientsRepositoryProvider)
          .createOrUpdateClient(
            existingClientId: widget.clientId,
            name: widget.clientName,
            rawPhone: rawPhone,
            phoneE164: e164,
            googleContactId: resolvedGoogleContactId,
          );

      try {
        final auth = ref.read(authControllerProvider);
        final sync = ref.read(syncControllerProvider);
        if (auth.isSignedIn && sync.isOnline && !sync.isSyncing) {
          unawaited(
            ref.read(syncControllerProvider.notifier).syncNow(silent: true),
          );
        }
      } catch (_) {
        // Ignore when auth/sync services are not initialized (e.g. isolated tests).
      }

      final appointment = widget.appointment;
      if (appointment != null && _sendReminderAfterSaving) {
        final normalizedAppointment = appointment.copyWith(
          clientRawPhone: rawPhone,
          clientPhoneE164: e164,
          clientGoogleContactId: resolvedGoogleContactId,
        );
        final String templateBody =
            widget.reminderTemplateBody ??
            ref.read(responseTemplateBodyProvider);
        final launched = await ref
            .read(appointmentsControllerProvider.notifier)
            .sendWhatsAppReminder(
              appointment: normalizedAppointment,
              templateBody: templateBody,
            );
        if (!launched && mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.whatsappOpenError)));
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(contactsFeedback ?? l10n.phoneNormalizedSavedMessage),
          ),
        );
      }

      if (mounted) {
        Navigator.of(context).pop(updatedClient);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final contactsState = ref.watch(contactsControllerProvider);
    final activeCountry =
        _selectedCountry ?? contactsState.inferredDefaultCountry;
    final dialCode = PhoneSanitizer.dialCodeFor(activeCountry);
    final flag = PhoneSanitizer.flagEmojiFor(activeCountry);

    return AnimatedPadding(
      padding:
          MediaQuery.viewInsetsOf(context) +
          const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      duration: const Duration(milliseconds: 100),
      curve: Curves.decelerate,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ExpressiveGlassDialogFrame(
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: AlertDialog(
                insetPadding: EdgeInsets.zero,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                title: Row(
                  children: [
                    Icon(
                      Icons.contact_phone_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(l10n.normalizeContactTitle)),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.normalizeContactBody(widget.clientName),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: l10n.countryCodeTooltip,
                              child: OutlinedButton(
                                onPressed: _isSaving
                                    ? null
                                    : () => _pickCountry(activeCountry),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 52),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: PixelShapes.inputBorderRadius,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      flag,
                                      style: const TextStyle(fontSize: 18),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      dialCode,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>(
                                  'normalize_phone_field',
                                ),
                                controller: _phoneController,
                                autofocus: true,
                                enabled: !_isSaving,
                                keyboardType: TextInputType.phone,
                                onChanged: (String value) => _onPhoneChanged(
                                  value,
                                  contactsState.inferredDefaultCountry,
                                ),
                                decoration: InputDecoration(
                                  labelText: l10n.whatsappPhoneFieldLabel,
                                  hintText: '461 123 4567',
                                  prefixIcon: const Icon(Icons.phone_outlined),
                                ),
                                validator: (String? value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return l10n.phoneRequiredError;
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
                        const SizedBox(height: 10),
                        AnimatedSwitcher(
                          duration: ExpressiveMotion.duration(
                            context,
                            ExpressiveMotion.fastDuration,
                          ),
                          child: _phonePreview == null
                              ? const SizedBox.shrink()
                              : Container(
                                  key: ValueKey<String>(_phonePreview!),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer
                                        .withValues(alpha: 0.6),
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
                                          '${l10n.readyLabel} · ${PhoneSanitizer.formatForDisplay(_phonePreview!, callerCountry: activeCountry)}',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onPrimaryContainer,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _syncToContacts,
                          onChanged: _isSaving
                              ? null
                              : (bool value) =>
                                    setState(() => _syncToContacts = value),
                          title: Text(
                            _hasLinkedOrMatchedDeviceContact
                                ? l10n.alsoUpdateContactsTitle
                                : l10n.alsoSaveToGoogleContactsTitle,
                          ),
                          subtitle: Text(
                            _hasLinkedOrMatchedDeviceContact
                                ? l10n.alsoUpdateContactsSubtitle
                                : l10n.alsoSaveToGoogleContactsSubtitle,
                          ),
                        ),
                        if (widget.appointment != null)
                          SwitchListTile(
                            key: const ValueKey<String>(
                              'normalize_send_after_switch',
                            ),
                            contentPadding: EdgeInsets.zero,
                            value: _sendReminderAfterSaving,
                            onChanged: _isSaving
                                ? null
                                : (bool value) => setState(
                                    () => _sendReminderAfterSaving = value,
                                  ),
                            title: Text(l10n.sendReminderAfterSavingTitle),
                            subtitle: Text(
                              l10n.sendReminderAfterSavingSubtitle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton.icon(
                    key: const ValueKey<String>('normalize_save_button'),
                    onPressed: _isSaving ? null : () => _save(activeCountry),
                    icon: _isSaving
                        ? const ExpressiveWavyCircularIndicator.compact(
                            size: 16,
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(l10n.savePhoneButton),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
