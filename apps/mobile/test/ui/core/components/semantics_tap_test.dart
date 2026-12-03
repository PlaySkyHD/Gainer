import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

/// Bausteine, die die Semantik ihres Kindes ausschließen, müssen die
/// Tippaktion selbst anbieten. Sonst lösen VoiceOver, Schaltersteuerung und
/// `SemanticsAction.tap` sie nicht aus.
void main() {
  testWidgets('Kopftaste im Sheet-Kopf ist per Semantik auslösbar', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerSheetHeader(
          title: 'Check-in',
          trailing: GainerPillButton(label: 'Sichern', onPressed: () => taps++),
        ),
      ),
    );

    final node = tester.getSemantics(find.bySemanticsLabel('Sichern'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel('Sichern'));
    await tester.pump();
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('deaktivierte Kopftaste bietet keine Tippaktion an', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: const GainerSheetHeader(
          title: 'Check-in',
          trailing: GainerPillButton(label: 'Sichern', onPressed: null),
        ),
      ),
    );

    final node = tester.getSemantics(find.bySemanticsLabel('Sichern'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('Kalender: Titel, Jahr und Monat sind per Semantik auslösbar', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    DateTime? picked;
    await tester.pumpWidget(
      componentHarness(
        child: StatefulBuilder(
          builder: (context, setState) => GainerCalendar(
            value: picked ?? DateTime(2026, 12, 2),
            today: DateTime(2026, 12, 2),
            minimum: DateTime(2020),
            maximum: DateTime(2026, 12, 31),
            onChanged: (value) => setState(() => picked = value),
          ),
        ),
      ),
    );

    tester.semantics.tap(
      find.semantics.byLabel(RegExp('^Monat und Jahr wählen')),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Zurück zum Monat'), findsOneWidget);

    final year = find.bySemanticsLabel(RegExp(r'^2024'));
    expect(year, findsWidgets);
    final yearNode = tester.getSemantics(year.first);
    expect(yearNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel(RegExp(r'^2024')).first);
    await tester.pumpAndSettle();

    final month = find.bySemanticsLabel(RegExp('^März'));
    expect(month, findsWidgets);
    final monthNode = tester.getSemantics(month.first);
    expect(monthNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });
}
