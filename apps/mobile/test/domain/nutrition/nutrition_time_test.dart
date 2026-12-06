import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

NutritionEntry _entry({
  NutritionMeal meal = NutritionMeal.breakfast,
  NutritionTime? localTime,
}) => NutritionEntry(
  entryId: 'entry-a',
  meal: meal,
  position: 0,
  productName: 'Skyr',
  brand: null,
  amountGrams: 150,
  per100Grams: const NutritionTotals(kilocalories: 63),
  source: null,
  localTime: localTime,
);

void main() {
  test('Standardzeiten der vier Mahlzeiten wie im Backend', () {
    expect(
      {
        for (final meal in NutritionMeal.values)
          meal: NutritionTime.defaultFor(meal).format(),
      },
      {
        NutritionMeal.breakfast: '08:00',
        NutritionMeal.lunch: '12:00',
        NutritionMeal.dinner: '19:00',
        NutritionMeal.snacks: '15:00',
      },
    );
  });

  test('liest und schreibt HH:mm zweistellig im 24-Stunden-Format', () {
    expect(NutritionTime.parse('07:05'), const NutritionTime(7, 5));
    expect(NutritionTime.parse('23:59').format(), '23:59');
    expect(const NutritionTime(0, 0).format(), '00:00');
    expect(
      NutritionTime.fromDateTime(DateTime(2026, 12, 6, 14, 37, 59)),
      const NutritionTime(14, 37),
    );
  });

  test('lehnt ungültige Uhrzeiten ab', () {
    for (final value in [
      '7:05',
      '07:5',
      '24:00',
      '12:60',
      '12:00:00',
      '12:00.5',
      ' 12:00',
      '',
    ]) {
      expect(
        () => NutritionTime.parse(value),
        throwsFormatException,
        reason: value,
      );
    }
  });

  test('Eintrag schreibt localTime nur mit Wert und liest es zurück', () {
    final timed = _entry(localTime: const NutritionTime(14, 37));
    expect(timed.toJson()['localTime'], '14:37');
    expect(NutritionEntry.fromJson(timed.toJson()).localTime, timed.localTime);

    final untimed = _entry();
    expect(untimed.toJson().containsKey('localTime'), isFalse);
    expect(NutritionEntry.fromJson(untimed.toJson()).localTime, isNull);
    expect(
      () =>
          NutritionEntry.fromJson({...timed.toJson(), 'localTime': '14:37:00'}),
      throwsFormatException,
    );
  });

  test('copyWith behält, setzt und entfernt die Uhrzeit', () {
    final timed = _entry(localTime: const NutritionTime(8, 0));
    expect(
      timed.copyWith(meal: NutritionMeal.dinner).localTime,
      const NutritionTime(8, 0),
    );
    expect(
      timed.copyWith(localTime: const NutritionTime(9, 15)).localTime,
      const NutritionTime(9, 15),
    );
    expect(timed.copyWith(clearLocalTime: true).localTime, isNull);
  });

  test('Verschieben in eine andere Mahlzeit ändert die Uhrzeit nicht', () {
    final day = NutritionDay(
      localDate: '2026-12-06',
      entries: [_entry(localTime: const NutritionTime(7, 30))],
    );
    final moved = day.move('entry-a', NutritionMeal.snacks, 0);
    expect(moved.entries.single.meal, NutritionMeal.snacks);
    expect(moved.entries.single.localTime, const NutritionTime(7, 30));
  });

  test('Tagesvorlagen speichern keine Uhrzeit', () {
    final template = NutritionDayTemplate(
      templateId: 'template-a',
      name: 'Trainingstag',
      dayKind: null,
      entries: [_entry(localTime: const NutritionTime(7, 30))],
    );
    expect(template.entries.single.localTime, isNull);
    final json = template.toJson()['entries']! as List;
    expect((json.single as Map).containsKey('localTime'), isFalse);
    expect(
      _entry(localTime: const NutritionTime(7, 30)).forTemplate('b').localTime,
      isNull,
    );
  });
}
