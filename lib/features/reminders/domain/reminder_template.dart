import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';

/// Supported template placeholders for WhatsApp reminder messages.
abstract final class ReminderTemplateVariables {
  static const String cliente = '{cliente}';
  static const String fecha = '{fecha}';
  static const String hora = '{hora}';
  static const String servicio = '{servicio}';
  static const String agente = '{agente}';
  static const String duracion = '{duracion}';

  static const List<String> all = <String>[
    cliente,
    fecha,
    hora,
    servicio,
    agente,
    duracion,
  ];
}

/// Metadata definition for built-in editable WhatsApp templates.
class BuiltInTemplateSpec {
  const BuiltInTemplateSpec({
    required this.id,
    required this.defaultName,
    required this.defaultBody,
    required this.sortOrder,
    required this.autoConfirmByDefault,
  });

  final String id;
  final String defaultName;
  final String defaultBody;
  final int sortOrder;
  final bool autoConfirmByDefault;
}

/// Domain model for an editable WhatsApp message template.
class ReminderTemplateEntity {
  const ReminderTemplateEntity({
    required this.id,
    required this.name,
    required this.body,
    required this.updatedAt,
    this.isDefault = false,
    this.deleted = false,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String body;
  final DateTime updatedAt;
  final bool isDefault;
  final bool deleted;
  final int sortOrder;

  bool get isTomorrowTemplate => id == AppConstants.tomorrowTemplateId;
  bool get isBuiltIn => ReminderTemplateEngine.isBuiltInId(id);
}

/// Renders dynamic WhatsApp templates using appointment details and provides
/// metadata for the built-in starter pack.
abstract final class ReminderTemplateEngine {
  static const List<BuiltInTemplateSpec> builtInSpecs = <BuiltInTemplateSpec>[
    BuiltInTemplateSpec(
      id: AppConstants.tomorrowTemplateId,
      defaultName: AppConstants.tomorrowTemplateName,
      defaultBody: AppConstants.defaultTomorrowReminderBody,
      sortOrder: 0,
      autoConfirmByDefault: true,
    ),
    BuiltInTemplateSpec(
      id: AppConstants.confirmationTemplateId,
      defaultName: AppConstants.confirmationTemplateName,
      defaultBody: AppConstants.defaultConfirmationBody,
      sortOrder: 1,
      autoConfirmByDefault: true,
    ),
    BuiltInTemplateSpec(
      id: AppConstants.rescheduleTemplateId,
      defaultName: AppConstants.rescheduleTemplateName,
      defaultBody: AppConstants.defaultRescheduleBody,
      sortOrder: 2,
      autoConfirmByDefault: false,
    ),
    BuiltInTemplateSpec(
      id: AppConstants.followUpTemplateId,
      defaultName: AppConstants.followUpTemplateName,
      defaultBody: AppConstants.defaultFollowUpBody,
      sortOrder: 3,
      autoConfirmByDefault: false,
    ),
    BuiltInTemplateSpec(
      id: AppConstants.thanksTemplateId,
      defaultName: AppConstants.thanksTemplateName,
      defaultBody: AppConstants.defaultThanksBody,
      sortOrder: 4,
      autoConfirmByDefault: false,
    ),
    BuiltInTemplateSpec(
      id: AppConstants.cancellationPolicyTemplateId,
      defaultName: AppConstants.cancellationPolicyTemplateName,
      defaultBody: AppConstants.defaultCancellationPolicyBody,
      sortOrder: 5,
      autoConfirmByDefault: false,
    ),
  ];

  static bool isBuiltInId(String templateId) {
    return AppConstants.builtInTemplateIds.contains(templateId);
  }

  static BuiltInTemplateSpec? specFor(String templateId) {
    for (final spec in builtInSpecs) {
      if (spec.id == templateId) {
        return spec;
      }
    }
    return null;
  }

  static bool shouldAutoConfirmByDefault(String templateId) {
    return specFor(templateId)?.autoConfirmByDefault ?? false;
  }

  static String defaultBodyFor(String templateId) {
    return specFor(templateId)?.defaultBody ??
        AppConstants.defaultTomorrowReminderBody;
  }

  static String defaultNameFor(String templateId) {
    return specFor(templateId)?.defaultName ??
        AppConstants.tomorrowTemplateName;
  }

  static String formatDuration(int minutes) {
    final safe = minutes.clamp(0, 24 * 60);
    if (safe <= 0) {
      return '';
    }
    if (safe < 60) {
      return '$safe min';
    }
    final hours = safe ~/ 60;
    final mins = safe % 60;
    if (mins == 0) {
      return '$hours h';
    }
    return '$hours h $mins min';
  }

  static String render({
    required String templateBody,
    required String clientName,
    required DateTime appointmentStart,
    required String serviceTitle,
    String workerName = '',
    int durationMinutes = 60,
  }) {
    final formattedDate = DateFormatters.formatShortDate(appointmentStart);
    final formattedTime = DateFormatters.formatTime(appointmentStart);
    final formattedDuration = formatDuration(durationMinutes);

    return templateBody
        .replaceAll(ReminderTemplateVariables.cliente, clientName.trim())
        .replaceAll(ReminderTemplateVariables.fecha, formattedDate)
        .replaceAll(ReminderTemplateVariables.hora, formattedTime)
        .replaceAll(ReminderTemplateVariables.servicio, serviceTitle.trim())
        .replaceAll(ReminderTemplateVariables.agente, workerName.trim())
        .replaceAll(ReminderTemplateVariables.duracion, formattedDuration)
        .replaceAll(RegExp(r'\(\s*\)'), '')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }

  static String renderForAppointment({
    required String templateBody,
    required AppointmentEntity appointment,
    String workerName = '',
  }) {
    final durationMinutes = appointment.endTime
        .difference(appointment.startTime)
        .inMinutes
        .clamp(0, 24 * 60);
    return render(
      templateBody: templateBody,
      clientName: appointment.clientName,
      appointmentStart: appointment.startTime,
      serviceTitle: appointment.title,
      workerName: workerName,
      durationMinutes: durationMinutes,
    );
  }
}
