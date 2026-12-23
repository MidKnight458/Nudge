import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/features/appointments/data/appointments_repository_impl.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/widgets/home_widget_sync_service.dart';

/// UI state reflecting connectivity and cloud synchronization status.
class SyncUiState {
  const SyncUiState({
    this.isSyncing = false,
    this.isOnline = true,
    this.lastSyncAt,
    this.lastResult,
    this.lastError,
  });

  final bool isSyncing;
  final bool isOnline;
  final DateTime? lastSyncAt;
  final SyncResult? lastResult;
  final String? lastError;

  SyncUiState copyWith({
    bool? isSyncing,
    bool? isOnline,
    DateTime? lastSyncAt,
    bool clearLastSyncAt = false,
    SyncResult? lastResult,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncUiState(
      isSyncing: isSyncing ?? this.isSyncing,
      isOnline: isOnline ?? this.isOnline,
      lastSyncAt: clearLastSyncAt ? null : (lastSyncAt ?? this.lastSyncAt),
      lastResult: lastResult ?? this.lastResult,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Orchestrates real-time Cloud Firestore listeners, offline queue drain,
/// Google Calendar/Drive mirroring, and safe account switching.
class SyncController extends Notifier<SyncUiState> {
  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<List<CloudAppointmentDocument>>?
  _appointmentsCloudSubscription;
  StreamSubscription<List<CloudTemplateDocument>>? _templatesCloudSubscription;
  StreamSubscription<List<CloudClientDocument>>? _clientsCloudSubscription;
  StreamSubscription<List<CloudAttachmentDocument>>?
  _attachmentsCloudSubscription;
  StreamSubscription<List<CloudWorkerAttachmentDocument>>?
  _workerAttachmentsCloudSubscription;
  StreamSubscription<CloudSettingsDocument?>? _settingsCloudSubscription;
  String? _activeCloudUid;
  int _sessionEpoch = 0;
  Future<void> _sessionQueue = Future<void>.value();

  @override
  SyncUiState build() {
    final connectivity = ref.watch(connectivityServiceProvider);

    _connectivitySubscription?.cancel();
    _connectivitySubscription = connectivity.onConnectivityChanged.listen((
      bool online,
    ) {
      state = state.copyWith(isOnline: online);
      if (online && ref.read(authControllerProvider).isSignedIn) {
        unawaited(syncNow(silent: true));
      }
    });

    ref.listen<AuthState>(authControllerProvider, (
      AuthState? previous,
      AuthState next,
    ) {
      final previousUid = previous?.user?.id;
      final nextUid = next.user?.id;
      final userChanged = previousUid != nextUid;
      final finishedSignIn =
          next.user != null &&
          !next.isLoading &&
          (userChanged || previous?.isLoading == true);

      if (finishedSignIn && nextUid != null) {
        unawaited(_handleAuthenticatedSession(nextUid));
      } else if (next.user != null &&
          !next.isLoading &&
          nextUid != null &&
          _activeCloudUid != nextUid) {
        unawaited(_handleAuthenticatedSession(nextUid));
      } else if (next.user == null && previous?.user != null) {
        _sessionEpoch++;
        _stopRealtimeListeners();
        ref.read(googleCalendarDatasourceProvider).clearCachedCalendar();
        ref.read(googleDriveFilesDatasourceProvider).clearFolderCache();
        ref.read(selectedWorkerFilterProvider.notifier).state = null;
        final repo = ref.read(appointmentsRepositoryProvider);
        if (repo is AppointmentsRepositoryImpl) {
          unawaited(repo.resetSyncMetadata());
        }
        state = state.copyWith(clearLastSyncAt: true, clearError: true);
      }
    });

    ref.onDispose(() {
      _connectivitySubscription?.cancel();
      _stopRealtimeListeners();
    });

    Future<void>.microtask(_initialize);
    return const SyncUiState();
  }

  AppointmentsRepository get _repository =>
      ref.read(appointmentsRepositoryProvider);

  FirestoreSyncDatasource get _firestoreDatasource =>
      ref.read(firestoreSyncDatasourceProvider);

  ReminderTemplatesRepository get _templatesRepository =>
      ref.read(reminderTemplatesRepositoryProvider);

  ClientsRepository get _clientsRepository =>
      ref.read(clientsRepositoryProvider);

  SettingsRepository get _settingsRepository =>
      ref.read(settingsRepositoryProvider);

  WorkerAttachmentsRepository get _workerAttachmentsRepository =>
      ref.read(workerAttachmentsRepositoryProvider);

  Future<void> _enqueueSessionTransition(Future<void> Function() action) {
    final next = _sessionQueue.then((_) => action());
    _sessionQueue = next.catchError((_) {});
    return next;
  }

  Future<void> _initialize() async {
    final connectivity = ref.read(connectivityServiceProvider);
    final online = await connectivity.isOnline;
    final lastSync = await _repository.getLastSyncTimestamp();
    state = state.copyWith(isOnline: online, lastSyncAt: lastSync);

    final authState = ref.read(authControllerProvider);
    final uid = authState.user?.id;
    if (!authState.isLoading && authState.isSignedIn && uid != null) {
      await _handleAuthenticatedSession(uid, triggerSync: online);
    }
  }

  Future<void> _handleAuthenticatedSession(
    String uid, {
    bool triggerSync = true,
  }) {
    final epoch = ++_sessionEpoch;
    return _enqueueSessionTransition(() async {
      if (_sessionEpoch != epoch ||
          ref.read(authControllerProvider).user?.id != uid) {
        return;
      }

      _stopRealtimeListeners();
      final local = ref.read(localAppointmentsDatasourceProvider);
      final previousAccountUid = await local.getLastAccountUid();
      if (_sessionEpoch != epoch ||
          ref.read(authControllerProvider).user?.id != uid) {
        return;
      }

      if (previousAccountUid != null &&
          previousAccountUid.isNotEmpty &&
          previousAccountUid != uid) {
        final repo = _repository;
        if (repo is AppointmentsRepositoryImpl) {
          await repo.waitForIdle();
        }
        if (_sessionEpoch != epoch ||
            ref.read(authControllerProvider).user?.id != uid) {
          return;
        }
        ref.read(googleCalendarDatasourceProvider).clearCachedCalendar();
        ref.read(googleDriveFilesDatasourceProvider).clearFolderCache();
        ref.read(selectedWorkerFilterProvider.notifier).state = null;
        await ref.read(homeWidgetSyncServiceProvider).clearWidgets();
        await _clientsRepository.clearLocalAttachmentFiles();
        await _workerAttachmentsRepository.clearLocalAttachmentFiles();
        await local.clearAllLocalUserData();
        state = state.copyWith(clearLastSyncAt: true, clearError: true);
      }

      if (_sessionEpoch != epoch ||
          ref.read(authControllerProvider).user?.id != uid) {
        return;
      }

      await local.setLastAccountUid(uid);
      _startRealtimeListeners(uid, epoch);
      if (triggerSync) {
        unawaited(syncNow(silent: true, expectedEpoch: epoch));
      }
    });
  }

  void _startRealtimeListeners(String uid, int epoch) {
    if (_activeCloudUid == uid && _appointmentsCloudSubscription != null) {
      return;
    }

    _stopRealtimeListeners();
    _activeCloudUid = uid;

    bool isCurrentSession() => _sessionEpoch == epoch && _activeCloudUid == uid;

    _appointmentsCloudSubscription = _firestoreDatasource
        .watchAppointments(uid)
        .listen((List<CloudAppointmentDocument> documents) {
          if (!isCurrentSession()) {
            return;
          }
          unawaited(_applyCloudAppointments(documents, uid, epoch));
        }, onError: (_) {});

    _templatesCloudSubscription = _firestoreDatasource
        .watchTemplates(uid)
        .listen((List<CloudTemplateDocument> documents) {
          if (!isCurrentSession()) {
            return;
          }
          unawaited(
            _templatesRepository.applyCloudTemplates(
              documents,
              expectedUserId: uid,
            ),
          );
        }, onError: (_) {});

    _clientsCloudSubscription = _firestoreDatasource.watchClients(uid).listen((
      List<CloudClientDocument> documents,
    ) {
      if (!isCurrentSession()) {
        return;
      }
      unawaited(
        _clientsRepository.applyCloudClients(documents, expectedUserId: uid),
      );
    }, onError: (_) {});

    _attachmentsCloudSubscription = _firestoreDatasource
        .watchClientAttachments(uid)
        .listen((List<CloudAttachmentDocument> documents) {
          if (!isCurrentSession()) {
            return;
          }
          unawaited(
            _clientsRepository.applyCloudAttachments(
              documents,
              expectedUserId: uid,
            ),
          );
        }, onError: (_) {});

    _workerAttachmentsCloudSubscription = _firestoreDatasource
        .watchWorkerAttachments(uid)
        .listen((List<CloudWorkerAttachmentDocument> documents) {
          if (!isCurrentSession()) {
            return;
          }
          unawaited(
            _workerAttachmentsRepository.applyCloudAttachments(
              documents,
              expectedUserId: uid,
            ),
          );
        }, onError: (_) {});

    _settingsCloudSubscription = _firestoreDatasource.watchSettings(uid).listen(
      (CloudSettingsDocument? document) {
        if (!isCurrentSession()) {
          return;
        }
        unawaited(
          _settingsRepository.applyCloudPreferences(
            document,
            expectedUserId: uid,
          ),
        );
      },
      onError: (_) {},
    );
  }

  void _stopRealtimeListeners() {
    _appointmentsCloudSubscription?.cancel();
    _appointmentsCloudSubscription = null;
    _templatesCloudSubscription?.cancel();
    _templatesCloudSubscription = null;
    _clientsCloudSubscription?.cancel();
    _clientsCloudSubscription = null;
    _attachmentsCloudSubscription?.cancel();
    _attachmentsCloudSubscription = null;
    _workerAttachmentsCloudSubscription?.cancel();
    _workerAttachmentsCloudSubscription = null;
    _settingsCloudSubscription?.cancel();
    _settingsCloudSubscription = null;
    _activeCloudUid = null;
  }

  Future<void> _applyCloudAppointments(
    List<CloudAppointmentDocument> documents,
    String uid,
    int epoch,
  ) async {
    if (_sessionEpoch != epoch || _activeCloudUid != uid) {
      return;
    }
    try {
      await _repository.applyCloudSnapshot(documents, expectedUserId: uid);
      if (_sessionEpoch == epoch && _activeCloudUid == uid) {
        state = state.copyWith(lastSyncAt: DateTime.now(), clearError: true);
      }
    } catch (_) {}
  }

  Future<SyncResult> syncNow({bool silent = false, int? expectedEpoch}) async {
    if (expectedEpoch != null && expectedEpoch != _sessionEpoch) {
      return const SyncResult();
    }
    if (state.isSyncing) {
      return state.lastResult ?? const SyncResult();
    }

    final capturedEpoch = expectedEpoch ?? _sessionEpoch;
    state = state.copyWith(isSyncing: true, clearError: true);

    try {
      await _settingsRepository.syncWithCloud();
    } catch (_) {}

    if (capturedEpoch != _sessionEpoch) {
      state = state.copyWith(isSyncing: false);
      return const SyncResult();
    }

    final result = await _repository.synchronize(interactive: !silent);
    var discoveredAttachmentChanges = 0;
    if (!result.wasSkipped && capturedEpoch == _sessionEpoch) {
      try {
        discoveredAttachmentChanges += await _clientsRepository.syncWithCloud();
      } catch (_) {}
      try {
        final prefs = await _settingsRepository.getPreferences();
        discoveredAttachmentChanges += await _workerAttachmentsRepository
            .syncWithCloud(workers: prefs.workers);
      } catch (_) {}
      try {
        await _templatesRepository.syncWithCloud();
      } catch (_) {}
    }

    if (capturedEpoch != _sessionEpoch) {
      state = state.copyWith(isSyncing: false);
      return result;
    }

    final effectiveResult = discoveredAttachmentChanges > 0
        ? SyncResult(
            pushedCreated: result.pushedCreated,
            pushedUpdated: result.pushedUpdated,
            pushedDeleted: result.pushedDeleted,
            pulledUpserted: result.pulledUpserted + discoveredAttachmentChanges,
            pulledDeleted: result.pulledDeleted,
            calendarBackfilled: result.calendarBackfilled,
            usedFullResync: result.usedFullResync,
            syncedAt: result.syncedAt ?? DateTime.now(),
            skippedReason: result.skippedReason,
            errorMessage: result.errorMessage,
          )
        : result;

    state = state.copyWith(
      isSyncing: false,
      lastResult: effectiveResult,
      lastSyncAt: effectiveResult.syncedAt ?? state.lastSyncAt,
      lastError: effectiveResult.hasError
          ? effectiveResult.errorMessage
          : (silent ? null : effectiveResult.skippedReason),
      clearError:
          !effectiveResult.hasError && (silent || !effectiveResult.wasSkipped),
    );

    return effectiveResult;
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncUiState>(
  SyncController.new,
);
