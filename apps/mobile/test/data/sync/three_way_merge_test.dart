import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';

const _day = '2026-11-30';

/// Eintrag wie im Serverstand (Summen, `portion`) oder, mit [local], wie die
/// App ihn schreibt (flache Stückfelder).
Map<String, Object?> _entry(
  String id,
  String name, {
  String meal = 'Breakfast',
  int position = 0,
  num amount = 100,
  num kcal = 100,
  num? protein,
  num? pieceGrams,
  bool local = false,
}) => {
  'entryId': id,
  'meal': meal,
  'position': position,
  'productName': name,
  'brand': null,
  'amountGrams': amount,
  'totals': {'kilocalories': kcal * amount / 100},
  'per100Grams': {'kilocalories': kcal, 'proteinGrams': ?protein},
  'source': null,
  if (pieceGrams != null && local) 'pieceGrams': pieceGrams,
  if (pieceGrams != null && !local)
    'portion': {'pieceGrams': pieceGrams, 'pieceCount': null},
};

Map<String, Object?> _nutritionDay(
  List<Map<String, Object?>> entries, {
  String updatedAtUtc = '2026-11-30T08:00:00Z',
  bool server = true,
}) => {
  'localDate': _day,
  'entries': entries,
  if (server) 'totals': {'kilocalories': 0},
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': updatedAtUtc,
};

Map<String, Object?>? _mergeDays(
  List<Map<String, Object?>> base,
  List<Map<String, Object?>> ours,
  List<Map<String, Object?>> theirs,
) => threeWayMerge(
  base: _nutritionDay(base),
  ours: _nutritionDay(ours, server: false),
  theirs: _nutritionDay(theirs, updatedAtUtc: '2026-11-30T09:00:00Z'),
  aggregateType: 'nutrition-day',
);

List<String> _names(Map<String, Object?>? day) => [
  for (final entry in day!['entries']! as List) (entry as Map)['productName'],
];

List<(String, int)> _positions(Map<String, Object?>? day) => [
  for (final entry in day!['entries']! as List)
    ((entry as Map)['meal'] as String, entry['position'] as int),
];

Map<String, Object?> _checkIn({
  num weightKg = 80,
  int? steps,
  num? caloriesKcal,
  String updatedAtUtc = '2026-11-30T08:00:00Z',
}) => {
  'localDate': _day,
  'weightKg': weightKg,
  'caloriesKcal': caloriesKcal,
  'proteinGrams': null,
  'carbohydrateGrams': null,
  'fatGrams': null,
  'steps': steps,
  'sleepMinutes': null,
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': updatedAtUtc,
};

Map<String, Object?> _water(int amountMl, {bool setLocally = false}) => {
  'localDate': _day,
  'amountMl': amountMl,
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': '2026-11-30T08:00:00Z',
  if (setLocally) 'amountSetLocally': true,
};

