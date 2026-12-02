import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/sync_api_models.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/local/pending_handover_secret_store.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/sync/sync_screen.dart';

import '../../support/platform_feedback.dart';
import '../core/kennung_finder.dart';
import '../core/signal_budget.dart';

void main() {
  testWidgets('source handover reveals its one-time code after confirmation', (
    tester,
  ) async {
    String? clipboardText;
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String?;
        return null;
      }
      if (call.method == 'Clipboard.getData') return {'text': clipboardText};
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: SyncScreen(
          sync: sync,
          isOnline: true,
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          apiOrigin: 'https://gainer.markfort.xyz',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dieses Gerät ablösen'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Änderungen auf diesem Gerät werden angehalten. Nach dem Wechsel kann nur das neue Gerät Daten ändern.',
      ),
      findsOneWidget,
    );
    expect(find.text('one_time-code-123'), findsNothing);
    await tester.tap(find.text('Übergabe starten'));
    await tester.pumpAndSettle();

    expect(find.text('Dein Einmalcode'), findsOneWidget);
    expect(find.textContaining('one_time-code-123'), findsOneWidget);
    expect(sync.lastRequestId, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(sync.pending?.phase, 'sourceBegan');
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Wechselcode kopieren'));
    tester.takeAnnouncements();
    haptics.clear();
    await tester.tap(find.text('Wechselcode kopieren'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('in die Zwischenablage kopiert'),
      findsOneWidget,
    );
    await tester.tap(find.text('Kopieren'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('gainer-sync-handover'));
    expect(find.text('Kopiert'), findsOneWidget);
    // Nur einmal Rückmeldung: die Statusmeldung danach bleibt still.
    expect(tester.takeAnnouncements().map((a) => a.message), ['Kopiert']);
    expect(haptics, hasLength(1));
    await tester.pump(gainerConfirmationDuration);
    await tester.pumpAndSettle();
    expect(find.text('Kopiert'), findsNothing);
  });

  testWidgets('expired source handover disables copy and code reveal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..pending = PendingHandoverRecord(
        apiOrigin: 'https://gainer.markfort.xyz',
        accountId: 'a1234567-1234-4234-8234-123456789abc',
        requestId: 'd1234567-1234-4234-8234-123456789abc',
        sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
        phase: 'sourceBegan',
        expiresAtUtc: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
        handoverId: 'c1234567-1234-4234-8234-123456789abc',
        frozenRevision: 41,
        oneTimeCode: 'one_time-code-123',
      );
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: SyncScreen(
          sync: sync,
          isOnline: true,
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          apiOrigin: 'https://gainer.markfort.xyz',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(findKennung('Übergabe abgelaufen'), findsOneWidget);
    expect(find.textContaining('Brich die Übergabe ab'), findsOneWidget);
    await tester.ensureVisible(find.text('Wechselcode kopieren'));
    await tester.tap(find.text('Wechselcode kopieren'));
    await tester.pumpAndSettle();
    expect(find.text('Wechselcode kopieren?'), findsNothing);
    await tester.tap(find.text('Einmalcode'));
    await tester.pumpAndSettle();
    expect(find.text('Einmalcode anzeigen'), findsNothing);
    expect(find.text('Übergabe abbrechen'), findsOneWidget);
  });

  testWidgets('handover expiring while the screen is open locks its actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..pending = PendingHandoverRecord(
        apiOrigin: 'https://gainer.markfort.xyz',
        accountId: 'a1234567-1234-4234-8234-123456789abc',
        requestId: 'd1234567-1234-4234-8234-123456789abc',
        sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
        phase: 'sourceBegan',
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(minutes: 5)),
        handoverId: 'c1234567-1234-4234-8234-123456789abc',
        frozenRevision: 41,
        oneTimeCode: 'one_time-code-123',
      );
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: SyncScreen(
          sync: sync,
          isOnline: true,
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          apiOrigin: 'https://gainer.markfort.xyz',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(findKennung('Übergabe bereit'), findsOneWidget);

    await tester.pump(const Duration(minutes: 5, seconds: 1));

    expect(findKennung('Übergabe abgelaufen'), findsOneWidget);
    expect(find.textContaining('Brich die Übergabe ab'), findsOneWidget);
  });

  testWidgets('popping during a pending handover stops follow-up view work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..beginGate = Completer<BeginSyncHandoverResponse>();
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => SyncScreen(
                      sync: sync,
                      isOnline: true,
                      accountId: 'a1234567-1234-4234-8234-123456789abc',
                      apiOrigin: 'https://gainer.markfort.xyz',
                    ),
                  ),
                ),
                child: const Text('Open Sync'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sync'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dieses Gerät ablösen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übergabe starten'));
    await tester.pumpAndSettle();
    expect(sync.beginCalls, 1);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    sync.beginGate!.complete(
      BeginSyncHandoverResponse(
        handoverId: 'c1234567-1234-4234-8234-123456789abc',
        oneTimeCode: 'one_time-code-123',
        frozenRevision: 41,
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    await tester.pump();

    expect(sync.pendingReads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expired target handover offers explicit local recovery', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..pending = PendingHandoverRecord(
        apiOrigin: 'https://gainer.markfort.xyz',
        accountId: 'a1234567-1234-4234-8234-123456789abc',
        requestId: 'd1234567-1234-4234-8234-123456789abc',
        sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
        targetClientId: 'target-client',
        handoverId: 'c1234567-1234-4234-8234-123456789abc',
        phase: 'targetCompletePending',
        frozenRevision: 41,
        expiresAtUtc: DateTime.now().toUtc().subtract(
          const Duration(minutes: 1),
        ),
        oneTimeCode: 'one_time-code-123',
      );
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: SyncScreen(
          sync: sync,
          isOnline: true,
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          apiOrigin: 'https://gainer.markfort.xyz',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nach Serverprüfung lokal freigeben'), findsOneWidget);

    await tester.tap(find.text('Nach Serverprüfung lokal freigeben'));
    await tester.pumpAndSettle();

    expect(sync.recoveryCalls, 1);
    expect(
      find.textContaining('Dieses Gerät bleibt schreibgeschützt'),
      findsOneWidget,
    );
  });

  testWidgets(
    'handover requires confirmation and submits the full source bundle',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sync = _SyncActions();
      final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          home: SyncScreen(
            sync: sync,
            isOnline: true,
            accountId: 'a1234567-1234-4234-8234-123456789abc',
            apiOrigin: 'https://gainer.markfort.xyz',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dieses Gerät ablösen'), findsOneWidget);
      await _openManualEntry(tester);
      await tester.enterText(
        find.byType(CupertinoTextField).at(0),
        '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}',
      );
      tester.testTextInput.hide();
      await tester.pump();
      await tester.tap(find.text('Wechselcode einfügen'));
      await tester.pump();
      await tester.ensureVisible(find.text('Gerätewechsel bestätigen'));
      await tester.tap(find.text('Gerätewechsel bestätigen'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Dieses Gerät wird zum aktiven Gerät. Das bisherige kann danach keine Daten mehr ändern.',
        ),
        findsOneWidget,
      );
      expect(sync.completed, isNull);

      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(sync.completed, isNotNull);
      expect(
        sync.completed!.handoverId,
        'c1234567-1234-4234-8234-123456789abc',
      );
      expect(sync.completed!.oneTimeCode, 'one_time-code-123');
      expect(
        sync.completed!.sourceClientId,
        'b1234567-1234-4234-8234-123456789abc',
      );
      expect(sync.completed!.frozenRevision, 41);
      expect(sync.completed!.expiresAtUtc, expiry);
    },
  );

  testWidgets('non-writer device cannot start a handover and says why', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    await tester.pumpWidget(_app(sync, isWriter: false));
    await tester.pumpAndSettle();

    expect(find.text('Anderes Gerät'), findsOneWidget);
    expect(
      find.textContaining('Nur auf dem aktiven Gerät möglich'),
      findsOneWidget,
    );
    await tester.tap(find.text('Dieses Gerät ablösen'));
    await tester.pumpAndSettle();
    expect(find.text('Übergabe starten'), findsNothing);
    expect(sync.beginCalls, 0);
  });

  testWidgets('„Jetzt synchronisieren“ syncs like Mehr and reloads the page', (
    tester,
  ) async {
    final sync = _SyncActions();
    await tester.pumpWidget(
      _app(
        sync,
        synchronize: ({bool takeOverWriting = false}) =>
            sync.synchronize(takeOverWriting: takeOverWriting),
      ),
    );
    await tester.pumpAndSettle();
    final readsBefore = sync.pendingReads;

    // Ein Name für eine Aktion: kein zweites „Status aktualisieren“.
    expect(find.text('Status aktualisieren'), findsNothing);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();

    expect(sync.synchronizeCalls, 1);
    expect(sync.pendingReads, readsBefore + 1);
    expect(find.text('Änderungen synchronisiert.'), findsOneWidget);
  });

  testWidgets('writer device shows its role and can start a handover', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_SyncActions()));
    await tester.pumpAndSettle();

    expect(find.text('Dieses Gerät'), findsOneWidget);
    expect(
      find.textContaining('Nur auf dem aktiven Gerät möglich'),
      findsNothing,
    );
    await tester.tap(find.text('Dieses Gerät ablösen'));
    await tester.pumpAndSettle();
    expect(find.text('Übergabe starten'), findsOneWidget);
  });

  for (final (width, scale) in [
    (390.0, 1.3),
    (390.0, 2.0),
    (320.0, 1.0),
    (320.0, 1.3),
  ]) {
    testWidgets('writer rows do not overflow at $width pt, text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(_SyncActions(), isWriter: false, textScale: scale),
      );
      await tester.pumpAndSettle();
      for (final text in [
        'Aktives Gerät',
        'Anderes Gerät',
        'Dieses Gerät ablösen',
      ]) {
        await tester.scrollUntilVisible(
          find.text(text),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(text), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'expired target recovery that makes this device writer notifies',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sync = _SyncActions()
        ..recoveryBecomesWriter = true
        ..pending = PendingHandoverRecord(
          apiOrigin: 'https://gainer.markfort.xyz',
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          requestId: 'd1234567-1234-4234-8234-123456789abc',
          sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
          targetClientId: 'target-client',
          handoverId: 'c1234567-1234-4234-8234-123456789abc',
          phase: 'targetCompletePending',
          frozenRevision: 41,
          expiresAtUtc: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
          oneTimeCode: 'one_time-code-123',
        );
      var becameWriter = 0;
      await tester.pumpWidget(
        _app(sync, isWriter: false, onBecameWriter: () => becameWriter++),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nach Serverprüfung lokal freigeben'));
      await tester.pumpAndSettle();

      expect(sync.recoveryCalls, 1);
      expect(becameWriter, 1);
    },
  );

  testWidgets('unknown writer role claims nothing but still allows handover', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    await tester.pumpWidget(_app(sync, isWriter: null));
    await tester.pumpAndSettle();

    expect(find.text('Wird geprüft …'), findsOneWidget);
    expect(find.text('Dieses Gerät'), findsNothing);
    expect(find.text('Anderes Gerät'), findsNothing);
    expect(
      find.textContaining('Nur auf dem aktiven Gerät möglich'),
      findsNothing,
    );
    await tester.tap(find.text('Dieses Gerät ablösen'));
    await tester.pumpAndSettle();
    expect(find.text('Übergabe starten'), findsOneWidget);
  });

  testWidgets('role row shows this device after a completed handover', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    final writer = ValueNotifier<bool?>(false);
    addTearDown(writer.dispose);
    final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
    await tester.pumpWidget(
      ValueListenableBuilder<bool?>(
        valueListenable: writer,
        builder: (_, value, _) => _app(
          sync,
          isWriter: value,
          onBecameWriter: () => writer.value = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Anderes Gerät'), findsOneWidget);
    await _openManualEntry(tester);
    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pump();
    await tester.ensureVisible(find.text('Gerätewechsel bestätigen'));
    await tester.tap(find.text('Gerätewechsel bestätigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    expect(find.text('Dieses Gerät'), findsOneWidget);
    expect(find.text('Anderes Gerät'), findsNothing);
  });

  testWidgets('resuming a target handover clears the accept form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    var becameWriter = 0;
    final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
    await tester.pumpWidget(_app(sync, onBecameWriter: () => becameWriter++));
    await tester.pumpAndSettle();
    await _openManualEntry(tester);
    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pump();
    expect(find.textContaining('Erkannt: Gerät b1234567'), findsOneWidget);

    sync.pending = PendingHandoverRecord(
      apiOrigin: 'https://gainer.markfort.xyz',
      accountId: 'a1234567-1234-4234-8234-123456789abc',
      requestId: 'd1234567-1234-4234-8234-123456789abc',
      sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
      targetClientId: 'target-client',
      handoverId: 'c1234567-1234-4234-8234-123456789abc',
      phase: 'targetCompletePending',
      frozenRevision: 41,
      expiresAtUtc: expiry,
      oneTimeCode: 'one_time-code-123',
    );
    await _pullToRefresh(tester);
    await tester.tap(find.text('Übernahme fortsetzen'));
    await tester.pumpAndSettle();

    expect(sync.completed, isNotNull);
    expect(becameWriter, 1);
    expect(find.textContaining('Erkannt: Gerät b1234567'), findsNothing);
    final fields = tester.widgetList<CupertinoTextField>(
      find.byType(CupertinoTextField),
    );
    expect(fields, isNotEmpty);
    for (final field in fields) {
      expect(field.controller!.text, isEmpty);
    }
  });

  testWidgets('pasting reads the clipboard again after an invalid paste', (
    tester,
  ) async {
    var clipboardText = 'kein Paket';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return {'text': clipboardText};
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
    await tester.pumpWidget(_app(_SyncActions()));
    await tester.pumpAndSettle();

    // Ohne sichtbares Textfeld bleibt ein ungültiger Inhalt nicht hängen.
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wechselcode ungültig'), findsOneWidget);

    clipboardText =
        '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}';
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Erkannt: Gerät b1234567'), findsOneWidget);
    expect(find.byType(CupertinoTextField), findsNothing);
  });

  testWidgets('successful handover completion clears the accept form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions();
    final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();
    await _openManualEntry(tester);
    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pump();
    expect(find.textContaining('Gerät b1234567'), findsOneWidget);

    await tester.ensureVisible(find.text('Gerätewechsel bestätigen'));
    await tester.tap(find.text('Gerätewechsel bestätigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(sync.completed, isNotNull);

    final fields = tester.widgetList<CupertinoTextField>(
      find.byType(CupertinoTextField),
    );
    expect(fields, isNotEmpty);
    for (final field in fields) {
      expect(field.controller!.text, isEmpty);
    }
    expect(find.textContaining('Erkannt: Gerät b1234567'), findsNothing);
    final confirm = tester.widget<GainerPillButton>(
      find.byKey(const ValueKey('sync-confirm-handover')),
    );
    expect(confirm.onPressed, isNull);
  });

  testWidgets('conflict resolution is explicit and shows destructive warning', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..conflicts = [
        LocalConflictRecord(
          conflictId: 'conflict-1',
          aggregateType: 'daily-check-in',
          aggregateId: 'resource-1',
          createdAtUtc: DateTime.utc(2026, 10, 12),
          code: 'version_conflict',
          detail: {'message': 'Neue Serverversion vorhanden.'},
        ),
      ]
      ..infos = {
        'conflict-1': _info(title: '2026-10-12', hasServerState: true),
      };
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();
    expect(find.text('Check-in · 2026-10-12'), findsOneWidget);
    expect(
      find.textContaining('Auf dem Server gibt es eine neuere Version'),
      findsOneWidget,
    );

    await tester.tap(find.text('Check-in · 2026-10-12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Serverstand nutzen'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Die ausstehenden lokalen Änderungen dieses Eintrags werden verworfen und durch den letzten Serverstand ersetzt.',
      ),
      findsOneWidget,
    );
    expect(sync.acceptedConflictIds, isEmpty);
    await tester.tap(find.text('Serverstand nutzen').last);
    await tester.pumpAndSettle();
    expect(sync.acceptedConflictIds, ['conflict-1']);
  });

  testWidgets('source handover reveals the one-time code only on request', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..pending = PendingHandoverRecord(
        apiOrigin: 'https://gainer.markfort.xyz',
        accountId: 'a1234567-1234-4234-8234-123456789abc',
        requestId: 'd1234567-1234-4234-8234-123456789abc',
        sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
        targetClientId: 'target-client',
        handoverId: 'c1234567-1234-4234-8234-123456789abc',
        phase: 'sourceBegan',
        frozenRevision: 41,
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(hours: 1)),
        oneTimeCode: 'one_time-code-123',
      );
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: SyncScreen(
          sync: sync,
          isOnline: true,
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          apiOrigin: 'https://gainer.markfort.xyz',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('one_time-code-123'), findsNothing);

    await tester.tap(find.text('Einmalcode'));
    await tester.pumpAndSettle();
    expect(find.text('Einmalcode anzeigen'), findsOneWidget);
    expect(find.textContaining('one_time-code-123'), findsOneWidget);
  });

  testWidgets('local retry conflict action asks before resubmitting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..conflicts = [
        LocalConflictRecord(
          conflictId: 'conflict-2',
          aggregateType: 'workout',
          aggregateId: 'workout-7',
          createdAtUtc: DateTime.utc(2026, 10, 12),
          code: 'version_conflict',
          detail: {'message': 'Neue Serverversion vorhanden.'},
        ),
      ]
      ..infos = {
        'conflict-2': _info(
          title: 'Push',
          hasServerState: true,
          canRetry: true,
        ),
      };
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Training · Push'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lokale Änderung erneut senden'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Die ausstehende lokale Änderung wird mit einer neuen sicheren Änderungs-ID gegen die aktuelle Serverversion gesendet. Der Vorgang kann erneut abgelehnt werden.',
      ),
      findsOneWidget,
    );
    expect(sync.retriedConflictIds, isEmpty);

    await tester.tap(find.text('Erneut senden'));
    await tester.pumpAndSettle();
    expect(sync.retriedConflictIds, ['conflict-2']);
  });

  testWidgets(
    'permanent rejections offer no resend; unknown entries can be discarded',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sync = _SyncActions()
        ..conflicts = [
          _conflict('c-known', 'daily-check-in', 'invalid_payload'),
          _conflict('c-new', 'water-intake-day', 'water_day_exists'),
        ]
        ..infos = {
          // Der Server hat eine Kopie, lehnt den lokalen Stand aber dauerhaft
          // ab: Erneut senden scheiterte immer.
          'c-known': _info(
            title: '2026-10-12',
            hasServerState: true,
            canForce: false,
          ),
          'c-new': _info(
            title: '2026-10-13',
            hasServerState: true,
            canForce: false,
            discardsLocal: true,
          ),
        };
      await tester.pumpWidget(_app(sync));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Check-in · 2026-10-12'));
      await tester.pumpAndSettle();
      expect(find.text('Serverstand nutzen'), findsOneWidget);
      expect(find.text('Lokale Änderung erneut senden'), findsNothing);
      expect(find.text('Verwerfen'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Wasser · 2026-10-13'));
      await tester.pumpAndSettle();
      expect(find.text('Serverstand nutzen'), findsNothing);
      expect(find.text('Lokale Änderung erneut senden'), findsNothing);
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(find.text('Eintrag verwerfen?'), findsOneWidget);
      expect(sync.acceptedConflictIds, isEmpty);
      await tester.tap(find.text('Verwerfen').last);
      await tester.pumpAndSettle();
      expect(sync.acceptedConflictIds, ['c-new']);
    },
  );

  testWidgets(
    'conflict row names the resource and the reason; no server copy',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sync = _SyncActions()
        ..conflicts = [
          _conflict('c-1', 'workout', 'active_workout_exists'),
          _conflict('c-2', 'workout', 'validation_failed'),
          _conflict('c-3', 'custom-exercise', 'validation_failed'),
          _conflict('c-4', 'training-plan', 'resource_not_found'),
          _conflict('c-5', 'unknown-type', 'something_else'),
        ]
        ..infos = {
          'c-1': _info(title: 'Push · 17.10.2026'),
          'c-2': _info(title: 'Pull · 16.10.2026'),
          'c-3': _info(title: 'Rudern'),
          'c-4': _info(title: 'Plan A'),
        };
      await tester.pumpWidget(_app(sync));
      await tester.pumpAndSettle();

      expect(find.text('Training · Push · 17.10.2026'), findsOneWidget);
      expect(
        find.textContaining('Ein anderes Training war noch aktiv'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Übung oder Plan fehlt auf dem Server'),
        findsOneWidget,
      );
      expect(find.text('Übung · Rudern'), findsOneWidget);
      expect(
        find.textContaining('Der Server hat die Daten abgelehnt'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Auf dem Server nicht gefunden'),
        findsOneWidget,
      );
      expect(find.text('Eintrag · aaaaaaaa'), findsOneWidget);
      expect(
        find.textContaining('Der Server hat die Änderung abgelehnt'),
        findsOneWidget,
      );

      await tester.tap(find.text('Training · Push · 17.10.2026'));
      await tester.pumpAndSettle();
      expect(find.text('Lokalen Stand erzwingen'), findsOneWidget);
      expect(find.text('Serverstand nutzen'), findsNothing);
      expect(find.text('Lokale Änderung erneut senden'), findsNothing);
    },
  );

  testWidgets('a new error far below is scrolled into view and announced', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final feedback = HapticRecorder(tester);
    final sync = _SyncActions();
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();

    await _openManualEntry(tester);

    await tester.enterText(find.byType(CupertinoTextField).at(0), 'kein Paket');
    tester.testTextInput.hide();
    await tester.pump();
    await tester.ensureVisible(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();

    final message = find.textContaining('Wechselcode ungültig');
    expect(message, findsOneWidget);
    final top = tester.getTopLeft(message).dy;
    expect(top, inInclusiveRange(0, 844));
    final announcement = tester.takeAnnouncements().single;
    expect(announcement.message, startsWith('Wechselcode ungültig'));
    expect(announcement.assertiveness, Assertiveness.assertive);
    expect(feedback.haptics, ['HapticFeedbackType.errorNotification']);
  });

  testWidgets('the same error after a second try is reported again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final feedback = HapticRecorder(tester);
    await tester.pumpWidget(_app(_SyncActions()));
    await tester.pumpAndSettle();

    await _openManualEntry(tester);

    await tester.enterText(find.byType(CupertinoTextField).at(0), 'kein Paket');
    tester.testTextInput.hide();
    await tester.pump();
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.ensureVisible(find.text('Wechselcode einfügen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wechselcode einfügen'));
      await tester.pumpAndSettle();
    }

    expect(tester.takeAnnouncements(), hasLength(2));
    expect(feedback.haptics, [
      'HapticFeedbackType.errorNotification',
      'HapticFeedbackType.errorNotification',
    ]);
  });

  testWidgets('valid handover data keeps the details and confirm in view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final expiry = DateTime.now().toUtc().add(const Duration(hours: 1));
    await tester.pumpWidget(_app(_SyncActions()));
    await tester.pumpAndSettle();

    await _openManualEntry(tester);

    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      '{"kind":"gainer-sync-handover","version":1,"accountId":"a1234567-1234-4234-8234-123456789abc","apiOrigin":"https://gainer.markfort.xyz","sourceClientId":"b1234567-1234-4234-8234-123456789abc","handoverId":"c1234567-1234-4234-8234-123456789abc","oneTimeCode":"one_time-code-123","frozenRevision":41,"expiresAtUtc":"${expiry.toIso8601String()}"}',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.ensureVisible(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final before = page.position.pixels;
    await tester.tap(find.text('Wechselcode einfügen'));
    await tester.pumpAndSettle();

    // Kein Sprung nach oben zur Statusmeldung; sie wird nur angesagt.
    expect(page.position.pixels, before);
    expect(
      tester.takeAnnouncements().single.message,
      startsWith('Wechselcode ist gültig'),
    );
  });

  testWidgets('a failed first load is silent, a failed refresh is not', (
    tester,
  ) async {
    final feedback = HapticRecorder(tester);
    final sync = _SyncActions()..failReads = 1;
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();

    expect(
      find.text('Sync-Status kann gerade nicht geladen werden.'),
      findsOneWidget,
    );
    expect(feedback.haptics, isEmpty);
    expect(tester.takeAnnouncements(), hasLength(1));

    sync.failReads = 1;
    await _pullToRefresh(tester);

    // Ziehen zum Aktualisieren gibt beim Auslösen selbst einen Impuls.
    expect(feedback.haptics, [
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.errorNotification',
    ]);
    expect(tester.takeAnnouncements(), hasLength(1));
  });

  testWidgets('forcing one conflict asks first, then forces and syncs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..conflicts = [_conflict('c-1', 'workout', 'active_workout_exists')]
      ..infos = {'c-1': _info(title: 'Push')};
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Training · Push'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lokalen Stand erzwingen'));
    await tester.pumpAndSettle();
    expect(find.text('Lokalen Stand erzwingen?'), findsOneWidget);
    expect(find.textContaining('überschrieben'), findsOneWidget);
    expect(sync.forcedConflictIds, isEmpty);

    await tester.tap(find.text('Erzwingen'));
    await tester.pumpAndSettle();
    expect(sync.forcedConflictIds, ['c-1']);
    expect(sync.synchronizeCalls, 1);
    expect(
      find.text('Lokaler Stand erzwungen und synchronisiert.'),
      findsOneWidget,
    );
    expect(find.text('Keine ungelösten Konflikte'), findsOneWidget);
  });

  testWidgets('selection mode forces all selected conflicts in send order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..conflicts = [
        _conflict('c-workout', 'workout', 'validation_failed'),
        _conflict('c-exercise', 'custom-exercise', 'validation_failed'),
        _conflict('c-server', 'training-plan', 'stale_base_version'),
      ]
      ..infos = {
        'c-workout': _info(
          title: 'Push',
          queuedAt: DateTime.utc(2026, 10, 17, 9),
        ),
        'c-exercise': _info(
          title: 'Rudern',
          queuedAt: DateTime.utc(2026, 10, 17, 8),
        ),
        'c-server': _info(
          title: 'Plan A',
          hasServerState: true,
          canForce: false,
        ),
      };
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();
    expect(find.text('Alle auswählen'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('sync-select-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 von 3 ausgewählt'), findsOneWidget);
    await tester.tap(find.text('Alle auswählen'));
    await tester.pumpAndSettle();
    expect(find.text('3 von 3 ausgewählt'), findsOneWidget);
    expect(find.text('Auswahl aufheben'), findsOneWidget);
    await tester.tap(find.text('Auswahl aufheben'));
    await tester.pumpAndSettle();
    expect(find.text('0 von 3 ausgewählt'), findsOneWidget);

    // Ohne Auswahl sind beide Sammelaktionen gesperrt.
    await tester.tap(find.byKey(const ValueKey('sync-force-selected')));
    await tester.pumpAndSettle();
    expect(find.text('Erzwingen'), findsNothing);

    await tester.tap(find.text('Training · Push'));
    await tester.tap(find.text('Übung · Rudern'));
    await tester.pumpAndSettle();
    expect(find.text('2 von 3 ausgewählt'), findsOneWidget);
    // VoiceOver hört den Zustand, nicht nur ein Symbol.
    expect(
      tester.getSemantics(
        find.byKey(const ValueKey('sync-conflict-c-workout')),
      ),
      isSemantics(isSelected: true, isButton: true),
    );
    await tester.tap(find.byKey(const ValueKey('sync-force-selected')));
    await tester.pumpAndSettle();
    expect(
      find.text('Lokalen Stand für 2 Einträge erzwingen?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Erzwingen'));
    await tester.pumpAndSettle();

    expect(sync.forcedConflictIds, ['c-exercise', 'c-workout']);
    expect(sync.synchronizeCalls, 1);
    expect(find.byKey(const ValueKey('sync-select-start')), findsOneWidget);
  });

  testWidgets('selection accepts the server state only where a copy exists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sync = _SyncActions()
      ..conflicts = [
        _conflict('c-a', 'workout', 'stale_base_version'),
        _conflict('c-b', 'workout', 'active_workout_exists'),
      ]
      ..infos = {
        'c-a': _info(title: 'A', hasServerState: true),
        'c-b': _info(title: 'B'),
      };
    await tester.pumpWidget(_app(sync));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sync-select-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alle auswählen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sync-accept-selected')));
    await tester.pumpAndSettle();
    expect(find.text('Serverstand übernehmen?'), findsOneWidget);
    await tester.tap(find.text('Serverstand nutzen'));
    await tester.pumpAndSettle();

    expect(sync.acceptedConflictIds, ['c-a']);
    expect(find.byKey(const ValueKey('sync-select-start')), findsOneWidget);
    expect(find.text('Training · B'), findsOneWidget);
    expect(find.text('Training · A'), findsNothing);
  });

  group('Graphit', () {
    void tall(WidgetTester tester) {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Finder glyph(GainerGlyph kind) => find.byWidgetPredicate(
      (widget) => widget is GainerGlyphIcon && widget.glyph == kind,
    );

    testWidgets('Kopf „Hierher wechseln“ ist eine Kennung', (tester) async {
      tall(tester);
      await tester.pumpWidget(_app(_SyncActions()));
      await tester.pumpAndSettle();

      expect(findKennung('Hierher wechseln'), findsOneWidget);
      expect(find.text('Auf dieses Gerät wechseln'), findsNothing);
      expect(findKennung('Gerätewechsel'), findsOneWidget);
    });

    testWidgets('Fehler oben tragen das Achteck in Rot, ohne doppelte '
        'Ansage', (tester) async {
      tall(tester);
      await tester.pumpWidget(_app(_SyncActions()));
      await tester.pumpAndSettle();
      await _openManualEntry(tester);
      await tester.enterText(
        find.byType(CupertinoTextField).at(0),
        'kein Paket',
      );
      tester.testTextInput.hide();
      await tester.pump();
      await tester.ensureVisible(find.text('Wechselcode einfügen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wechselcode einfügen'));
      await tester.pumpAndSettle();

      const message =
          'Wechselcode ungültig, abgelaufen oder für ein anderes Konto '
          'bestimmt.';
      expect(find.text(message), findsOneWidget);
      expect(glyph(GainerGlyph.error), findsOneWidget);
      final colors = GainerDesign.colorsOf(tester.element(find.text(message)));
      expect(
        tester.widget<GainerGlyphIcon>(glyph(GainerGlyph.error)).color,
        colors.destructive,
      );
      expect(
        tester.widget<Text>(find.text(message)).style?.color,
        colors.destructive,
      );
      expect(tester.takeAnnouncements(), hasLength(1));
    });

    testWidgets('unbekannter Übergabeschritt warnt mit dem Dreieck', (
      tester,
    ) async {
      tall(tester);
      final sync = _SyncActions()
        ..pending = const PendingHandoverRecord(
          apiOrigin: 'https://gainer.markfort.xyz',
          accountId: 'a1234567-1234-4234-8234-123456789abc',
          requestId: 'd1234567-1234-4234-8234-123456789abc',
          sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
          phase: 'unbekannt',
          expiresAtUtc: null,
        );
      await tester.pumpWidget(_app(sync));
      await tester.pumpAndSettle();

      expect(find.textContaining('nicht sicher zuordnen'), findsOneWidget);
      expect(glyph(GainerGlyph.warning), findsOneWidget);
    });

    testWidgets('ohne vollständigen Wechselcode keine Signaltaste', (
      tester,
    ) async {
      tall(tester);
      await tester.pumpWidget(_app(_SyncActions()));
      await tester.pumpAndSettle();

      expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
    });
  });
}

