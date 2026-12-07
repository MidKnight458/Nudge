import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';

/// File attachment (image, PDF, or Google Drive document) attached to a worker.
class WorkerAttachmentEntity {
  const WorkerAttachmentEntity({
    required this.id,
    required this.syncId,
    required this.workerId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.localPath,
    this.driveFileId,
    required this.syncStatus,
    required this.createdAt,
    required this.lastModified,
  });

  final int id;
  final String syncId;
  final String workerId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String? localPath;
  final String? driveFileId;
  final AppointmentSyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime lastModified;

  bool get isImage {
    final lowerMime = mimeType.toLowerCase();
    final lowerName = fileName.toLowerCase();
    return lowerMime.startsWith('image/') ||
        lowerName.endsWith('.jpg') ||
        lowerName.endsWith('.jpeg') ||
        lowerName.endsWith('.png') ||
        lowerName.endsWith('.webp');
  }

  bool get isPdf {
    return mimeType.toLowerCase() == 'application/pdf' ||
        fileName.toLowerCase().endsWith('.pdf') ||
        GoogleDriveFilesDatasourceImpl.isExportableGoogleDocMime(mimeType);
  }

  bool get isSyncedToDrive => driveFileId != null && driveFileId!.isNotEmpty;
}
