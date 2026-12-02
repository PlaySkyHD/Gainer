import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

BoxDecoration _frameOf(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(GainerActionGlyph),
      matching: find.byType(Container),
    ),
  );
  return box.decoration! as BoxDecoration;
}

void main() {
  testWidgets('Zeilenaktion: Aktionssymbol im Rahmen, Text 600 in '
      'Textfarbe, Trefferfläche über die ganze Zeile', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerTextAction(
              label: 'Satz hinzufügen',
              glyph: CupertinoIcons.plus,
              onPressed: () => taps++,
            ),
          ],
        ),
      ),
    );
    final colors = GainerColors.light;
    final text = tester.widget<Text>(find.text('Satz hinzufügen'));
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(text.style?.color, colors.accent);
    expect(text.style?.decoration, isNot(TextDecoration.underline));

    expect(tester.getSize(find.byType(GainerActionGlyph)), const Size(20, 20));
    final frame = _frameOf(tester);
    expect(frame.borderRadius, BorderRadius.circular(GainerRadii.actionGlyph));
    expect((frame.border! as Border).top.width, 1.5);
    expect((frame.border! as Border).top.color, colors.accent);

    final action = tester.getSize(find.byType(GainerTextAction));
    expect(action.height, greaterThanOrEqualTo(44));
    expect(action.width, tester.getSize(find.byType(Column)).width);

    // Auch rechts neben dem Text greift der Tipp.
    final rect = tester.getRect(find.byType(GainerTextAction));
    await tester.tapAt(rect.centerRight - const Offset(4, 0));
    expect(taps, 1);
  });

  testWidgets('Verweis: Beschriftung mit Chevron in Steuerfarbe', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: Row(
          children: [
            GainerTextAction(
              label: 'Alle anzeigen',
              chevron: true,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    final chevron = tester.widget<Icon>(
      find.byIcon(CupertinoIcons.chevron_forward),
    );
    expect(chevron.color, GainerColors.light.control);
    expect(find.byType(GainerActionGlyph), findsNothing);
  });

  testWidgets('deaktiviert: Text und Rahmen blass, VoiceOver deaktiviert', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: const GainerTextAction(
          label: 'Stufe',
          glyph: CupertinoIcons.plus,
        ),
      ),
    );
    final colors = GainerColors.light;
    expect(
      tester.widget<Text>(find.text('Stufe')).style?.color,
      colors.disabledText,
    );
    expect((_frameOf(tester).border! as Border).top.color, colors.disabledText);
    final node = tester.getSemantics(find.bySemanticsLabel('Stufe'));
    expect(node.label, 'Stufe');
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled, Tristate.isFalse);
    semantics.dispose();
  });

  testWidgets('VoiceOver liest die Aktion als Button mit Beschriftung', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: GainerTextAction(
          label: 'Neuer Plan',
          glyph: CupertinoIcons.plus,
          onPressed: () {},
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Neuer Plan')),
      isSemantics(label: 'Neuer Plan', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });
}
