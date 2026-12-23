import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/exports/domain/report_export_models.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates branded PDF and formula-safe UTF-8 CSV reports for appointments
/// archives and client histories, then writes/shares them securely.
class ReportExporterService {
  const ReportExporterService();

  static const MethodChannel _filesChannel = MethodChannel(
    'com.midknight.nudge/files',
  );

  /// Neutralizes CSV formula injection (Excel/Sheets) and applies RFC 4180
  /// quoting rules.
  static String sanitizeCsvCell(String raw) {
    var value = raw
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('\r', ' ');
    if (value.isNotEmpty) {
      final first = value[0];
      if (first == '=' ||
          first == '+' ||
          first == '-' ||
          first == '@' ||
          first == '\t') {
        value = "'$value";
      }
    }
    final needsQuoting =
        value.contains(',') || value.contains('"') || value.contains(';');
    if (!needsQuoting) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  /// Strips glyphs outside Latin-1 / WinAnsiEncoding so built-in PDF Helvetica
  /// renders Spanish/English text cleanly without tofu boxes or crashes.
  static String sanitizePdfText(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      if (rune == 0x0A || rune == 0x09) {
        buffer.write(' ');
      } else if (rune >= 0x20 && rune <= 0x7E) {
        buffer.writeCharCode(rune);
      } else if (rune >= 0xA0 && rune <= 0xFF) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x2013 || rune == 0x2014) {
        buffer.write('-');
      } else if (rune == 0x2018 || rune == 0x2019) {
        buffer.write("'");
      } else if (rune == 0x201C || rune == 0x201D) {
        buffer.write('"');
      } else if (rune == 0x2026) {
        buffer.write('...');
      } else if (rune == 0x2022 || rune == 0x00B7) {
        buffer.write('-');
      }
    }
    return buffer.toString().replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  /// Sanitizes a filename stem to avoid path traversal or invalid characters.
  static String safeFileSlug(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (cleaned.isEmpty) {
      return 'report';
    }
    return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
  }

  /// Builds RFC 4180 CSV bytes with a UTF-8 BOM for clean accent rendering in
  /// Excel and Google Sheets.
  static Uint8List buildAppointmentsCsv({
    required List<AppointmentEntity> appointments,
    required AppPreferencesEntity preferences,
    required AppLocalizations l10n,
    required DateTime now,
    ClientEntity? client,
  }) {
    final rows = <String>[];
    final headers = <String>[
      l10n.isEnglish ? 'Date' : 'Fecha',
      l10n.isEnglish ? 'Start' : 'Inicio',
      l10n.isEnglish ? 'End' : 'Fin',
      l10n.isEnglish ? 'Duration (min)' : 'Duracion (min)',
      l10n.isEnglish ? 'Service / Title' : 'Servicio / Titulo',
      preferences.clientLabelSingular,
      l10n.isEnglish ? 'Phone' : 'Telefono',
      l10n.isEnglish ? 'Worker' : 'Agente',
      l10n.isEnglish ? 'Status' : 'Estado',
      l10n.isEnglish ? 'Confirmed' : 'Confirmada',
      l10n.isEnglish ? 'Booked on' : 'Agendada el',
      l10n.isEnglish ? 'Notes' : 'Notas',
    ];
    rows.add(headers.map(sanitizeCsvCell).join(','));

    for (final appt in appointments) {
      final duration = appt.endTime
          .difference(appt.startTime)
          .inMinutes
          .clamp(0, 24 * 60);
      final workerName = preferences.isMultiWorkerActive
          ? (preferences.workerById(appt.workerId)?.name ??
                l10n.unassignedWorkerLabel)
          : '';
      final isPast = appt.endTime.toLocal().isBefore(now.toLocal());
      final status = isPast
          ? l10n.completedStatusBadge
          : l10n.upcomingStatusBadge;
      final confirmed = appt.reminderSent
          ? (l10n.isEnglish ? 'Yes' : 'Si')
          : 'No';
      final phone = appt.hasValidWhatsAppPhone
          ? PhoneSanitizer.formatForDisplay(appt.clientPhoneE164)
          : (l10n.noPhone);

      final cells = <String>[
        DateFormatters.formatShortDate(appt.startTime),
        DateFormatters.formatTime(appt.startTime),
        DateFormatters.formatTime(appt.endTime),
        '$duration',
        appt.title,
        appt.clientName,
        phone,
        workerName,
        status,
        confirmed,
        DateFormatters.formatShortDateTime(appt.bookedAt),
        appt.notes ?? '',
      ];
      rows.add(cells.map(sanitizeCsvCell).join(','));
    }

    if (client != null && (client.generalNotes?.trim().isNotEmpty ?? false)) {
      rows.add('');
      rows.add(
        '${sanitizeCsvCell(l10n.generalNotesTitle)},${sanitizeCsvCell(client.generalNotes!.trim())}',
      );
    }

    final csvContent = '\uFEFF${rows.join('\r\n')}';
    return Uint8List.fromList(utf8.encode(csvContent));
  }

