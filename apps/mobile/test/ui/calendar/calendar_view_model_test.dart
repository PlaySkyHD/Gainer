import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_view_model.dart';

import 'calendar_test_support.dart';

void main() {
  late CalendarHarness harness;
  late CalendarViewModel model;

  setUp(() async {
    harness = await CalendarHarness.create();
    model = harness.viewModel();
  });

  tearDown(() async {
    model.dispose();
    await harness.dispose();
  });

  LocalDay oct(int day) => LocalDay(2026, 10, day);

  test('starts on today in the current month', () {
    expect(model.today, calendarToday);
    expect(model.selected, calendarToday);
    expect(model.month, LocalDay(2026, 10, 1));
    expect(model.isCurrentMonth, isTrue);
  });

  test('visible days are full weeks from Monday to Sunday', () {
    final days = CalendarViewModel.visibleDaysOf(LocalDay(2026, 10, 1));
    expect(days.first, LocalDay(2026, 9, 28));
    expect(days.last, LocalDay(2026, 11, 1));
    expect(days.length, 35);
    expect(days.first.weekday, DateTime.monday);
    expect(days.last.weekday, DateTime.sunday);

    // Februar 2027 beginnt am Montag und endet am Sonntag: genau vier Wochen.
    final february = CalendarViewModel.visibleDaysOf(LocalDay(2027, 2, 1));
    expect(february.first, LocalDay(2027, 2, 1));
    expect(february.length, 28);
  });

  test('markers: done strength and check-in yesterday, planned tomorrow; '
      'nutrition makes no marker', () async {
    final push = await harness.plan('Push');
    final pull = await harness.plan('Pull');
    // Mi Push, Fr Pull, sonst Ruhetag.
    await harness.weekly([
      null,
      null,
      push.planId,
      null,
      pull.planId,
      null,
      null,
    ]);
    await harness.finishedFromPlan(push, oct(21));
    await harness.checkIn(oct(21));
    await harness.food(oct(20), kcal: 1800, protein: 120);

    await model.load();

    expect(model.day(oct(21))!.markersFor(model.today), [
      CalendarMarker.strength,
      CalendarMarker.checkIn,
    ]);
    expect(model.day(oct(23))!.markersFor(model.today), [
      CalendarMarker.planned,
    ]);
    expect(model.day(oct(20))!.markersFor(model.today), isEmpty);
    expect(model.day(oct(20))!.nutrition, isNotNull);
    expect(model.day(oct(22))!.markersFor(model.today), isEmpty);
  });

  test(
    'missed trainings get a marker, done ones the strength marker',
    () async {
      final push = await harness.plan('Push');
      final pull = await harness.plan('Pull');
      // Mo Push, Mi Pull, gültig seit Montag, 12. Oktober.
      await harness.weekly([
        push.planId,
        null,
        pull.planId,
        null,
        null,
        null,
        null,
      ], validFrom: oct(12));
      await harness.finishedFromPlan(push, oct(19));

      await model.load();

      expect(model.day(oct(12))!.markersFor(model.today), [
        CalendarMarker.missed,
      ]);
      expect(model.day(oct(19))!.markersFor(model.today), [
        CalendarMarker.strength,
      ]);
      expect(
        model.day(oct(19))!.schedule.trainings.single.status,
        ScheduledTrainingStatus.done,
      );
      expect(model.day(oct(21))!.markersFor(model.today), [
        CalendarMarker.missed,
      ]);
      // In einer Pause ist weder etwas verpasst noch geplant.
      final pause = TrainingBreak(from: oct(12), through: oct(26));
      await harness.repository.schedule.saveBreak(pause);
      await model.load();
      expect(model.day(oct(12))!.markersFor(model.today), isEmpty);
      expect(model.day(oct(19))!.markersFor(model.today), [
        CalendarMarker.strength,
      ]);
      expect(model.day(oct(26))!.markersFor(model.today), isEmpty);
      await harness.repository.schedule.deleteBreak(pause);
      await model.load();
      expect(model.day(oct(12))!.markersFor(model.today), [
        CalendarMarker.missed,
      ]);
      // Vor Gültig-ab gibt es nichts zu verpassen.
      expect(model.day(oct(5))!.markersFor(model.today), isEmpty);
      expect(model.day(oct(26))!.markersFor(model.today), [
        CalendarMarker.planned,
      ]);
    },
  );

  test('cardio sessions mark their day in fixed order', () async {
    await harness.finishedEmpty('Ganzkörper', oct(14));
    await harness.cardioOn(oct(14));
    await harness.checkIn(oct(14));

    await model.load();

    final day = model.day(oct(14))!;
    expect(day.markersFor(model.today), [
      CalendarMarker.strength,
      CalendarMarker.cardio,
      CalendarMarker.checkIn,
    ]);
    expect(day.cardio, hasLength(1));
    expect(day.hasEntries, isTrue);
  });

  test('day data has workout duration, volume and nutrition target', () async {
    final pull = await harness.plan('Pull');
    await harness.target(from: '2026-10-01');
    await harness.finishedFromPlan(pull, oct(14));
    await harness.food(oct(14), kcal: 2350, protein: 142, carbs: 250, fat: 70);

    await model.load();

    final day = model.day(oct(14))!;
    final workout = day.workouts.single;
    expect(workout.workout.title, 'Pull');
    expect(workout.duration, const Duration(minutes: 58));
    // 3 Sätze × 40 kg × 10 Wiederholungen.
    expect(workout.volumeKg, 1200);
    expect(day.nutrition!.kilocalories, 2350);
    expect(day.nutrition!.targetKilocalories, 2600);
    expect(day.nutrition!.proteinGrams, 142);
    expect(day.nutrition!.targetProteinGrams, 180);
    expect(day.nutrition!.carbohydrateGrams, 250);
    expect(day.nutrition!.targetCarbohydrateGrams, 300);
    expect(day.nutrition!.fatGrams, 70);
    expect(day.nutrition!.targetFatGrams, 80);
  });

  test('the nutrition target includes the activity adjustment', () async {
    await harness.target(from: '2026-09-01', activityAdjustment: true);
    // 28 Tage je 600 kcal vor dem 13. Oktober, an ihm 1.000 kcal: +300.
    for (
      var day = LocalDay(2026, 9, 15);
      day.isBefore(oct(13));
      day = day.addDays(1)
    ) {
      await harness.activeEnergy(day, 600);
    }
    await harness.activeEnergy(oct(13), 1000);
    await harness.food(oct(14), kcal: 2350, protein: 142, carbs: 250, fat: 70);

    await model.load();

    final day = model.day(oct(14))!;
    expect(day.nutrition!.targetKilocalories, 2900);
    expect(day.nutrition!.targetCarbohydrateGrams, 375);
    expect(day.nutritionTarget!.activityAdjustmentKcal, 300);
    // Am 13. zählt der 12. mit 600 kcal: wie üblich, Ausgleich 0.
    expect(model.day(oct(13))!.nutritionTarget!.activityAdjustmentKcal, 0);
  });

  test('nutrition knows which macros every entry of the day has', () async {
    await harness.food(oct(14), kcal: 300, protein: 20, carbs: 30, fat: 10);
    await harness.food(oct(14), kcal: 200, carbs: 40, fat: 5);

    await model.load();

    final nutrition = model.day(oct(14))!.nutrition!;
    // Der zweite Eintrag hat kein Protein: 20 g sind nur eine Teilsumme.
    expect(nutrition.proteinGrams, 20);
    expect(nutrition.proteinComplete, isFalse);
    expect(nutrition.carbohydrateComplete, isTrue);
    expect(nutrition.fatComplete, isTrue);
  });

  test('today has its nutrition target without logged food', () async {
    await harness.target(from: '2026-10-01', kcal: 2724, carbs: 332);

    await model.load();

    final today = model.day(oct(22))!;
    expect(today.nutrition, isNull);
    expect(today.hasEntries, isFalse);
    expect(today.nutritionTarget!.kilocalories, 2724);
    expect(today.nutritionTarget!.carbohydrateGrams, 332);
    expect(today.nutritionTarget!.proteinGrams, 180);
    expect(today.nutritionTarget!.fatGrams, 80);
    expect(model.day(oct(1))!.nutritionTarget, isNotNull);
    expect(model.day(LocalDay(2026, 9, 30))!.nutritionTarget, isNull);
  });

  test('without a schedule no day is planned', () async {
    await model.load();

    expect(model.projection!.schedule, isNull);
    for (final date in model.visibleDays) {
      expect(model.day(date)!.markersFor(model.today), isEmpty);
    }
    expect(model.day(oct(3))!.hasEntries, isFalse);
  });

  test(
    'sequence: no planned or missed markers, only finished workouts',
    () async {
      final a = await harness.plan('A');
      final b = await harness.plan('B');
      final c = await harness.plan('C');
      // Reihenfolge ab dem 1.10.: ausgefallene Tage gelten nicht als verpasst.
      harness.training.now = DateTime.utc(2026, 10, 1, 10);
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: [
          for (final plan in [a, b, c])
            TrainingScheduleSlot(planId: plan.planId),
        ],
      );
      harness.resetClock();
      await harness.finishedFromPlan(a, oct(21));

      await model.load();

      expect(model.day(oct(21))!.markersFor(model.today), [
        CalendarMarker.strength,
      ]);
      for (final date in model.visibleDays) {
        final markers = model.day(date)!.markersFor(model.today);
        expect(
          markers,
          isNot(contains(CalendarMarker.planned)),
          reason: '$date',
        );
        expect(
          markers,
          isNot(contains(CalendarMarker.missed)),
          reason: '$date',
        );
        expect(model.day(date)!.schedule.trainings, isEmpty, reason: '$date');
      }
      expect(model.day(oct(20))!.markersFor(model.today), isEmpty);
      expect(model.projection!.nextInSequence(), b.planId);
    },
  );

  test('changing months and back to today', () async {
    await model.load();
    await model.changeMonth(-1);
    await model.changeMonth(-1);

    expect(model.month, LocalDay(2026, 8, 1));
    expect(model.selected, LocalDay(2026, 8, 1));
    expect(model.day(LocalDay(2026, 8, 15)), isNotNull);
    expect(model.isCurrentMonth, isFalse);

    await model.goToToday();

    expect(model.month, LocalDay(2026, 10, 1));
    expect(model.selected, calendarToday);
    expect(model.isCurrentMonth, isTrue);
  });

  test(
    'selecting a day of the neighbouring month switches the month',
    () async {
      await model.load();
      model.select(LocalDay(2026, 11, 1));
      await model.load();

      expect(model.month, LocalDay(2026, 11, 1));
      expect(model.selected, LocalDay(2026, 11, 1));
      expect(model.selectedDay, isNotNull);
    },
  );

  test('reloading shows data saved in the meantime', () async {
    await model.load();
    expect(model.day(calendarToday)!.workouts, isEmpty);

    await harness.finishedEmpty('Abends', calendarToday);
    await model.load();

    expect(model.day(calendarToday)!.workouts.single.workout.title, 'Abends');
    expect(model.day(calendarToday)!.markersFor(model.today), [
      CalendarMarker.strength,
    ]);
  });

  test('concurrent loads coalesce and end with the newest data', () async {
    final first = model.load();
    await harness.finishedEmpty('Spät', oct(20));
    final second = model.load();
    await Future.wait([first, second]);

    expect(model.day(oct(20))!.workouts, hasLength(1));
    expect(model.isLoading, isFalse);
  });

  test('deleted and running workouts do not count', () async {
    final deleted = await harness.finishedEmpty('Gelöscht', oct(15));
    await harness.repository.deleteWorkout(deleted.workoutId);
    harness.training.now = DateTime.utc(2026, 10, 22, 8);
    await harness.repository.startEmpty(title: 'Läuft');
    harness.resetClock();

    await model.load();

    expect(model.day(oct(15))!.workouts, isEmpty);
    expect(model.day(calendarToday)!.workouts, isEmpty);
  });

  test('a failing source keeps grid, plan and the other sources', () async {
    final push = await harness.plan('Push');
    await harness.cycle([push.planId, null]);
    await harness.checkIn(oct(20));
    final failing = CalendarViewModel(
      training: harness.repository,
      cardio: _FailingCardio(harness),
      nutrition: _FailingNutrition(harness),
    );
    addTearDown(failing.dispose);

    await failing.load();

    expect(failing.isLoaded, isTrue);
    expect(failing.visibleDays.every((d) => failing.day(d) != null), isTrue);
    expect(
      failing.day(calendarToday)!.schedule.trainings.single.isOpen,
      isTrue,
    );
    expect(failing.day(oct(20))!.checkIn, isNotNull);
    expect(failing.failedSources, {
      CalendarSource.cardio,
      CalendarSource.nutrition,
    });
    expect(failing.errorMessage, 'Nicht geladen: Cardio, Ernährung.');
  });

  test('month changes reuse history; load reads it again', () async {
    final cardio = _CountingCardio(harness);
    final counting = CalendarViewModel(
      training: harness.repository,
      cardio: cardio,
      nutrition: harness.nutrition,
    );
    addTearDown(counting.dispose);

    await counting.load();
    expect(cardio.reads, 1);

    await counting.changeMonth(-1);
    await counting.changeMonth(1);
    await counting.goToToday();
    expect(cardio.reads, 1);

    await counting.load();
    expect(cardio.reads, 2);
  });

  test('checkToday reloads only when the date changed', () async {
    await model.load();
    expect(model.checkToday(), isFalse);

    harness.training.now = DateTime.utc(2026, 10, 23, 10);
    expect(model.checkToday(), isTrue);
    await model.load();

    expect(model.today, oct(23));
    expect(model.selected, oct(23));
  });
}

class _FailingNutrition extends NutritionRepository {
  _FailingNutrition(CalendarHarness harness)
    : super(store: harness.training.store);

  @override
  Future<({List<NutritionDay> days, NutritionTargetSchedule? targets})>
  readDays(String from, String to) async => throw StateError('kaputt');
}

class _FailingCardio extends CardioRepository {
  _FailingCardio(CalendarHarness harness)
    : super(store: harness.training.store);

  @override
  Future<List<CardioSession>> readSessions() async =>
      throw StateError('kaputt');
}

class _CountingCardio extends CardioRepository {
  _CountingCardio(CalendarHarness harness)
    : super(store: harness.training.store);

  int reads = 0;

  @override
  Future<List<CardioSession>> readSessions() {
    reads++;
    return super.readSessions();
  }
}
