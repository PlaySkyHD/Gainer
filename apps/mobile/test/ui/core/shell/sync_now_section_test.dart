import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/ui/core/shell/sync_now_section.dart';

import '../../../support/platform_feedback.dart';
import '../components/component_harness.dart';

SyncRunReport _report(SyncRunState state) =>
    SyncRunReport(state: state, pushed: 0, pulledBatches: 0);

void main() {
  late List<bool> calls;
  late List<Object> results;

  Future<SyncRunReport> fake({bool takeOverWriting = false}) async {
    calls.add(takeOverWriting);
    final next = results.removeAt(0);
    if (next is Exception) throw next;
    return next as SyncRunReport;
  }

  setUp(() {
    calls = [];
    results = [];
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    componentHarness(
      child: SingleChildScrollView(
        child: SyncNowSection(online: true, synchronize: fake),
      ),
    ),
  );

  testWidgets('anderes Schreibgerät: Übernahme nach Bestätigung', (
    tester,
  ) async {
    results = [
      _report(SyncRunState.inactiveClient),
      _report(SyncRunState.synced),
    ];
    await pump(tester);
    expect(find.byKey(const ValueKey('sync-take-over')), findsNothing);

    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.textContaining('anderes Gerät'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sync-take-over')));
    await tester.pumpAndSettle();
    expect(find.text('Schreiben übernehmen?'), findsOneWidget);
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    expect(calls, [false, true]);
    expect(find.textContaining('jetzt dein Schreibgerät'), findsOneWidget);
    expect(find.byKey(const ValueKey('sync-take-over')), findsNothing);
  });

  testWidgets('Abbrechen übernimmt nicht', (tester) async {
    results = [_report(SyncRunState.inactiveClient)];
    await pump(tester);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sync-take-over')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(calls, [false]);
  });

  testWidgets('verlangte Übergabe wird erklärt', (tester) async {
    results = [
      _report(SyncRunState.inactiveClient),
      const ApiException(
        statusCode: 409,
        code: 'handover_required',
        message: 'handover required',
      ),
    ];
    await pump(tester);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sync-take-over')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dieses Gerät ablösen'), findsOneWidget);
  });

  testWidgets('weitere Zustände und Fehler', (tester) async {
    results = [
      _report(SyncRunState.idle),
      const ApiException(
        statusCode: 409,
        code: 'handover_in_progress',
        message: 'in progress',
      ),
      Exception('offline'),
    ];
    await pump(tester);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.text('Keine ausstehenden Änderungen.'), findsOneWidget);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Geräteübergabe'), findsOneWidget);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nicht möglich'), findsOneWidget);
  });

  testWidgets('offline: deaktiviert und die Fußnote nennt den Grund', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: SingleChildScrollView(
          child: SyncNowSection(online: false, synchronize: fake),
        ),
      ),
    );

    expect(
      find.text('Synchronisieren geht nur mit Verbindung.'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Jetzt synchronisieren')),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );
    await tester.tap(find.text('Jetzt synchronisieren'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('Erfolg: Ansage und Erfolgs-Haptik', (tester) async {
    final feedback = HapticRecorder(tester);
    results = [_report(SyncRunState.synced)];
    await pump(tester);

    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();

    expect(feedback.haptics, ['HapticFeedbackType.successNotification']);
    final announcement = tester.takeAnnouncements().single;
    expect(announcement.message, 'Änderungen synchronisiert.');
    expect(announcement.assertiveness, Assertiveness.polite);
  });

  testWidgets('Fehler: sofortige Ansage und Warn-Haptik', (tester) async {
    final feedback = HapticRecorder(tester);
    results = [const ApiException(statusCode: 500, code: 'boom', message: 'x')];
    await pump(tester);

    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();

    expect(feedback.haptics, ['HapticFeedbackType.warningNotification']);
    final announcement = tester.takeAnnouncements().single;
    expect(announcement.message, startsWith('Synchronisierung nicht möglich'));
    expect(announcement.assertiveness, Assertiveness.assertive);
  });

  testWidgets('Übernahme mit retryPending ist ein Erfolg mit Hinweis', (
    tester,
  ) async {
    results = [
      _report(SyncRunState.inactiveClient),
      _report(SyncRunState.retryPending),
    ];
    await pump(tester);
    await tester.tap(find.text('Jetzt synchronisieren'));
    await tester.pumpAndSettle();
    tester.takeAnnouncements();
    final feedback = HapticRecorder(tester);

    await tester.tap(find.byKey(const ValueKey('sync-take-over')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    expect(calls, [false, true]);
    expect(feedback.haptics.last, 'HapticFeedbackType.successNotification');
    final announcement = tester.takeAnnouncements().single;
    expect(
      announcement.message,
      'Dieses iPhone ist jetzt dein Schreibgerät. Änderungen warten auf '
      'einen erneuten Sync-Versuch.',
    );
    expect(announcement.assertiveness, Assertiveness.polite);
  });
}
