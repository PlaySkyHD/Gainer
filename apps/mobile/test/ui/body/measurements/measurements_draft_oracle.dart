import 'package:gainer_mobile/domain/models/body/body_measurement.dart';

/// Ein Schritt im Formular „Maße“.
sealed class DraftStep {
  const DraftStep();
}

/// Der Nutzer ändert das Feld auf [text]; [value] ist die Bedeutung, null
/// steht für leer oder ungültig.
final class TypeStep extends DraftStep {
  const TypeStep(this.measure, this.text, this.value);

  final BodyMeasure measure;
  final String text;
  final double? value;

  bool get isBlank => text.isEmpty;

  @override
  String toString() => '${measure.name}="$text"';
}

/// Der Nutzer wählt einen anderen Tag.
final class DayStep extends DraftStep {
  const DayStep(this.day);

  final String day;

  @override
  String toString() => '→$day';
}

typedef StoredDays = Map<String, Map<BodyMeasure, double>>;

/// Was Sichern für ein Maß bedeutet: [text] speichern ([value] null heißt
/// ungültig), den Wert löschen oder ihn lassen.
enum DraftEffect { keep, delete, write }

typedef DraftOutcome = ({DraftEffect effect, TypeStep? input});

/// Unabhängiges Soll für [measure] nach [steps]. Es führt keinen Zustand mit,
/// sondern liest allein aus dem Verlauf ab, welche Eingabe gilt.
DraftOutcome expectedOutcome(
  BodyMeasure measure,
  String firstDay,
  List<DraftStep> steps,
  StoredDays stored,
) {
  const keep = (effect: DraftEffect.keep, input: null);
  final last = steps.lastIndexWhere(
    (step) => step is TypeStep && step.measure == measure,
  );
  if (last < 0) return keep;
  final input = steps[last] as TypeStep;
  final typedOn = _dayAfter(firstDay, steps.take(last));
  final day = _dayAfter(firstDay, steps);
  if (input.isBlank) {
    // Nur derselbe Aufenthalt zählt, und nur ohne mitgebrachte Eingabe.
    final stayed = !steps.skip(last).any((step) => step is DayStep);
    final arrival = steps
        .take(last)
        .toList()
        .lastIndexWhere((step) => step is DayStep);
    final brought =
        arrival >= 0 &&
        expectsInput(measure, firstDay, steps.sublist(0, arrival), stored);
    return stayed && !brought && stored[day]?[measure] != null
        ? (effect: DraftEffect.delete, input: null)
        : keep;
  }
  bool isValueOf(String day) =>
      input.value != null && input.value == stored[day]?[measure];
  return isValueOf(typedOn) || isValueOf(day)
      ? keep
      : (effect: DraftEffect.write, input: input);
}

/// Ob ein Tageswechsel nach [steps] eine Eingabe mitnimmt: Die letzte ist
/// ausgefüllt und war an ihrem Tag ein anderer Wert.
bool expectsInput(
  BodyMeasure measure,
  String firstDay,
  List<DraftStep> steps,
  StoredDays stored,
) {
  final last = steps.lastIndexWhere(
    (step) => step is TypeStep && step.measure == measure,
  );
  if (last < 0) return false;
  final input = steps[last] as TypeStep;
  final typedOn = _dayAfter(firstDay, steps.take(last));
  return !input.isBlank &&
      (input.value == null || input.value != stored[typedOn]?[measure]);
}

/// Gespeicherter Wert, den das Formular als „bisher“ nennt: Vor dem letzten
/// Tageswechsel gab es eine Eingabe, die mitgeht, und das Feld trägt jetzt
/// einen anderen Wert als der gewählte Tag.
double? expectedReplaced(
  BodyMeasure measure,
  String firstDay,
  List<DraftStep> steps,
  StoredDays stored,
) {
  final arrival = steps.lastIndexWhere((step) => step is DayStep);
  if (arrival < 0 ||
      !expectsInput(measure, firstDay, steps.sublist(0, arrival), stored)) {
    return null;
  }
  final input = steps.whereType<TypeStep>().lastWhere(
    (step) => step.measure == measure,
  );
  final value = stored[_dayAfter(firstDay, steps)]?[measure];
  return input.isBlank || input.value == value ? null : value;
}

String _dayAfter(String firstDay, Iterable<DraftStep> steps) =>
    steps.whereType<DayStep>().lastOrNull?.day ?? firstDay;
