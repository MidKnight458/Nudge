import 'dart:io';

/// Supported export formats for Nudge appointment & client history reports.
enum ReportExportFormat {
  pdf('pdf', 'application/pdf'),
  csv('csv', 'text/csv');

  const ReportExportFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;
}

/// Persisted report file ready to open locally or share via Android share sheet.
class ExportedReportResult {
  const ExportedReportResult({
    required this.file,
    required this.fileName,
    required this.mimeType,
    required this.format,
    required this.recordCount,
  });

  final File file;
  final String fileName;
  final String mimeType;
  final ReportExportFormat format;
  final int recordCount;
}
