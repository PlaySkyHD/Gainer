import 'cardio_draft.dart';
import 'cardio_session.dart';
import 'cardio_template.dart';
import 'gps_track.dart';

/// Bildet aus einem Entwurf die beendete Einheit samt ausgedünnter Strecke.
/// Gilt gleich für die Aufzeichnung am iPhone und auf der Uhr (#845).
abstract final class CardioFinish {
  /// [track] sind die Punkte bis zum Ende (leer ohne Strecke); [sensorName]
  /// gilt, wenn der Entwurf keinen nennt.
  static ({CardioSession saved, GpsTrack? track}) build(
    CardioDraft draft,
    DateTime endedAt, {
    GpsTrack? track,
    String? sensorName,
  }) {
    final heartRate = CardioBucketer.finish(draft, endedAt);
    final thinned = track == null || track.isEmpty
        ? null
        : GpsTrackThinning.thin(track, draft.pauses, GpsTrack.maxPoints);
    final analysis = thinned == null
        ? null
        : GpsTrackAnalysis.of(
            track: thinned,
            pauses: draft.pauses,
            activityType: draft.activityType,
            heartRateBpm: heartRate,
            sampleIntervalSeconds: draft.sampleIntervalSeconds,
          );
    final energy = draft.watchMetrics?.roundedEnergyKcal;
    final saved = CardioSession(
      sessionId: draft.sessionId,
      activityType: draft.activityType,
      startedAtUtc: draft.startedAtUtc,
      endedAtUtc: endedAt,
      // Vorlage: Zone der längsten Phase, damit Tagebuch und Statistik passen.
      targetZone: draft.phases.isEmpty
          ? draft.targetZone
          : longestPhaseZone(draft.phases),
      templateName: draft.templateName,
      origin: CardioSessionOrigin(cardioBlockId: draft.block?.cardioBlockId),
      phases: draft.phases,
      pauses: draft.pauses,
      sampleIntervalSeconds: draft.sampleIntervalSeconds,
      heartRateBpm: heartRate,
      rrIntervalsMs: draft.rrIntervalsMs,
      sensorName: draft.sensorName ?? sensorName,
      // Mit Strecke gilt die GPS-Distanz (#823), sonst die der Uhr (#831).
      distanceKm: analysis?.distanceKm ?? draft.watchMetrics?.distanceKm,
      energyKcal: energy,
      energyMethod: energy == null ? null : UnitEnergyMethod.watch,
      createdAtUtc: endedAt,
      updatedAtUtc: endedAt,
      trackStats: analysis == null
          ? null
          : CardioTrackStats(
              elevationGainM: analysis.elevationGainM,
              elevationLossM: analysis.elevationLossM,
              splits: analysis.splits,
              bestEfforts: analysis.bestEfforts,
            ),
    );
    return (saved: saved, track: thinned);
  }
}
