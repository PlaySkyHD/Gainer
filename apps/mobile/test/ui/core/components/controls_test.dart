import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../theme/color_math.dart';
import '../theme/palette_cases.dart';
import 'component_harness.dart';

void main() {
  group('GainerGlyphIcon', () {
    const red = Color(0xFFFF0000);

    Future<void> pumpGlyphs(WidgetTester tester) => tester.pumpWidget(
      componentHarness(
        child: Wrap(
          children: [
            for (final glyph in GainerGlyph.values)
              GainerGlyphIcon(glyph, color: red),
          ],
        ),
      ),
    );

    testWidgets('Symbole schweigen für VoiceOver', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpGlyphs(tester);
      for (final glyph in GainerGlyph.values) {
        expect(
          find.descendant(
            of: find.byWidgetPredicate(
              (widget) => widget is GainerGlyphIcon && widget.glyph == glyph,
            ),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
      }
      semantics.dispose();
    });
  });

  group('GainerSearchField', () {
    testWidgets('ohne Barcode keine Werkzeugtaste', (tester) async {
      await tester.pumpWidget(
        componentHarness(child: const GainerSearchField()),
      );
      expect(find.byType(GainerToolbarButton), findsNothing);
    });
  });

  group('GainerNumericAccessoryBar', () {
    testWidgets('ruft die Callbacks auf und trägt Semantik-Labels', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calls = <String>[];
      await tester.pumpWidget(
        componentHarness(
          child: GainerNumericAccessoryBar(
            onPrevious: () => calls.add('zurück'),
            onNext: () => calls.add('weiter'),
            onDone: () => calls.add('fertig'),
            onHideKeyboard: () => calls.add('ausblenden'),
          ),
        ),
      );

      for (final label in [
        'Zurück',
        'Weiter',
        'Fertig',
        'Tastatur ausblenden',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }

      await tester.tap(find.bySemanticsLabel('Zurück'));
      await tester.tap(find.bySemanticsLabel('Weiter'));
      await tester.tap(find.bySemanticsLabel('Fertig'));
      await tester.tap(find.bySemanticsLabel('Tastatur ausblenden'));
      expect(calls, ['zurück', 'weiter', 'fertig', 'ausblenden']);
      semantics.dispose();
    });

    testWidgets('deaktiviert Buttons ohne Callback', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(child: const GainerNumericAccessoryBar(onNext: null)),
      );

      final next = tester.getSemantics(find.bySemanticsLabel('Weiter'));
      expect(next.flagsCollection.isEnabled, Tristate.isFalse);
      final previous = tester.getSemantics(find.bySemanticsLabel('Zurück'));
      expect(previous.flagsCollection.isEnabled, Tristate.isFalse);
      semantics.dispose();
    });
  });

  testWidgets('GainerSegmentedControl wechselt die Auswahl', (tester) async {
    final selections = <int>[];
    var value = 0;
    await tester.pumpWidget(
      componentHarness(
        child: StatefulBuilder(
          builder: (context, setState) => GainerSegmentedControl<int>(
            options: const {0: 'Tagebuch', 1: 'Pläne', 2: 'Statistik'},
            value: value,
            onChanged: (selected) {
              selections.add(selected);
              setState(() => value = selected);
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pläne'));
    await tester.pumpAndSettle();
    expect(value, 1);

    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    expect(value, 2);
    expect(selections, [1, 2]);
  });

  testWidgets(
    'Toolbar-Buttons tragen Semantik-Labels und sind ohne Callback deaktiviert',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        componentHarness(
          child: Row(
            children: [
              GainerToolbarButton(
                icon: CupertinoIcons.add,
                semanticLabel: 'Hinzufügen',
                onPressed: () => taps++,
              ),
              const GainerToolbarButton(
                icon: CupertinoIcons.ellipsis,
                semanticLabel: 'Mehr',
                onPressed: null,
              ),
            ],
          ),
        ),
      );

      expect(find.bySemanticsLabel('Hinzufügen'), findsOneWidget);
      expect(find.bySemanticsLabel('Mehr'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Mehr'))
            .flagsCollection
            .isEnabled,
        Tristate.isFalse,
      );
      await tester.tap(find.bySemanticsLabel('Hinzufügen'));
      expect(taps, 1);
      semantics.dispose();
    },
  );

  group('GainerSwitch', () {
    testWidgets('VoiceOver liest den Zustand „ein“ bzw. „aus“', (tester) async {
      final semantics = tester.ensureSemantics();
      var value = false;
      await tester.pumpWidget(
        componentHarness(
          child: StatefulBuilder(
            builder: (context, setState) => GainerSwitch(
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(CupertinoSwitch)),
        isSemantics(
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.byType(GainerSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(
        tester.getSemantics(find.byType(CupertinoSwitch)),
        isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('Ein/Aus-Beschriftungen aus den Bedienungshilfen erscheinen', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(onOffSwitchLabels: true),
              child: GainerSwitch(value: true, onChanged: (_) {}),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    test('Kontrast des Schalters in allen Welten und Paletten', () {
      for (final (world, palette) in allPaletteCases()) {
        final name = '${world.id}/${palette.name}';
        final colors = palette.colors;
        // An: Spur gegen die Seite (Spec 6.2) und das Panel, Knopf auf
        // der Spur.
        expect(
          contrast(colors.accent, colors.background),
          greaterThanOrEqualTo(15),
          reason: name,
        );
        expect(
          contrast(colors.accent, colors.surface),
          greaterThanOrEqualTo(7),
          reason: name,
        );
        expect(
          contrast(colors.onAccent, colors.accent),
          greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
          reason: name,
        );
        // Aus: Knopf in Steuerfarbe auf der Feldspur, Beschriftung lesbar.
        expect(
          contrast(colors.control, colors.elevatedSurface),
          greaterThanOrEqualTo(3),
          reason: name,
        );
        expect(
          contrast(colors.secondaryText, colors.elevatedSurface),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
        if (palette.highContrast) {
          for (final page in [colors.background, colors.surface]) {
            expect(
              contrast(colors.fieldBorder, page),
              greaterThanOrEqualTo(3),
              reason: name,
            );
          }
        }
      }
    });
  });

  group('GainerTextAction', () {
    testWidgets('Zeilenaktion: Aktionssymbol im Rahmen, Text 500 in '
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
      const colors = GainerColors.light;
      final text = tester.widget<Text>(find.text('Satz hinzufügen'));
      // Leiser als Inhaltszeilen (R5 E #6).
      expect(text.style?.fontWeight, FontWeight.w500);
      expect(text.style?.color, colors.accent);
      expect(text.style?.decoration, isNot(TextDecoration.underline));

      expect(
        tester.getSize(find.byType(GainerActionGlyph)),
        const Size(20, 20),
      );
      final frame = _frameOf(tester);
      expect(
        frame.borderRadius,
        BorderRadius.circular(GainerRadii.actionGlyph),
      );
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
      const colors = GainerColors.light;
      expect(
        tester.widget<Text>(find.text('Stufe')).style?.color,
        colors.disabledText,
      );
      expect(
        (_frameOf(tester).border! as Border).top.color,
        colors.disabledText,
      );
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
  });

  group('GainerSegmentedControl Semantik', () {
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

    testWidgets('ohne Gruppennamen bleibt das Label unverändert', (
      tester,
    ) async {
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
  });
}

BoxDecoration _frameOf(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(GainerActionGlyph),
      matching: find.byType(Container),
    ),
  );
  return box.decoration! as BoxDecoration;
}

/// Gruppenname der Segment-Steuerung für VoiceOver (Spec 8.3): Mit
/// `semanticsGroupLabel` liest jedes Segment „Erscheinungsbild, Automatisch,
/// ausgewählt“ als ein Element; ohne bleibt es beim Namen des Segments.
