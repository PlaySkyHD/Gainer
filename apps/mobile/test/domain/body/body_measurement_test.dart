import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';

import '../../support/contract_fixture.dart';

const _file = 'body-measurements.json';

/// Körpermaße rechnen und begrenzen wie der Server (`list_body_measurements`).
void main() {
  for (final testCase in loadFixtureCases(_file)) {
    test('Fall ${testCase['name']}', () {
      final days = [
        for (final day in fixtureList(testCase['days']))
          BodyMeasurementDay.fromJson(day! as Map<String, dynamic>),
      ];
      expect([
        for (final measure in BodyMeasure.values)
          if (BodyMeasureSeries.of(measure, days) case final series?)
            _json(series),
      ], testCase['expected']);
    });
  }

  test('Grenzen einschließlich, höchstens eine Nachkommastelle', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/$_file').readAsStringSync(),
    ) as Map<String, Object?>;
    for (final limit in fixtureList(fixture['limits'])) {
      final entry = limit! as Map<String, Object?>;
      final measure = BodyMeasure.values.byName(entry['measure']! as String);
      for (final value in fixtureList(entry['valid'])) {
        expect(measure.accepts((value! as num).toDouble()), isTrue);
      }
      for (final value in fixtureList(entry['invalid'])) {
        expect(measure.accepts((value! as num).toDouble()), isFalse);
      }
    }
  });

  test('die Eingabe nimmt Komma und Punkt, sonst nur Ziffern', () {
    const waist = BodyMeasure.waist;
    expect(waist.parse(' 82,5 '), 82.5);
    expect(waist.parse('82.5'), 82.5);
    expect(waist.parse('82,'), 82);
    expect(waist.parse('82,50'), 82.5);
    for (final text in [
      '',
      '82,55',
      '82,50000001',
      '8,2,5',
      '-82',
      '1e2',
      'NaN',
    ]) {
      expect(waist.parse(text), isNull, reason: text);
    }
  });
}

Map<String, Object?> _json(BodyMeasureSeries series) => {
  'measure': series.measure.name,
  'count': series.values.length,
  'firstDate': series.first.localDate,
  'firstCm': series.first.centimeters,
  'latestDate': series.latest.localDate,
  'latestCm': series.latest.centimeters,
  'previousDate': series.previous?.localDate,
  'previousCm': series.previous?.centimeters,
  'changeSincePreviousCm': _cm(series.tenthsSincePrevious),
  'changeSinceFirstCm': _cm(series.tenthsSinceFirst),
};

double? _cm(int? tenths) => tenths == null ? null : tenths / 10;
