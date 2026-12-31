import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_share_service.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_feature.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';

import '../../domain/insights/year_review_test_support.dart';
import '../core/components/display_harness.dart';

/// 5. Januar 2027 mittags.
final yearReviewNow = DateTime(2027, 1, 5, 12);

const _plans = ['Push', 'Pull', 'Beine'];

/// Erfundenes Jahr mit allen zehn Karten: 42 Krafttrainings ab 18. März,
/// 8 Cardio-Einheiten, Check-ins und Training an Weihnachten. Sätze mit
/// [oddRepetitions] fallen auf.
YearReviewInput fullYearInput({List<int> oddRepetitions = const []}) {
  final start = LocalDay(2026, 1, 1).daysUntil(LocalDay(2026, 3, 18));
  final christmas = LocalDay(2026, 1, 1).daysUntil(LocalDay(2026, 12, 25));
  const count = 42;
  // Ein übersprungenes „Pull“ zeigt eine Lücke im Raster.
  final slots = [for (var i = 0; i < count; i++) (i < 20 ? i : i + 1) % 3];
  return YearReviewInput(
    year: 2026,
    workouts: [
      for (var i = 0; i < count; i++)
        workout(
          noon(start + (christmas - start) * i ~/ (count - 1)),
          minutes: 55 + i % 5 * 8,
          title: _plans[slots[i]],
          planId: _plans[slots[i]],
          blocks: [
            for (final (exercise, from, to) in const [
              ('Bankdrücken', 40.0, 50.0),
              ('Kniebeuge', 60.0, 82.5),
              ('Latziehen', 50.0, 57.5),
            ])
              block(exercise, [
                for (var set = 0; set < 3; set++)
                  reps(10, kg: i < count ~/ 2 ? from : to),
              ]),
            block('Rudern', [
              reps(9 + i * 3 ~/ (count - 1), kg: 45),
              if (i == 5)
                for (final (index, odd) in oddRepetitions.indexed)
                  reps(odd, kg: 45, id: 'odd-$index'),
            ]),
          ],
        ),
    ],
    cardioSessions: [
      for (var i = 0; i < 8; i++) _run(noon(start + 9 + i * 30)),
    ],
    checkIns: [
      for (var i = 0; i < 12; i++)
        checkIn(
          LocalDay(2026, 3, 20).addDays(i * 24),
          80 - i * 0.2 + (i.isEven ? 0.3 : 0),
        ),
    ],
    catalog: [
      exercise(
        'Bankdrücken',
        primary: const [Muscle.chest],
        secondary: const [Muscle.triceps],
      ),
      exercise('Kniebeuge', primary: const [Muscle.quads]),
      exercise('Latziehen', primary: const [Muscle.lats]),
      exercise(
        'Rudern',
        primary: const [Muscle.chest],
        secondary: const [Muscle.lats],
      ),
    ],
    schedule: sequence(_plans),
  );
}

CardioSession _run(DateTime start) => cardio(start, minutes: 40);

/// Kleinstes Jahr: fünf kurze Trainings, also nur erste und letzte Karte.
YearReviewInput smallYearInput({int days = 5}) =>
    YearReviewInput(year: 2026, workouts: emptyWorkouts(days, from: 20));

/// Quelle im Speicher; [failReads] und [failWrites] werfen.
class FakeYearReviewSource implements YearReviewSource {
  FakeYearReviewSource(this.input);

  YearReviewInput input;
  bool failReads = false;
  bool failWrites = false;

  /// Hält Schreibvorgänge auf, bis er fertig ist.
  Future<void>? writeGate;

  /// Hält gelesene Daten zurück, bis er fertig ist.
  Future<void>? readGate;
  int reads = 0;
  int? dismissedYear;
  int? seenYear;
  final confirmed = <SetConfirmation>{};
  final _changes = ValueNotifier(0);

  @override
  Listenable get confirmationChanges => _changes;

  void _check(bool failing) {
    if (failing) throw StateError('nicht lesbar');
  }

  @override
  Future<YearReviewData> read(int year) async {
    reads++;
    _check(failReads);
    final data = YearReviewData(input: input, confirmed: {...confirmed});
    await readGate;
    return data;
  }