  /// Builds a multi-page branded PDF report containing KPI summary, optional
  /// client metadata/notes, and a detailed appointments table.
  static Future<Uint8List> buildAppointmentsPdf({
    required String reportTitle,
    required String reportSubtitle,
    required List<AppointmentEntity> appointments,
    required AppPreferencesEntity preferences,
    required AppLocalizations l10n,
    required DateTime now,
    ClientEntity? client,
  }) async {
    final doc = pw.Document(
      title: sanitizePdfText(reportTitle),
      author: 'Nudge',
    );

    final totalCount = appointments.length;
    final confirmedCount = appointments
        .where((AppointmentEntity a) => a.reminderSent)
        .length;
    final pendingCount = totalCount - confirmedCount;
    final totalMinutes = appointments.fold<int>(
      0,
      (int sum, AppointmentEntity a) =>
          sum + a.endTime.difference(a.startTime).inMinutes.clamp(0, 24 * 60),
    );
    final totalHours = (totalMinutes / 60).toStringAsFixed(1);

    const primary = PdfColor.fromInt(0xFF1A73E8);
    const surfaceTint = PdfColor.fromInt(0xFFF1F5FD);
    const borderGrey = PdfColor.fromInt(0xFFDADCE0);
    const textMuted = PdfColor.fromInt(0xFF5F6368);

    final tableHeaders = <String>[
      l10n.isEnglish ? 'Date & Time' : 'Fecha y hora',
      l10n.isEnglish ? 'Service' : 'Servicio',
      sanitizePdfText(preferences.clientLabelSingular),
      if (preferences.isMultiWorkerActive) l10n.isEnglish ? 'Worker' : 'Agente',
      l10n.isEnglish ? 'Status' : 'Estado',
      l10n.isEnglish ? 'Booked' : 'Agendada',
    ];

    final tableData = appointments
        .map((AppointmentEntity appt) {
          final workerName = preferences.isMultiWorkerActive
              ? (preferences.workerById(appt.workerId)?.name ??
                    l10n.unassignedWorkerLabel)
              : null;
          final confirmedText = appt.reminderSent
              ? (l10n.isEnglish ? 'Confirmed' : 'Confirmada')
              : (l10n.isEnglish ? 'Pending' : 'Pendiente');
          return <String>[
            sanitizePdfText(
              '${DateFormatters.formatShortDate(appt.startTime)}\n'
              '${DateFormatters.formatTimeRange(appt.startTime, appt.endTime)}',
            ),
            sanitizePdfText(
              appt.notes != null && appt.notes!.trim().isNotEmpty
                  ? '${appt.title}\n${appt.notes!.trim()}'
                  : appt.title,
            ),
            sanitizePdfText(
              appt.hasValidWhatsAppPhone
                  ? '${appt.clientName}\n${PhoneSanitizer.formatForDisplay(appt.clientPhoneE164)}'
                  : appt.clientName,
            ),
            if (workerName != null) sanitizePdfText(workerName),
            sanitizePdfText(confirmedText),
            sanitizePdfText(DateFormatters.formatShortDate(appt.bookedAt)),
          ];
        })
        .toList(growable: false);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'NUDGE',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: primary,
                            letterSpacing: 1.5,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          sanitizePdfText(reportTitle),
                          style: const pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          sanitizePdfText(reportSubtitle),
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Text(
                    sanitizePdfText(DateFormatters.formatShortDateTime(now)),
                    style: const pw.TextStyle(fontSize: 8.5, color: textMuted),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Divider(color: borderGrey, thickness: 0.7),
              pw.SizedBox(height: 8),
            ],
          );
        },
        footer: (pw.Context ctx) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Nudge - Offline-first Schedule',
                  style: const pw.TextStyle(fontSize: 8, color: textMuted),
                ),
                pw.Text(
                  '${ctx.pageNumber} / ${ctx.pagesCount}',
                  style: const pw.TextStyle(fontSize: 8, color: textMuted),
                ),
              ],
            ),
          );
        },
        build: (pw.Context ctx) => [
          pw.Row(
            children: [
              _kpiBox(
                label: l10n.isEnglish ? 'Appointments' : 'Citas',
                value: '$totalCount',
                bg: surfaceTint,
                accent: primary,
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                label: l10n.isEnglish ? 'Confirmed' : 'Confirmadas',
                value: '$confirmedCount',
                bg: surfaceTint,
                accent: const PdfColor.fromInt(0xFF137333),
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                label: l10n.isEnglish ? 'Pending' : 'Pendientes',
                value: '$pendingCount',
                bg: surfaceTint,
                accent: const PdfColor.fromInt(0xFFB06000),
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                label: l10n.isEnglish ? 'Total hours' : 'Horas totales',
                value: '${totalHours}h',
                bg: surfaceTint,
                accent: primary,
              ),
            ],
          ),
          if (client != null) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: surfaceTint,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    sanitizePdfText(
                      '${preferences.clientLabelSingular}: ${client.name}',
                    ),
                    style: const pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    sanitizePdfText(
                      client.hasValidWhatsAppPhone
                          ? PhoneSanitizer.formatForDisplay(client.phoneE164)
                          : l10n.noPhone,
                    ),
                    style: const pw.TextStyle(fontSize: 9, color: textMuted),
                  ),
                  if (client.generalNotes != null &&
                      client.generalNotes!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 6),
                    pw.Text(
                      sanitizePdfText(
                        '${l10n.generalNotesTitle}: ${client.generalNotes!.trim()}',
                      ),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ],
              ),
            ),
          ],
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: tableHeaders,
            data: tableData,
            headerStyle: const pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: primary),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            rowDecoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: borderGrey, width: 0.4),
              ),
            ),
            oddRowDecoration: const pw.BoxDecoration(color: surfaceTint),
            headerAlignment: pw.Alignment.centerLeft,
            cellAlignment: pw.Alignment.topLeft,
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _kpiBox({
    required String label,
    required String value,
    required PdfColor bg,
    required PdfColor accent,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          ],
        ),
      ),
    );
  }

  Future<ExportedReportResult> generateAndSaveReport({
    required ReportExportFormat format,
    required String fileSlug,
    required String reportTitle,
    required String reportSubtitle,
    required List<AppointmentEntity> appointments,
    required AppPreferencesEntity preferences,
    required AppLocalizations l10n,
    ClientEntity? client,
    DateTime? now,
  }) async {
    final effectiveNow = now ?? DateTime.now();
    final bytes = format == ReportExportFormat.csv
        ? buildAppointmentsCsv(
            appointments: appointments,
            preferences: preferences,
            l10n: l10n,
            now: effectiveNow,
            client: client,
          )
        : await buildAppointmentsPdf(
            reportTitle: reportTitle,
            reportSubtitle: reportSubtitle,
            appointments: appointments,
            preferences: preferences,
            l10n: l10n,
            now: effectiveNow,
            client: client,
          );

    final baseDir = await getTemporaryDirectory();
    final exportsDir = Directory(p.join(baseDir.path, 'exports'));
    await exportsDir.create(recursive: true);
    await _cleanupOldExports(exportsDir);

    final stamp =
        '${effectiveNow.year}'
        '${effectiveNow.month.toString().padLeft(2, '0')}'
        '${effectiveNow.day.toString().padLeft(2, '0')}-'
        '${effectiveNow.hour.toString().padLeft(2, '0')}'
        '${effectiveNow.minute.toString().padLeft(2, '0')}';
    final fileName =
        'nudge-${safeFileSlug(fileSlug)}-$stamp.${format.extension}';
    final targetPath = p.join(exportsDir.path, p.basename(fileName));
    final file = File(targetPath);
    await file.writeAsBytes(bytes, flush: true);

    return ExportedReportResult(
      file: file,
      fileName: fileName,
      mimeType: format.mimeType,
      format: format,
      recordCount: appointments.length,
    );
  }

  Future<void> _cleanupOldExports(Directory exportsDir) async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(hours: 24));
      await for (final entity in exportsDir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        }
      }
    } catch (_) {
      // Non-critical housekeeping.
    }
  }

  /// Launches the native Android share sheet via `FileProvider`.
  Future<bool> shareFile(ExportedReportResult report, {String? title}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final shared = await _filesChannel.invokeMethod<bool>(
        'shareFile',
        <String, dynamic>{
          'path': report.file.path,
          'mimeType': report.mimeType,
          'title': title ?? report.fileName,
        },
      );
      return shared ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

final reportExporterServiceProvider = Provider<ReportExporterService>((
  Ref ref,
) {
  return const ReportExporterService();
});
