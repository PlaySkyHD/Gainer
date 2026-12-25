import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/health/health_connection_section.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _connectFooter =
    'Ein Dialog für alles, was Gainer liest und schreibt: Gewicht, '
    'Körperwerte, Schlaf, Schritte, aktive Energie, Trainings, Puls, Ruhepuls und HRV. '
    'Einzelnes kannst du dort abwählen.';
const _connectedFooter =
    'Ob Gainer lesen darf, verrät iOS keiner App. Ändern kannst du alles in '
    'Health → Datenzugriff & Geräte → Gainer.';
const _newTypesFooter =
    'Diese Version nutzt weitere Daten aus Apple Health. Ein Dialog fragt nur '
    'das Neue ab.';

void main() {
  late FakeHealthPlatform platform;
  late MemoryHealthImportAuthorizationFlag flag;
  late HealthAuthorization authorization;

  setUp(() {
    platform = FakeHealthPlatform();
    flag = MemoryHealthImportAuthorizationFlag();
    authorization = HealthAuthorization(
      platform: platform,
      weightReadRequested: flag,
    );
  });

  Future<void> pumpSection(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: CupertinoPageScaffold(
          child: SafeArea(
            child: ListView(
              children: [
                HealthConnectionSection(authorization: authorization),
                const Text('Darunter'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final action = find.byKey(const ValueKey('health-connection-request'));
  final status = find.byKey(const ValueKey('health-connection-status'));

  testWidgets('noch nie verbunden: die Aktion fragt einmal, danach verbunden', (
    tester,
  ) async {
    await pumpSection(tester);

    expect(find.text('Verbindung'), findsOneWidget);
    expect(find.text('Apple Health verbinden'), findsOneWidget);
    expect(find.text(_connectFooter), findsOneWidget);
    expect(status, findsNothing);
    // Öffnen fragt nie.
    expect(platform.healthAuthorizationRequests, 0);

    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(platform.healthAuthorizationRequests, 1);
    expect(flag.requested, isTrue);
    expect(action, findsNothing);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Verbunden'), findsOneWidget);
    expect(find.text(_connectedFooter), findsOneWidget);
  });

  testWidgets('ein Doppeltipp fragt nur einmal und zeigt den Ladezustand', (
    tester,
  ) async {
    final gate = Completer<void>();
    platform.healthAuthorizationGate = gate.future;
    await pumpSection(tester);

    await tester.tap(action);
    await tester.pump();
    expect(
      find.descendant(
        of: action,
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );
    await tester.tap(action, warnIfMissed: false);
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();
    expect(platform.healthAuthorizationRequests, 1);
    expect(find.text('Verbunden'), findsOneWidget);
  });

  testWidgets('verbunden: Status ohne Aktion', (tester) async {
    platform.authorizationPending = false;
    await pumpSection(tester);

    expect(find.text('Verbunden'), findsOneWidget);
    expect(find.text(_connectedFooter), findsOneWidget);
    expect(action, findsNothing);
  });

  testWidgets('neue Daten nach einem Update: Status und Aktion', (
    tester,
  ) async {
    flag.requested = true;
    await pumpSection(tester);

    expect(find.text('Neue Daten'), findsOneWidget);
    expect(find.text('Freigaben ergänzen'), findsOneWidget);
    expect(find.text(_newTypesFooter), findsOneWidget);

    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(platform.healthAuthorizationRequests, 1);
    expect(find.text('Verbunden'), findsOneWidget);
  });

  testWidgets('ohne Apple Health fehlt der Abschnitt', (tester) async {
    platform.available = false;
    await pumpSection(tester);

    expect(find.text('Verbindung'), findsNothing);
    expect(find.text('Darunter'), findsOneWidget);
  });

  testWidgets('die Rückkehr in die App liest den Stand ohne Dialog neu', (
    tester,
  ) async {
    await pumpSection(tester);
    expect(find.text('Apple Health verbinden'), findsOneWidget);

    // In den Health-Einstellungen entschieden.
    platform.authorizationPending = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Verbunden'), findsOneWidget);
    expect(platform.healthAuthorizationRequests, 0);
  });

  testWidgets('eine Anfrage eines anderen Auslösers aktualisiert den '
      'Abschnitt', (tester) async {
    await pumpSection(tester);

    // Etwa „Gewichte laden“ auf demselben Screen.
    await tester.runAsync(authorization.request);
    await tester.pumpAndSettle();

    expect(find.text('Verbunden'), findsOneWidget);
  });

  testWidgets('ein Fehler der Anfrage erscheint unter dem Abschnitt', (
    tester,
  ) async {
    platform.healthAuthorizationError = StateError('sheet');
    await pumpSection(tester);

    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('health-connection-error')),
      findsOneWidget,
    );
    expect(find.text('Apple Health verbinden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Textgröße $scale: kein Überlauf in allen drei Zuständen', (
      tester,
    ) async {
      // Jeder Zustand mit frischem Aufbau, der den Stand neu liest.
      Future<void> expectState(String text) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpSection(tester, textScale: scale);
        expect(find.text(text), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await expectState('Apple Health verbinden');
      flag.requested = true;
      await expectState('Freigaben ergänzen');
      platform.authorizationPending = false;
      await expectState('Verbunden');
    });
  }
}
