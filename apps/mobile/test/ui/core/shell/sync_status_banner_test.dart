import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_status.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/ui/core/shell/sync_now_section.dart';
import 'package:gainer_mobile/ui/core/shell/sync_status_banner.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/sync/sync_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show createUiDesignFixture;
import '../../../support/platform_feedback.dart';
import '../components/component_harness.dart';

SyncRunReport _report(SyncRunState state) => SyncRunState.values.contains(state)
    ? SyncRunReport(state: state, pushed: 0, pulledBatches: 0)
    : throw StateError('unreachable');

void main() {
  late ValueNotifier<SyncStatus> status;
  late List<bool> calls;
  late Object? failure;
  late SyncRunState outcome;

  Future<SyncRunReport> fake({bool takeOverWriting = false}) async {
    calls.add(takeOverWriting);
    if (failure case final error?) throw error;
    // Wie im echten Ablauf: nach der Übernahme meldet der Sync „Schreibgerät“.
    // Wie SyncStatusTracker.recordRun: diese Zustände machen zum Schreibgerät.
    if (const {
      SyncRunState.synced,
      SyncRunState.idle,
      SyncRunState.retryPending,
    }.contains(outcome)) {
      status.value = status.value.copyWith(isWriter: true);
    }
    if (outcome == SyncRunState.upgradeRequired) {
      status.value = status.value.copyWith(upgradeRequired: true);
    }
    return _report(outcome);
  }

  setUp(() {
    outcome = SyncRunState.synced;
    status = ValueNotifier(const SyncStatus(isWriter: false));
    calls = [];
    failure = null;
  });

  tearDown(() => status.dispose());

  Widget banner() => componentHarness(
    child: SyncStatusBanner(
      status: status,
      synchronize: fake,
      child: const Center(child: Text('Inhalt')),
    ),
  );

  testWidgets('abgelehnte Änderungen: Hinweis öffnet die Konflikte', (
    tester,
  ) async {
    var opened = 0;
    status.value = const SyncStatus(conflictCount: 2);
    await tester.pumpWidget(
      componentHarness(
        child: SyncStatusBanner(
          status: status,
          synchronize: fake,
          onOpenConflicts: () => opened++,
          child: const Center(child: Text('Inhalt')),
        ),
      ),
    );

    expect(find.text('2 Änderungen nicht gespeichert'), findsOneWidget);
    expect(find.text('Inhalt'), findsOneWidget);
    await tester.tap(find.text('Ansehen'));
    expect(opened, 1);

    status.value = const SyncStatus(conflictCount: 1);
    await tester.pump();
    expect(find.text('1 Änderung nicht gespeichert'), findsOneWidget);

    // Ein anderes Schreibgerät geht vor: Ohne Schreibrecht hilft Auflösen nicht.
    status.value = const SyncStatus(conflictCount: 1, isWriter: false);
    await tester.pump();
    expect(find.text('Dieses iPhone lädt nichts hoch'), findsOneWidget);
    expect(find.byKey(const ValueKey('sync-conflict-banner')), findsNothing);

    status.value = const SyncStatus();
    await tester.pump();
    expect(find.byKey(const ValueKey('sync-conflict-banner')), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Konflikthinweis läuft bei Textgröße $scale nicht über', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      status.value = const SyncStatus(conflictCount: 12);
      await tester.pumpWidget(
        componentHarness(
          textScale: scale,
          child: SyncStatusBanner(
            status: status,
            synchronize: fake,
            onOpenConflicts: () {},
            child: const SizedBox.expand(),
          ),
        ),
      );

      expect(find.text('12 Änderungen nicht gespeichert'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('Schreibgerät-Hinweis stapelt bei Textgröße $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        componentHarness(
          textScale: scale,
          child: SyncStatusBanner(
            status: status,
            synchronize: fake,
            child: const SizedBox.expand(),
          ),
        ),
      );

      final button = find.byKey(const ValueKey('sync-banner-take-over'));
      final text = find.text('Ein anderes Gerät schreibt.');
      // Der Knopf steht unter dem Text statt ihn zusammenzudrücken.
      expect(
        tester.getTopLeft(button).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(text).dy),
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Übernahme mit retryPending nennt den Hinweis', (tester) async {
    outcome = SyncRunState.retryPending;
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    expect(
      tester.takeAnnouncements().single.message,
      'Dieses iPhone ist jetzt dein Schreibgerät. Änderungen warten auf '
      'einen erneuten Sync-Versuch.',
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('Übernahme wird bestätigt und angesagt', (tester) async {
    final feedback = HapticRecorder(tester);
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    expect(
      tester.takeAnnouncements().single.message,
      'Dieses iPhone ist jetzt dein Schreibgerät.',
    );
    expect(feedback.haptics, ['HapticFeedbackType.lightImpact']);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('Schreibgerät: kein Hinweis, Inhalt bleibt sichtbar', (
    tester,
  ) async {
    status.value = const SyncStatus();
    await tester.pumpWidget(banner());

    expect(find.text('Dieses iPhone lädt nichts hoch'), findsNothing);
    expect(find.text('Inhalt'), findsOneWidget);
  });

  testWidgets('nötiges Update: Hinweis ohne Übernehmen, Inhalt bleibt', (
    tester,
  ) async {
    status.value = const SyncStatus(upgradeRequired: true);
    await tester.pumpWidget(banner());

    expect(find.text('Bitte App aktualisieren'), findsOneWidget);
    expect(
      find.text(
        'Neue Daten brauchen eine neuere Version. Lokale Änderungen bleiben '
        'gespeichert.',
      ),
      findsOneWidget,
    );
    expect(find.text('Übernehmen'), findsNothing);
    expect(find.text('Inhalt'), findsOneWidget);

    status.value = const SyncStatus();
    await tester.pump();
    expect(find.text('Bitte App aktualisieren'), findsNothing);
  });

  testWidgets('kein Schreibgerät: Hinweis mit Übernehmen über dem Inhalt', (
    tester,
  ) async {
    await tester.pumpWidget(banner());

    expect(find.text('Dieses iPhone lädt nichts hoch'), findsOneWidget);
    expect(find.text('Übernehmen'), findsOneWidget);
    expect(find.text('Inhalt'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Dieses iPhone lädt nichts hoch')).dy,
      lessThan(tester.getTopLeft(find.text('Inhalt')).dy),
    );
  });

  testWidgets('Übernehmen fragt nach und blendet den Hinweis danach aus', (
    tester,
  ) async {
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(find.text('Schreiben übernehmen?'), findsOneWidget);
    expect(calls, isEmpty);

    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    expect(calls, [true]);
    expect(find.text('Dieses iPhone lädt nichts hoch'), findsNothing);
  });

  testWidgets('Abbrechen übernimmt nicht und lässt den Hinweis stehen', (
    tester,
  ) async {
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(calls, isEmpty);
    expect(find.text('Dieses iPhone lädt nichts hoch'), findsOneWidget);
  });

  testWidgets('verlangte Übergabe wird erklärt, der Hinweis bleibt', (
    tester,
  ) async {
    failure = const ApiException(
      statusCode: 409,
      code: 'handover_required',
      message: 'handover required',
    );
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    expect(find.text('Übernehmen nicht möglich'), findsOneWidget);
    expect(find.textContaining('Dieses Gerät ablösen'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Dieses iPhone lädt nichts hoch'), findsOneWidget);
  });

  for (final (state, text) in [
    (SyncRunState.authBlocked, 'melde dich erneut an'),
    (SyncRunState.busy, 'während einer Geräteübergabe pausiert'),
    (SyncRunState.inactiveClient, 'Server hat dir das Schreiben nicht'),
  ]) {
    testWidgets('Übernehmen ohne Ausnahme, Ergebnis $state wird erklärt', (
      tester,
    ) async {
      outcome = state;
      await tester.pumpWidget(banner());

      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen').last);
      await tester.pumpAndSettle();

      expect(find.text('Übernehmen nicht möglich'), findsOneWidget);
      expect(find.textContaining(text), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Dieses iPhone lädt nichts hoch'), findsOneWidget);
    });
  }

  for (final state in [SyncRunState.retryPending, SyncRunState.idle]) {
    testWidgets('Übernehmen mit $state: Schreibgerät, kein Dialog', (
      tester,
    ) async {
      outcome = state;
      await tester.pumpWidget(banner());

      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen').last);
      await tester.pumpAndSettle();

      expect(find.text('Übernehmen nicht möglich'), findsNothing);
      expect(find.text('Dieses iPhone lädt nichts hoch'), findsNothing);
    });
  }

  testWidgets('Übernehmen mit upgradeRequired: Update-Hinweis, kein Dialog', (
    tester,
  ) async {
    outcome = SyncRunState.upgradeRequired;
    await tester.pumpWidget(banner());

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    expect(find.text('Übernehmen nicht möglich'), findsNothing);
    expect(find.text('Bitte App aktualisieren'), findsOneWidget);
  });

  testWidgets('Tabs behalten ihren Zustand, wenn der Hinweis erscheint', (
    tester,
  ) async {
    status.value = const SyncStatus();
    final counter = ValueNotifier(0);
    addTearDown(counter.dispose);
    await tester.pumpWidget(
      componentHarness(
        child: SyncStatusBanner(
          status: status,
          synchronize: fake,
          child: _StatefulChild(counter),
        ),
      ),
    );
    await tester.tap(find.text('zählen'));
    await tester.pump();
    expect(find.text('Zähler 1'), findsOneWidget);

    status.value = const SyncStatus(isWriter: false);
    await tester.pump();

    expect(find.text('Zähler 1'), findsOneWidget);
  });

  group('Mehr: Fußnote', () {
    final now = DateTime.utc(2026, 10, 18, 12);

    test('relative deutsche Zeit', () {
      expect(
        relativeSyncTime(now.subtract(const Duration(seconds: 20)), now),
        'gerade eben',
      );
      expect(
        relativeSyncTime(now.subtract(const Duration(minutes: 2)), now),
        'vor 2 Min.',
      );
      expect(
        relativeSyncTime(now.subtract(const Duration(minutes: 59)), now),
        'vor 59 Min.',
      );
      expect(
        relativeSyncTime(now.subtract(const Duration(hours: 3)), now),
        'vor 3 Std.',
      );
      expect(
        relativeSyncTime(now.subtract(const Duration(hours: 23)), now),
        'vor 23 Std.',
      );
      expect(
        relativeSyncTime(DateTime.utc(2026, 10, 12, 10), now),
        'am 12.10.2026',
      );
    });

    test('Zeile mit Zeit und Anzahl, auch ohne bisherigen Sync', () {
      expect(
        syncStatusLine(
          SyncStatus(
            lastSyncedAtUtc: now.subtract(const Duration(minutes: 2)),
            pendingCount: 3,
          ),
          now,
        ),
        'Zuletzt synchronisiert vor 2 Min. · 3 ausstehend',
      );
      expect(
        syncStatusLine(const SyncStatus(), now),
        'Noch nicht synchronisiert · 0 ausstehend',
      );
    });

    testWidgets('steht unter Synchronisierung und folgt dem Zustand', (
      tester,
    ) async {
      status.value = SyncStatus(
        lastSyncedAtUtc: now.subtract(const Duration(minutes: 2)),
        pendingCount: 3,
      );
      await tester.pumpWidget(
        componentHarness(
          child: SyncNowSection(
            online: true,
            synchronize: fake,
            status: status,
            clock: () => now,
          ),
        ),
      );
      expect(
        find.text('Zuletzt synchronisiert vor 2 Min. · 3 ausstehend'),
        findsOneWidget,
      );

      status.value = status.value.copyWith(pendingCount: 0);
      await tester.pump();

      expect(
        find.text('Zuletzt synchronisiert vor 2 Min. · 0 ausstehend'),
        findsOneWidget,
      );
    });
  });

  group('in der Shell', () {
    testWidgets('Hinweis in allen Tabs, Fußnote unter Mehr', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await tester.runAsync(createUiDesignFixture);
      addTearDown(() => tester.runAsync(fixture!.dispose));
      await tester.pumpWidget(
        fixture!.app(GainerTheme.forBrightness(Brightness.light)),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      final notifier = fixture.account.syncStatus as ValueNotifier<SyncStatus>;
      expect(notifier.value.isWriter, isTrue);
      expect(find.text('Dieses iPhone lädt nichts hoch'), findsNothing);

      notifier.value = SyncStatus(
        lastSyncedAtUtc: DateTime.now().subtract(
          const Duration(minutes: 2, seconds: 30),
        ),
        pendingCount: 3,
        isWriter: false,
      );
      for (final area in MobileArea.values) {
        await tester.tap(find.text(area.label).last);
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.text('Dieses iPhone lädt nichts hoch'),
          findsOneWidget,
          reason: area.label,
        );
      }
      // Offline steht der Grund für den deaktivierten Sync davor.
      final footnote = find.textContaining(
        'Zuletzt synchronisiert vor 2 Min. · 3 ausstehend',
      );
      await tester.scrollUntilVisible(
        footnote,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(footnote, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lokale Änderungen erhöhen die Zahl ausstehender Einträge', (
      tester,
    ) async {
      final fixture = await tester.runAsync(createUiDesignFixture);
      addTearDown(() => tester.runAsync(fixture!.dispose));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      final before = fixture!.account.syncStatus.value.pendingCount;

      await tester.runAsync(() async {
        await fixture.account.training.startEmpty(title: 'Neu');
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });

      expect(fixture.account.syncStatus.value.pendingCount, before + 1);
    });

    testWidgets(
      '„Ansehen“ im Konflikthinweis öffnet „Sync & Gerät“ genau einmal',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fixture = await tester.runAsync(createUiDesignFixture);
        if (fixture == null) {
          throw StateError('Could not create the design fixture.');
        }
        addTearDown(() => tester.runAsync(fixture.dispose));
        await tester.pumpWidget(
          fixture.app(GainerTheme.forBrightness(Brightness.light)),
        );
        await tester.pumpAndSettle();

        (fixture.account.syncStatus as ValueNotifier<SyncStatus>).value =
            const SyncStatus(conflictCount: 1, writerKnown: true);
        await tester.pumpAndSettle();
        expect(find.text('1 Änderung nicht gespeichert'), findsOneWidget);

        await tester.tap(find.text('Ansehen'));
        await tester.pumpAndSettle();
        expect(find.byType(SyncScreen), findsOneWidget);

        // Die Seite liegt über allen Tabs; der Hinweis ist darunter verdeckt.
        expect(find.text('Ansehen').hitTestable(), findsNothing);

        // Der Weg über Mehr öffnet dieselbe Seite, ebenfalls nur einmal.
        await tester.tap(find.bySemanticsLabel('Zurück'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mehr').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sync & Gerät'));
        await tester.pumpAndSettle();
        expect(find.byType(SyncScreen, skipOffstage: false), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StatefulChild extends StatefulWidget {
  const _StatefulChild(this.counter);

  final ValueNotifier<int> counter;

  @override
  State<_StatefulChild> createState() => _StatefulChildState();
}

class _StatefulChildState extends State<_StatefulChild> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('Zähler $_count'),
      CupertinoButton(
        onPressed: () => setState(() => _count++),
        child: const Text('zählen'),
      ),
    ],
  );
}
