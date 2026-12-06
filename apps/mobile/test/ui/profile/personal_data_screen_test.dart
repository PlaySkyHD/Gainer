import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart'
    show userProfileAggregateType;
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_settings.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart'
    show NutritionTime;
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../support/personal_data_support.dart';
import '../training/training_test_support.dart';

const _accountId = '00000000-0000-4000-8000-000000000424';
final _today = DateTime(2026, 11, 30, 9);

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late PersonalData personalData;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    personalData = personalDataFor(store, now: _today);
  });

  tearDown(() async {
    await personalData.dispose();
    await database.close();
  });

  PersonalDataState state() => personalData.state.value;

  /// Speichert synthetische Werte, wie sie ein anderes Gerät gesetzt hätte.
  Future<void> seed(WidgetTester tester, UserProfile values) async {
    await tester.runAsync(
      () => personalData.save(values, {
        for (final field in UserProfileField.values)
          if (values.valueOf(field) != null) field,
      }),
    );
  }

  Future<void> open(
    WidgetTester tester, {
    bool prompted = false,
    VoidCallback? onShown,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    double height = 844,
    bool serverKnown = true,
  }) async {
    tester.view.physicalSize = Size(390, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Wie nach dem ersten vollständigen Pull: Erst dann gilt etwas als fehlend.
    if (serverKnown) {
      unawaited(personalData.onSyncFinished(pulled: true));
    }
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: PersonalDataScreen(
          personalData: personalData,
          prompted: prompted,
          onShown: onShown,
        ),
      ),
    );
    await settle(tester);
  }

  Finder row(String key) => find.byKey(ValueKey('personal-data-$key'));

  group('Anzeige', () {
    testWidgets('zeigt alle Angaben deutsch formatiert und beschriftet', (
      tester,
    ) async {
      await seed(
        tester,
        const UserProfile(
          birthDate: '1998-03-14',
          heightCm: 180.5,
          sex: ProfileSex.female,
          maxHeartRateBpm: 190,
          restingHeartRateBpm: 55,
          weightUnit: WeightUnit.lbs,
        ),
      );
      await open(tester);

      expect(find.text('Persönliche Daten'), findsWidgets);
      expect(find.text('14. März 1998'), findsOneWidget);
      expect(find.text('28 Jahre'), findsOneWidget);
      expect(find.text('180,5 cm'), findsOneWidget);
      expect(find.text('190 bpm'), findsOneWidget);
      expect(find.text('55 bpm'), findsOneWidget);
      expect(find.text('Fehlt'), findsNothing);
      expect(find.text('Später'), findsNothing);
      expect(
        tester
            .widget<GainerSegmentedControl<ProfileSex>>(
              find.byType(GainerSegmentedControl<ProfileSex>),
            )
            .value,
        ProfileSex.female,
      );
      expect(
        tester
            .widget<GainerSegmentedControl<WeightUnit>>(
              find.byType(GainerSegmentedControl<WeightUnit>),
            )
            .value,
        WeightUnit.lbs,
      );
    });

    testWidgets('fehlende Pflichtangaben zeigen „Fehlt“, Herzdaten sind '
        'optional', (tester) async {
      await open(tester);

      expect(find.text('Fehlt'), findsNWidgets(3));
      // Graphit: „Fehlt“ in Textfarbe 600, die Zeile trägt den Chevron
      // (Spec 11, Hinweis „Persönliche Daten“).
      for (final element in find.text('Fehlt').evaluate()) {
        final style = (element.widget as Text).style!;
        expect(style.color, GainerDesign.colorsOf(element).primaryText);
        expect(style.fontWeight, FontWeight.w600);
      }
      for (final key in ['birth-date', 'height']) {
        expect(
          find.descendant(
            of: row(key),
            matching: find.byIcon(CupertinoIcons.chevron_forward),
          ),
          findsOneWidget,
          reason: key,
        );
      }
      expect(find.text('Optional'), findsNWidgets(2));
      expect(
        find.text(
          'Nur für den Kalorienrechner, dessen Formeln mit diesen zwei '
          'Werten rechnen.',
        ),
        findsOneWidget,
      );
      expect(find.text('Für Cardio-Zonen.'), findsOneWidget);
    });

    testWidgets('unbekannter Profilstand: kein „Fehlt“', (tester) async {
      await open(tester, serverKnown: false);

      expect(find.text('Fehlt'), findsNothing);
      expect(state().missingRequired, isEmpty);
    });

    testWidgets('ohne Max-HF steht der Schätzwert aus dem Alter', (
      tester,
    ) async {
      // Am 30.11.2026 23 Jahre: 208 − 0,7 × 23 = 191,9.
      await seed(tester, const UserProfile(birthDate: '2003-03-14'));
      await open(tester);

      expect(find.text('geschätzt 192 bpm (aus dem Alter)'), findsOneWidget);
    });

    testWidgets('altes Alter 34: Hinweis und Startjahr, aber kein '
        'Geburtsdatum', (tester) async {
      await tester.runAsync(
        () => store.writeSyncMetadata('cardioPreferences', {'age': 34}),
      );
      await open(tester);

      expect(find.text('In Cardio war Alter 34 hinterlegt'), findsOneWidget);
      expect(state().values.birthDate, isNull);

      await tester.tap(row('birth-date'));
      await settle(tester);
      final calendar = tester.widget<GainerCalendar>(
        find.byType(GainerCalendar),
      );
      expect(calendar.value, DateTime(1992));
      // Ein Tag übernimmt sofort und schließt die Auswahl.
      calendar.onChanged(DateTime(1992));
      await settle(tester);

      expect(state().values.birthDate, '1992-01-01');
      expect(find.text('1. Jan. 1992'), findsOneWidget);
      expect(find.text('34 Jahre'), findsOneWidget);
      expect(find.text('In Cardio war Alter 34 hinterlegt'), findsNothing);
    });
  });

  group('Bearbeiten', () {
    testWidgets('Größe über das Sheet, deutsches Komma, Grenzen', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(row('height'));
      await settle(tester);
      final field = find.byKey(const ValueKey('personal-data-number-field'));
      final save = find.byKey(const ValueKey('personal-data-number-save'));

      await tester.enterText(field, '99');
      await tester.pump();
      expect(
        find.text(
          'Erlaubt sind 100 bis 250 cm mit höchstens einer Nachkommastelle.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<GainerPillButton>(save).onPressed, isNull);

      await tester.enterText(field, '180,5');
      await tester.pump();
      await tester.tap(save);
      await settle(tester);

      expect(find.text('180,5 cm'), findsOneWidget);
      expect(state().values.heightCm, 180.5);
      expect(
        state().values.initializedFields,
        contains(UserProfileField.heightCm),
      );
    });

    testWidgets('Geschlecht und Einheit speichern sofort', (tester) async {
      await open(tester);

      await tester.tap(find.text('weiblich'));
      await settle(tester);
      await tester.tap(find.text('lbs'));
      await settle(tester);

      expect(state().values.sex, ProfileSex.female);
      expect(state().weightUnit, WeightUnit.lbs);
      expect(find.text('Fehlt'), findsNWidgets(2));
    });

    testWidgets('leer gespeichert leert die Max-HF, das Feld bleibt leer', (
      tester,
    ) async {
      await seed(tester, const UserProfile(maxHeartRateBpm: 190));
      await open(tester);

      await tester.tap(row('max-heart-rate'));
      await settle(tester);
      await tester.enterText(
        find.byKey(const ValueKey('personal-data-number-field')),
        '',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('personal-data-number-save')));
      await settle(tester);

      expect(state().values.maxHeartRateBpm, isNull);
      expect(
        state().values.initializedFields,
        contains(UserProfileField.maxHeartRateBpm),
      );
      expect(find.text('190 bpm'), findsNothing);
    });

    testWidgets('sind alle Pflichtangaben gesetzt, verschwindet „Fehlt“ '
        'sofort', (tester) async {
      await seed(
        tester,
        const UserProfile(birthDate: '1990-05-14', heightCm: 178),
      );
      await open(tester);
      expect(find.text('Fehlt'), findsOneWidget);

      await tester.tap(find.text('männlich'));
      await settle(tester);

      expect(find.text('Fehlt'), findsNothing);
      expect(state().values.missingRequired, isEmpty);
    });
  });

  group('Koffein', () {
    Finder caffeine(String key) => find.byKey(ValueKey('caffeine-$key'));
    Finder stepper(IconData icon) => find.descendant(
      of: find.byType(GainerCard),
      matching: find.byWidgetPredicate(
        (widget) => widget is GainerStepperButton && widget.icon == icon,
      ),
    );

    Future<void> openRow(WidgetTester tester, String key) async {
      await scrollIntoView(tester, caffeine(key));
      await tester.tap(caffeine(key));
      await settle(tester);
    }

    testWidgets('zeigt die wirksamen Werte und „Standard“', (tester) async {
      await open(tester);
      await scrollIntoView(tester, caffeine('tolerance'));

      expect(find.text('Koffein'), findsOneWidget);
      expect(find.text('5 h'), findsOneWidget);
      expect(find.text('23:00'), findsOneWidget);
      expect(find.text('30 mg'), findsOneWidget);
      expect(find.text('Standard'), findsNWidgets(3));
    });

    testWidgets('Halbwertszeit in 0,5-h-Schritten, sofort gespeichert', (
      tester,
    ) async {
      await open(tester);
      await openRow(tester, 'half-life');

      await tester.tap(stepper(CupertinoIcons.plus));
      await tester.pump();
      expect(find.text('5,5 h'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-save')));
      await settle(tester);

      expect(state().values.caffeine.halfLifeHours, 5.5);
      expect(
        state().values.initializedFields,
        contains(UserProfileField.caffeineHalfLifeHours),
      );
      expect(find.text('5,5 h'), findsOneWidget);
      expect(find.text('Standard'), findsNWidgets(2));
    });

    group('Halbwertszeit schätzen', () {
      Finder estimate(String key) =>
          find.byKey(ValueKey('caffeine-estimate-$key'));

      Future<void> openEstimate(WidgetTester tester) async {
        await openRow(tester, 'half-life');
        await tester.tap(
          find.byKey(const ValueKey('caffeine-half-life-estimate')),
        );
        await settle(tester);
      }

      String? halfLifeValue() =>
          (find
                      .byKey(const ValueKey('caffeine-half-life-value'))
                      .evaluate()
                      .single
                      .widget
                  as Text)
              .data;

      Future<void> tapVisible(WidgetTester tester, Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pump();
      }

      Future<void> answer(WidgetTester tester, String key, String label) async {
        await tapVisible(
          tester,
          find.descendant(of: estimate(key), matching: find.text(label)),
        );
      }

      GainerPillButton apply(WidgetTester tester) =>
          tester.widget<GainerPillButton>(estimate('apply'));

      Future<List<Object?>> profileBodies(WidgetTester tester) async => [
        for (final mutation in (await tester.runAsync(
          () => store.readOutbox(aggregateType: userProfileAggregateType),
        ))!)
          mutation.body,
      ];

      testWidgets('„Übernehmen“ erst mit beiden Antworten', (tester) async {
        await open(tester);
        await openEstimate(tester);

        expect(
          find.text(
            'Zwei Fragen für einen groben Richtwert. Deine Antworten werden '
            'nicht gespeichert.',
          ),
          findsOneWidget,
        );
        expect(apply(tester).onPressed, isNull);
        await answer(tester, 'smoking', 'Ja');
        expect(apply(tester).onPressed, isNull);
        expect(estimate('result'), findsNothing);

        await answer(tester, 'pill', 'Nein');
        expect(apply(tester).onPressed, isNotNull);
        expect(
          find.text('Geschätzte Halbwertszeit: 3,5 Stunden'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            RegExp(
              r'^Geschätzte Halbwertszeit: 3,5 Stunden\. Schätzung\..*'
              r'Keine medizinische Aussage\.$',
            ),
          ),
          findsOneWidget,
        );

        await answer(tester, 'pill', 'Ja');
        expect(
          find.text('Geschätzte Halbwertszeit: 5 Stunden'),
          findsOneWidget,
        );
      });

      testWidgets('Übernehmen setzt den Wert und speichert nur ihn', (
        tester,
      ) async {
        await open(tester);
        final before = (await profileBodies(tester)).length;
        await openEstimate(tester);
        await answer(tester, 'smoking', 'Ja');
        await answer(tester, 'pill', 'Nein');
        await tester.tap(estimate('apply'));
        await settle(tester);

        expect(estimate('apply'), findsNothing);
        expect(halfLifeValue(), '3,5 h');
        expect(state().values.caffeine.halfLifeHours, 3.5);
        final bodies = await profileBodies(tester);
        expect(bodies, hasLength(before + 1));
        final body = '${bodies.last}';
        expect(body, contains('3.5'));
        expect(
          body,
          isNot(matches(RegExp('smok|pill|contracept', caseSensitive: false))),
        );

        await tester.tap(
          find.byKey(const ValueKey('caffeine-half-life-estimate')),
        );
        await settle(tester);
        expect(estimate('result'), findsNothing);
        expect(apply(tester).onPressed, isNull);
      });

      testWidgets('gleicher Wert schließt ohne Speichern', (tester) async {
        await open(tester);
        await openEstimate(tester);
        final before = (await profileBodies(tester)).length;
        await answer(tester, 'smoking', 'Nein');
        await answer(tester, 'pill', 'Nein');
        await tester.tap(estimate('apply'));
        await settle(tester);

        expect(estimate('apply'), findsNothing);
        expect(await profileBodies(tester), hasLength(before));
        expect(state().values.caffeine.halfLifeHours, isNull);
      });

      testWidgets('Abbrechen ändert nichts, Quellen erreichbar', (
        tester,
      ) async {
        await open(tester);
        await openEstimate(tester);
        final before = (await profileBodies(tester)).length;
        await answer(tester, 'smoking', 'Ja');
        await answer(tester, 'pill', 'Ja');
        await tapVisible(tester, estimate('sources'));
        expect(
          find.textContaining('Tantcheva-Poór et al. 1999'),
          findsOneWidget,
        );

        await tester.tap(estimate('cancel'));
        await settle(tester);
        expect(estimate('apply'), findsNothing);
        expect(halfLifeValue(), '5 h');
        expect(await profileBodies(tester), hasLength(before));
        expect(state().values.caffeine.halfLifeHours, isNull);
      });

      testWidgets('Wegwischen während des Speicherns zieht den Wert nach', (
        tester,
      ) async {
        await open(tester);
        await openEstimate(tester);
        await answer(tester, 'smoking', 'Nein');
        await answer(tester, 'pill', 'Ja');
        await tester.tap(estimate('apply'));
        await tester.pump();
        await tester.drag(
          find.text('Halbwertszeit schätzen').first,
          const Offset(0, 600),
        );
        await settle(tester);

        expect(estimate('apply'), findsNothing);
        expect(halfLifeValue(), '7,5 h');
        expect(state().values.caffeine.halfLifeHours, 7.5);
      });

      testWidgets('Wegwischen ändert nichts', (tester) async {
        await open(tester);
        await openEstimate(tester);
        final before = (await profileBodies(tester)).length;
        await answer(tester, 'smoking', 'Ja');
        await answer(tester, 'pill', 'Nein');
        await tester.drag(
          find.text('Halbwertszeit schätzen').first,
          const Offset(0, 600),
        );
        await settle(tester);

        expect(estimate('apply'), findsNothing);
        expect(halfLifeValue(), '5 h');
        expect(await profileBodies(tester), hasLength(before));
      });

      testWidgets(
        'Taste „Schätzen“ heißt für VoiceOver „Halbwertszeit schätzen“',
        (tester) async {
          await open(tester);
          await openRow(tester, 'half-life');
          expect(
            find.bySemanticsLabel('Halbwertszeit schätzen'),
            findsOneWidget,
          );
        },
      );

      testWidgets('Textgröße 2 läuft nicht über', (tester) async {
        await open(tester, textScale: 2);
        await openEstimate(tester);
        await answer(tester, 'smoking', 'Ja');
        await answer(tester, 'pill', 'Ja');
        await tapVisible(tester, estimate('sources'));
        await tester.ensureVisible(estimate('source-list'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(estimate('source-list'), findsOneWidget);
      });
    });

    testWidgets('an den Grenzen sind die Schritte gesperrt', (tester) async {
      await seed(
        tester,
        const UserProfile().withCaffeine(
          const CaffeineSettingsValues(
            halfLifeHours: 10,
            toleranceMilligrams: 0,
          ),
        ),
      );
      await open(tester);

      await openRow(tester, 'half-life');
      expect(
        tester.widget<GainerStepperButton>(stepper(CupertinoIcons.plus)).onStep,
        isNull,
      );
      await tester.tap(stepper(CupertinoIcons.minus));
      await tester.pump();
      expect(find.text('9,5 h'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-save')));
      await settle(tester);

      await openRow(tester, 'tolerance');
      expect(
        tester
            .widget<GainerStepperButton>(stepper(CupertinoIcons.minus))
            .onStep,
        isNull,
      );
      await tester.tap(stepper(CupertinoIcons.plus));
      await tester.pump();
      expect(find.text('5 mg'), findsOneWidget);
    });

    testWidgets('Toleranz in 5-mg-Schritten; „Standard verwenden“ leert', (
      tester,
    ) async {
      await open(tester);
      await openRow(tester, 'tolerance');
      await tester.tap(stepper(CupertinoIcons.plus));
      await tester.pump();
      await tester.tap(stepper(CupertinoIcons.plus));
      await tester.pump();
      expect(find.text('40 mg'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-save')));
      await settle(tester);
      expect(state().values.caffeine.toleranceMilligrams, 40);

      await openRow(tester, 'tolerance');
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-default')));
      await settle(tester);
      expect(state().values.caffeine.toleranceMilligrams, isNull);
      expect(
        state().values.initializedFields,
        contains(UserProfileField.caffeineToleranceMilligrams),
      );
      expect(find.text('30 mg'), findsOneWidget);
    });

    testWidgets('Schlafenszeit über die Uhrzeitwahl', (tester) async {
      await open(tester);
      await openRow(tester, 'bedtime');
      tester
          .widget<GainerTimeOfDayPicker>(find.byType(GainerTimeOfDayPicker))
          .onChanged(22 * 60 + 30);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-save')));
      await settle(tester);

      expect(state().values.caffeine.bedtime, const NutritionTime(22, 30));
      expect(find.text('22:30'), findsOneWidget);
    });
  });

  group('von selbst geöffnet', () {
    testWidgets('„Später“ schließt die Seite, sichtbar gemeldet', (
      tester,
    ) async {
      var shown = 0;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => openPersonalData(
                context,
                personalData,
                prompted: true,
                onShown: () => shown++,
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await settle(tester);

      expect(find.byType(PersonalDataScreen), findsOneWidget);
      expect(shown, 1);
      await tester.tap(find.byKey(const ValueKey('personal-data-later')));
      await settle(tester);

      expect(find.byType(PersonalDataScreen), findsNothing);
      expect(shown, 1);
    });
  });

  // Die Zeilen stapeln nichts; lange Werte brechen um. Geprüft werden 2,0 und
  // 1,3 wie bei den übrigen Listen.
  for (final scale in [1.3, 2.0]) {
    testWidgets('Textgröße $scale läuft nicht über', (tester) async {
      await tester.runAsync(
        () => store.writeSyncMetadata('cardioPreferences', {'age': 34}),
      );
      await seed(tester, const UserProfile(heightCm: 180.5));
      await open(tester, textScale: scale, prompted: true);

      for (final finder in [
        row('birth-date'),
        find.text('In Cardio war Alter 34 hinterlegt'),
        row('height'),
        row('sex'),
        row('max-heart-rate'),
        row('resting-heart-rate'),
        row('weight-unit'),
        find.byKey(const ValueKey('caffeine-half-life')),
        find.byKey(const ValueKey('caffeine-bedtime')),
        find.byKey(const ValueKey('caffeine-tolerance')),
      ]) {
        await scrollIntoView(tester, finder);
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await scrollIntoView(tester, row('height'));
      await tester.tap(row('height'));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('personal-data-number-field')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      await scrollIntoView(
        tester,
        find.byKey(const ValueKey('caffeine-tolerance')),
      );
      await tester.tap(find.byKey(const ValueKey('caffeine-tolerance')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('caffeine-setting-default')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('Golden ${brightness.name}', (tester) async {
      await tester.runAsync(
        () => store.writeSyncMetadata('cardioPreferences', {'age': 34}),
      );
      await seed(
        tester,
        const UserProfile(heightCm: 180.5, restingHeartRateBpm: 55),
      );
      await open(tester, brightness: brightness, prompted: true, height: 900);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(PersonalDataScreen),
        matchesGoldenFile('goldens/personal_data_${brightness.name}.png'),
      );
    }, tags: ['golden']);
  }
}
