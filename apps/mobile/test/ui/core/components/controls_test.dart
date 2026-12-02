import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Zeichnet ein Symbol auf eine Prüf-Leinwand und liefert Pfade mit Farbe.
List<(Path, Paint)> _paths(WidgetTester tester, GainerGlyph glyph) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is GainerGlyphIcon && widget.glyph == glyph,
      ),
      matching: find.byType(CustomPaint),
    ),
  );
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, const Size.square(24));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        (
          call.invocation.positionalArguments[0] as Path,
          call.invocation.positionalArguments[1] as Paint,
        ),
  ];
}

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

    testWidgets('Warnung ist ein Dreieck, Fehler ein Achteck, beide mit '
        'ausgespartem Ausrufezeichen', (tester) async {
      await pumpGlyphs(tester);
      final (warning, warningPaint) = _paths(
        tester,
        GainerGlyph.warning,
      ).single;
      final (error, errorPaint) = _paths(tester, GainerGlyph.error).single;
      for (final paint in [warningPaint, errorPaint]) {
        expect(paint.style, PaintingStyle.fill);
        expect(paint.color.toARGB32(), red.toARGB32());
      }
      // Mitte unten: in beiden Formen; Ausrufezeichen: ausgespart.
      for (final path in [warning, error]) {
        expect(path.contains(const Offset(12, 19.5)), isTrue);
        expect(path.contains(const Offset(12, 11)), isFalse);
        expect(path.contains(const Offset(12, 17)), isFalse);
      }
      // Links auf halber Höhe: nur im Achteck. Ecke oben links: in keinem.
      expect(warning.contains(const Offset(4, 12)), isFalse);
      expect(error.contains(const Offset(4, 12)), isTrue);
      expect(error.contains(const Offset(3, 3)), isFalse);
    });

    testWidgets('Haken, Waagen-Dreieck und Randpfeil sind Striche', (
      tester,
    ) async {
      await pumpGlyphs(tester);
      for (final glyph in [
        GainerGlyph.squareCheck,
        GainerGlyph.triangleMarker,
        GainerGlyph.arrowEdge,
      ]) {
        final paths = _paths(tester, glyph);
        expect(paths, isNotEmpty, reason: glyph.name);
        for (final (_, paint) in paths) {
          expect(paint.style, PaintingStyle.stroke, reason: glyph.name);
          expect(paint.color.toARGB32(), red.toARGB32());
        }
      }
      // Das hohle Dreieck der Waage zeigt nach unten und hat 1,5 pt Strich.
      final (marker, markerPaint) = _paths(
        tester,
        GainerGlyph.triangleMarker,
      ).single;
      expect(markerPaint.strokeWidth, 1.5);
      final bounds = marker.getBounds();
      expect(marker.contains(Offset(bounds.center.dx, bounds.top + 1)), isTrue);
      expect(
        marker.contains(Offset(bounds.left + 1, bounds.bottom - 1)),
        isFalse,
      );
    });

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
    Border? frame(WidgetTester tester) {
      for (final box in tester.widgetList<DecoratedBox>(
        find.ancestor(
          of: find.byType(CupertinoSearchTextField),
          matching: find.byType(DecoratedBox),
        ),
      )) {
        if (box.position == DecorationPosition.foreground) {
          return (box.decoration as BoxDecoration).border as Border?;
        }
      }
      return null;
    }

    testWidgets('Feld mit Radius 8, Fokus als 2-pt-Rand, Barcode als '
        'Werkzeugtaste', (tester) async {
      var scans = 0;
      await tester.pumpWidget(
        componentHarness(
          child: GainerSearchField(
            placeholder: 'Lebensmittel oder Marke',
            onScanBarcode: () => scans++,
          ),
        ),
      );
      final colors = GainerColors.light;
      final field = tester.widget<CupertinoSearchTextField>(
        find.byType(CupertinoSearchTextField),
      );
      expect(field.backgroundColor, colors.elevatedSurface);
      expect(field.borderRadius, BorderRadius.circular(GainerRadii.field));
      expect(frame(tester), isNull);

      await tester.tap(find.byType(CupertinoSearchTextField));
      await tester.pump();
      expect(frame(tester), Border.all(color: colors.primaryText, width: 2));

      final barcode = tester.widget<GainerToolbarButton>(
        find.byType(GainerToolbarButton),
      );
      expect(barcode.semanticLabel, 'Barcode scannen');
      await tester.tap(find.byType(GainerToolbarButton));
      expect(scans, 1);
    });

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

    testWidgets('Zurück und Weiter als Werkzeugtasten, „Fertig“ als '
        'kompakte tonale Taste rechts', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerNumericAccessoryBar(
            onPrevious: () {},
            onNext: () {},
            onDone: () {},
            onHideKeyboard: () {},
          ),
        ),
      );
      final tools = tester
          .widgetList<GainerToolbarButton>(find.byType(GainerToolbarButton))
          .map((button) => button.semanticLabel)
          .toList();
      expect(tools, ['Zurück', 'Weiter', 'Tastatur ausblenden']);
      final done = find.widgetWithText(GainerPillButton, 'Fertig');
      expect(
        tester.widget<GainerPillButton>(done).variant,
        GainerPillVariant.tonal,
      );
      // Kompakt wie eine Kopftaste: 36 hoch in 44 Trefferfläche.
      expect(
        find.ancestor(of: done, matching: find.byType(GainerHeaderActionScope)),
        findsOneWidget,
      );
      final doneRect = tester.getRect(done);
      for (final tool in find.byType(GainerToolbarButton).evaluate()) {
        final rect = tester.getRect(find.byWidget(tool.widget));
        expect(rect.right, lessThanOrEqualTo(doneRect.left));
        expect(rect.size, const Size.square(44));
      }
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
}
