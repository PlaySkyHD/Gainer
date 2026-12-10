import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';

void main() {
  final start = DateTime.utc(2026, 10, 18, 10);

  CardioSession session({CardioTrackStats? trackStats}) => CardioSession(
    sessionId: '00000000-0000-4000-8000-000000000001',
    activityType: CardioActivityType.running,
    startedAtUtc: start,
    endedAtUtc: start.add(const Duration(minutes: 30)),
    heartRateBpm: const [130, 131],
    rrIntervalsMs: const [],
    distanceKm: 5.012,
    trackStats: trackStats,
    createdAtUtc: start,
    updatedAtUtc: start,
  );

  final stats = CardioTrackStats(
    elevationGainM: 42,
    elevationLossM: 40,
    splits: const [
      CardioSplit(
        index: 1,
        distanceM: 1000,
        activeSeconds: 312,
        elevationGainM: 8,
        elevationLossM: 2,
        averageHeartRateBpm: 151,
      ),
      CardioSplit(index: 2, distanceM: 12, activeSeconds: 4),
    ],
    bestEfforts: const [
      CardioBestEffort(distanceM: 1000, seconds: 300, startOffsetSeconds: 15),
    ],
  );

  group('CardioSession track fields (#823)', () {
    test('round-trips stats in the sync format', () {
      final json = session(trackStats: stats).toJson();
      expect(json['trackRecorded'], isTrue);
      expect(json['elevationGainM'], 42);
      expect(json['elevationLossM'], 40);
      expect(json['splits'], hasLength(2));
      expect(json['bestEfforts'], hasLength(1));

      final copy = CardioSession.fromJson(json);
      expect(copy.trackRecorded, isTrue);
      expect(copy.trackStats, stats);
      expect(copy.splits.first.averageHeartRateBpm, 151);
      expect(copy.bestEfforts.single.seconds, 300);
      expect(copy.distanceKm, 5.012);
    });

    test('old state without track fields reads as without track', () {
      final json = session().toJson();
      expect(json.containsKey('trackRecorded'), isFalse);
      expect(json.containsKey('splits'), isFalse);

      final legacy = Map<String, dynamic>.of(json)
        ..remove('trackRecorded')
        ..remove('elevationGainM');
      final copy = CardioSession.fromJson(legacy);
      expect(copy.trackRecorded, isFalse);
      expect(copy.trackStats, isNull);
      expect(copy.elevationGainM, isNull);
      expect(copy.splits, isEmpty);
      expect(copy.bestEfforts, isEmpty);
    });

    test('a track without altitude keeps elevation empty', () {
      final copy = CardioSession.fromJson(
        session(trackStats: CardioTrackStats()).toJson(),
      );
      expect(copy.trackRecorded, isTrue);
      expect(copy.elevationGainM, isNull);
      expect(copy.splits, isEmpty);
    });

    test('copyWith keeps the stats', () {
      final copy = session(trackStats: stats).copyWith(notes: () => 'Lauf');
      expect(copy.trackStats, stats);
      expect(copy.notes, 'Lauf');
    });
  });

  group('CardioDraft track state (#823)', () {
    test('round-trips recording, auto pause and announced kilometers', () {
      final draft = CardioDraft(
        sessionId: 'a',
        activityType: CardioActivityType.hiking,
        startedAtUtc: start,
        warmupSeconds: 0,
        pausedAtUtc: start.add(const Duration(minutes: 5)),
        track: const CardioDraftTrack(
          recording: true,
          autoPaused: true,
          announcedKilometers: 3,
        ),
      );
      final copy = CardioDraft.fromJson(draft.toJson());
      expect(copy.trackRecording, isTrue);
      expect(copy.autoPaused, isTrue);
      expect(copy.announcedKilometers, 3);
      expect(copy.track, draft.track);
    });

    test('old drafts and drafts without track have no track state', () {
      final draft = CardioDraft(
        sessionId: 'a',
        startedAtUtc: start,
        warmupSeconds: 0,
      );
      final json = draft.toJson();
      expect(json.containsKey('trackRecording'), isFalse);
      expect(json.containsKey('announcedKilometers'), isFalse);
      final copy = CardioDraft.fromJson(json);
      expect(copy.trackRecording, isFalse);
      expect(copy.autoPaused, isFalse);
      expect(copy.announcedKilometers, 0);
      expect(copy.track, CardioDraftTrack.none);
    });

    test('copyWith changes only the given track values', () {
      const track = CardioDraftTrack(recording: true, announcedKilometers: 2);
      final next = track.copyWith(autoPaused: true);
      expect(next.recording, isTrue);
      expect(next.autoPaused, isTrue);
      expect(next.announcedKilometers, 2);
      expect(track.copyWith(announcedKilometers: 5).announcedKilometers, 5);
    });
  });
}
