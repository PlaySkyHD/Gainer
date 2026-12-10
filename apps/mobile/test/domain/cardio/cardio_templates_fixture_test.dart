import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';

import '../../support/contract_fixture.dart';

const _fileName = 'cardio-templates.json';
const _id = '00000000-0000-4000-8000-000000000001';

/// Intervall-Vorlagen folgen denselben Regeln wie der Server
/// (`CardioTemplatesFixtureTests`, #837).
void main() {
  final cases = loadFixtureCases(_fileName);
  for (final testCase in cases) {
    test('${testCase['kind']}: ${testCase['name']}', () => _verify(testCase));
  }

  test('mitgelieferte Vorlagen in der Reihenfolge der Fixture', () {
    expect(
      [
        for (final testCase in cases)
          if (testCase['kind'] == 'builtIn') testCase['templateId'],
      ],
      [for (final template in CardioTemplate.builtIns) template.id],
    );
  });
}

void _verify(Map<String, Object?> testCase) {
  switch (testCase['kind']) {
    case 'validate':
      final errors = testCase['errors']! as List<Object?>;
      expect(
        _tryParse(testCase['template']) != null,
        errors.isEmpty,
        reason: 'Fehler laut Server: $errors',
      );
    case 'normalize':
      final normalized = _parse(testCase['template']).normalized();
      final expected = testCase['expected']! as Map<String, Object?>;
      expect(normalized.name, expected['name']);
      expect(normalized.toSyncJson()['phases'], expected['phases']);
    case 'sameContent':
      final a = _parse(testCase['a']);
      final b = _parse(testCase['b']).copyWith(id: '${_id}x');
      expect(a.hasSameContent(b), testCase['same']);
      expect(b.hasSameContent(a), testCase['same']);
    case 'builtIn':
      final template = CardioTemplate.builtIns.singleWhere(
        (entry) => entry.id == testCase['templateId'],
      );
      expect(template.name, testCase['name']);
      expect(template.toJson()['phases'], testCase['phases']);
    default:
      fail('Unbekannte Art: ${testCase['kind']}');
  }
}

CardioTemplate _parse(Object? template) =>
    _tryParse(template) ?? (throw StateError('Ungültige Vorlage im Fall.'));

/// Liest wie ein Sync-Snapshot; null, wenn die App ihn ablehnt.
CardioTemplate? _tryParse(Object? template) {
  try {
    return CardioTemplate.fromSyncJson({
      ...template! as Map<String, Object?>,
      'templateId': _id,
    });
  } on FormatException {
    return null;
  }
}
