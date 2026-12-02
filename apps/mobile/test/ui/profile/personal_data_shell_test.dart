import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../../integration_test/ui_design_fixture.dart';
import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';

/// Ablauf über die Shell (#424): Mit leerem, vom Server bestätigtem Profil
/// öffnet sich „Persönliche Daten“ genau einmal; danach führen die Karte auf
/// der Übersicht und die Zeile unter Mehr dorthin.
void main() {
  Future<UiDesignFixture> start(
    WidgetTester tester, {
    double textScale = 1,
    Future<void> Function(UiDesignFixture fixture)? before,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = (await tester.runAsync(
      () => createUiDesignFixture(completePersonalData: false),
    ))!;
    addTearDown(() => tester.runAsync(fixture.dispose));
    await tester.runAsync(() async => before?.call(fixture));
    // Ein vollständiger Pull bestätigt: Auf dem Server gibt es kein Profil.
    unawaited(fixture.account.personalData.onSyncFinished(pulled: true));
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: fixture.app(GainerTheme.forBrightness(Brightness.light)),
      ),
    );
    await settle(tester);
    return fixture;
  }

  PersonalData personal(UiDesignFixture fixture) =>
      fixture.account.personalData;

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  testWidgets('leeres Profil: die Seite öffnet sich genau einmal, nach '
      '„Später“ zeigt die Übersicht den Hinweis', (tester) async {
    final fixture = await start(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('personal-data-later')), findsOneWidget);
    expect(personal(fixture).state.value.promptShown, isTrue);
    expect(
      await tester.runAsync(
        () =>
            fixture.account.store.readSyncMetadata(personalDataPromptShownKey),
      ),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('personal-data-later')));
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(
      find.text('Persönliche Daten fehlen: Geburtsdatum, Größe, Geschlecht'),
      findsOneWidget,
    );

    // Ein Tabwechsel öffnet die Seite nicht erneut.
    await openTab(tester, 'Mehr');
    await openTab(tester, 'Übersicht');
    expect(find.byType(PersonalDataScreen), findsNothing);

    // Die Karte führt zur Seite.
    await tester.tap(find.byKey(const ValueKey('personal-data-hint')));
    await settle(tester);
    expect(find.byType(PersonalDataScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('personal-data-later')), findsNothing);
  });

  testWidgets('Mehr: Warnsymbol bei fehlenden Angaben; Karte und Symbol '
      'verschwinden, sobald alles eingetragen ist', (tester) async {
    final fixture = await start(tester);
    await tester.tap(find.byKey(const ValueKey('personal-data-later')));
    await settle(tester);
    await openTab(tester, 'Mehr');

    expect(findKennung('Über dich'), findsOneWidget);
    expect(find.text('Angaben fehlen'), findsOneWidget);
    // Graphit: Warnung als Dreieck in Warnfarbe statt rotem Kreis (Spec
    // 3.4); die Bedeutung trägt „Angaben fehlen“.
    final mark = find.byKey(const ValueKey('more-personal-data-dot'));
    expect(mark, findsOneWidget);
    final glyph = tester.widget<GainerGlyphIcon>(mark);
    expect(glyph.glyph, GainerGlyph.warning);
    expect(glyph.color, GainerDesign.colorsOf(tester.element(mark)).warning);

    // Die Konto-Karte öffnet die Seite.
    await tester.tap(find.byKey(const ValueKey('more-account-card')));
    await settle(tester);
    expect(find.byType(PersonalDataScreen), findsOneWidget);
    await tester.tap(find.text('männlich'));
    await settle(tester);
    await tester.runAsync(
      () => personal(fixture).save(
        const UserProfile(birthDate: '1990-05-14', heightCm: 178),
        {UserProfileField.birthDate, UserProfileField.heightCm},
      ),
    );
    await settle(tester);
    expect(find.text('Fehlt'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Zurück'));
    await settle(tester);

    expect(find.text('Angaben fehlen'), findsNothing);
    expect(find.byKey(const ValueKey('more-personal-data-dot')), findsNothing);
    await openTab(tester, 'Übersicht');
    expect(find.byKey(const ValueKey('personal-data-hint')), findsNothing);
  });

  testWidgets('die auf der Seite gewählte Einheit gilt im Check-in', (
    tester,
  ) async {
    final fixture = await start(tester);
    await tester.tap(find.byKey(const ValueKey('personal-data-later')));
    await settle(tester);
    await openTab(tester, 'Check-in');
    // Das Gewicht steht als Anzeige (Zahl und Einheit getrennt); VoiceOver
    // liest es als ein Element mit ausgeschriebener Einheit.
    expect(find.bySemanticsLabel(RegExp(r'82,4 Kilogramm')), findsWidgets);

    await openTab(tester, 'Mehr');
    await tester.tap(find.byKey(const ValueKey('more-personal-data')));
    await settle(tester);
    expect(find.byType(PersonalDataScreen), findsOneWidget);
    final unit = find.descendant(
      of: find.byKey(const ValueKey('personal-data-weight-unit')),
      matching: find.text('lbs'),
    );
    await tester.ensureVisible(unit);
    await settle(tester);
    await tester.tap(unit);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Zurück'));
    await settle(tester);
    await openTab(tester, 'Check-in');

    expect(personal(fixture).state.value.weightUnit, WeightUnit.lbs);
    expect(fixture.account.bodyViewModel.weightUnit.value, WeightUnit.lbs);
    // 82,4 kg × 2,20462 = 181,66 lbs.
    expect(find.bySemanticsLabel(RegExp(r'181,7 Pfund')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'82,4 Kilogramm')), findsNothing);
  });

  testWidgets('ein laufendes Training verschiebt die Seite bis zur Rückkehr '
      'zur Übersicht', (tester) async {
    late String workoutId;
    final fixture = await start(
      tester,
      before: (fixture) async {
        workoutId = (await fixture.account.training.startEmpty()).workoutId;
        await fixture.account.activeWorkout.load();
      },
    );

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(personal(fixture).state.value.promptShown, isFalse);

    await tester.runAsync(() async {
      await fixture.account.training.deleteWorkout(workoutId);
      await fixture.account.activeWorkout.load();
    });
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
    expect(personal(fixture).state.value.promptShown, isTrue);
  });

  testWidgets('unbekannter Profilstand: kein Hinweis und keine Seite', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = (await tester.runAsync(
      () => createUiDesignFixture(completePersonalData: false),
    ))!;
    addTearDown(() => tester.runAsync(fixture.dispose));
    // Offline gestartet, noch kein Pull: nichts über fehlende Angaben sagen.
    await tester.pumpWidget(
      fixture.app(GainerTheme.forBrightness(Brightness.light)),
    );
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(find.byKey(const ValueKey('personal-data-hint')), findsNothing);
    await openTab(tester, 'Mehr');
    expect(find.text('Angaben fehlen'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Golden: Mehr mit fehlenden Angaben ${brightness.name}', (
      tester,
    ) async {
      final fixture = (await tester.runAsync(
        () => createUiDesignFixture(completePersonalData: false),
      ))!;
      addTearDown(() => tester.runAsync(fixture.dispose));
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Hinweis schon gesehen: Nur Punkt und Karte bleiben.
      await tester.runAsync(personal(fixture).markPromptShown);
      unawaited(personal(fixture).onSyncFinished(pulled: true));
      await tester.pumpWidget(
        fixture.app(GainerTheme.forBrightness(brightness)),
      );
      await settle(tester);
      await openTab(tester, 'Mehr');

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/more_missing_${brightness.name}.png'),
      );
    }, tags: ['golden']);
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('Textgröße $scale: Hinweis und Mehr-Zeile laufen nicht über', (
      tester,
    ) async {
      await start(tester, textScale: scale);
      await tester.tap(find.byKey(const ValueKey('personal-data-later')));
      await settle(tester);

      final hint = find.byKey(const ValueKey('personal-data-hint'));
      await scrollIntoView(tester, hint);
      expect(hint, findsOneWidget);
      expect(tester.takeException(), isNull);

      await openTab(tester, 'Mehr');
      for (final finder in [
        find.byKey(const ValueKey('more-account-card')),
        find.byKey(const ValueKey('more-personal-data')),
      ]) {
        await scrollIntoView(tester, finder);
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
