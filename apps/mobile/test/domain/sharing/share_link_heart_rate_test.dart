import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

final _start = DateTime.utc(2026, 12, 8, 17);

Workout _workout(
  String id, {
  List<int>? bpm,
  bool ended = true,
  bool deleted = false,
}) => Workout(
  workoutId: id,
  title: 'Push A',
  startedAtUtc: _start,
  endedAtUtc: ended ? _start.add(const Duration(hours: 1)) : null,
  previousValueSource: PreviousValueSource.exercise,
  heartRate: bpm == null ? null : WorkoutHeartRate(heartRateBpm: bpm),
  deletedAtUtc: deleted ? _start.add(const Duration(hours: 2)) : null,
);

void main() {
  late Map<String, Workout> workouts;
  late List<LocalDay> askedDays;

  setUp(() {
    workouts = {};
    askedDays = [];
  });

  Future<bool> available(ShareLinkTarget target) => shareLinkHeartRateAvailable(
    target,
    readWorkout: (id) async => workouts[id],
    readWorkoutsStartedOn: (day) async {
      askedDays.add(day);
      return workouts.values.toList();
    },
  );

  test('Training: nur ein beendetes mit Signal in der Pulsreihe', () async {
    workouts['measured'] = _workout('measured', bpm: [0, 118, 121]);
    workouts['silent'] = _workout('silent', bpm: [0, 0, 0]);
    workouts['none'] = _workout('none');
    workouts['running'] = _workout('running', bpm: [118], ended: false);

    expect(await available(const ShareLinkTarget.workout('measured')), isTrue);
    expect(await available(const ShareLinkTarget.workout('silent')), isFalse);
    expect(await available(const ShareLinkTarget.workout('none')), isFalse);
    expect(await available(const ShareLinkTarget.workout('running')), isFalse);
    expect(await available(const ShareLinkTarget.workout('gone')), isFalse);
  });

  test('Tag: ein beendetes Training des Tages mit Puls genügt', () async {
    workouts['plain'] = _workout('plain');
    workouts['running'] = _workout('running', bpm: [118], ended: false);
    workouts['deleted'] = _workout('deleted', bpm: [118], deleted: true);

    expect(await available(const ShareLinkTarget.day('2026-12-08')), isFalse);
    expect(askedDays.single, LocalDay(2026, 12, 8));

    workouts['measured'] = _workout('measured', bpm: [118]);
    expect(await available(const ShareLinkTarget.day('2026-12-08')), isTrue);
  });

  test('Woche und Monat haben keinen Puls', () async {
    workouts['measured'] = _workout('measured', bpm: [118]);

    expect(await available(const ShareLinkTarget.week('2026-11-30')), isFalse);
    expect(await available(const ShareLinkTarget.month('2026-11-01')), isFalse);
    expect(askedDays, isEmpty);
  });
}
