import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/training/plan_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training_import/training_import_review_screen.dart';

import '../../support/fake_ai_consent.dart';
import '../training/training_plans_test_support.dart' show usePhoneSize;
import '../training/training_test_support.dart';
import 'training_import_test_support.dart';

const _failed =
    'Die Screenshots ließen sich nicht auslesen. Deine Bilder sind noch '
    'gewählt.';
const _noTraining = 'Auf den Bildern ist kein Trainingsplan zu erkennen.';
const _limit =
    'Für heute sind alle 3 Importe verbraucht. Morgen geht es weiter.';

ApiException _failure(int status, String code) =>
    ApiException(statusCode: status, code: code, message: 'Fehler');

void main() {
  Future<bool> enabled(WidgetTester tester, String key) async {
    await reveal(tester, byKey(key));
    return tester.widget<GainerPillButton>(byKey(key)).onPressed != null;
  }

  testWidgets('Bilder wählen, ergänzen und entfernen; bei 10 entfällt „+“', (
    tester,
  ) async {
    usePhoneSize(tester);
    final semantics = tester.ensureSemantics();
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    expect(find.text('0 von 10 Bildern'), findsOneWidget);
    await reveal(tester, byKey('training-import-remaining'));
    expect(find.text('Bis zu 3 Importe am Tag'), findsOneWidget);
    expect(await enabled(tester, 'training-import-read'), isFalse);

    app.picker.next = 4;
    await tapKey(tester, 'training-import-add');
    expect(find.text('4 von 10 Bildern'), findsOneWidget);
    expect(await enabled(tester, 'training-import-read'), isTrue);

    await reveal(tester, find.bySemanticsLabel('Bild 2 von 4, entfernen'));
    await tester.tap(find.bySemanticsLabel('Bild 2 von 4, entfernen'));
    await tester.pumpAndSettle();
    expect(find.text('3 von 10 Bildern'), findsOneWidget);

    app.picker.next = 20;
    await tapKey(tester, 'training-import-add');
    expect(app.picker.limits, [10, 7]);
    expect(find.text('10 von 10 Bildern'), findsOneWidget);
    expect(byKey('training-import-add'), findsNothing);
    expect(app.service.reads, isEmpty);
    semantics.dispose();
  });

  testWidgets('ein nicht lesbares Bild meldet einen Fehler, die übrigen '
      'bleiben', (tester) async {
    final app = await ImportHarness.create(tester);
    app.picker.unreadable = 1;
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    expect(find.text('2 von 10 Bildern'), findsOneWidget);
    expect(find.text('Ein Bild ließ sich nicht laden.'), findsOneWidget);
  });

  testWidgets('solange iOS Bilder lädt, ist weder „+“ noch Auslesen aktiv', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    final gate = app.picker.gate = Completer<void>();
    await reveal(tester, byKey('training-import-add'));
    await tester.tap(byKey('training-import-add'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    await tester.tap(byKey('training-import-add'), warnIfMissed: false);
    await tester.pump();
    expect(app.picker.limits, [10, 8]);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('4 von 10 Bildern'), findsOneWidget);
  });

  testWidgets('ein beim Laden entferntes Bild kommt nicht zurück', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    final gate = app.picker.gate = Completer<void>();
    app.picker.next = 1;
    await reveal(tester, byKey('training-import-add'));
    await tester.tap(byKey('training-import-add'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Bild 1 von 2, entfernen'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('2 von 10 Bildern'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('ohne KI-Zustimmung kommt der Dialog vor der Bildauswahl', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester, granted: false);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    expect(find.text(aiConsentTitle), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(app.picker.limits, isEmpty);

    await tapKey(tester, 'training-import-add');
    await tester.tap(find.text(aiConsentGrantLabel));
    await tester.pumpAndSettle();
    expect(find.text('2 von 10 Bildern'), findsOneWidget);
  });

  testWidgets('fehlt die Zustimmung auf dem Server, fragt die App erneut', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    await reveal(tester, byKey('training-import-read'));
    app.service.failure = _failure(403, 'ai_consent_required');
    await tester.tap(byKey('training-import-read'));
    // Der Ladekreis dreht unter dem Dialog weiter.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(aiConsentTitle), findsOneWidget);
    app.service.failure = null;
    await tester.tap(find.text(aiConsentGrantLabel));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
    expect(app.service.reads, [2, 2]);
    expect(find.byType(TrainingImportReviewScreen), findsOneWidget);
  });

  testWidgets('offline ist das Auslesen gesperrt und nennt den Grund', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester, online: false);
    await app.pump(tester);
    await reveal(tester, byKey('training-import-read'));
    expect(find.text(aiConsentOnlineRequired), findsOneWidget);
    expect(await enabled(tester, 'training-import-read'), isFalse);
  });

  for (final (name, failure) in [
    ('Anbieterfehler', _failure(502, 'provider_error')),
    ('Zeitüberschreitung', _failure(504, 'provider_timeout')),
    ('Verbindung', networkFailure),
  ]) {
    testWidgets('$name: Text, Bilder bleiben, neuer Versuch gelingt', (
      tester,
    ) async {
      final app = await ImportHarness.create(tester);
      await app.pump(tester);
      await tapKey(tester, 'training-import-add');
      app.service.failure = failure;
      tester.takeAnnouncements();
      await tapKey(tester, 'training-import-read');
      expect(find.text(_failed), findsOneWidget);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(_failed),
      );
      expect(find.text('2 von 10 Bildern'), findsOneWidget);

      app.service.failure = null;
      await reveal(tester, find.text('Erneut versuchen'));
      await tester.tap(find.text('Erneut versuchen'));
      await settle(tester);
      expect(find.byType(TrainingImportReviewScreen), findsOneWidget);
    });
  }

  testWidgets('„Plan selbst anlegen“ öffnet den Planeditor', (tester) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    app.service.failure = _failure(502, 'provider_error');
    await tapKey(tester, 'training-import-read');
    await tapKey(tester, 'training-import-own');
    expect(find.byType(PlanEditorScreen), findsOneWidget);
  });

  testWidgets('ohne erkanntes Training wählt der Nutzer andere Bilder', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    app.service.failure = _failure(422, 'no_training_found');
    await tapKey(tester, 'training-import-read');
    expect(find.text(_noTraining), findsOneWidget);
    expect(find.text('2 von 10 Bildern'), findsOneWidget);

    // Abgebrochen oder nur unlesbare Bilder: Die bisherigen bleiben.
    app.picker.next = 0;
    for (final (unreadable, message) in [
      (0, findsNothing),
      (1, findsOneWidget),
    ]) {
      app.picker.unreadable = unreadable;
      await tapKey(tester, 'training-import-others');
      expect(find.text('2 von 10 Bildern'), findsOneWidget);
      expect(find.text(_noTraining), findsOneWidget);
      expect(find.text('Ein Bild ließ sich nicht laden.'), message);
    }

    app.picker
      ..next = 1
      ..unreadable = 0;
    await tapKey(tester, 'training-import-others');
    expect(app.picker.limits, [10, 10, 10, 10]);
    expect(find.text('1 von 10 Bildern'), findsOneWidget);
    expect(find.text(_noTraining), findsNothing);
  });

  testWidgets('bei 10 Bildern zeigt „Andere Bilder wählen“ das Laden', (
    tester,
  ) async {
    usePhoneSize(tester);
    final semantics = tester.ensureSemantics();
    final app = await ImportHarness.create(tester);
    app.picker.next = 10;
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    app.service.failure = _failure(422, 'no_training_found');
    await tapKey(tester, 'training-import-read');
    expect(find.text('10 von 10 Bildern'), findsOneWidget);

    final gate = app.picker.gate = Completer<void>();
    await reveal(tester, byKey('training-import-others'));
    await tester.tap(byKey('training-import-others'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Andere Bilder wählen, lädt'), findsOneWidget);

    // Ohne das 10. Bild steht das Laden wieder in der Kachel „+“.
    final first = find.bySemanticsLabel('Bild 1 von 10, entfernen');
    await tester.ensureVisible(first);
    await tester.pump();
    await tester.tap(first);
    await tester.pump();
    expect(byKey('training-import-others'), findsNothing);
    expect(
      find.descendant(
        of: byKey('training-import-add'),
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    semantics.dispose();
  });

  testWidgets('die erschöpfte Tagesgrenze sperrt bis zum nächsten Tag', (
    tester,
  ) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    app.service.failure = _failure(429, 'daily_budget_exhausted');
    tester.takeAnnouncements();
    await tapKey(tester, 'training-import-read');
    expect(find.text(_limit), findsOneWidget);
    expect(tester.takeAnnouncements().map((a) => a.message), contains(_limit));
    expect(await enabled(tester, 'training-import-read'), isFalse);
    expect(find.text('2 von 10 Bildern'), findsOneWidget);

    app.training.now = importNow.add(const Duration(days: 1));
    expect(app.repository.remainingToday, isNull);
  });

  testWidgets('„Abbrechen“ beendet das Warten, ein spätes Ergebnis erscheint '
      'nicht', (tester) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    app.picker.next = 1;
    await tapKey(tester, 'training-import-add');
    final gate = app.service.gate = Completer<void>();
    await reveal(tester, byKey('training-import-read'));
    await tester.tap(byKey('training-import-read'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('1 Screenshot wird gelesen'), findsOneWidget);
    expect(find.text('Das kann eine Minute dauern.'), findsOneWidget);

    await tester.tap(byKey('training-import-cancel'));
    await tester.pumpAndSettle();
    expect(find.text('1 von 10 Bildern'), findsOneWidget);
    gate.complete();
    await settle(tester);
    expect(find.byType(TrainingImportReviewScreen), findsNothing);
    expect(byKey('training-import-error'), findsNothing);
  });

  testWidgets('das Ergebnis wird angesagt; nach dem Verwerfen bleiben Bilder '
      'und Restzahl', (tester) async {
    final app = await ImportHarness.create(tester);
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
    tester.takeAnnouncements();
    await tapKey(tester, 'training-import-read');
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains('Vorschlag bereit'),
    );
    Navigator.of(tester.element(find.byType(TrainingImportReviewScreen)))
        .maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Vorschlag verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainingImportReviewScreen), findsNothing);
    expect(find.text('2 von 10 Bildern'), findsOneWidget);
    await reveal(tester, byKey('training-import-remaining'));
    expect(find.text('Heute noch 2 Importe möglich'), findsOneWidget);
  });

  testWidgets('Textgröße 2 auf 320 pt läuft nicht über', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await ImportHarness.create(tester);
    app.picker.next = 3;
    await app.pump(tester, textScale: 2);
    await tapKey(tester, 'training-import-add');
    for (final failure in [
      _failure(502, 'provider_error'),
      _failure(422, 'no_training_found'),
    ]) {
      app.service.failure = failure;
      await tapKey(tester, 'training-import-read');
      expect(tester.takeException(), isNull);
    }
    await reveal(tester, byKey('training-import-others'));
    expect(tester.takeException(), isNull);
  });
}
