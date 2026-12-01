import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_derivation_sheet.dart';

import '../../support/contract_fixture.dart';

void main() {
  testWidgets('eigenes Tempo und Stufe aus dem bisherigen Ziel', (
    tester,
  ) async {
    final testCase = loadFixtureCases('energy-derivation-record.json')
        .singleWhere(
          (item) => item['name'] == 'genau-diaet-eigenes-tempo-mit-einheit',
        );
    final record = EnergyDerivationRecord.fromJson(
      testCase['expected']! as Map<String, Object?>,
    );

    await tester.pumpWidget(
      CupertinoApp(
        debugShowCheckedModeBanner: false,
        theme: GainerTheme.forBrightness(Brightness.light),
        home: CupertinoPageScaffold(
          child: SafeArea(child: EnergyDerivationSheet(record: record)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byKey(const ValueKey('energy-derivation-list'));
    await tester.scrollUntilVisible(
      find.text('Eigenes Tempo −20 %'),
      200,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(find.text('Eigenes Tempo −20 %'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Aus dem bisherigen Ziel'),
      -200,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(find.textContaining('Aus dem bisherigen Ziel'), findsWidgets);
  });
}
