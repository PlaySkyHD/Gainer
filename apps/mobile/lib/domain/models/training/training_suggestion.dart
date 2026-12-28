import '../body/body_tracking.dart';
import 'training_analysis.dart';
import 'training_plan_model.dart';
import 'workout_input.dart';
import 'workout_model.dart';

/// Angezeigte Platzhalter der Sätze eines Blocks, wenn die Empfehlung der
/// Trainingsanalyse als Vorwert dient (#897).
///
/// [previous] sind die Vorwerte je Satz ([previousValuesFor]). Arbeitssätze
/// (alle außer Aufwärmsätzen) ohne Vorwert oder mit dem höchsten
/// Vorwert-Gewicht der Arbeitssätze bekommen vorgeschlagenes Gewicht und
/// vorgeschlagene Wiederholungen; fehlt ein Teil, bleibt dort der Vorwert.
/// Abweichende Sätze (Back-off, Pyramide) und Aufwärmsätze behalten ihren
/// Vorwert. Ohne Empfehlung, bei „Reiz wechseln“ oder ohne Gewicht und
/// Wiederholungen bleibt alles beim Vorwert. Platzhalter erscheinen nur in
/// leeren Feldern; eingetragene Werte bleiben so unberührt.
List<LoggedSet?> suggestedPlaceholders(
  WorkoutBlock block,
  List<LoggedSet?> previous,
  TrainingRecommendation? recommendation,
) {
  LoggedSet? at(int index) => index < previous.length ? previous[index] : null;
  final sets = block.sets;
  final weight = recommendation?.suggestedWeightKg;
  final repetitions = recommendation?.suggestedRepetitions;
  if (recommendation == null ||
      recommendation.kind == RecommendationKind.changeStimulus ||
      (weight == null && repetitions == null)) {
    return [for (var i = 0; i < sets.length; i++) at(i)];
  }
  final top = _topWorkWeight(sets, at);
  return [
    for (var i = 0; i < sets.length; i++)
      if (sets[i].setType == SetType.warmup ||
          (at(i) != null && at(i)!.weightKg != top))
        at(i)
      else
        LoggedSet(
          setId: sets[i].setId,
          setType: sets[i].setType,
          weightKg: weight ?? at(i)?.weightKg,
          repetitions: repetitions ?? at(i)?.repetitions,
        ),
  ];
}

/// Höchstes Vorwert-Gewicht der Arbeitssätze oder `null`.
double? _topWorkWeight(List<LoggedSet> sets, LoggedSet? Function(int) at) {
  double? top;
  for (var i = 0; i < sets.length; i++) {
    final kg = at(i)?.weightKg;
    if (sets[i].setType == SetType.warmup || kg == null) continue;
    if (top == null || kg > top) top = kg;
  }
  return top;
}

/// Hinweiszeile zum Vorschlag einer Übung: [value] („Vorschlag: 92,5 kg ×
/// 6“) steht fett vor der Begründung [reason]; ohne vorgeschlagenen Wert
/// (Reiz wechseln, Deload ohne Gewicht) nur die Begründung.
/// [semanticsLabel] liest VoiceOver als ein Element.
class SuggestionHint {
  const SuggestionHint({
    required this.value,
    required this.reason,
    required this.semanticsLabel,
  });

  final String? value;
  final String reason;
  final String semanticsLabel;
}

/// Hinweis zu [recommendation] in der Gewichtseinheit [unit]. Die
/// Begründung entsteht aus Art und Feldern der Empfehlung, ohne den Wert zu
/// wiederholen; `text()` der Analyse bleibt unverändert. `null` ohne
/// Empfehlung.
SuggestionHint? suggestionHintFor(
  TrainingRecommendation? recommendation,
  WeightUnit unit,
) {
  if (recommendation == null) return null;
  final kg = recommendation.suggestedWeightKg;
  final reps = recommendation.suggestedRepetitions;
  final fullText = recommendation.text(
    formatWeight: (value) => '${formatWeight(value, unit)} ${unit.label}',
  );
  if (recommendation.kind == RecommendationKind.changeStimulus ||
      (kg == null && reps == null)) {
    return SuggestionHint(
      value: null,
      reason: fullText,
      semanticsLabel: fullText,
    );
  }
  final weight = kg == null ? null : formatWeight(kg, unit);
  final shown = switch ((weight, reps)) {
    (final w?, final r?) => '$w ${unit.label} × $r',
    (final w?, null) => '$w ${unit.label}',
    (null, final r) => '$r Wdh.',
  };
  final spoken = switch ((weight, reps)) {
    (final w?, final r?) => '$w ${_unitName(unit)} mal $r',
    (final w?, null) => '$w ${_unitName(unit)}',
    (null, final r) => '$r Wiederholungen',
  };
  final reason = _reason(recommendation);
  return SuggestionHint(
    value: 'Vorschlag: $shown',
    reason: reason,
    semanticsLabel: 'Vorschlag: $spoken. $reason',
  );
}

String _unitName(WeightUnit unit) =>
    unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';

/// Begründung ohne den vorgeschlagenen Wert.
String _reason(TrainingRecommendation recommendation) {
  final low = recommendation.repetitionRangeLow;
  final single = low == recommendation.repetitionRangeHigh;
  final range = switch (recommendation.range) {
    final value? => repetitionRangeLabel(value),
    null => '',
  };
  final percent = recommendation.weightChangePercent;
  return switch (recommendation.kind) {
    RecommendationKind.increaseWeight =>
      'Oberes Ende von $range in allen Sätzen erreicht.',
    RecommendationKind.increaseReps =>
      'Im Bereich $range: Wiederholungen steigern.',
    RecommendationKind.keepWeight when recommendation.brake != null =>
      recommendation.text(),
    RecommendationKind.keepWeight =>
      'Unter $low Wdh.${single ? '' : ' im Bereich $range'}: Gewicht halten.',
    RecommendationKind.deload when percent != null =>
      'Ermüdung oder Leistungsabfall: '
          '${formatSigned(percent, suffix: ' %')} und nicht bis zum '
          'Muskelversagen.',
    RecommendationKind.deload =>
      'Ermüdung oder Leistungsabfall: leichter und nicht bis zum '
          'Muskelversagen.',
    RecommendationKind.changeStimulus => recommendation.text(),
    RecommendationKind.hold => _holdReason(recommendation),
  };
}

/// Begründung von „Halten“ ohne Wert, z. B. „Im Cut: halten. Mehr Wdh. sind
/// ein Plus.“
String _holdReason(TrainingRecommendation recommendation) {
  final goal = recommendation.bodyGoal == BodyGoalKind.maintain
      ? 'Im Erhalt'
      : 'Im Cut';
  return recommendation.holdReason == HoldReason.slightDecline
      ? '$goal ist ein leichter Rückgang normal.'
      : '$goal: halten. Mehr Wdh. sind ein Plus.';
}
