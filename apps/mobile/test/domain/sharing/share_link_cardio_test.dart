import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link_cardio.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link_heart_rate.dart';

const _sessionId = '40000000-0000-4000-8000-000000000004';
final _start = DateTime.utc(2026, 12, 8, 7);

CardioSession _session({
  List<int> bpm = const [],
  int? averageBpm,
  double? distanceKm = 5.2,
  double? energyKcal,
  UnitEnergyMethod energyMethod = UnitEnergyMethod.watch,
  CardioTrackStats? trackStats,
}) => CardioSession(
  sessionId: _sessionId,
  activityType: CardioActivityType.running,
  startedAtUtc: _start,
  endedAtUtc: _start.add(const Duration(minutes: 30)),
  heartRateBpm: bpm,
  rrIntervalsMs: const [],
  averageHeartRateBpm: averageBpm,
  distanceKm: distanceKm,
  energyKcal: energyKcal,
  energyMethod: energyKcal == null ? null : energyMethod,
  trackStats: trackStats,
  createdAtUtc: _start,
  updatedAtUtc: _start,
);

/// Feste Inhalte und Pulsdaten einer geteilten Cardio-Einheit (#844), wie der
/// Server sie nennt. Werte synthetisch.
void main() {
  group('cardioShareContents', () {
    test('mit Strecke: nur, was die Einheit hat', () {
      final full = _session(
        energyKcal: 410,
        trackStats: CardioTrackStats(
          elevationGainM: 42,
          elevationLossM: 38,
          splits: const [
            CardioSplit(index: 1, distanceM: 1000, activeSeconds: 300),
          ],
          bestEfforts: const [
            CardioBestEffort(
              distanceM: 1000,
              seconds: 290,
              startOffsetSeconds: 0,
            ),
          ],
        ),
      );
      final bare = _session(trackStats: CardioTrackStats());

      expect(
        cardioShareContents(full),
        'Strecke, Splits, Höhe, Bestzeiten, Energie',
      );
      expect(cardioShareContents(bare), 'Strecke');
    });

    test('ohne Strecke: Distanz und Tempo, Energie nur mit Wert', () {
      expect(
        cardioShareContents(_session(energyKcal: 380)),
        'Distanz, Tempo, Energie',
      );
      expect(cardioShareContents(_session()), 'Distanz, Tempo');
    });

    test('geschätzte Energie nennt die Zeile nicht, die Seite zeigt sie nie '
        '(#930)', () {
      for (final method in UnitEnergyMethod.values) {
        expect(
          cardioShareContents(_session(energyKcal: 410, energyMethod: method)),
          method.isEstimate ? 'Distanz, Tempo' : 'Distanz, Tempo, Energie',
          reason: method.wireName,
        );
      }
    });
  });

  group('Puls einer Cardio-Einheit', () {
    test('Reihe mit Signal oder Ø-Puls zählt, Nullen nicht', () {
      expect(cardioSessionHasHeartRate(_session(bpm: const [0, 141])), isTrue);
      expect(cardioSessionHasHeartRate(_session(averageBpm: 138)), isTrue);
      expect(cardioSessionHasHeartRate(_session(bpm: const [0, 0])), isFalse);
      expect(cardioSessionHasHeartRate(_session()), isFalse);
    });

    test('die Shell fragt die Einheit über ihre Id', () async {
      final asked = <String>[];
      Future<bool> available(CardioSession? session, {bool reader = true}) =>
          shareLinkHeartRateAvailable(
            const ShareLinkTarget.cardio(_sessionId),
            readWorkout: (_) async => null,
            readWorkoutsStartedOn: (_) async => const [],
            readCardioSession: reader
                ? (id) async {
                    asked.add(id);
                    return session;
                  }
                : null,
          );

      expect(await available(_session(bpm: const [140])), isTrue);
      expect(await available(_session()), isFalse);
      expect(await available(null), isFalse, reason: 'unbekannte Einheit');
      expect(
        await available(_session(bpm: const [140]), reader: false),
        isFalse,
        reason: 'ohne Cardio im Konto kein Puls',
      );
      expect(asked, [_sessionId, _sessionId, _sessionId]);
    });
  });
}