ConflictResourceInfo _info({
  String? title,
  bool hasServerState = false,
  bool canForce = true,
  bool canRetry = false,
  bool discardsLocal = false,
  DateTime? queuedAt,
}) => ConflictResourceInfo(
  title: title,
  hasServerState: hasServerState,
  canForceLocal: canForce,
  canRetry: canRetry,
  discardsLocal: discardsLocal,
  firstQueuedAtUtc: queuedAt ?? DateTime.utc(2026, 10, 17, 8),
  firstSequence: 1,
);

LocalConflictRecord _conflict(String id, String type, String code) =>
    LocalConflictRecord(
      conflictId: id,
      aggregateType: type,
      aggregateId: 'aaaaaaaa-1234-4234-8234-123456789abc',
      createdAtUtc: DateTime.utc(2026, 10, 12),
      code: code,
      detail: {'message': 'abgelehnt'},
    );

Widget _app(
  MobileSyncActions sync, {
  bool? isWriter = true,
  double textScale = 1,
  VoidCallback? onBecameWriter,
  Future<SyncRunReport> Function({bool takeOverWriting})? synchronize,
}) => CupertinoApp(
  theme: GainerTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: SyncScreen(
    sync: sync,
    isOnline: true,
    accountId: 'a1234567-1234-4234-8234-123456789abc',
    apiOrigin: 'https://gainer.markfort.xyz',
    isWriter: isWriter,
    onBecameWriter: onBecameWriter,
    synchronize: synchronize,
  ),
);

