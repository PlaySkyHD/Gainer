import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

NutritionEntry entry({
  int position = 0,
  NutritionMeal meal = NutritionMeal.breakfast,
  String id = 'entry-a',
}) => NutritionEntry(
  entryId: id,
  meal: meal,
  position: position,
  productName: 'Haferflocken',
  brand: null,
  amountGrams: 50,
  per100Grams: const NutritionTotals(
    kilocalories: 370.5,
    proteinGrams: 13.2,
    carbohydrateGrams: 58.7,
    fatGrams: 7.1,
  ),
  source: null,
);

void main() {
  test('names and brands allow the server lengths (200 and 160)', () {
    NutritionEntry named(String name, String? brand) => NutritionEntry(
      entryId: 'entry-a',
      meal: NutritionMeal.breakfast,
      position: 0,
      productName: name,
      brand: brand,
      amountGrams: 50,
      per100Grams: const NutritionTotals(kilocalories: 100),
      source: null,
    );
    ReusableMealComponent component(String name) => ReusableMealComponent(
      componentId: 'component-a',
      position: 0,
      name: name,
      brand: null,
      amountGrams: 50,
      per100Grams: const NutritionTotals(kilocalories: 100),
      source: null,
    );

    expect(named('a' * 200, 'b' * 160).productName, hasLength(200));
    expect(component('a' * 200).name, hasLength(200));
    expect(
      () => named('a' * 201, null),
      throwsA(isA<NutritionValidationException>()),
    );
    expect(
      () => named('Skyr', 'b' * 161),
      throwsA(isA<NutritionValidationException>()),
    );
    expect(
      () => component('a' * 201),
      throwsA(isA<NutritionValidationException>()),
    );
  });

  test('scales per-100g values with two decimal rounding and preserves unknown macros', () {
    final value = entry();
    expect(value.totals.kilocalories, 185.25);
    expect(value.totals.proteinGrams, 6.6);
    expect(value.totals.carbohydrateGrams, 29.35);
    expect(
      const NutritionTotals(kilocalories: 12).scaled(2).proteinGrams,
      isNull,
    );
  });

  test('salt is scaled, summed only over entries with salt and validated', () {
    NutritionEntry food(String id, double? salt) => NutritionEntry(
      entryId: id,
      meal: NutritionMeal.breakfast,
      position: id.length,
      productName: id,
      brand: null,
      amountGrams: 50,
      per100Grams: NutritionTotals(kilocalories: 250, saltGrams: salt),
      source: null,
    );
    final day = NutritionDay(
      localDate: '2026-10-12',
      entries: [food('brot', 1.25), food('apfel', null)],
    );
    expect(day.entries.first.totals.saltGrams, 0.63);
    expect(day.totals.saltGrams, 0.63);
    expect(
      NutritionDay(
        localDate: '2026-10-12',
        entries: [food('apfel', null)],
      ).totals.saltGrams,
      isNull,
    );
    expect(
      NutritionTotals.fromJson({'kilocalories': 10, 'saltGrams': 0.5})
          .saltGrams,
      0.5,
    );
    expect(
      const NutritionTotals(kilocalories: 10).toJson().containsKey('saltGrams'),
      isFalse,
    );
  });

  test('target phases fall back to 6 g salt and reject invalid limits', () {
    NutritionTargetVersion phase(double? salt) => NutritionTargetVersion(
      targetVersionId: 'phase',
      name: 'Ziel',
      category: NutritionTargetCategory.custom,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2000,
      proteinGrams: 150,
      carbohydrateGrams: 200,
      fatGrams: 60,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      saltGrams: salt,
    );
    expect(phase(null).effectiveSaltGrams, 6);
    expect(phase(5).effectiveSaltGrams, 5);
    expect(phase(5).toJson()['saltGrams'], 5);
    expect(phase(null).toJson().containsKey('saltGrams'), isFalse);
    for (final invalid in [0.0, -1.0, 101.0]) {
      expect(
        () => NutritionTargetSchedule(versions: [phase(invalid)]),
        throwsA(isA<NutritionValidationException>()),
      );
    }
  });

  test(
    'fiber is scaled, summed only over entries with fiber and validated',
    () {
      NutritionEntry food(String id, double? fiber) => NutritionEntry(
        entryId: id,
        meal: NutritionMeal.breakfast,
        position: id.length,
        productName: id,
        brand: null,
        amountGrams: 80,
        per100Grams: NutritionTotals(kilocalories: 370, fiberGrams: fiber),
        source: null,
      );
      final day = NutritionDay(
        localDate: '2026-10-23',
        entries: [food('hafer', 10), food('kaffee', null)],
      );
      expect(day.entries.first.totals.fiberGrams, 8);
      expect(day.totals.fiberGrams, 8);
      expect(
        NutritionDay(
          localDate: '2026-10-23',
          entries: [food('kaffee', null)],
        ).totals.fiberGrams,
        isNull,
      );
      expect(
        NutritionTotals.fromJson({'kilocalories': 10, 'fiberGrams': 2.5})
            .fiberGrams,
        2.5,
      );
      expect(
        const NutritionTotals(kilocalories: 10)
            .toJson()
            .containsKey('fiberGrams'),
        isFalse,
      );
      expect(
        () => validateNutritionEntry(food('x', -1)),
        throwsA(isA<NutritionValidationException>()),
      );
    },
  );

  group('target origin', () {
    const derivation = <String, Object?>{
      'algorithmVersion': 'kcal-calc-v1',
      'inputs': <String, Object?>{},
      'results': {'tdeeKcal': 2587},
    };
    const goalId = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
    NutritionTargetVersion phase({
      String origin = NutritionTargetVersion.calculatedOrigin,
      String? algorithmVersion = 'kcal-calc-v1',
      String? reason = 'Erhaltung',
      String? bodyGoalId = goalId,
      Map<String, Object?>? derivation = derivation,
    }) => NutritionTargetVersion(
      targetVersionId: 'phase',
      name: 'Berechnet',
      category: NutritionTargetCategory.cut,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2000,
      proteinGrams: 150,
      carbohydrateGrams: 200,
      fatGrams: 60,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      origin: origin,
      algorithmVersion: algorithmVersion,
      reason: reason,
      bodyGoalId: bodyGoalId,
      derivation: derivation,
    );
    Map<String, String> errorsOf(NutritionTargetVersion version) {
      try {
        NutritionTargetSchedule(versions: [version]);
        return const {};
      } on NutritionValidationException catch (error) {
        return error.fields;
      }
    }

    test('calculated phases survive local and server JSON', () {
      final restored = NutritionTargetVersion.fromJson(
        jsonDecode(jsonEncode(phase().toJson())) as Map<String, dynamic>,
      );
      expect(restored.isCalculated, isTrue);
      expect(restored.algorithmVersion, 'kcal-calc-v1');
      expect(restored.reason, 'Erhaltung');
      expect(restored.bodyGoalId, goalId);
      expect(restored.derivation, derivation);
      expect(errorsOf(restored), isEmpty);
      expect(errorsOf(phase(bodyGoalId: null)), isEmpty);

      final server = NutritionTargetVersion.fromJson({
        ...phase().toJson(),
        'origin': 'calculated',
      });
      expect(server.origin, NutritionTargetVersion.calculatedOrigin);
    });

    test('manual phases leave out the calculation fields', () {
      final manual = phase(
        origin: NutritionTargetVersion.manualOrigin,
        algorithmVersion: null,
        reason: null,
        bodyGoalId: null,
        derivation: null,
      );
      expect(manual.isCalculated, isFalse);
      expect(manual.toJson().containsKey('bodyGoalId'), isFalse);
      expect(manual.toJson().containsKey('derivation'), isFalse);
      expect(errorsOf(manual), isEmpty);
    });

    test('mirror the server rules per origin', () {
      expect(
        errorsOf(phase(origin: NutritionTargetVersion.manualOrigin)).keys,
        unorderedEquals([
          'versions.0.algorithmVersion',
          'versions.0.reason',
          'versions.0.bodyGoalId',
          'versions.0.derivation',
        ]),
      );
      expect(
        errorsOf(phase(algorithmVersion: ' ', reason: null, derivation: null))
            .keys,
        unorderedEquals([
          'versions.0.algorithmVersion',
          'versions.0.reason',
          'versions.0.derivation',
        ]),
      );
      expect(
        errorsOf(phase(algorithmVersion: 'v' * 81, reason: 'r' * 501)).keys,
        unorderedEquals(['versions.0.algorithmVersion', 'versions.0.reason']),
      );
      expect(errorsOf(phase(origin: 'Automated')).keys, ['versions.0.origin']);
    });

    test('derivation may have 8 KB as compact UTF-8 JSON', () {
      // {"x":"…"} has 8 bytes around the text; umlauts count two bytes.
      expect(errorsOf(phase(derivation: {'x': 'ä' * 4092})), isEmpty);
      expect(errorsOf(phase(derivation: {'x': 'ä' * 4093})).keys, [
        'versions.0.derivation',
      ]);
    });

    // Dieselben Grenzen wie der Server (SmartNutritionDomainTests).
    // {"x":"…"} hat 8 Bytes um den Text, der Text darf also 8184 haben.
    for (final (name, unit, fitting) in [
      ('Emoji (4 Bytes)', '\u{1F600}', 2046),
      ('Umlaut (2 Bytes)', 'ä', 4092),
      ('Zeilentrenner U+2028 (3 Bytes)', '\u{2028}', 2728),
      ('geschütztes Leerzeichen (2 Bytes)', '\u{a0}', 4092),
      ('Delete (1 Byte)', '\u007f', 8184),
      ('Anführungszeichen (2 Bytes)', '"', 4092),
      ('Backslash (2 Bytes)', r'\', 4092),
      ('Backspace (2 Bytes)', '\b', 4092),
      ('Tab (2 Bytes)', '\t', 4092),
      ('Zeilenumbruch (2 Bytes)', '\n', 4092),
      ('Seitenvorschub (2 Bytes)', '\f', 4092),
      ('Wagenrücklauf (2 Bytes)', '\r', 4092),
      ('anderes Steuerzeichen (6 Bytes)', '\u0001', 1364),
    ]) {
      test('derivation size counts like the server: $name', () {
        expect(errorsOf(phase(derivation: {'x': unit * fitting})), isEmpty);
        expect(errorsOf(phase(derivation: {'x': unit * fitting + unit})).keys, [
          'versions.0.derivation',
        ]);
      });
    }

    test(
      'derivation size counts keys, structure and numbers like the server',
      () {
        void expectLimit(
          Map<String, Object?> Function(String) build,
          int length,
        ) {
          expect(errorsOf(phase(derivation: build('a' * length))), isEmpty);
          expect(errorsOf(phase(derivation: build('a' * (length + 1)))).keys, [
            'versions.0.derivation',
          ]);
        }

        expectLimit((filler) => {'x': '\u{1F600}' * 2045 + filler}, 4);
        expectLimit(
          (filler) => {
            'a': [1, true, false, null, <String, Object?>{}],
            'x': filler,
          },
          8157,
        );
        // Dart schreibt 0.0000001 als 1e-7; der Server zählt diesen Text.
        expect(jsonEncode(0.0000001), '1e-7');
        expectLimit((filler) => {'n': 1e-7, 'x': filler}, 8175);
        expectLimit((filler) => {'\u{1F600}' * 2046 + filler: 1}, 2);
      },
    );

    test('a calculated body goal must be a non-empty UUID', () {
      expect(errorsOf(phase(bodyGoalId: goalId.toUpperCase())), isEmpty);
      for (final invalid in [
        '',
        ' ',
        'goal-1',
        '00000000-0000-0000-0000-000000000000',
        '$goalId ',
        '$goalId\n',
        goalId.replaceAll('-', ''),
      ]) {
        expect(errorsOf(phase(bodyGoalId: invalid)).keys, [
          'versions.0.bodyGoalId',
        ], reason: invalid);
      }
    });

    test('copies keep the calculation unless they become manual', () {
      final ended = phase().copyWith(effectiveUntil: '2026-10-31');
      expect(ended.isCalculated, isTrue);
      expect(ended.bodyGoalId, goalId);
      expect(ended.derivation, derivation);

      final edited = phase().copyWith(asManual: true);
      expect(edited.origin, NutritionTargetVersion.manualOrigin);
      expect(edited.algorithmVersion, isNull);
      expect(edited.reason, isNull);
      expect(edited.bodyGoalId, isNull);
      expect(edited.derivation, isNull);
      expect(errorsOf(edited), isEmpty);
    });
  });

  test('target phases fall back to 30 g fiber and reject invalid goals', () {
    NutritionTargetVersion phase(double? fiber) => NutritionTargetVersion(
      targetVersionId: 'phase',
      name: 'Ziel',
      category: NutritionTargetCategory.custom,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2000,
      proteinGrams: 150,
      carbohydrateGrams: 200,
      fatGrams: 60,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      fiberGrams: fiber,
    );
    expect(phase(null).effectiveFiberGrams, 30);
    expect(phase(25).effectiveFiberGrams, 25);
    expect(phase(25).toJson()['fiberGrams'], 25);
    expect(phase(null).toJson().containsKey('fiberGrams'), isFalse);
    for (final invalid in [0.0, -1.0, 101.0]) {
      expect(
        () => NutritionTargetSchedule(versions: [phase(invalid)]),
        throwsA(isA<NutritionValidationException>()),
      );
    }
  });

  test('pieces must match the amount and survive local and server JSON', () {
    NutritionEntry eggs({double amount = 200, double? count = 4}) =>
        NutritionEntry(
          entryId: 'egg',
          meal: NutritionMeal.breakfast,
          position: 0,
          productName: 'Ei',
          brand: null,
          amountGrams: amount,
          per100Grams: const NutritionTotals(kilocalories: 155),
          source: null,
          pieceGrams: 50,
          pieceCount: count,
        );
    expect(eggs().totals.kilocalories, 310);
    expect(gramsForPieces(2.5, 50), 125);
    expect(
      () => eggs(amount: 180),
      throwsA(isA<NutritionValidationException>()),
    );
    expect(eggs(amount: 130, count: null).pieceGrams, 50);

    final local = NutritionEntry.fromJson(eggs().toJson());
    expect(local.pieceCount, 4);
    final server = NutritionEntry.fromJson({
      ...eggs().toJson()
        ..remove('pieceGrams')
        ..remove('pieceCount'),
      'portion': {'pieceGrams': 50, 'pieceCount': 4},
    });
    expect(server.pieceGrams, 50);
    expect(server.pieceCount, 4);
  });

  test('day totals stay nullable when no entries contain macro values', () {
    final day = NutritionDay(
      localDate: '2026-10-12',
      entries: [
        NutritionEntry(
          entryId: 'a',
          meal: NutritionMeal.lunch,
          position: 0,
          productName: 'Suppe',
          brand: null,
          amountGrams: 200,
          per100Grams: const NutritionTotals(kilocalories: 50),
          source: null,
        ),
      ],
    );
    expect(day.totals.kilocalories, 100);
    expect(day.totals.proteinGrams, isNull);
  });

  test('moving entries between meals reindexes both meal sequences', () {
    final day = NutritionDay(
      localDate: '2026-10-12',
      entries: [
        entry(position: 0, id: 'a'),
        entry(position: 1, id: 'b'),
        entry(position: 0, meal: NutritionMeal.lunch, id: 'c'),
      ],
    );
    final moved = day.move('b', NutritionMeal.lunch, 0);
    expect(
      moved.entries
          .where((e) => e.meal == NutritionMeal.breakfast)
          .map((e) => e.position),
      [0],
    );
    expect(
      moved.entries
          .where((e) => e.meal == NutritionMeal.lunch)
          .map((e) => (e.entryId, e.position)),
      [('b', 0), ('c', 1)],
    );
  });

  test(
    'rejects invalid nutrition values, duplicate positions and malformed dates',
    () {
      expect(
        () => entry().copyWith(amountGrams: 0),
        throwsA(isA<NutritionValidationException>()),
      );
      expect(
        () => NutritionDay(localDate: '2026-02-30', entries: const []),
        throwsA(isA<NutritionValidationException>()),
      );
      expect(
        () => NutritionDay(
          localDate: '2026-10-12',
          entries: [
            entry(id: 'a'),
            entry(id: 'b'),
          ],
        ),
        throwsA(isA<NutritionValidationException>()),
      );
    },
  );

  test('target phases require valid nonoverlapping dates and four-four-nine percentages', () {
    const phase = NutritionTargetVersion(
      targetVersionId: 'phase-1',
      name: 'Cut',
      category: NutritionTargetCategory.cut,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.percent,
      kilocalories: 2000,
      proteinGrams: 150,
      carbohydrateGrams: 200,
      fatGrams: 66.67,
      proteinPercent: 30,
      carbohydratePercent: 40,
      fatPercent: 30,
    );
    expect(() => NutritionTargetSchedule(versions: [phase]), returnsNormally);
    const invalid = NutritionTargetVersion(
      targetVersionId: 'phase-2',
      name: 'Bulk',
      category: NutritionTargetCategory.bulk,
      effectiveFrom: '2026-10-02',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.percent,
      kilocalories: 2500,
      proteinGrams: 150,
      carbohydrateGrams: 300,
      fatGrams: 80,
      proteinPercent: 25,
      carbohydratePercent: 40,
      fatPercent: 30,
    );
    expect(
      () => NutritionTargetSchedule(versions: [phase, invalid]),
      throwsA(isA<NutritionValidationException>()),
    );
  });

  group('activity adjustment', () {
    const version = NutritionTargetVersion(
      targetVersionId: 'phase',
      name: 'Ziele',
      category: NutritionTargetCategory.custom,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2600,
      proteinGrams: 180,
      carbohydrateGrams: 290,
      fatGrams: 80,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
    );

    test('is off by default and survives local and server JSON', () {
      expect(version.activityAdjustment, isFalse);
      expect(version.toJson().containsKey('activityAdjustment'), isFalse);
      final on = version.copyWith(activityAdjustment: true);
      expect(on.toJson()['activityAdjustment'], isTrue);
      expect(
        NutritionTargetVersion.fromJson(
          jsonDecode(jsonEncode(on.toJson())) as Map<String, dynamic>,
        ).activityAdjustment,
        isTrue,
      );
      // Der Server sendet das Feld immer, auch als false oder null.
      for (final value in [false, null]) {
        expect(
          NutritionTargetVersion.fromJson({
            ...on.toJson(),
            'activityAdjustment': value,
          }).activityAdjustment,
          isFalse,
        );
      }
    });

    test('copies keep the switch, also as manual target', () {
      final on = version.copyWith(activityAdjustment: true);
      expect(on.copyWith(saltGrams: 5).activityAdjustment, isTrue);
      expect(on.copyWith(asManual: true).activityAdjustment, isTrue);
      expect(
        on.copyWith(activityAdjustment: false).activityAdjustment,
        isFalse,
      );
    });
  });
}
