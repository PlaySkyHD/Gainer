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

  group('CardioSession track fields (#823)', () {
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
  });

  group('CardioDraft track state (#823)', () {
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
  });
}
