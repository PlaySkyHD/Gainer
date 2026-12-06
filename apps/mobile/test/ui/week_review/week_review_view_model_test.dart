import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_view_model.dart';

import 'week_review_test_support.dart';

void main() {
  Future<WeekReviewViewModel> loaded(
    FakeWeekReviewSource source,
    DateTime now,
  ) async {
    final model = WeekReviewViewModel(source: source, clock: () => now);
    await model.load();
    return model;
  }

  test('Montag: Karte der Vorwoche für heute', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      mondayMorning(),
    );

    expect(model.previousWeekStart, LocalDay(2026, 11, 23));
    expect(model.showCard, isTrue);
    expect(model.showCardOn(LocalDay(2026, 11, 30)), isTrue);
  });

  test('Sonntag: noch dieselbe Vorwoche', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      DateTime(2026, 12, 6, 22),
    );

    expect(model.previousWeekStart, LocalDay(2026, 11, 23));
    expect(model.showCardOn(LocalDay(2026, 12, 6)), isTrue);
  });

  test('anderer Tag als heute zeigt keine Karte', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      mondayMorning(),
    );

    expect(model.showCardOn(LocalDay(2026, 11, 29)), isFalse);
    expect(model.showCardOn(LocalDay(2026, 12, 1)), isFalse);
  });

  test('Vorwoche ohne Daten zeigt keine Karte, die Statistik schon', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-18'])),
      mondayMorning(),
    );

    expect(model.previousWeek!.hasData, isFalse);
    expect(model.showCard, isFalse);
    expect(model.hasWeeks, isTrue);
    expect(model.firstWeek, LocalDay(2026, 11, 16));
  });

  test('nur Daten der laufenden Woche: keine Woche erreichbar', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-30'])),
      mondayMorning(),
    );

    expect(model.hasWeeks, isFalse);
    expect(model.showCard, isFalse);
  });

  test('ohne Daten keine Woche', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn([])),
      mondayMorning(),
    );

    expect(model.firstWeek, isNull);
    expect(model.hasWeeks, isFalse);
  });

  test('nach × oder Öffnen fehlt die Karte in dieser Woche', () async {
    final source = FakeWeekReviewSource(waterOn(['2026-11-25']));
    final model = await loaded(source, mondayMorning());

    await model.markSeen();

    expect(model.showCard, isFalse);
    expect(source.seenWeek, LocalDay(2026, 11, 23));
    final later = await loaded(source, DateTime(2026, 12, 3, 9));
    expect(later.showCard, isFalse);
  });

  test('Wochenwechsel: ab Montag erscheint die neue Woche', () async {
    final source = FakeWeekReviewSource(
      waterOn(['2026-11-25', '2026-12-02']),
      seenWeek: LocalDay(2026, 11, 23),
    );

    final sunday = await loaded(source, DateTime(2026, 12, 6, 20));
    expect(sunday.showCard, isFalse);

    final monday = await loaded(source, DateTime(2026, 12, 7, 7));
    expect(monday.previousWeekStart, LocalDay(2026, 11, 30));
    expect(monday.showCard, isTrue);
  });

  test('Zeitraum deutsch, auch über den Monat', () {
    final today = LocalDay(2026, 12, 6);
    expect(
      formatWeekRange(LocalDay(2026, 11, 23), today: today),
      '23.–29. November',
    );
    expect(
      formatWeekRange(LocalDay(2026, 10, 26), today: today),
      '26. Okt.–1. Nov.',
    );
    expect(
      formatWeekRange(LocalDay(2025, 12, 29), today: today),
      '29. Dez.–4. Jan.',
    );
    expect(
      formatWeekRange(LocalDay(2025, 11, 24), today: today),
      '24.–30. November 2025',
    );
    expect(
      spokenWeekRange(LocalDay(2026, 10, 26), today: today),
      '26. Oktober bis 1. November',
    );
  });
}
