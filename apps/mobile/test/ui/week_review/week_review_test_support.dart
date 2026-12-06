import 'package:gainer_mobile/data/repositories/insights/week_review_source.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';

/// Quelle mit festen Daten; [markSeen] wirkt beim nächsten [read].
class FakeWeekReviewSource implements WeekReviewSource {
  FakeWeekReviewSource(
    this.input, {
    this.seenWeek,
    this.weightUnit = WeightUnit.kg,
  });

  WeekReviewInput input;
  LocalDay? seenWeek;
  WeightUnit weightUnit;
  int reads = 0;

  @override
  Future<WeekReviewData> read() async {
    reads++;
    return WeekReviewData(
      input: input,
      weightUnit: weightUnit,
      seenWeek: seenWeek,
    );
  }

  @override
  Future<void> markSeen(LocalDay weekStart) async => seenWeek = weekStart;
}

/// Wasser an den Tagen [dates] (`YYYY-MM-DD`), je 1.000 ml.
WeekReviewInput waterOn(List<String> dates) => WeekReviewInput(
  weekStart: LocalDay(2026, 11, 23),
  water: [for (final date in dates) (date: date, value: 1000)],
);

/// Montag, 30. November 2026, 9 Uhr: Vorwoche 23.–29. November.
DateTime mondayMorning() => DateTime(2026, 11, 30, 9);