class _SyncActions implements MobileSyncActions {
  List<LocalConflictRecord> conflicts = [];
  Map<String, ConflictResourceInfo> infos = {};
  final forcedConflictIds = <String>[];
  int synchronizeCalls = 0;
  List<String> acceptedConflictIds = [];
  CompleteHandoverInput? completed;
  PendingHandoverRecord? pending;
  String? lastRequestId;
  Completer<BeginSyncHandoverResponse>? beginGate;
  int beginCalls = 0;
  int pendingReads = 0;
  int recoveryCalls = 0;
  bool recoveryBecomesWriter = false;
  final retriedConflictIds = <String>[];

  /// So viele folgende Lesezugriffe schlagen fehl.
  int failReads = 0;

  @override
  Future<PendingHandoverRecord?> readPendingHandover() async {
    pendingReads++;
    if (failReads > 0) {
      failReads--;
      throw StateError('read failed');
    }
    return pending;
  }

  @override
  Future<BeginSyncHandoverResponse> beginHandover({
    required String requestId,
  }) async {
    beginCalls++;
    lastRequestId = requestId;
    if (beginGate != null) return beginGate!.future;
    final expiresAtUtc = DateTime.now().toUtc().add(const Duration(hours: 1));
    pending = PendingHandoverRecord(
      apiOrigin: 'https://gainer.markfort.xyz',
      accountId: 'a1234567-1234-4234-8234-123456789abc',
      requestId: requestId,
      sourceClientId: 'b1234567-1234-4234-8234-123456789abc',
      phase: 'sourceBegan',
      expiresAtUtc: expiresAtUtc,
      handoverId: 'c1234567-1234-4234-8234-123456789abc',
      frozenRevision: 41,
      oneTimeCode: 'one_time-code-123',
    );
    return BeginSyncHandoverResponse(
      handoverId: 'c1234567-1234-4234-8234-123456789abc',
      oneTimeCode: 'one_time-code-123',
      frozenRevision: 41,
      expiresAtUtc: expiresAtUtc,
    );
  }

