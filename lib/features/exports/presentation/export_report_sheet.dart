import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/exports/data/report_exporter_service.dart';
import 'package:nudge/features/exports/domain/report_export_models.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:open_filex/open_filex.dart';

/// Expressive bottom sheet to export appointment reports or client histories
/// in PDF or CSV format, then open or share the resulting file.
class ExportReportSheet extends ConsumerStatefulWidget {
  const ExportReportSheet({
    super.key,
    required this.fileSlug,
    required this.reportTitle,
    required this.reportSubtitle,
    required this.appointments,
    required this.preferences,
    this.client,
  });

  final String fileSlug;
  final String reportTitle;
  final String reportSubtitle;
  final List<AppointmentEntity> appointments;
  final AppPreferencesEntity preferences;
  final ClientEntity? client;

  static Future<void> show(
    BuildContext context, {
    required String fileSlug,
    required String reportTitle,
    required String reportSubtitle,
    required List<AppointmentEntity> appointments,
    required AppPreferencesEntity preferences,
    ClientEntity? client,
  }) {
    final l10n = AppLocalizations.of(context);
    if (appointments.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.exportEmptyError)));
      return Future<void>.value();
    }
    return showExpressiveGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ExportReportSheet(
        fileSlug: fileSlug,
        reportTitle: reportTitle,
        reportSubtitle: reportSubtitle,
        appointments: appointments,
        preferences: preferences,
        client: client,
      ),
    );
  }

  @override
  ConsumerState<ExportReportSheet> createState() => _ExportReportSheetState();
}

class _ExportReportSheetState extends ConsumerState<ExportReportSheet> {
  bool _isGenerating = false;
  ReportExportFormat? _generatingFormat;
  ExportedReportResult? _result;
  String? _errorText;

  Future<void> _export(ReportExportFormat format) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    setState(() {
      _isGenerating = true;
      _generatingFormat = format;
      _errorText = null;
    });
    try {
      final result = await ref
          .read(reportExporterServiceProvider)
          .generateAndSaveReport(
            format: format,
            fileSlug: widget.fileSlug,
            reportTitle: widget.reportTitle,
            reportSubtitle: widget.reportSubtitle,
            appointments: widget.appointments,
            preferences: widget.preferences,
            l10n: l10n,
            client: widget.client,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = l10n.exportGenericError;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _generatingFormat = null;
        });
      }
    }
  }

  Future<void> _openResult(ExportedReportResult report) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    final opened = await OpenFilex.open(
      report.file.path,
      type: report.mimeType,
    );
    if (opened.type != ResultType.done && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.cannotOpenFileMessage(opened.message))),
      );
    }
  }

  Future<void> _shareResult(ExportedReportResult report) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    final shared = await ref
        .read(reportExporterServiceProvider)
        .shareFile(report, title: widget.reportTitle);
    if (!shared && mounted) {
      await _openResult(report);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.exportSuccessBody(report.fileName))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final result = _result;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.exportReportTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.reportTitle} · '
              '${l10n.appointmentsCount(widget.appointments.length)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (result != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: PixelShapes.cardBorderRadius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.exportSuccessTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.exportSuccessBody(result.fileName),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openResult(result),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 18,
                            ),
                            label: Text(l10n.exportOpenAction),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _shareResult(result),
                            icon: const Icon(Icons.share_rounded, size: 18),
                            label: Text(l10n.exportShareAction),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            ExpressiveGroupedSection(
              children: [
                ListTile(
                  enabled: !_isGenerating,
                  leading: ExpressiveIconBadge(
                    icon: Icons.picture_as_pdf_outlined,
                    backgroundColor: colorScheme.errorContainer,
                    foregroundColor: colorScheme.onErrorContainer,
                  ),
                  title: Text(
                    l10n.exportPdfOption,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(l10n.exportPdfSubtitle),
                  trailing: _generatingFormat == ReportExportFormat.pdf
                      ? const ExpressiveWavyCircularIndicator.compact(size: 20)
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => _export(ReportExportFormat.pdf),
                ),
                ListTile(
                  enabled: !_isGenerating,
                  leading: ExpressiveIconBadge(
                    icon: Icons.table_chart_outlined,
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
                  title: Text(
                    l10n.exportCsvOption,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(l10n.exportCsvSubtitle),
                  trailing: _generatingFormat == ReportExportFormat.csv
                      ? const ExpressiveWavyCircularIndicator.compact(size: 20)
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => _export(ReportExportFormat.csv),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
