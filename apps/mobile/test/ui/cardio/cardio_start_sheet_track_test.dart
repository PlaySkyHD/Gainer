import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_offer_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// „Strecke aufzeichnen“ und Standortfreigabe im Start-Sheet (#823).
void main() {
  late CardioHarness harness;
  late FakeGps gps;

  setUp(() async {
    harness = await CardioHarness.create();
    gps = FakeGps();
    harness.controller.gpsPlatform = gps;
  });

  tearDown(() async => harness.dispose());

  Future<void> lastType(WidgetTester tester, CardioActivityType type) =>
      tester.runAsync(
        () => harness.repository.preferences.write(
          CardioPreferenceValues(lastActivityType: type),
        ),
      );

  Future<void> openSheet(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => showCardioStartSheet(context, harness.feature),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUi(tester);
  }

  final trackRow = find.byKey(const ValueKey('cardio-start-track'));
  final trackSwitch = find.byKey(const ValueKey('cardio-start-track-switch'));
  final blocked = find.byKey(const ValueKey('cardio-start-location-blocked'));
  final startButton = find.byKey(const ValueKey('cardio-start'));

  GainerSwitch switchOf(WidgetTester tester) =>
      tester.widget<GainerSwitch>(trackSwitch);

  String startLabel(WidgetTester tester) =>
      tester.widget<GainerPillButton>(startButton).label;

  Future<void> pickType(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('cardio-start-activity')));
    await pumpUi(tester);
    await tester.tap(find.text(label).last);
    await pumpUi(tester);
  }

  Future<void> start(WidgetTester tester) async {
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    await pumpUi(tester);
  }

  group('Zeile „Strecke aufzeichnen“', () {
    testWidgets('steht nur bei Sportarten mit GPS, standardmäßig an', (
      tester,
    ) async {
      await lastType(tester, CardioActivityType.rowing);
      await openSheet(tester);
      expect(trackRow, findsNothing);

      await pickType(tester, 'Laufen');
      expect(trackRow, findsOneWidget);
      expect(switchOf(tester).value, isTrue);
      expect(blocked, findsNothing);
      expect(startLabel(tester), 'Starten');
    });

    testWidgets('fehlt ohne GPS (nicht iOS)', (tester) async {
      harness.controller.gpsPlatform = null;
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      expect(trackRow, findsNothing);
    });

    testWidgets('Laufband: aus gestartet, je Sportart gemerkt', (tester) async {
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      await tester.tap(trackSwitch);
      await pumpUi(tester);
      expect(switchOf(tester).value, isFalse);
      // Wandern hat eine eigene Wahl.
      await pickType(tester, 'Wandern');
      expect(switchOf(tester).value, isTrue);
      await pickType(tester, 'Laufen');
      expect(switchOf(tester).value, isFalse);

      await start(tester);
      expect(harness.controller.isRunning, isTrue);
      expect(harness.controller.recordsTrack, isFalse);
      expect(gps.calls, isEmpty);
      expect(gps.permissionRequests, 0);
      await tester.runAsync(() => harness.controller.discard());

      // Das nächste Start-Sheet für „Laufen“ zeigt den Schalter aus.
      await openSheet(tester);
      expect(switchOf(tester).value, isFalse);
      final stored = await tester.runAsync(
        () => harness.repository.preferences.readOutdoor(),
      );
      expect(stored!.recordsTrack(CardioActivityType.running), isFalse);
      expect(stored.recordsTrack(CardioActivityType.hiking), isTrue);
    });

    testWidgets('Sportart Laufband: ohne Schalter und ohne Standort, die '
        'Wahl für Laufen bleibt', (tester) async {
      const hint = 'Auf dem Laufband die Sportart „Laufband“ wählen.';
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      expect(find.text(hint), findsOneWidget);
      await pickType(tester, 'Rad draußen');
      expect(trackRow, findsOneWidget);
      expect(find.text(hint), findsNothing);

      await pickType(tester, 'Laufband');
      expect(trackRow, findsNothing);
      expect(find.text(hint), findsNothing);
      await start(tester);
      expect(harness.controller.isRunning, isTrue);
      expect(
        harness.controller.active!.activityType,
        CardioActivityType.treadmill,
      );
      expect(harness.controller.recordsTrack, isFalse);
      expect(gps.calls, isEmpty);
      expect(gps.permissionRequests, 0);
      await tester.runAsync(() => harness.controller.discard());

      final stored = await tester.runAsync(
        () => harness.repository.preferences.readOutdoor(),
      );
      expect(stored!.recordsTrack(CardioActivityType.running), isTrue);
    });

    testWidgets('an gestartet zeichnet die Strecke auf', (tester) async {
      gps.authorization = LocationAuthorization.notDetermined;
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      await start(tester);
      expect(gps.permissionRequests, 1);
      expect(harness.controller.recordsTrack, isTrue);
      expect(gps.calls.first, 'start(paused: false)');
    });
  });

  group('Standortfreigabe', () {
    testWidgets('abgelehnt: Schalter aus, Hinweis, ohne Strecke starten', (
      tester,
    ) async {
      var opened = 0;
      harness.controller.openSettings = () async => opened++;
      gps.authorization = LocationAuthorization.denied;
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);

      expect(switchOf(tester).value, isFalse);
      expect(switchOf(tester).onChanged, isNull);
      expect(blocked, findsOneWidget);
      expect(find.text('Standort nicht freigegeben'), findsOneWidget);
      expect(
        find.text('Ohne Standortfreigabe zeichnet Gainer keine Strecke auf.'),
        findsOneWidget,
      );
      expect(
        find.text('Für Strecken braucht Gainer „Genauer Standort“.'),
        findsOneWidget,
      );
      expect(startLabel(tester), 'Ohne Strecke starten');

      await tester.ensureVisible(
        find.byKey(const ValueKey('cardio-start-location-settings')),
      );
      await tester.tap(
        find.byKey(const ValueKey('cardio-start-location-settings')),
      );
      await pumpUi(tester);
      expect(opened, 1);

      await start(tester);
      expect(harness.controller.isRunning, isTrue);
      expect(harness.controller.recordsTrack, isFalse);
      expect(gps.permissionRequests, 0);
      await tester.runAsync(() => harness.controller.discard());

      // Ohne Freigabe ist „aus“ keine Wahl des Nutzers: Nach der Freigabe
      // steht der Schalter wieder an, auch für den Schnellstart (#823).
      final stored = await tester.runAsync(
        () => harness.repository.preferences.readOutdoor(),
      );
      expect(stored!.recordsTrack(CardioActivityType.running), isTrue);
      gps.authorization = LocationAuthorization.whenInUse;
      await openSheet(tester);
      expect(blocked, findsNothing);
      expect(switchOf(tester).value, isTrue);
    });

    testWidgets('ohne Weg in die Einstellungen fehlt die Taste', (
      tester,
    ) async {
      gps.authorization = LocationAuthorization.restricted;
      await lastType(tester, CardioActivityType.walking);
      await openSheet(tester);
      expect(blocked, findsOneWidget);
      expect(
        find.byKey(const ValueKey('cardio-start-location-settings')),
        findsNothing,
      );
    });

    testWidgets('ungenau: Start mit Strecke zeigt den Hinweis, startet nicht', (
      tester,
    ) async {
      gps
        ..authorization = LocationAuthorization.notDetermined
        ..requestResult = LocationAuthorization.reducedAccuracy;
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      expect(switchOf(tester).value, isTrue);
      expect(blocked, findsNothing);

      await start(tester);
      expect(gps.permissionRequests, 1);
      expect(harness.controller.isRunning, isFalse);
      expect(find.text('Cardio starten'), findsOneWidget);
      expect(switchOf(tester).value, isFalse);
      expect(blocked, findsOneWidget);
      expect(
        find.text('Für Strecken braucht Gainer „Genauer Standort“.'),
        findsOneWidget,
      );
      expect(startLabel(tester), 'Ohne Strecke starten');

      await start(tester);
      expect(harness.controller.isRunning, isTrue);
      expect(harness.controller.recordsTrack, isFalse);
    });

    testWidgets('nach der Rückkehr aus den Einstellungen wieder frei', (
      tester,
    ) async {
      gps.authorization = LocationAuthorization.denied;
      await lastType(tester, CardioActivityType.running);
      await openSheet(tester);
      expect(blocked, findsOneWidget);

      gps.authorization = LocationAuthorization.whenInUse;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpUi(tester);
      expect(blocked, findsNothing);
      expect(switchOf(tester).value, isTrue);
      expect(startLabel(tester), 'Starten');
    });

    testWidgets('Sportart ohne GPS startet trotz Ablehnung normal', (
      tester,
    ) async {
      gps.authorization = LocationAuthorization.denied;
      await lastType(tester, CardioActivityType.rowing);
      await openSheet(tester);
      expect(blocked, findsNothing);
      expect(startLabel(tester), 'Starten');
    });

    testWidgets('Hinweis bei Textgröße 2.0 läuft nicht über', (tester) async {
      harness.controller.openSettings = () async {};
      gps.authorization = LocationAuthorization.reducedAccuracy;
      await lastType(tester, CardioActivityType.outdoorCycling);
      await openSheet(tester, textScale: 2);
      await tester.ensureVisible(blocked);
      await tester.pump();
      expect(blocked, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Cardio-Angebot: ohne Freigabe öffnet „Starten“ das Sheet', (
    tester,
  ) async {
    gps.authorization = LocationAuthorization.denied;
    await lastType(tester, CardioActivityType.running);
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SafeArea(child: CardioOfferCard(feature: harness.feature)),
        ),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-offer-start')));
    await pumpUi(tester);
    expect(harness.controller.isRunning, isFalse);
    expect(find.text('Cardio starten'), findsOneWidget);
    expect(blocked, findsOneWidget);
    expect(startLabel(tester), 'Ohne Strecke starten');
    expect(
      find.textContaining('Über „Anpassen“ ohne Strecke starten'),
      findsNothing,
    );
  });
}
