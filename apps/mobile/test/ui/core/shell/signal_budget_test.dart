import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/licenses/font_license_screen.dart';
import 'package:gainer_mobile/ui/features/licenses/licenses_screen.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';
import 'package:gainer_mobile/ui/features/strava/strava_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show createUiDesignFixture;
import '../../../support/personal_data_support.dart';
import '../../cardio/cardio_test_support.dart' show phoneSize;
import '../../strava/strava_test_support.dart';
import '../../training/training_test_support.dart';
import '../signal_budget.dart';

/// Signal-Zählung für Mehr und seine Unterseiten (Spec 9.6, 12.1 Punkt 4):
/// Mehr trägt kein Signal; „Mit Strava verbinden“ ist dort die eine
/// Signaltaste.
void main() {
  Finder verticalList() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;

  testWidgets('Mehr: oben und unten kein Signal', (tester) async {
    phoneSize(tester);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) throw StateError('Fixture fehlt.');
    addTearDown(() => tester.runAsync(fixture.dispose));
    await tester.pumpWidget(fixture.app(GainerTheme.light));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();

    expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('account-logout-everywhere')),
      200,
      scrollable: verticalList(),
    );
    expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
  });

  group('Strava', () {
    Future<void> open(WidgetTester tester, {required bool connected}) async {
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: StravaScreen(
            service: FakeStravaService(stravaStatus(connected: connected)),
            online: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('nicht verbunden: „Mit Strava verbinden“ ist die eine '
        'Signaltaste', (tester) async {
      await open(tester, connected: false);
      final budget = countSignalSurfaces(tester);
      expect(budget.keys, 1, reason: '$budget');
      expect(budget.groups, 1, reason: '$budget');
    });

    testWidgets('verbunden: Schalter sind Auswahl, kein Signal', (
      tester,
    ) async {
      await open(tester, connected: true);
      expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
    });
  });

  testWidgets('Lizenzen und Schriftlizenz tragen kein Signal', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(trainingTestApp(home: const LicensesScreen()));
    await tester.pumpAndSettle();
    expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);

    // Die Sans-Titel (R5 D.3) sind höher; die Zeile liegt unter dem Bild
    // und ist erst nach dem Scrollen gebaut.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('licenses-geist')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('licenses-geist')));
    await tester.pumpAndSettle();
    expect(find.byType(FontLicenseScreen), findsOneWidget);
    expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
  });

  testWidgets('Persönliche Daten: kein Signal, auch von selbst geöffnet', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(
      database: database,
      accountId: '00000000-0000-4000-8000-000000000f00',
    );
    final personalData = personalDataFor(store, now: DateTime(2026, 12, 2, 9));
    addTearDown(() async {
      await personalData.dispose();
      await database.close();
    });
    unawaited(personalData.onSyncFinished(pulled: true));
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: PersonalDataScreen(personalData: personalData, prompted: true),
      ),
    );
    await settle(tester);

    expect(find.text('Fehlt'), findsWidgets);
    expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
  });

  // R5 H.1 Punkt 4: Mehr in Graphit und Mitternacht dunkel ohne Signal und
  // ohne Glow; die Zeile „Darstellung“ nennt die gewählte Welt.
  for (final world in [
    GainerColorWorlds.signal,
    GainerColorWorlds.mitternacht,
  ]) {
    testWidgets('Mehr in ${world.name} dunkel: kein Signal, kein Glow', (
      tester,
    ) async {
      phoneSize(tester);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final fixture = await tester.runAsync(createUiDesignFixture);
      if (fixture == null) throw StateError('Fixture fehlt.');
      addTearDown(() => tester.runAsync(fixture.dispose));
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.forWorld(world, Brightness.dark),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: const [
            GlobalWidgetsLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) =>
              GainerDesign(colorWorld: world, child: child!),
          home: MobileShell(
            controller: fixture.controller,
            account: fixture.account,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mehr').last);
      await tester.pumpAndSettle();

      expect(
        GainerDesign.colorsOf(tester.element(find.text('Mehr').first)),
        same(world.palettes(Brightness.dark).page),
      );
      expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
      expect(countGlows(tester), 0);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('account-logout-everywhere')),
        200,
        scrollable: verticalList(),
      );
      expectSignalBudget(tester, maxGroups: 0, maxKeys: 0);
      expect(countGlows(tester), 0);
    });
  }
}
