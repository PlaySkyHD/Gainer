import '../../../domain/models/training/timed_sets.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import 'training_format.dart';

/// Text einer Kennzahl für Bildschirm und VoiceOver.
typedef SpokenText = ({String text, String spoken});

String spokenWeightUnit(WeightUnit unit) =>
    unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';

/// Gewicht in der Kontoeinheit mit zwei Stellen, wie es in Karten steht.
double shownLoad(double kg, WeightUnit unit) =>
    roundToTwoDecimals(unit.fromKg(kg));

/// Zahl ohne Umrechnung, höchstens zwei Nachkommastellen.
String formatShownNumber(double value) => formatWeight(value, WeightUnit.kg);

SpokenText loadText(double kg, WeightUnit unit) {
  final number = formatShownNumber(shownLoad(kg, unit));
  return (
    text: '$number ${unit.label}',
    spoken: '$number ${spokenWeightUnit(unit)}',
  );
}

SpokenText _addedLoadText(double kg, WeightUnit unit) {
  final load = loadText(kg, unit);
  return (text: '+${load.text}', spoken: '+${load.spoken}');
}

SpokenText distanceText(int meters) =>
    (text: '${formatCount(meters)} m', spoken: '${formatCount(meters)} Meter');

SpokenText durationText(int seconds) =>
    (text: formatSetDuration(seconds), spoken: spokenSetDuration(seconds));

/// Kennzahlen eines Satzes auf Zeit oder Strecke: „60 s“, „+10 kg · 45 s“,
/// „64 kg · 40 m“. Das Gewicht enthält den Gewichtsfaktor der Übung; beim Halten
/// ist es Zusatzgewicht.
SpokenText timedValuesText(TimedSet values, WeightUnit unit) => joinSpoken([
  if (values.loadKg case final load?)
    values.measure == SetMeasure.duration
        ? _addedLoadText(load, unit)
        : loadText(load, unit),
  if (values.distanceMeters case final meters?) distanceText(meters),
  if (values.durationSeconds case final seconds?) durationText(seconds),
]);

SpokenText joinSpoken(List<SpokenText> parts) => (
  text: parts.map((part) => part.text).join(' · '),
  spoken: parts.map((part) => part.spoken).join(', '),
);

/// Rekordwert einer Art, die nur Sätze auf Zeit oder Strecke haben; `null` bei
/// den Arten in Wiederholungen.
SpokenText? timedRecordText(RecordKind kind, double value, WeightUnit unit) =>
    switch (kind) {
      RecordKind.maxLoad => loadText(value, unit),
      RecordKind.maxDuration => durationText(value.round()),
      RecordKind.maxDistance => distanceText(value.round()),
      _ => null,
    };