  @override
  Future<int> readTrainingDays(int year) async {
    _check(failReads);
    return yearTrainingDays(
      year,
      workouts: input.workouts,
      cardioSessions: input.cardioSessions,
    ).length;
  }

  @override
  Future<Set<SetConfirmation>> readConfirmed(int year) async => {...confirmed};

  @override
  Future<bool> isDismissed(int year) async => dismissedYear == year;

  @override
  Future<void> dismiss(int year) async => dismissedYear = year;

  bool soundOn = true;

  @override
  Future<bool> isSoundOn() async {
    _check(failReads);
    return soundOn;
  }

  @override
  Future<void> setSoundOn(bool on) async {
    _check(failWrites);
    soundOn = on;
  }

  @override
  Future<bool> isSeen(int year) async => seenYear == year;

  @override
  Future<void> markSeen(int year) async {
    _check(failWrites);
    seenYear = year;
  }

  @override
  Future<Set<SetConfirmation>> confirm(int year, SetConfirmation set) async {
    await writeGate;
    _check(failWrites);
    confirmed.add(set);
    _changes.value++;
    return {...confirmed};
  }

  @override
  Future<Set<SetConfirmation>> revoke(int year, SetConfirmation set) async {
    _check(failWrites);
    confirmed.remove(set);
    _changes.value++;
    return {...confirmed};
  }
}

/// Merkt sich geteilte Bilder, statt das Teilen-Menü zu öffnen.
class FakeYearReviewShare extends YearReviewShareService {
  FakeYearReviewShare() : super(directory: () async => Directory.systemTemp);

  final images = <Uint8List>[];
  bool fails = false;

  @override
  Future<void> shareImage(Uint8List png, {required int year}) async {
    images.add(png);
    if (fails) throw StateError('share failed');
  }
}

/// Zeichnet Sounds auf; `null` steht für das Beenden eines Tons.
class FakeYearReviewSounds implements YearReviewSoundPlatform {
  final calls = <YearReviewSound?>[];
  bool fails = false;

  List<YearReviewSound> takePlayed() {
    final played = calls.nonNulls.toList();
    calls.clear();
    return played;
  }

  @override
  Future<void> play(YearReviewSound sound) async {
    calls.add(sound);
    if (fails) throw StateError('kein Ton');
  }

  @override
  Future<void> stop() async {
    calls.add(null);
    if (fails) throw StateError('kein Ton');
  }
}

YearReviewFeature yearReviewFeature(
  YearReviewSource source, {
  YearReviewShareService? share,
  YearReviewSoundPlatform? sounds,
  DateTime Function()? clock,
  Future<void> Function(String workoutId)? openWorkout,
}) => YearReviewFeature(
  source: source,
  share: share ?? FakeYearReviewShare(),
  sounds: sounds ?? FakeYearReviewSounds(),
  clock: clock ?? () => yearReviewNow,
  openWorkout: (_, workoutId) async => openWorkout?.call(workoutId),
);

/// Öffnet den Rückblick in Telefongröße [size].
Future<void> pumpYearReview(
  WidgetTester tester,
  YearReviewFeature feature, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool disableAnimations = false,
  bool highContrast = false,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    displayHarness(
      padding: EdgeInsets.zero,
      textScale: textScale,
      disableAnimations: disableAnimations,
      highContrast: highContrast,
      brightness: brightness,
      child: YearReviewScreen(feature: feature, year: feature.year),
    ),
  );
  await tester.pumpAndSettle();
  await passDoubleTap(tester);
}

/// Danach zählt ein Tipp nicht mehr zu einem Doppeltipp.
Future<void> passDoubleTap(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 400));

/// Tippt auf den rechten bzw. linken Rand der Karte.
Future<void> tapNext(WidgetTester tester) =>
    tester.tapAt(Offset(tester.view.physicalSize.width * 0.9, 300));

Future<void> tapBack(WidgetTester tester) =>
    tester.tapAt(Offset(tester.view.physicalSize.width * 0.1, 300));

/// Blättert mit fertigen Übergängen bis Karte [index].
Future<void> goToCard(WidgetTester tester, int index) async {
  for (var i = 0; i < index; i++) {
    await tapNext(tester);
    await tester.pumpAndSettle();
  }
}
