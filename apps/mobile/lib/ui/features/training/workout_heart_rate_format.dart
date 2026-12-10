import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/training/workout_heart_rate_analysis.dart';

/// Typografisches Minus wie in den Cardio-Werten.
const _minus = '−';

/// „+50“, „−5“, „0“.
String _signed(int value) => switch (value) {
  < 0 => '$_minus${value.abs()}',
  > 0 => '+$value',
  _ => '0',
};

/// Erholung als Abfall: 33 → „−33“, ein gestiegener Puls (−4) → „+4“.
String _drop(int recovery) => _signed(-recovery);

/// Gesprochene Zahl ohne Pluszeichen: „50“, „−5“.
String _spoken(int value) => value < 0 ? '$_minus${-value}' : '$value';

/// Geschütztes Leerzeichen: Umbrüche nur zwischen den Angaben.
const _nbsp = '\u00A0';

/// Verbindet Angaben mit „ · “; innerhalb einer Angabe bricht nichts um.
String _joined(List<String> parts) =>
    parts.map((part) => part.replaceAll(' ', _nbsp)).join(' · ');

/// Pulsangabe eines Satzes ohne Herz, etwa „98→148 · +50 · −33“ oder
/// „98→148 · +50 · zu kurze Pause“; die Ansicht setzt das Herzsymbol davor.
/// Fehlende Werte entfallen; null, wenn nichts bleibt.
String? setHeartRateText(SetHeartRate value) {
  final start = value.startBpm;
  final peak = value.peakBpm;
  final rise = value.riseBpm;
  final recovery = value.recovery60Bpm;
  final parts = [
    if (start != null && peak != null)
      '$start→$peak'
    else if (peak != null)
      '$peak'
    else if (start != null)
      'Start $start',
    if (rise != null) _signed(rise),
    if (value.note == SetHeartRateNote.shortRest)
      'zu kurze Pause'
    else if (recovery != null)
      _drop(recovery),
  ];
  return parts.isEmpty ? null : _joined(parts);
}

/// VoiceOver-Text zur Pulsangabe: „Startpuls 98, Spitze 148, Anstieg 50,
/// Erholung 33“.
String? setHeartRateLabel(SetHeartRate value) {
  final start = value.startBpm;
  final peak = value.peakBpm;
  final rise = value.riseBpm;
  final recovery = value.recovery60Bpm;
  final parts = [
    if (start != null) 'Startpuls $start',
    if (peak != null) 'Spitze $peak',
    if (rise != null) 'Anstieg ${_spoken(rise)}',
    if (value.note == SetHeartRateNote.shortRest)
      'Erholung: zu kurze Pause'
    else if (recovery != null)
      'Erholung ${_spoken(recovery)}',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Kurzzeile einer Übung: „Ø Start 101 · Ø Spitze 151 · Ø Anstieg +50 ·
/// Ø Erholung −31“; null ohne Wert.
String? exerciseHeartRateText(ExerciseHeartRate value) {
  final start = value.averageStartBpm;
  final peak = value.averagePeakBpm;
  final rise = value.averageRiseBpm;
  final recovery = value.averageRecovery60Bpm;
  final parts = [
    if (start != null) 'Ø Start $start',
    if (peak != null) 'Ø Spitze $peak',
    if (rise != null) 'Ø Anstieg ${_signed(rise)}',
    if (recovery != null) 'Ø Erholung ${_drop(recovery)}',
  ];
  return parts.isEmpty ? null : _joined(parts);
}

/// VoiceOver-Text zur Kurzzeile einer Übung.
String? exerciseHeartRateLabel(ExerciseHeartRate value) {
  final start = value.averageStartBpm;
  final peak = value.averagePeakBpm;
  final rise = value.averageRiseBpm;
  final recovery = value.averageRecovery60Bpm;
  final parts = [
    if (start != null) 'Startpuls $start',
    if (peak != null) 'Spitze $peak',
    if (rise != null) 'Anstieg ${_spoken(rise)}',
    if (recovery != null) 'Erholung ${_spoken(recovery)}',
  ];
  return parts.isEmpty ? null : 'Durchschnitt: ${parts.join(', ')}';
}

/// Quellzeile: „Gemessen mit Apple Watch · 5-s-Werte“.
String heartRateSourceText(WorkoutHeartRate heartRate) {
  final interval = '${heartRate.sampleIntervalSeconds}-s-Werte';
  final sensor = heartRate.sensorName;
  return sensor == null ? interval : 'Gemessen mit $sensor · $interval';
}
