import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/today_widget_publisher.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_view_model.dart';

import '../../../ui/calendar/calendar_test_support.dart';

final _today = LocalDay(2026, 10, 22);

const _rest = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2100.5,
  proteinGrams: 170.5,
  carbohydrateGrams: 200,
  fatGrams: 70,
);

void main() {
  late CalendarHarness harness;
  late TodayWidgetPublisher publisher;
  late List<TodayWidgetSnapshot> written;
  Object? writeError;
  late DateTime Function(int year, int month, int day) localMidnight;

  setUp(() async {
    harness = await CalendarHarness.create();
    written = [];
    writeError = null;
    localMidnight = DateTime.new;
    publisher = TodayWidgetPublisher(
      training: harness.repository,
      nutrition: harness.nutrition,
      clock: () => harness.training.now,
      localMidnight: (year, month, day) => localMidnight(year, month, day),
    );
  });

  tearDown(() async {
    await publisher.close();
    await harness.dispose();
  });

  Future<void> start() async {
    publisher.start((snapshot) async {
      if (writeError case final error?) throw error;
      written.add(snapshot);
    });
    await publisher.flush();
  }

  /// Der Stand muss dieselben ganzen Zahlen zeigen wie die Ernährungskarte
  /// der Übersicht.
  Future<TodayWidgetSnapshot> expectLikeOverview() async {
    await publisher.refresh();
    final model = harness.viewModel();
    await model.load();
    final day = model.day(_today)!;
    final target = day.nutritionTarget;
    final shown = day.nutrition ?? CalendarNutrition.empty(target);
    final snapshot = written.last;
    expect(snapshot.energyEatenKcal, shown.kilocalories.round());
    expect(snapshot.energyTargetKcal, target?.kilocalories.round());
    expect(snapshot.proteinEatenGrams, shown.proteinGrams?.round());
    expect(snapshot.proteinTargetGrams, target?.proteinGrams.round());
    expect(snapshot.proteinComplete, shown.proteinComplete);
    model.dispose();
    return snapshot;
  }

  group('Werte wie in der Übersicht', () {
    setUp(start);

    test('ohne Ziel und ohne Einträge', () async {
      final snapshot = await expectLikeOverview();
      expect(snapshot.energyEatenKcal, 0);
      expect(snapshot.energyTargetKcal, isNull);
    });

    test('an Trainings- und Ruhetagen und mit eigener Tagesart', () async {
      final plan = await harness.plan('Beine');
      await harness.target(from: '2026-10-01', rest: _rest);
      await harness.cycle([plan.planId, null]);
      expect((await expectLikeOverview()).energyTargetKcal, 2600);

      await harness.cycle([plan.planId, null], todayIndex: 1);
      expect((await expectLikeOverview()).energyTargetKcal, 2101);

      await harness.nutrition.setDayKind(
        _today.toIso(),
        NutritionDayKind.training,
      );
      expect((await expectLikeOverview()).energyTargetKcal, 2600);
    });

    test('mit Aktivitätsausgleich', () async {
      await harness.target(from: '2026-09-01', activityAdjustment: true);
      // Wie üblich 600 kcal, gestern 1.000 kcal: 75 % der 400 kcal mehr.
      for (var offset = -29; offset < -1; offset++) {
        await harness.activeEnergy(_today.addDays(offset), 600);
      }
      await harness.activeEnergy(_today.addDays(-1), 1000);
      expect((await expectLikeOverview()).energyTargetKcal, 2900);
    });

    test('ein Eintrag ohne Protein macht die Summe unvollständig', () async {
      await harness.food(_today, kcal: 300);
      expect((await expectLikeOverview()).proteinEatenGrams, isNull);
      await harness.food(_today, kcal: 300, protein: 20);
      final snapshot = await expectLikeOverview();
      expect(snapshot.proteinEatenGrams, 20);
      expect(snapshot.proteinComplete, isFalse);
    });

    test('mit beliebigen Nachkommastellen', () async {
      final random = Random(1150);
      for (var run = 0; run < 25; run++) {
        // Halbe Werte treffen die Rundungsgrenze.
        double value(int max) =>
            random.nextInt(max) +
            (random.nextBool() ? 0.5 : random.nextDouble());
        await harness.target(
          from: '2026-10-01',
          kcal: 1500 + value(1500),
          protein: 100 + value(100),
        );
        await harness.food(_today, kcal: value(400), protein: value(30));
        await expectLikeOverview();
      }
    });
  });

  test('eine Änderung ist nach zwei Sekunden geschrieben', () async {
    await start();
    await harness.food(_today, kcal: 100);
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    // Die zweite Änderung verlängert die Sammelzeit nicht.
    await harness.food(_today, kcal: 200);
    expect(written, hasLength(1));
    await Future<void>.delayed(const Duration(milliseconds: 900));
    expect(written, hasLength(2));
    expect(written.last.energyEatenKcal, 300);
  });

  test(
    'flush schreibt Vorgemerktes sofort und Gleiches nicht erneut',
    () async {
      await start();
      await harness.food(_today, kcal: 100);
      await pumpEventQueue();
      await publisher.flush();
      expect(written.last.energyEatenKcal, 100);
      await publisher.refresh();
      expect(written, hasLength(2));
    },
  );

  test('am nächsten Tag beginnt der Stand mit dem neuen Datum', () async {
    await start();
    await harness.food(_today, kcal: 900);
    harness.training.now = calendarNow.add(const Duration(days: 1));
    await publisher.refresh();
    expect(written.last.days.first.localDate, '2026-10-23');
    expect(written.last.energyEatenKcal, 0);
  });

  test('bleibt die App offen, beginnt der neue Tag von selbst', () async {
    harness.training.now = DateTime(2026, 10, 22, 23, 59, 59, 700).toUtc();
    await start();
    expect(written.single.days.first.localDate, '2026-10-22');
    harness.training.now = DateTime(2026, 10, 23, 0, 0, 1).toUtc();
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    expect(written.last.days.first.localDate, '2026-10-23');
  });

  test('nach einem Zonenwechsel schreibt er gleichen Inhalt erneut', () async {
    await start();
    await publisher.refresh();
    expect(written, hasLength(1));
    // Das Widget muss die Mitternachten der neuen Zone berechnen.
    localMidnight = (year, month, day) =>
        DateTime(year, month, day).subtract(const Duration(hours: 6));
    await publisher.refresh();
    expect(written, hasLength(2));
    expect(written.last, written.first);
  });

  test('auch bei gleichem UTC-Versatz zählt die andere Mitternacht', () async {
    // Am Nachmittag des 4. April 2026 gilt in Santiago und Buenos Aires
    // UTC−3. In der Nacht stellt nur Chile auf UTC−4 um.
    harness.training.now = DateTime.utc(2026, 4, 4, 18);
    localMidnight = (year, month, day) => DateTime.utc(year, month, day, 4);
    await start();
    await publisher.refresh();
    expect(written, hasLength(1));
    localMidnight = (year, month, day) => DateTime.utc(year, month, day, 3);
    await publisher.refresh();
    expect(written, hasLength(2));
    expect(written.last, written.first);
  });

  test('ausgeblendet liegen weder Plan noch Werte vor', () async {
    await harness.plan('Beine');
    await start();
    await publisher.setValuesVisible(false);
    expect(written.last.valuesVisible, isFalse);
    expect(written.last.energyEatenKcal, isNull);

    // Auch neue Einträge und ein neuer Start ändern daran nichts.
    await harness.food(_today, kcal: 100);
    await publisher.refresh();
    expect(written, hasLength(2));
    await publisher.close();
    publisher = TodayWidgetPublisher(
      training: harness.repository,
      nutrition: harness.nutrition,
      clock: () => harness.training.now,
    );
    written.clear();
    await start();
    expect(written.single.valuesVisible, isFalse);
    expect(publisher.valuesVisible.value, isFalse);
  });

  test('scheitert das Ausblenden, gilt wieder die alte Wahl', () async {
    await start();
    writeError = StateError('App Group nicht erreichbar');
    await expectLater(publisher.setValuesVisible(false), throwsStateError);
    expect(publisher.valuesVisible.value, isTrue);

    writeError = null;
    await publisher.refresh();
    expect(written.last.valuesVisible, isTrue);
  });

  for (final stored in [true, false]) {
    test('scheitert das Lesen, zeigt der Schalter weiter die geltende Wahl '
        '($stored)', () async {
      await start();
      await publisher.setValuesVisible(stored);
      final database = harness.training.database;
      await database.customStatement(
        'ALTER TABLE local_sync_metadata RENAME TO unreadable',
      );
      // Auch ein zweiter Tipp davor ändert daran nichts.
      final first = publisher.setValuesVisible(!stored);
      final second = publisher.setValuesVisible(!stored);
      await expectLater(first, throwsA(anything));
      await expectLater(second, throwsA(anything));
      expect(publisher.valuesVisible.value, stored);

      await database.customStatement(
        'ALTER TABLE unreadable RENAME TO local_sync_metadata',
      );
      await publisher.refresh();
      expect(publisher.valuesVisible.value, stored);
      expect(written.last.valuesVisible, stored);
    });
  }

  test(
    'nach einem fehlgeschlagenen Schreiben folgt ein neuer Versuch',
    () async {
      writeError = StateError('App Group nicht erreichbar');
      await start();
      expect(written, isEmpty);
      writeError = null;
      await publisher.refresh();
      expect(written, hasLength(1));
    },
  );
}
