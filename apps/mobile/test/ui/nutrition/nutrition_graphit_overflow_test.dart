import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_derivation_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_targets_editor.dart';

import '../../support/contract_fixture.dart';
import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

/// Überlauf der Essen-Seiten mit Kennungen und Anzeigen in Geist Mono auf
/// 320 pt (Spec 12.1, Punkt 2): echte Schriften statt der Testschrift.
///
/// - Kennungen dürfen ab 1,5 zweizeilig werden: 1,3 liegt darunter, 1,5
///   genau an der Schwelle.
/// - `GainerTextFieldRow` stapelt Beschriftung und Feld ab `> 1.5`: 1,4 und
///   1,5 liegen darunter.
const _kennungScales = [1.3, 1.5, 2.0];
const _fieldScales = [1.4, 1.5, 2.0];

/// Herleitung mit Mischung aus Formel und Verlauf und einer Anpassung nach
/// dem Verlauf (+160 kcal).
EnergyDerivationRecord _observedRecord() =>
    EnergyDerivationRecord.fromJson(_fixture('gemischt-genau-aufbau-nur-kcal'))
        .withObservedAdjustment(
          const EnergyObservedAdjustment(
            date: '2026-12-29',
            deltaKcal: 160,
            trendKgPerWeek: 0.12,
            expectedKgPerWeek: 0.33,
          ),
        );

Map<String, Object?> _fixture(String name) =>
    loadFixtureCases('energy-derivation-record.json')
            .singleWhere((item) => item['name'] == name)['expected']!
        as Map<String, Object?>;

final _targets = NutritionTargetVersion(
  targetVersionId: '00000000-0000-4000-8000-000000000071',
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
  restDay: const NutritionDayTarget(
    inputMode: NutritionTargetInputMode.percent,
    kilocalories: 2200,
    proteinGrams: 165,
    carbohydrateGrams: 220,
    fatGrams: 73.33,
    proteinPercent: 30,
    carbohydratePercent: 40,
    fatPercent: 30,
  ),
);

void main() {
  setUpAll(loadGainerFonts);

  for (final scale in _kennungScales) {
    testWidgets('Herleitung mit Verlauf bei $scale auf 320 pt', (tester) async {
      await _pumpSheet(
        tester,
        scale,
        EnergyDerivationSheet(record: _observedRecord()),
      );

      await _expectRows(tester, _derivationList, const [
        // Kopf „NACH VERLAUF“ mit „+160 kcal“ rechts.
        'energy-derivation-observed-adjustment',
        'energy-result-tdee',
        // Skala Formel ↔ Verlauf mit beiden Werten.
        'energy-result-observed',
        'energy-result-formula',
      ]);
    });

    testWidgets('Herleitung mit Begrenzung bei $scale auf 320 pt', (
      tester,
    ) async {
      final record = EnergyDerivationRecord.fromJson(
        _fixture('neuberechnung-begrenzt-volle-uebernahme'),
      );
      await _pumpSheet(tester, scale, EnergyDerivationSheet(record: record));

      await _expectRows(tester, _derivationList, const [
        'energy-derivation-limit',
        'energy-derivation-adjustment',
      ]);
    });
  }

  for (final scale in _fieldScales) {
    testWidgets('Ziele bei $scale auf 320 pt', (tester) async {
      await _pumpSheet(
        tester,
        scale,
        NutritionTargetsEditor(
          current: _targets,
          hasSchedule: false,
          hasBodyGoal: true,
          onSetUpSchedule: () {},
          onRecalculate: () {},
        ),
      );

      await _expectRows(tester, _verticalList, const [
        'nutrition-targets-recalculate',
        'nutrition-targets-training-mode',
        'nutrition-targets-training-kcal',
        'nutrition-targets-training-fat',
        'nutrition-targets-rest-switch',
        'nutrition-targets-rest-mode',
        'nutrition-targets-rest-kcal',
        'nutrition-targets-rest-fat',
      ]);
    });
  }
}

Finder _derivationList() => find
    .descendant(
      of: find.byKey(const ValueKey('energy-derivation-list')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Die senkrechte Liste des Sheets; Textfelder haben eigene, waagrechte
/// Scrollables.
Finder _verticalList() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

Future<void> _pumpSheet(WidgetTester tester, double scale, Widget child) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: scale,
      home: GainerSheetFrame(heightFactor: 0.92, child: child),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// Holt jede Zeile ins Bild (Listen bauen nur Sichtbares) und prüft, dass
/// nichts überläuft.
Future<void> _expectRows(
  WidgetTester tester,
  Finder Function() scrollable,
  List<String> keys,
) async {
  for (final key in keys) {
    final finder = find.byKey(ValueKey(key));
    await tester.scrollUntilVisible(finder, 120, scrollable: scrollable());
    await tester.pumpAndSettle();
    expect(finder, findsOneWidget, reason: key);
    expect(tester.takeException(), isNull, reason: key);
  }
}
