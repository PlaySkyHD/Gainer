import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measurements_draft.dart';

import 'measurements_draft_oracle.dart';

const _waist = BodyMeasure.waist;
const _hip = BodyMeasure.hip;
const _chest = BodyMeasure.chest;

const _days = ['A', 'B', 'C'];
const _waistInputs = [
  TypeStep(_waist, '', null),
  TypeStep(_waist, '82', 82),
  TypeStep(_waist, '82.0', 82),
  TypeStep(_waist, '90,0', 90),
  TypeStep(_waist, '9', null),
];
const _hipInputs = [TypeStep(_hip, '', null), TypeStep(_hip, '97', 97)];

/// Jede Verteilung von leer, 82 und 90 cm Taille auf die drei Tage. Die Brust
/// ist an jedem Tag anders und wird nie berührt.
final List<StoredDays> _storedDays = [
  for (final a in const [null, 82.0, 90.0])
    for (final b in const [null, 82.0, 90.0])
      for (final c in const [null, 82.0, 90.0])
        {
          'A': {_waist: ?a, _hip: 97, _chest: 101},
          'B': {_waist: ?b, _hip: 98, _chest: 102},
          'C': {_waist: ?c, _chest: 103},
        },
];

BodyMeasurementDay _dayOf(StoredDays stored, String day) =>
    BodyMeasurementDay(localDate: day, values: stored[day]!);

void _check(StoredDays stored, List<DraftStep> steps, String day) {
  final draft = BodyMeasurementsDraft(_dayOf(stored, _days.first));
  for (final step in steps) {
    switch (step) {
      case TypeStep(:final measure, :final text):
        draft.edit(measure, text);
      case DayStep(:final day):
        draft.changeDay(_dayOf(stored, day));
    }
  }
  final changes = <BodyMeasure, double?>{};
  final invalid = <BodyMeasure>{};
  for (final measure in const [_waist, _hip]) {
    final expected = expectedOutcome(measure, _days.first, steps, stored);
    switch (expected.effect) {
      case DraftEffect.keep:
        break;
      case DraftEffect.delete:
        changes[measure] = null;
      case DraftEffect.write:
        changes[measure] = expected.input!.value;
        if (expected.input!.value == null) invalid.add(measure);
    }
  }
  // Der Hinweis nennt genau den Wert, den eine mitgenommene Eingabe ersetzt.
  final wrongHint = const [_waist, _hip].where((measure) {
    final expected = expectedReplaced(measure, _days.first, steps, stored);
    return draft.replacedValue(measure) != expected;
  });
  bool same<K, V>(Map<K, V> a, Map<K, V> b) =>
      a.length == b.length &&
      a.entries.every((e) => b.containsKey(e.key) && b[e.key] == e.value);

  // Ein leeres Feld über einem gespeicherten Wert löscht ihn oder nennt ihn.
  final silent = const [_waist, _hip].where((measure) {
    final value = stored[day]![measure];
    return value != null &&
        draft.text(measure).isEmpty &&
        !changes.containsKey(measure) &&
        draft.coveredValue(measure) != value;
  });
  if (!same(draft.changes, changes) ||
      draft.invalid.length != invalid.length ||
      !draft.invalid.containsAll(invalid) ||
      draft.isDirty != changes.isNotEmpty ||
      draft.text(_chest) != '${stored[day]![_chest]!.round()}' ||
      silent.isNotEmpty ||
      wrongHint.isNotEmpty) {
    fail(
      'Stand $stored, Schritte $steps, Tag $day:\n'
      'erwartet $changes, ungültig $invalid\n'
      'erhalten ${draft.changes}, ungültig ${draft.invalid}, '
      'still leer ${silent.toList()}, falscher Hinweis ${wrongHint.toList()}',
    );
  }
}

/// Prüft nach jedem Schritt jeder Folge bis [length], also jedes Sichern.
int _checkAll(List<TypeStep> inputs, int length) {
  var checked = 0;
  final steps = <DraftStep>[];
  void visit(String day) {
    for (final stored in _storedDays) {
      _check(stored, steps, day);
      checked++;
    }
    if (steps.length == length) return;
    for (final step in <DraftStep>[
      ...inputs,
      for (final other in _days)
        if (other != day) DayStep(other),
    ]) {
      steps.add(step);
      visit(step is DayStep ? step.day : day);
      steps.removeLast();
    }
  }

  visit(_days.first);
  return checked;
}

void main() {
  test('jede Folge aus fünf Schritten an einem Maß speichert nur Eingaben, '
      'löscht nur Gezeigtes und nennt jeden ersetzten Wert', () {
    expect(_checkAll(_waistInputs, 5), 27 * 19608);
  });

  test('jede Folge aus vier Schritten an zwei Maßen hält sie getrennt', () {
    expect(_checkAll([..._waistInputs, ..._hipInputs], 4), 27 * 7381);
  });

  test('ohne gespeicherten Tag ist jeder gültige Wert neu', () {
    final draft = BodyMeasurementsDraft(null);
    expect(draft.hasText, isFalse);
    draft.edit(_waist, ' 82,5 ');
    expect(draft.hasText, isTrue);
    expect(draft.changes, {_waist: 82.5});
  });
}
