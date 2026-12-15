import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/domain/worker_attachment_entity.dart';
import 'package:nudge/features/settings/presentation/screens/worker_detail_screen.dart';

class _DelayedOpenClientsRepository implements ClientsRepository {
  Completer<File>? nextOpenCompleter;
  int ensureLocalCalls = 0;

  @override
  Future<File> ensureLocalAttachmentFile(
    ClientAttachmentEntity attachment,
  ) async {
    ensureLocalCalls++;
    if (nextOpenCompleter != null) {
      return nextOpenCompleter!.future;
    }
    throw StateError('No completer');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DelayedOpenWorkerRepository implements WorkerAttachmentsRepository {
  Completer<File>? nextOpenCompleter;
  int ensureLocalCalls = 0;

  @override
  Future<File> ensureLocalAttachmentFile(
    WorkerAttachmentEntity attachment,
  ) async {
    ensureLocalCalls++;
    if (nextOpenCompleter != null) {
      return nextOpenCompleter!.future;
    }
    throw StateError('No completer');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubContactsController extends ContactsController {
  @override
  ContactsState build() => const ContactsState(hasLoadedOnce: true);
}

void main() {
  void mockPlatformHaptics() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall _) async => null,
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
  }

  group('Attachment opening loading indicator & tap guard', () {
    testWidgets(
      'ClientDetailScreen shows loading indicator & subtitle while opening file, guards duplicate taps, and clears when finished',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        mockPlatformHaptics();

        final repo = _DelayedOpenClientsRepository();
        final openGate = Completer<File>();
        repo.nextOpenCompleter = openGate;

        final now = DateTime(2026, 12, 14, 10, 0);
        final client = ClientEntity(
          id: 7,
          syncId: 'client-7',
          name: 'Mariana Solís',
          rawPhone: '4611234567',
          phoneE164: '524611234567',
          syncStatus: AppointmentSyncStatus.synced,
          lastModified: now,
        );
        final att = ClientAttachmentEntity(
          id: 51,
          syncId: 'att-51',
          clientId: 7,
          clientSyncId: 'client-7',
          fileName: 'consentimiento.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 20480,
          driveFileId: 'drive_att_51',
          syncStatus: AppointmentSyncStatus.synced,
          createdAt: now,
          lastModified: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clientsRepositoryProvider.overrideWithValue(repo),
              contactsControllerProvider.overrideWith(
                _StubContactsController.new,
              ),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              clientDetailProvider(
                7,
              ).overrideWith((Ref ref) => Stream<ClientEntity?>.value(client)),
              clientAppointmentsProvider(7).overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              clientAttachmentsProvider(7).overrideWith(
                (Ref ref) => Stream<List<ClientAttachmentEntity>>.value(
                  <ClientAttachmentEntity>[att],
                ),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: ClientDetailScreen(clientId: 7),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final fileTile = find.text('consentimiento.pdf');
        await tester.ensureVisible(fileTile);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('attachment_opening_indicator_51')),
          findsNothing,
        );

        // Tap once while download/open is pending.
        await tester.tap(fileTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(repo.ensureLocalCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('attachment_opening_indicator_51')),
          findsOneWidget,
        );
        expect(find.byType(ExpressiveWavyCircularIndicator), findsNWidgets(2));
        expect(find.text('Cargando archivo...'), findsOneWidget);

        // Second tap while loading must be ignored.
        await tester.tap(fileTile);
        await tester.pump();
        expect(repo.ensureLocalCalls, 1);

        // Completing (or failing when offline/removed) clears the loading state cleanly.
        openGate.completeError(const HttpException('Offline'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('attachment_opening_indicator_51')),
          findsNothing,
        );
        expect(find.text('Cargando archivo...'), findsNothing);
      },
    );

    testWidgets(
      'WorkerDetailScreen shows loading indicator & subtitle while opening file, guards duplicate taps, and clears when finished',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        mockPlatformHaptics();

        final repo = _DelayedOpenWorkerRepository();
        final openGate = Completer<File>();
        repo.nextOpenCompleter = openGate;

        final now = DateTime(2026, 12, 14, 10, 0);
        const worker = WorkerProfile(
          id: 'w_ana',
          name: 'Dra. Ana',
          colorId: '7',
        );
        final att = WorkerAttachmentEntity(
          id: 88,
          syncId: 'watt-88',
          workerId: 'w_ana',
          fileName: 'titulo.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 10240,
          driveFileId: 'drive_watt_88',
          syncStatus: AppointmentSyncStatus.synced,
          createdAt: now,
          lastModified: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workerAttachmentsRepositoryProvider.overrideWithValue(repo),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(
                    multiWorkerEnabled: true,
                    workers: const <WorkerProfile>[worker],
                    updatedAt: DateTime.utc(2026),
                  ),
                ),
              ),
              workerAttachmentsProvider('w_ana').overrideWith(
                (Ref ref) => Stream<List<WorkerAttachmentEntity>>.value(
                  <WorkerAttachmentEntity>[att],
                ),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: WorkerDetailScreen(workerId: 'w_ana'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final fileTile = find.text('titulo.pdf');
        await tester.ensureVisible(fileTile);
        await tester.pumpAndSettle();

        await tester.tap(fileTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(repo.ensureLocalCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('attachment_opening_indicator_88')),
          findsOneWidget,
        );
        expect(find.byType(ExpressiveWavyCircularIndicator), findsNWidgets(2));
        expect(find.text('Cargando archivo...'), findsOneWidget);

        await tester.tap(fileTile);
        await tester.pump();
        expect(repo.ensureLocalCalls, 1);

        openGate.completeError(const HttpException('Offline'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('attachment_opening_indicator_88')),
          findsNothing,
        );
        expect(find.text('Cargando archivo...'), findsNothing);
      },
    );
  });
}