  @override
  Future<CompleteSyncHandoverResponse> completeHandover({
    required String handoverId,
    required String oneTimeCode,
    required int frozenRevision,
    required String sourceClientId,
    required DateTime expiresAtUtc,
  }) async {
    completed = CompleteHandoverInput(
      handoverId: handoverId,
      oneTimeCode: oneTimeCode,
      sourceClientId: sourceClientId,
      frozenRevision: frozenRevision,
      expiresAtUtc: expiresAtUtc,
    );
    pending = null;
    return CompleteSyncHandoverResponse(
      handoverId: handoverId,
      targetClientId: 'target-client',
      frozenRevision: frozenRevision,
      isActiveWriter: true,
      completedAtUtc: DateTime.utc(2026, 10, 12),
    );
  }

  @override
  Future<void> cancelHandover({required String handoverId}) async {}

  @override
  Future<bool> recoverExpiredTargetHandover() async {
    recoveryCalls++;
    pending = null;
    return recoveryBecomesWriter;
  }

  @override
  Future<List<LocalConflictRecord>> readConflicts() async => conflicts;

  @override
  Future<void> acceptConflictServerState(String conflictId) async {
    acceptedConflictIds.add(conflictId);
    conflicts = conflicts.where((c) => c.conflictId != conflictId).toList();
  }