void main() {
  group('Felder', () {
    test('was nur eine Seite geändert hat, gilt', () {
      final merged = threeWayMerge(
        base: _checkIn(),
        ours: _checkIn(weightKg: 81.5),
        theirs: _checkIn(steps: 4000, updatedAtUtc: '2026-11-30T09:00:00Z'),
        aggregateType: 'daily-check-in',
      );

      expect(merged, isNotNull);
      expect(merged!['weightKg'], 81.5);
      expect(merged['steps'], 4000);
      expect(merged['updatedAtUtc'], '2026-11-30T09:00:00Z');
    });

    test('derselbe Wert auf beiden Seiten gilt', () {
      final merged = threeWayMerge(
        base: _checkIn(),
        ours: _checkIn(weightKg: 82),
        theirs: _checkIn(weightKg: 82.0),
        aggregateType: 'daily-check-in',
      );

      expect(merged!['weightKg'], 82);
    });

    test('verschiedene Werte im selben Feld sind ein Konflikt', () {
      final merged = threeWayMerge(
        base: _checkIn(),
        ours: _checkIn(weightKg: 81),
        theirs: _checkIn(weightKg: 79),
        aggregateType: 'daily-check-in',
      );

      expect(merged, isNull);
    });

    test('Maps werden rekursiv zusammengeführt', () {
      final merged = _mergeDays(
        [_entry('a', 'Skyr', kcal: 60)],
        [_entry('a', 'Skyr', kcal: 65, local: true)],
        [_entry('a', 'Skyr', kcal: 60, protein: 11)],
      );

      final per100 =
          ((merged!['entries']! as List).single as Map)['per100Grams'] as Map;
      expect(per100['kilocalories'], 65);
      expect(per100['proteinGrams'], 11);
    });

    test('Server- und App-Form desselben Stands sind keine Änderung', () {
      // Server: `portion`, Summen, Zeitformat; App: flache Stückfelder.
      final merged = _mergeDays(
        [_entry('a', 'Ei', amount: 120, pieceGrams: 60)],
        [
          _entry('a', 'Ei', amount: 120, pieceGrams: 60, local: true),
          _entry('b', 'Banane', position: 1, local: true),
        ],
        [_entry('a', 'Ei', amount: 120, pieceGrams: 60)],
      );

      expect(_names(merged), ['Ei', 'Banane']);
      expect(((merged!['entries']! as List).first as Map)['pieceGrams'], 60);
    });
  });

  group('Listen mit ID', () {
    test('neue Einträge beider Seiten bleiben', () {
      final merged = _mergeDays(
        [_entry('x', 'Haferflocken')],
        [_entry('x', 'Haferflocken'), _entry('b', 'Banane', position: 1)],
        [_entry('x', 'Haferflocken'), _entry('s', 'Skyr', position: 1)],
      );

      expect(_names(merged), ['Haferflocken', 'Skyr', 'Banane']);
      expect(_positions(merged), [
        ('Breakfast', 0),
        ('Breakfast', 1),
        ('Breakfast', 2),
      ]);
    });

    test(
      'auf einer Seite gelöscht und auf der anderen unverändert entfällt',
      () {
        final merged = _mergeDays(
          [_entry('x', 'Haferflocken'), _entry('y', 'Toast', position: 1)],
          [_entry('x', 'Haferflocken')],
          [
            _entry('x', 'Haferflocken'),
            _entry('y', 'Toast', position: 1),
            _entry('s', 'Skyr', meal: 'Lunch'),
          ],
        );

        expect(_names(merged), ['Haferflocken', 'Skyr']);
      },
    );

    test('gelöscht gegen geändert ist ein Konflikt', () {
      final merged = _mergeDays(
        [_entry('x', 'Haferflocken'), _entry('y', 'Toast', position: 1)],
        [_entry('x', 'Haferflocken')],
        [
          _entry('x', 'Haferflocken'),
          _entry('y', 'Toast', position: 1, amount: 150),
        ],
      );

      expect(merged, isNull);
    });

    test('derselbe Eintrag verschieden geändert ist ein Konflikt', () {
      final merged = _mergeDays(
        [_entry('s', 'Skyr', amount: 200)],
        [_entry('s', 'Skyr', amount: 150)],
        [_entry('s', 'Skyr', amount: 250)],
      );

      expect(merged, isNull);
    });

    test('Neunummerierung nach einem Löschen ist keine Änderung', () {
      // Lokal fällt der erste Eintrag weg und die übrigen rücken auf; der
      // Server ändert den letzten. Kein Konflikt „gelöscht gegen geändert“.
      final merged = _mergeDays(
        [
          _entry('v', 'Apfel'),
          _entry('w', 'Brot', position: 1),
          _entry('x', 'Käse', position: 2),
        ],
        [_entry('w', 'Brot'), _entry('x', 'Käse', position: 1)],
        [
          _entry('v', 'Apfel'),
          _entry('w', 'Brot', position: 1),
          _entry('x', 'Käse', position: 2, amount: 30),
        ],
      );

      expect(_names(merged), ['Brot', 'Käse']);
      expect(_positions(merged), [('Breakfast', 0), ('Breakfast', 1)]);
      expect(((merged!['entries']! as List).last as Map)['amountGrams'], 30);
    });

    test('Reihenfolge: eigener Stand, fremde neue hinter ihrem Vorgänger, '
        'sonst am Ende', () {
      final merged = _mergeDays(
        [_entry('a', 'A'), _entry('b', 'B', position: 1)],
        // Lokal umsortiert und B gelöscht.
        [_entry('c', 'C'), _entry('a', 'A', position: 1)],
        [
          _entry('a', 'A'),
          _entry('n1', 'Neu hinter A', position: 1),
          _entry('b', 'B', position: 2),
          _entry('n2', 'Neu hinter B', position: 3),
        ],
      );

      expect(_names(merged), ['C', 'A', 'Neu hinter A', 'Neu hinter B']);
    });

    test('Positionen zählen je Mahlzeit ab 0', () {
      final merged = _mergeDays(
        [_entry('a', 'A'), _entry('l', 'L', meal: 'Lunch')],
        [
          _entry('a', 'A'),
          _entry('b', 'B', position: 1),
          _entry('l', 'L', meal: 'Lunch'),
        ],
        [
          _entry('a', 'A'),
          _entry('l', 'L', meal: 'Lunch'),
          _entry('m', 'M', meal: 'Lunch', position: 1),
          _entry('d', 'D', meal: 'Dinner', position: 4),
        ],
      );

      expect(_positions(merged), [
        ('Breakfast', 0),
        ('Breakfast', 1),
        ('Lunch', 0),
        ('Lunch', 1),
        ('Dinner', 0),
      ]);
    });

    test('Tagesvorlagen: neue Einträge beider Seiten je Mahlzeit', () {
      Map<String, Object?> template(
        List<Map<String, Object?>> entries, {
        String name = 'Trainingstag',
        String updatedAtUtc = '2026-11-30T08:00:00Z',
      }) => {
        'templateId': 'tpl',
        'name': name,
        'dayKind': 'Training',
        'entries': entries,
        'totals': {'kilocalories': 0},
        'createdAtUtc': '2026-11-30T06:00:00Z',
        'updatedAtUtc': updatedAtUtc,
      };

      final merged = threeWayMerge(
        base: template([_entry('a', 'Haferflocken')]),
        ours: template([
          _entry('a', 'Haferflocken', local: true),
          _entry('o', 'Reis', meal: 'Lunch', local: true),
        ], updatedAtUtc: '2026-11-30T08:30:00Z'),
        theirs: template(
          [
            _entry('a', 'Haferflocken'),
            _entry('t', 'Skyr', position: 1),
            _entry('l', 'Lachs', meal: 'Lunch'),
          ],
          name: 'Trainingstag lang',
          updatedAtUtc: '2026-11-30T09:00:00Z',
        ),
        aggregateType: 'nutrition-day-template',
      );

      expect(merged!['name'], 'Trainingstag lang');
      expect(merged['updatedAtUtc'], '2026-11-30T09:00:00Z');
      // Fremde neue Einträge folgen ihrem Vorgänger im fremden Stand.
      expect(_names(merged), ['Haferflocken', 'Skyr', 'Lachs', 'Reis']);
      expect(_positions(merged), [
        ('Breakfast', 0),
        ('Breakfast', 1),
        ('Lunch', 0),
        ('Lunch', 1),
      ]);
    });

    test('Gerichtskomponenten werden insgesamt neu nummeriert', () {
      Map<String, Object?> component(String id, String name, int position) => {
        'componentId': id,
        'position': position,
        'name': name,
        'brand': null,
        'amountGrams': 100,
        'totals': {'kilocalories': 100},
        'per100Grams': {'kilocalories': 100},
        'source': null,
      };
      Map<String, Object?> meal(
        List<Map<String, Object?>> components, {
        String status = 'Active',
        String name = 'Bowl',
      }) => {
        'name': name,
        'description': null,
        'standardPortion': 1,
        'status': status,
        'components': components,
        'createdAtUtc': '2026-11-30T06:00:00Z',
        'updatedAtUtc': '2026-11-30T08:00:00Z',
      };

      final merged = threeWayMerge(
        base: meal([component('a', 'Reis', 0)]),
        ours: meal([component('a', 'Reis', 0), component('o', 'Ei', 1)]),
        theirs: meal([
          component('a', 'Reis', 0),
          component('t', 'Lachs', 1),
        ], name: 'Lachs-Bowl'),
        aggregateType: 'reusable-meal',
      );

      expect(merged!['name'], 'Lachs-Bowl');
      expect(
        [
          for (final item in merged['components']! as List)
            ((item as Map)['name'], item['position']),
        ],
        [('Reis', 0), ('Lachs', 1), ('Ei', 2)],
      );

      // Auf dem Server archiviert: Archivieren sendet nur die ID, lokale
      // Änderungen gingen verloren.
      expect(
        threeWayMerge(
          base: meal([component('a', 'Reis', 0)]),
          ours: meal([component('a', 'Reis', 0), component('o', 'Ei', 1)]),
          theirs: meal([component('a', 'Reis', 0)], status: 'Archived'),
          aggregateType: 'reusable-meal',
        ),
        isNull,
      );
    });

    test('Zielphasen nach ID', () {
      Map<String, Object?> phase(
        String id,
        String from, {
        String? until,
        num kcal = 2500,
      }) => {
        'targetVersionId': id,
        'name': 'Phase $id',
        'category': 'Maintenance',
        'effectiveFrom': from,
        'effectiveUntil': until,
        'inputMode': 'Grams',
        'kilocalories': kcal,
        'proteinGrams': 150,
        'carbohydrateGrams': 300,
        'fatGrams': 70,
        'proteinPercent': null,
        'carbohydratePercent': null,
        'fatPercent': null,
        'origin': 'Manual',
        'algorithmVersion': null,
        'reason': null,
      };
      Map<String, Object?> schedule(List<Map<String, Object?>> versions) => {
        'versions': versions,
        'createdAtUtc': '2026-11-30T06:00:00Z',
        'updatedAtUtc': '2026-11-30T08:00:00Z',
      };

      final merged = threeWayMerge(
        base: schedule([phase('a', '2026-01-01')]),
        ours: schedule([phase('a', '2026-01-01', kcal: 2400)]),
        theirs: schedule([
          phase('a', '2026-01-01', until: '2026-11-30'),
          phase('b', '2026-12-01', kcal: 2800),
        ]),
        aggregateType: 'nutrition-target-schedule',
      );

      final versions = merged!['versions']! as List;
      expect(versions, hasLength(2));
      expect((versions.first as Map)['kilocalories'], 2400);
      expect((versions.first as Map)['effectiveUntil'], '2026-11-30');
      expect((versions.last as Map)['targetVersionId'], 'b');
    });

    test(
      'der Aktivitätsausgleich geht mit einer eigenen Änderung zusammen',
      () {
        Map<String, Object?> schedule({num kcal = 2500, bool? adjustment}) => {
          'versions': [
            {
              'targetVersionId': 'a',
              'name': 'Ziele',
              'category': 'Custom',
              'effectiveFrom': '2026-12-01',
              'effectiveUntil': null,
              'inputMode': 'Grams',
              'kilocalories': kcal,
              'proteinGrams': 150,
              'carbohydrateGrams': 300,
              'fatGrams': 70,
              'proteinPercent': null,
              'carbohydratePercent': null,
              'fatPercent': null,
              'origin': 'Manual',
              'algorithmVersion': null,
              'reason': null,
              'activityAdjustment': ?adjustment,
            },
          ],
          'createdAtUtc': '2026-11-30T06:00:00Z',
          'updatedAtUtc': '2026-11-30T08:00:00Z',
        };

        // Der Assistent schaltet ihn ein, die App ändert die kcal.
        final merged = threeWayMerge(
          base: schedule(adjustment: false),
          ours: schedule(kcal: 2400),
          theirs: schedule(adjustment: true),
          aggregateType: 'nutrition-target-schedule',
        );
        final version = (merged!['versions']! as List).single as Map;
        expect(version['kilocalories'], 2400);
        expect(version['activityAdjustment'], isTrue);

        // Server-Form (false) und App-Form (ohne Feld) sind derselbe Stand.
        expect(
          matchesForeignState(
            merged: schedule(),
            theirs: schedule(adjustment: false),
            aggregateType: 'nutrition-target-schedule',
          ),
          isTrue,
        );
      },
    );

    test('die Herleitung ist ein Wert', () {
      Map<String, Object?> schedule(
        Map<String, Object?> derivation, {
        String? until,
      }) => {
        'versions': [
          {
            'targetVersionId': 'a',
            'name': 'Berechnet',
            'category': 'Cut',
            'effectiveFrom': '2026-01-01',
            'effectiveUntil': until,
            'inputMode': 'Grams',
            'kilocalories': 2100,
            'proteinGrams': 160,
            'carbohydrateGrams': 220,
            'fatGrams': 65,
            'proteinPercent': null,
            'carbohydratePercent': null,
            'fatPercent': null,
            'origin': 'Calculated',
            'algorithmVersion': 'kcal-calc-v1',
            'reason': 'Erhaltung',
            'derivation': derivation,
          },
        ],
        'createdAtUtc': '2026-11-30T06:00:00Z',
        'updatedAtUtc': '2026-11-30T08:00:00Z',
      };
      Map<String, Object?>? merge(
        Map<String, Object?> ours,
        Map<String, Object?> theirs,
      ) => threeWayMerge(
        base: schedule({'a': 1, 'b': 1}),
        ours: ours,
        theirs: theirs,
        aggregateType: 'nutrition-target-schedule',
      );
      Object? mergedDerivation(Map<String, Object?>? merged) =>
          ((merged!['versions']! as List).single as Map)['derivation'];

      // Beide Seiten ändern die Herleitung verschieden: Konflikt, auch wenn
      // es verschiedene Schlüssel sind.
      expect(
        merge(schedule({'a': 2, 'b': 1}), schedule({'a': 1, 'b': 2})),
        isNull,
      );
      // Nur eine Seite ändert sie: Ihre Herleitung gilt ganz.
      final oneSide = merge(
        schedule({'a': 1, 'b': 1}, until: '2026-11-30'),
        schedule({'b': 2}),
      );
      expect(mergedDerivation(oneSide), {'b': 2});
      // Beide setzen dieselbe, in anderer Schlüsselreihenfolge.
      expect(
        mergedDerivation(
          merge(schedule({'a': 2, 'b': 2}), schedule({'b': 2, 'a': 2})),
        ),
        {'a': 2, 'b': 2},
      );

      // Der Inhalt bleibt unverändert, auch ein Schlüssel „totals“.
      final totals = {
        'totals': {'kcal': 1},
      };
      expect(
        mergedDerivation(
          merge(
            schedule({'a': 1, 'b': 1}, until: '2026-11-30'),
            schedule(totals),
          ),
        ),
        totals,
      );
      expect(
        matchesForeignState(
          merged: schedule(totals),
          theirs: schedule({
            'totals': {'kcal': 2},
          }),
          aggregateType: 'nutrition-target-schedule',
        ),
        isFalse,
      );
    });
  });

  group('Wasser als Zähler', () {
    test('eigener Wert plus fremder Zuwachs', () {
      final merged = threeWayMerge(
        base: _water(1000),
        ours: _water(1250),
        theirs: _water(1500),
        aggregateType: 'water-intake-day',
      );

      expect(merged!['amountMl'], 1750);
      expect(merged.containsKey('amountSetLocally'), isFalse);
    });

    test('begrenzt auf 0 bis 10.000 ml', () {
      expect(
        threeWayMerge(
          base: _water(9000),
          ours: _water(9800),
          theirs: _water(9900),
          aggregateType: 'water-intake-day',
        )!['amountMl'],
        10000,
      );
      expect(
        threeWayMerge(
          base: _water(1000),
          ours: _water(0),
          theirs: _water(500),
          aggregateType: 'water-intake-day',
        )!['amountMl'],
        0,
      );
    });

    test('der lokale Merker entfällt', () {
      final merged = threeWayMerge(
        base: _water(1000),
        ours: _water(1200, setLocally: true),
        theirs: _water(1000),
        aggregateType: 'water-intake-day',
      );

      expect(merged, {
        'localDate': _day,
        'amountMl': 1200,
        'createdAtUtc': '2026-11-30T06:00:00Z',
        'updatedAtUtc': '2026-11-30T08:00:00Z',
      });
    });
  });

  group('Abgeleitete Felder und Gültigkeit', () {
    test('Summen und Zeitstempel zählen nicht und werden neu gesetzt', () {
      final base = _nutritionDay([_entry('a', 'Skyr', amount: 200, kcal: 60)]);
      final ours = {
        ..._nutritionDay([
          _entry('a', 'Skyr', amount: 200, kcal: 60, local: true),
        ], server: false),
        'updatedAtUtc': '2026-11-30T08:30:00Z',
      };
      final theirs = {
        ..._nutritionDay([
          {
            ..._entry('a', 'Skyr', amount: 200, kcal: 60),
            'totals': {'kilocalories': 999},
          },
          _entry('b', 'Banane', position: 1),
        ], updatedAtUtc: '2026-11-30T09:00:00Z'),
        'totals': {'kilocalories': 12345},
        'version': 4,
      };

      final merged = threeWayMerge(
        base: base,
        ours: ours,
        theirs: theirs,
        aggregateType: 'nutrition-day',
      );

      expect(merged, isNotNull);
      expect(merged!.containsKey('version'), isFalse);
      expect(merged.containsKey('totals'), isFalse);
      expect(merged['updatedAtUtc'], '2026-11-30T09:00:00Z');
      expect(merged['createdAtUtc'], '2026-11-30T06:00:00Z');
      final skyr = (merged['entries']! as List).first as Map;
      expect((skyr['totals'] as Map)['kilocalories'], 120);
    });

    test('ein ungültiger zusammengeführter Stand ist ein Konflikt', () {
      final full = [
        for (var index = 0; index < 199; index++)
          _entry('e$index', 'Eintrag $index', position: index),
      ];

      final merged = _mergeDays(
        full,
        [...full, _entry('o', 'Ours', position: 199)],
        [...full, _entry('t', 'Theirs', position: 199)],
      );

      expect(merged, isNull);
    });

    test('unbekannte Typen und unlesbare Stände führen nicht zusammen', () {
      expect(
        threeWayMerge(
          base: {'title': 'A'},
          ours: {'title': 'B'},
          theirs: {'title': 'A', 'notes': 'x'},
          aggregateType: 'cardio-session',
        ),
        isNull,
      );
      expect(
        threeWayMerge(
          base: {'weightKg': 80},
          ours: {'weightKg': 81},
          theirs: {'weightKg': 80, 'steps': 1},
          aggregateType: 'daily-check-in',
        ),
        isNull,
      );
      expect(supportsThreeWayMerge('body-goal'), isFalse);
      expect(supportsThreeWayMerge('nutrition-day'), isTrue);
    });

    test('die Eingaben bleiben unverändert', () {
      final base = _nutritionDay([_entry('x', 'Haferflocken')]);
      final ours = _nutritionDay([
        _entry('x', 'Haferflocken'),
        _entry('b', 'Banane', position: 1),
      ], server: false);
      final theirs = _nutritionDay([
        _entry('x', 'Haferflocken'),
        _entry('s', 'Skyr', position: 1),
      ]);
      final before = jsonEncode([base, ours, theirs]);

      threeWayMerge(
        base: base,
        ours: ours,
        theirs: theirs,
        aggregateType: 'nutrition-day',
      );

      expect(jsonEncode([base, ours, theirs]), before);
    });
  });

  group('Profil', () {
    Map<String, Object?> profile(
      Map<String, Object?> values,
      List<String> initialized,
    ) => {
      'birthDate': null,
      'heightCm': null,
      'sex': null,
      'maxHeartRateBpm': null,
      'restingHeartRateBpm': null,
      'weightUnit': null,
      ...values,
      'initializedFields': initialized,
      'createdAtUtc': '2026-11-30T06:00:00Z',
      'updatedAtUtc': '2026-11-30T06:00:00Z',
    };

    test('je Feld; die Marker beider Seiten bleiben', () {
      final merged = threeWayMerge(
        base: profile({'heightCm': 170}, ['heightCm']),
        ours: profile({'heightCm': 171}, ['heightCm', 'restingHeartRateBpm']),
        theirs: profile({'heightCm': 170, 'sex': 'Male'}, ['heightCm', 'sex']),
        aggregateType: 'user-profile',
      )!;

      expect(merged['heightCm'], 171);
      expect(merged['sex'], 'Male');
      expect(merged['initializedFields'], [
        'heightCm',
        'sex',
        'restingHeartRateBpm',
      ]);
    });

    test('beide ändern dasselbe Feld verschieden: Konflikt', () {
      expect(
        threeWayMerge(
          base: profile({'maxHeartRateBpm': 190}, ['maxHeartRateBpm']),
          ours: profile({'maxHeartRateBpm': 192}, ['maxHeartRateBpm']),
          theirs: profile({'maxHeartRateBpm': 195}, ['maxHeartRateBpm']),
          aggregateType: 'user-profile',
        ),
        isNull,
      );
    });

    // Ob eine reine Markeränderung trotzdem hinausgeht, entscheidet
    // `foreign_change_merge` (siehe profile_sync_flow_test.dart).
    test('Marker zählen beim Vergleich der Werte nicht', () {
      expect(
        matchesForeignState(
          merged: profile({'heightCm': 170}, ['heightCm', 'sex']),
          theirs: profile({'heightCm': 170}, ['heightCm']),
          aggregateType: 'user-profile',
        ),
        isTrue,
      );
    });
  });

  group('Pausenvorgaben', () {
    Map<String, Object?> rest(int warmup, int normal) => {
      'warmupRestSeconds': warmup,
      'normalRestSeconds': normal,
      'createdAtUtc': '2026-12-05T06:00:00Z',
      'updatedAtUtc': '2026-12-05T06:00:00Z',
    };

    test('verschiedene Felder gehen zusammen', () {
      final merged = threeWayMerge(
        base: rest(120, 180),
        ours: rest(90, 180),
        theirs: rest(120, 240),
        aggregateType: 'training-rest-settings',
      )!;

      expect(merged['warmupRestSeconds'], 90);
      expect(merged['normalRestSeconds'], 240);
    });

    test('dasselbe Feld gleich geändert entspricht dem fremden Stand', () {
      final merged = threeWayMerge(
        base: rest(120, 180),
        ours: rest(120, 200),
        theirs: rest(120, 200),
        aggregateType: 'training-rest-settings',
      );

      expect(merged, isNotNull);
      expect(
        matchesForeignState(
          merged: merged,
          theirs: rest(120, 200),
          aggregateType: 'training-rest-settings',
        ),
        isTrue,
      );
    });

    test('dasselbe Feld verschieden geändert: Konflikt', () {
      expect(
        threeWayMerge(
          base: rest(120, 180),
          ours: rest(120, 200),
          theirs: rest(120, 240),
          aggregateType: 'training-rest-settings',
        ),
        isNull,
      );
    });

    test('ein ungültiger Stand ist ein Konflikt', () {
      expect(
        threeWayMerge(
          base: rest(120, 180),
          ours: rest(4, 180),
          theirs: rest(120, 180),
          aggregateType: 'training-rest-settings',
        ),
        isNull,
      );
    });
  });

  group('Gespeicherte Lebensmittel', () {
    // Server-Snapshot ohne ID und Version, wie die App ihn speichert.
    Map<String, Object?> food({
      String name = 'Skyr',
      num kcal = 63,
      num protein = 11,
      List<String> barcodes = const ['4006040000001'],
      List<Map<String, Object?>> portions = const [
        {'label': 'Becher', 'grams': 150},
      ],
      String category = 'DairyEggs',
      String status = 'Active',
      bool edited = false,
    }) => {
      'origin': 'OpenFoodFacts',
      'sourceProvider': 'Open Food Facts',
      'sourceCode': null,
      'sourceRetrievedAtUtc': '2026-12-01T08:30:00Z',
      'valuesEditedByUser': edited,
      'name': name,
      'brand': null,
      'category': category,
      'per100Grams': {
        'kilocalories': kcal,
        'proteinGrams': protein,
        'carbohydrateGrams': 4,
        'fatGrams': 0.2,
        'saltGrams': null,
        'fiberGrams': null,
        'caffeineMilligrams': null,
      },
      'portions': portions,
      'barcodes': barcodes,
      'status': status,
      'createdAtUtc': '2026-12-01T08:30:00Z',
      'updatedAtUtc': '2026-12-01T08:30:00Z',
    };

    test('Felder und Werte je 100 g gehen je Feld zusammen', () {
      final merged = threeWayMerge(
        base: food(),
        ours: food(name: 'Skyr Natur', edited: true),
        theirs: food(protein: 12, category: 'Other', edited: true),
        aggregateType: 'saved-food',
      )!;

      expect(merged['name'], 'Skyr Natur');
      expect(merged['category'], 'Other');
      expect(merged['valuesEditedByUser'], isTrue);
      final per100 = merged['per100Grams']! as Map<String, Object?>;
      expect(per100['proteinGrams'], 12);
      expect(per100['kilocalories'], 63);
    });

    test('Portionen und Barcodes sind je ein Wert', () {
      final merged = threeWayMerge(
        base: food(),
        ours: food(barcodes: ['4006040000001', '4006040000002']),
        theirs: food(
          portions: [
            {'label': 'Becher', 'grams': 150},
            {'label': 'Löffel', 'grams': 15},
          ],
        ),
        aggregateType: 'saved-food',
      )!;
      expect(merged['barcodes'], ['4006040000001', '4006040000002']);
      expect(merged['portions'], hasLength(2));

      expect(
        threeWayMerge(
          base: food(),
          ours: food(barcodes: ['4006040000002']),
          theirs: food(barcodes: ['4006040000003']),
          aggregateType: 'saved-food',
        ),
        isNull,
      );
    });

    test('fremdes Archivieren gegen wartende Änderungen ist ein Konflikt', () {
      expect(
        threeWayMerge(
          base: food(),
          ours: food(kcal: 70),
          theirs: food(status: 'Archived'),
          aggregateType: 'saved-food',
        ),
        isNull,
      );
      // Hat die eigene Seite ebenfalls archiviert, geht nichts verloren.
      expect(
        threeWayMerge(
          base: food(),
          ours: food(status: 'Archived'),
          theirs: food(status: 'Archived', protein: 12),
          aggregateType: 'saved-food',
        )?['status'],
        'Archived',
      );
    });

    test('ein ungültiger zusammengeführter Stand ist ein Konflikt', () {
      // Je Seite gültig, zusammen über 105 g Makros je 100 g.
      Map<String, Object?> macros(num protein, num carbohydrates) => {
        ...food(),
        'per100Grams': {
          'kilocalories': 63,
          'proteinGrams': protein,
          'carbohydrateGrams': carbohydrates,
          'fatGrams': 0,
        },
      };
      expect(
        threeWayMerge(
          base: macros(50, 50),
          ours: macros(55, 50),
          theirs: macros(50, 55),
          aggregateType: 'saved-food',
        ),
        isNull,
      );
    });

    test('gleiche Änderung auf beiden Seiten entspricht dem fremden Stand', () {
      final merged = threeWayMerge(
        base: food(),
        ours: food(kcal: 65, edited: true),
        theirs: food(kcal: 65, edited: true),
        aggregateType: 'saved-food',
      );

      expect(
        matchesForeignState(
          merged: merged,
          theirs: food(kcal: 65, edited: true),
          aggregateType: 'saved-food',
        ),
        isTrue,
      );
    });
  });

  group('Uhrzeit je Eintrag', () {
    Map<String, Object?> timed(Map<String, Object?> entry, String? time) => {
      ...entry,
      'localTime': ?time,
    };
    List<String?> times(Map<String, Object?>? day) => [
      for (final entry in day!['entries']! as List)
        (entry as Map)['localTime'] as String?,
    ];

    test('ein wartender Stand ohne Uhrzeit übernimmt die vom Server', () {
      final merged = _mergeDays(
        [_entry('a', 'Skyr')],
        [_entry('a', 'Skyr', amount: 150, local: true)],
        [timed(_entry('a', 'Skyr'), '08:00')],
      );
      expect(times(merged), ['08:00']);
      expect((merged!['entries']! as List).single['amountGrams'], 150);
    });

    test('eigene Uhrzeit und fremde Menge führen zusammen', () {
      final merged = _mergeDays(
        [timed(_entry('a', 'Skyr'), '08:00')],
        [timed(_entry('a', 'Skyr', local: true), '09:15')],
        [timed(_entry('a', 'Skyr', amount: 200), '08:00')],
      );
      expect(times(merged), ['09:15']);
      expect((merged!['entries']! as List).single['amountGrams'], 200);
    });

    test('verschiedene Uhrzeiten auf beiden Seiten sind ein Konflikt', () {
      final merged = _mergeDays(
        [timed(_entry('a', 'Skyr'), '08:00')],
        [timed(_entry('a', 'Skyr', local: true), '09:15')],
        [timed(_entry('a', 'Skyr'), '10:00')],
      );
      expect(merged, isNull);
    });
  });

  group('Intervall-Vorlagen', () {
    const id = '00000000-0000-4000-8000-000000000837';
    Map<String, Object?> phase(String name, int seconds, int zone) => {
      'name': name,
      'durationSeconds': seconds,
      'target': {'type': 'zone', 'zone': zone},
    };
    Map<String, Object?> template(
      String name,
      List<Map<String, Object?>> phases, {
      String updatedAtUtc = '2026-12-10T08:00:00Z',
    }) => {
      'templateId': id,
      'name': name,
      'phases': phases,
      'createdAtUtc': '2026-12-01T08:00:00Z',
      'updatedAtUtc': updatedAtUtc,
    };
    final base = template('4×4', [phase('Belastung', 240, 4)]);
    Map<String, Object?>? merge(Object? ours, Object? theirs) => threeWayMerge(
      base: base,
      ours: ours,
      theirs: theirs,
      aggregateType: 'cardio-template',
    );

    test('fremder Name und eigene Phasen führen zusammen', () {
      final merged = merge(
        template('4×4', [phase('Belastung', 300, 4)]),
        template('4×4 Rad', [
          phase('Belastung', 240, 4),
        ], updatedAtUtc: '2026-12-10T09:00:00Z'),
      );
      expect(merged!['name'], '4×4 Rad');
      expect(merged['phases'], [phase('Belastung', 300, 4)]);
      expect(merged['updatedAtUtc'], '2026-12-10T09:00:00Z');
      expect(merged['templateId'], id);
    });

    test('Phasen beider Seiten verschieden sind ein Konflikt', () {
      expect(
        merge(
          template('4×4', [phase('Belastung', 300, 4)]),
          template('4×4', [phase('Belastung', 240, 5)]),
        ),
        isNull,
      );
    });

    test('ein ungültiger fremder Stand ist ein Konflikt', () {
      expect(
        merge(
          template('4×4 neu', [phase('Belastung', 240, 4)]),
          template('4×4', [phase('Belastung', 10, 4)]),
        ),
        isNull,
      );
    });
  });
}
