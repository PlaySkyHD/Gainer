import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_nutrition_overview.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_view_model.dart';

import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

const _target = CalendarNutritionTarget(
  kilocalories: 2724,
  proteinGrams: 180,
  carbohydrateGrams: 332,
  fatGrams: 80,
);

const _restTarget = CalendarNutritionTarget(
  kilocalories: 2200,
  proteinGrams: 180,
  carbohydrateGrams: 190,
  fatGrams: 80,
  kind: NutritionDayKind.rest,
  manual: true,
);

const _restDay = CalendarNutrition(
  kilocalories: 2100,
  proteinGrams: 160,
  carbohydrateGrams: 180,
  fatGrams: 75,
  saltGrams: 4.2,
  target: _restTarget,
);

const _underTarget = CalendarNutrition(
  kilocalories: 1240,
  proteinGrams: 82,
  carbohydrateGrams: 120,
  fatGrams: 41.6,
  saltGrams: 3.44,
  fiberGrams: 18,
  target: _target,
  proteinComplete: true,
  carbohydrateComplete: true,
  fatComplete: true,
);

/// Einzelne Karte auf Seitenhintergrund, wie in der Tagesansicht eingerückt.
/// Die Tagesansicht scrollt; bei Textgröße 2 darf die Karte höher als der
/// Bildschirm sein.
Future<int> _pumpCard(
  WidgetTester tester,
  CalendarNutrition nutrition, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  var taps = 0;
  await tester.pumpWidget(
    trainingTestApp(
      brightness: brightness,
      textScale: textScale,
      home: Builder(
        builder: (context) => ColoredBox(
          color: GainerDesign.colorsOf(context).background,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(GainerSpacing.m),
            child: Column(
              children: [
                CalendarNutritionOverview(
                  nutrition: nutrition,
                  onTap: () => taps++,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return taps;
}

String _label(WidgetTester tester) => tester
    .getSemantics(find.byType(CalendarNutritionOverview))
    .getSemanticsData()
    .label;

/// Kein Text der Karte ist auf eine Zeile gekürzt oder abgeschnitten. Der
/// Tagesart-Chip kürzt bewusst selbst und läuft mit der breiten Testschrift
/// früher voll als mit der App-Schrift; er zählt hier nicht.
void _expectNoTruncatedText(WidgetTester tester) {
  final card = find.byType(CalendarNutritionOverview);
  final chipTexts = find
      .descendant(
        of: find.byKey(const ValueKey('nutrition-day-kind-chip')),
        matching: find.byType(RichText),
      )
      .evaluate()
      .toSet();
  for (final element
      in find
          .descendant(of: card, matching: find.byType(RichText))
          .evaluate()
          .where((element) => !chipTexts.contains(element))) {
    final paragraph = element.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'abgeschnitten: ${paragraph.text.toPlainText()}',
    );
  }
}

/// Leitzahl der Zusammenfassung (R5 D.1): die Mitte des Kalorienbogens.
String _centre(WidgetTester tester) => tester
    .widget<GainerReadout>(
      find.byKey(const ValueKey('calendar-nutrition-centre')),
    )
    .value;

/// Alle Anzeigen der Zusammenfassung in Lesereihenfolge: Leitzahl, gegessen
/// und Ziel (R5 D.1: „1.264“ + „gegessen“, „2.400“ + „Ziel“).
List<String> _figures(WidgetTester tester, {Finder? within}) => [
  for (final readout in tester.widgetList<GainerReadout>(
    find.descendant(
      of: within ?? find.byType(GainerNutritionSummary),
      matching: find.byType(GainerReadout),
    ),
  ))
    readout.value,
];

/// Warnhinweis mit genau diesem Text, etwa „über Ziel“ an der Leitzahl.
Finder _warning(String message) => find.byWidgetPredicate(
  (widget) => widget is GainerWarningText && widget.message == message,
);

void main() {
  testWidgets('today without food shows the full target as remaining', (
    tester,
  ) async {
    await _pumpCard(tester, const CalendarNutrition.empty(_target));

    expect(_centre(tester), '2.724');
    expect(find.text('kcal übrig'), findsOneWidget);
    // Für den schnellen Blick: gegessen und Ziel rechts neben der Leitzahl,
    // je Makro nur der Rest; Ballaststoffe und Salz im Essen-Tab.
    expect(_figures(tester), ['2.724', '0', '2.724']);
    expect(find.text('gegessen'), findsOneWidget);
    expect(find.text('Ziel'), findsOneWidget);
    expect(find.text('noch 332 g'), findsOneWidget);
    expect(find.text('noch 180 g'), findsOneWidget);
    expect(find.text('noch 80 g'), findsOneWidget);
    expect(find.textContaining('Ballaststoffe'), findsNothing);
    expect(find.byType(GainerNutritionSummary), findsOneWidget);
    expect(
      _label(tester),
      'Ernährung: 0 kcal gegessen, 2.724 kcal übrig, Ziel 2.724 kcal, '
      'Protein 0 von 180 g, noch 180 g, Kohlenhydrate 0 von 332 g, '
      'noch 332 g, Fett 0 von 80 g, noch 80 g, '
      'Ballaststoffe 0 von 30 g, Salz 0 von 6 g',
    );
  });

  testWidgets('a logged day under target shows eaten, remaining and macros', (
    tester,
  ) async {
    await _pumpCard(tester, _underTarget);

    expect(_centre(tester), '1.484');
    expect(find.text('kcal übrig'), findsOneWidget);
    expect(_figures(tester), ['1.484', '1.240', '2.724']);
    expect(find.text('gegessen'), findsOneWidget);
    expect(find.text('Ziel'), findsOneWidget);
    expect(find.text('Verbrannt'), findsNothing);
    // Rest aus ganzen Gramm, passend zu „82 von 180 g“ in der Beschriftung.
    expect(find.text('noch 98 g'), findsOneWidget);
    expect(find.text('noch 212 g'), findsOneWidget);
    expect(find.text('noch 38 g'), findsOneWidget);
    expect(
      _label(tester),
      'Ernährung: 1.240 kcal gegessen, 1.484 kcal übrig, Ziel 2.724 kcal, '
      'Protein 82 von 180 g, noch 98 g, Kohlenhydrate 120 von 332 g, '
      'noch 212 g, Fett 42 von 80 g, noch 38 g, '
      'Ballaststoffe 18 von 30 g, Salz 3,4 von 6 g',
    );
  });

  testWidgets('the target includes the activity adjustment with a note', (
    tester,
  ) async {
    const adjusted = CalendarNutrition(
      kilocalories: 1240,
      proteinGrams: 82,
      carbohydrateGrams: 120,
      fatGrams: 41.6,
      target: CalendarNutritionTarget(
        kilocalories: 2595,
        proteinGrams: 180,
        carbohydrateGrams: 316,
        fatGrams: 80,
        kind: NutritionDayKind.rest,
        activityAdjustmentKcal: -135,
      ),
    );
    await _pumpCard(tester, adjusted);

    expect(_figures(tester), contains('2.595'));
    expect(find.text('inkl. −135 Aktivität'), findsOneWidget);
    expect(
      _label(tester),
      startsWith(
        'Ernährung: 1.240 kcal gegessen, 1.355 kcal übrig, Ziel 2.595 kcal, '
        'inklusive minus 135 Kilokalorien Aktivität, Protein',
      ),
    );
    await tester.pumpWidget(const SizedBox());

    await _pumpCard(tester, _underTarget);
    expect(find.textContaining('Aktivität'), findsNothing);
    expect(_label(tester), isNot(contains('Aktivität')));
  });

  testWidgets('die Übersicht nutzt die kompakte Zusammenfassung (Council '
      'R4 N5)', (tester) async {
    await _pumpCard(tester, _underTarget);

    final summary = tester.widget<GainerNutritionSummary>(
      find.byType(GainerNutritionSummary),
    );
    expect(summary.compact, isTrue);
    expect(
      tester.getSize(find.byKey(const ValueKey('calendar-nutrition-ring'))),
      GainerCalorieArcGeometry.compact.size,
    );
  });

  testWidgets('die Makros nennen ihre Domänenfarbe ausdrücklich (R5 D.2)', (
    tester,
  ) async {
    await _pumpCard(tester, _underTarget);

    final summary = tester.widget<GainerNutritionSummary>(
      find.byType(GainerNutritionSummary),
    );
    expect(
      [for (final value in summary.macros) (value.name, value.macro)],
      [
        ('Protein', GainerMacro.protein),
        ('Kohlenhydrate', GainerMacro.carbohydrate),
        ('Fett', GainerMacro.fat),
      ],
    );
    final bars = tester.widgetList<GainerMacroBar>(find.byType(GainerMacroBar));
    expect(bars.map((bar) => bar.macro), GainerMacro.values);
  });

  testWidgets('a macro over target says how much, a macro with a missing '
      'value says no remainder', (tester) async {
    await _pumpCard(
      tester,
      const CalendarNutrition(
        kilocalories: 1900,
        proteinGrams: 105,
        carbohydrateGrams: 120,
        fatGrams: 95,
        target: _target,
        // Ein Eintrag ohne Protein: 105 g sind nur eine Teilsumme.
        proteinComplete: false,
        carbohydrateComplete: true,
        fatComplete: true,
      ),
    );

    expect(find.text('105 / 180 g'), findsOneWidget);
    expect(find.textContaining('noch 75'), findsNothing);
    expect(find.text('15 g über Ziel'), findsOneWidget);
    expect(find.text('noch 212 g'), findsOneWidget);
  });

  testWidgets('over target shows the excess as „über Ziel“ in warning colour', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      const CalendarNutrition(
        kilocalories: 3000,
        proteinGrams: 200,
        carbohydrateGrams: 340,
        fatGrams: 95,
        target: _target,
      ),
    );

    expect(_centre(tester), '276');
    // Über dem Ziel: Leitzahl in `warning`, darunter „über Ziel“ mit
    // Warnsymbol (Spec 6.1).
    expect(
      tester
          .widget<GainerReadout>(
            find.byKey(const ValueKey('calendar-nutrition-centre')),
          )
          .color,
      GainerColors.light.warning,
    );
    expect(_warning('über Ziel'), findsOneWidget);
    expect(find.text('kcal übrig'), findsNothing);
    expect(_label(tester), contains('3.000 kcal gegessen, 276 kcal über Ziel'));
  });

  testWidgets('without a target there is no ring, only eaten and macros', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      const CalendarNutrition(
        kilocalories: 1240,
        proteinGrams: 82,
        carbohydrateGrams: 120,
      ),
    );

    // Kein leerer grauer Ring, nur die gegessene Menge als Zahl.
    expect(find.byKey(const ValueKey('calendar-nutrition-ring')), findsNothing);
    expect(_figures(tester), ['1.240']);
    expect(find.text('gegessen'), findsOneWidget);
    expect(find.text('kcal übrig'), findsNothing);
    expect(find.text('Ziel'), findsNothing);
    expect(find.text('120 g'), findsOneWidget);
    expect(find.text('82 g'), findsOneWidget);
    // Fehlende Werte heißen „nicht erfasst“.
    expect(find.text('nicht erfasst'), findsOneWidget);
    expect(
      _label(tester),
      'Ernährung: 1.240 kcal gegessen, Protein 82 g, Kohlenhydrate 120 g, '
      'Fett nicht erfasst, Ballaststoffe nicht erfasst, Salz nicht erfasst',
    );
  });

  // Die Tagesart rückt ab `> 1.2` oder unter 360 pt unter den Titel; die
  // Makros rücken unter den Ring, ab `> 1.35` ohne Ring. 1,1 und 1,2
  // liegen unter bzw. an der Schwelle, 1,3 und 1,5 darüber.
  for (final (width, scale) in [
    for (final width in [320.0, 390.0])
      for (final scale in [1.1, 1.2, 1.3, 1.5]) (width, scale),
  ]) {
    for (final (name, nutrition) in [
      ('with a rest day chip', _restDay),
      ('under target', _underTarget),
    ]) {
      testWidgets('card $name at $width pt and text scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await _pumpCard(tester, nutrition, textScale: scale);

        // Bei großer Schrift ersetzt eine Zahl den Ring.
        for (final key in [
          scale > 1.35
              ? 'calendar-nutrition-centre'
              : 'calendar-nutrition-ring',
          'calendar-nutrition-summary',
        ]) {
          final finder = find.byKey(ValueKey(key));
          await tester.scrollUntilVisible(
            finder,
            100,
            scrollable: find
                .byWidgetPredicate(
                  (widget) =>
                      widget is Scrollable &&
                      widget.axisDirection == AxisDirection.down,
                )
                .first,
          );
          expect(finder, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        _expectNoTruncatedText(tester);
      });
    }
  }

  testWidgets('text size 2 stacks the macros without cutting text', (
    tester,
  ) async {
    usePhoneSize(tester);
    await _pumpCard(tester, _underTarget, textScale: 2);

    expect(tester.takeException(), isNull);
    _expectNoTruncatedText(tester);
    final protein = tester.getRect(find.text('Protein'));
    final carbs = tester.getRect(find.text('Kohlenhydrate'));
    // Protein zuerst, darunter Kohlenhydrate.
    expect(carbs.top, greaterThanOrEqualTo(protein.bottom));
    expect(find.text('Kohlenhydrate'), findsOneWidget);
  });

  testWidgets('the day kind chip is its own reachable semantics node', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var cardTaps = 0;
    var kindTaps = 0;
    await tester.pumpWidget(
      trainingTestApp(
        home: CalendarNutritionOverview(
          nutrition: _restDay,
          onTap: () => cardTaps++,
          onDayKind: () => kindTaps++,
        ),
      ),
    );
    await tester.pump();

    final chip = find.bySemanticsLabel(
      'Tagesart: Ruhetag, manuell festgelegt. Ändern',
    );
    expect(chip, findsOneWidget);
    final chipData = tester.getSemantics(chip).getSemanticsData();
    expect(chipData.flagsCollection.isButton, isTrue);
    expect(chipData.hasAction(SemanticsAction.tap), isTrue);
    // Die Karte nennt den Chip nicht ein zweites Mal.
    expect(_label(tester), isNot(contains('Tagesart')));
    expect(_label(tester), startsWith('Ernährung:'));

    tester.semantics.tap(find.semantics.byLabel(RegExp('^Tagesart')));
    await tester.pump();
    expect(kindTaps, 1);
    expect(cardTaps, 0);

    tester.semantics.tap(find.semantics.byLabel(RegExp('^Ernährung:')));
    await tester.pump();
    expect(cardTaps, 1);
    handle.dispose();
  });

  testWidgets('tapping the card opens the nutrition day', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      trainingTestApp(
        home: CalendarNutritionOverview(
          nutrition: _underTarget,
          onTap: () => taps++,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('calendar-nutrition-ring')));
    await tester.pump();
    expect(taps, 1);
  });

  group('day view', () {
    testWidgets('today shows the overview with its target before any food', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() => harness.target(from: '2026-10-01'));
      final days = <String>[];
      await pumpCalendar(tester, harness, onOpenNutritionDay: days.add);

      final card = find.byKey(const ValueKey('calendar-nutrition-card'));
      await scrollIntoView(tester, card);
      expect(_centre(tester), '2.600');
      expect(find.text('kcal übrig'), findsOneWidget);

      await tester.tap(card);
      await settle(tester);
      expect(days, ['2026-10-22']);
    });

    testWidgets('a failed day kind change is reported to the user', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() async {
        await harness.target(
          from: '2026-10-01',
          rest: const NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: 2200,
            proteinGrams: 180,
            carbohydrateGrams: 190,
            fatGrams: 80,
          ),
        );
        await harness.food(LocalDay(2026, 10, 14), kcal: 2100, protein: 150);
        await harness.nutrition.setDayKind(
          '2026-10-14',
          NutritionDayKind.training,
        );
      });
      await pumpCalendar(tester, harness);
      await tapDay(tester, LocalDay(2026, 10, 14));
      final chip = find.byKey(const ValueKey('nutrition-day-kind-chip'));
      await scrollIntoView(tester, chip);

      // Eine geschlossene Datenbank lässt das Speichern scheitern.
      await tester.runAsync(harness.training.database.close);
      await tester.tap(chip);
      await settle(tester);
      await tester.tap(find.text('Automatisch (Ruhetag)'));
      await settle(tester);

      expect(
        find.text('Die Tagesart konnte nicht gespeichert werden.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a past day shows its day kind and it can be changed', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() async {
        await harness.target(
          from: '2026-10-01',
          rest: const NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: 2200,
            proteinGrams: 180,
            carbohydrateGrams: 190,
            fatGrams: 80,
          ),
        );
        await harness.food(LocalDay(2026, 10, 14), kcal: 2100, protein: 150);
        await harness.nutrition.setDayKind(
          '2026-10-14',
          NutritionDayKind.training,
        );
      });
      await pumpCalendar(tester, harness);
      await tapDay(tester, LocalDay(2026, 10, 14));
      final chip = find.byKey(const ValueKey('nutrition-day-kind-chip'));
      await scrollIntoView(tester, chip);
      expect(find.text('Trainingstag · manuell'), findsOneWidget);
      final summary = find.byKey(const ValueKey('calendar-nutrition-summary'));
      expect(_figures(tester, within: summary).last, '2.600');

      await tester.tap(chip);
      await settle(tester);
      await tester.tap(find.text('Automatisch (Ruhetag)'));
      await settle(tester);
      await scrollIntoView(tester, chip);
      expect(find.text('Ruhetag'), findsOneWidget);
      expect(_figures(tester, within: summary).last, '2.200');
    });

    testWidgets('past days without food and future days show no overview', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() async {
        await harness.target(from: '2026-10-01');
        await harness.food(LocalDay(2026, 10, 14), kcal: 2350, protein: 142);
      });
      await pumpCalendar(tester, harness);

      await tapDay(tester, LocalDay(2026, 10, 13));
      expect(find.byType(CalendarNutritionOverview), findsNothing);
      await tapDay(tester, LocalDay(2026, 10, 23));
      expect(find.byType(CalendarNutritionOverview), findsNothing);
      await tapDay(tester, LocalDay(2026, 10, 14));
      expect(find.byType(CalendarNutritionOverview), findsOneWidget);
    });
  });

  group('goldens', () {
    void cardSize(WidgetTester tester, double height) {
      tester.view.physicalSize = Size(390, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    for (final brightness in Brightness.values) {
      testWidgets('Ernährungsübersicht ${brightness.name}', (tester) async {
        cardSize(tester, 400);
        await _pumpCard(tester, _underTarget, brightness: brightness);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(CupertinoApp),
          matchesGoldenFile(
            'goldens/calendar_nutrition_${brightness.name}.png',
          ),
        );
      }, tags: ['golden']);
    }

    for (final brightness in Brightness.values) {
      testWidgets('Ernährungsübersicht Ruhetag ${brightness.name}', (
        tester,
      ) async {
        cardSize(tester, 400);
        await _pumpCard(tester, _restDay, brightness: brightness);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(CupertinoApp),
          matchesGoldenFile(
            'goldens/calendar_nutrition_rest_day_${brightness.name}.png',
          ),
        );
      }, tags: ['golden']);
    }

    testWidgets('Ernährungsübersicht Ruhetag Textgröße 2', (tester) async {
      cardSize(tester, 880);
      await _pumpCard(tester, _restDay, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile(
          'goldens/calendar_nutrition_rest_day_scale2_light.png',
        ),
      );
    }, tags: ['golden']);

    testWidgets('Ernährungsübersicht über Ziel dunkel', (tester) async {
      cardSize(tester, 400);
      await _pumpCard(
        tester,
        const CalendarNutrition(
          kilocalories: 3000,
          proteinGrams: 200,
          carbohydrateGrams: 340,
          fatGrams: 95,
          target: _target,
        ),
        brightness: Brightness.dark,
      );
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/calendar_nutrition_over_dark.png'),
      );
    }, tags: ['golden']);

    testWidgets('Ernährungsübersicht ohne Ziel', (tester) async {
      cardSize(tester, 400);
      await _pumpCard(
        tester,
        const CalendarNutrition(
          kilocalories: 1240,
          proteinGrams: 82,
          carbohydrateGrams: 120,
          fatGrams: 41,
        ),
      );
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/calendar_nutrition_no_target_light.png'),
      );
    }, tags: ['golden']);

    testWidgets('Ernährungsübersicht Textgröße 2', (tester) async {
      cardSize(tester, 840);
      await _pumpCard(tester, _underTarget, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/calendar_nutrition_scale2_light.png'),
      );
    }, tags: ['golden']);
  });
}