  @override
  Future<Map<String, ConflictResourceInfo>> readConflictResourceInfos() async =>
      infos;

  @override
  Future<void> forceLocalState({
    required String conflictId,
    required String replacementMutationId,
    required DateTime createdAtUtc,
  }) async {
    forcedConflictIds.add(conflictId);
    conflicts = conflicts.where((c) => c.conflictId != conflictId).toList();
  }

  @override
  Future<SyncRunReport> synchronize({
    bool takeOverWriting = false,
    DateTime? now,
  }) async {
    synchronizeCalls++;
    return const SyncRunReport(
      state: SyncRunState.synced,
      pushed: 1,
      pulledBatches: 0,
    );
  }

  @override
  Future<String> retryConflictOnCurrentServerVersion({
    required String conflictId,
    required String replacementMutationId,
  }) async {
    retriedConflictIds.add(conflictId);
    return replacementMutationId;
  }
}

class CompleteHandoverInput {
  const CompleteHandoverInput({
    required this.handoverId,
    required this.oneTimeCode,
    required this.sourceClientId,
    required this.frozenRevision,
    required this.expiresAtUtc,
  });

  final String handoverId;
  final String oneTimeCode;
  final String sourceClientId;
  final int frozenRevision;
  final DateTime expiresAtUtc;
}

/// Text- und Einzelfelder der Übernahme stehen unter „Erweitert“.
Future<void> _openManualEntry(WidgetTester tester) async {
  final toggle = find.text('Manuell eingeben (erweitert)');
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pump();
}

/// Lädt den Stand der Seite neu wie ein Nutzer: ganz nach oben und darüber
/// hinaus ziehen.
Future<void> _pullToRefresh(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
  await tester.pumpAndSettle();
}
