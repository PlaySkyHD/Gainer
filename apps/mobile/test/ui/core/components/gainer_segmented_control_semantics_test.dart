import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

/// Gruppenname der Segment-Steuerung für VoiceOver (Spec 8.3): Mit
/// `semanticsGroupLabel` liest jedes Segment „Erscheinungsbild, Automatisch,
/// ausgewählt“ als ein Element; ohne bleibt es beim Namen des Segments.
void main() {
  Future<void> pumpSegment(
    WidgetTester tester, {
    String? semanticsGroupLabel,
  }) async {
    await tester.pumpWidget(
      componentHarness(
        child: Center(
          child: GainerSegmentedControl<int>(
            options: const {0: 'Automatisch', 1: 'Hell', 2: 'Dunkel'},
            value: 0,
            semanticsGroupLabel: semanticsGroupLabel,
            onChanged: (_) {},
          ),
        ),
      ),
    );
  }

  testWidgets('mit Gruppennamen steht er vor jedem Segment', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSegment(tester, semanticsGroupLabel: 'Erscheinungsbild');

    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Erscheinungsbild, Automatisch'),
      ),
      isSemantics(
        label: 'Erscheinungsbild, Automatisch',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Erscheinungsbild, Dunkel')),
      isSemantics(
        label: 'Erscheinungsbild, Dunkel',
        isButton: true,
        isSelected: false,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    // Ein Element je Segment: der Gruppenname steht nicht noch einmal
    // allein.
    expect(find.bySemanticsLabel('Erscheinungsbild'), findsNothing);
    // Sichtbar bleibt nur der Name des Segments.
    expect(find.text('Automatisch'), findsOneWidget);
    expect(find.textContaining('Erscheinungsbild'), findsNothing);
    handle.dispose();
  });

  testWidgets('ohne Gruppennamen bleibt das Label unverändert', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSegment(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Automatisch')),
      isSemantics(
        label: 'Automatisch',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel(RegExp(r'^Erscheinungsbild')), findsNothing);
    handle.dispose();
  });

  testWidgets('VoiceOver-Tipp wählt weiter das Segment', (tester) async {
    final handle = tester.ensureSemantics();
    int? chosen;
    await tester.pumpWidget(
      componentHarness(
        child: Center(
          child: GainerSegmentedControl<int>(
            options: const {0: 'Automatisch', 1: 'Hell', 2: 'Dunkel'},
            value: 0,
            semanticsGroupLabel: 'Erscheinungsbild',
            onChanged: (value) => chosen = value,
          ),
        ),
      ),
    );

    tester.semantics.tap(find.semantics.byLabel('Erscheinungsbild, Hell'));
    await tester.pump();

    expect(chosen, 1);
    handle.dispose();
  });
}
