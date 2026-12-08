import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/gainer_readout.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'display_harness.dart';

/// Der Absatz mit der Zahl (ohne Einheit).
RichText _number(WidgetTester tester, String value) => tester
    .widgetList<RichText>(find.byType(RichText))
    .firstWhere((text) => text.text.toPlainText() == value);

/// Laufweite je Zeichen der Zahl, in Leserichtung.
List<double> _spacing(RichText text) {
  final result = <double>[];
  text.text.visitChildren((span) {
    if (span is TextSpan && span.text != null) {
      for (var i = 0; i < span.text!.length; i++) {
        result.add(span.style?.letterSpacing ?? 0);
      }
    }
    return true;
  });
  return result;
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    displayHarness(
      textScale: textScale,
      brightness: brightness,
      disableAnimations: disableAnimations,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

void main() {
  setUpAll(loadGainerFonts);

  testWidgets('liest „82,4 Kilogramm“ als ein Element', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const GainerReadout(
        value: '82,4',
        unit: 'kg',
        size: GainerReadoutSize.xl,
        semanticsLabel: '82,4 Kilogramm',
      ),
    );
    expect(find.bySemanticsLabel('82,4 Kilogramm'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^82,4$')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^kg$')), findsNothing);
    // Zahl und Einheit bleiben als Text auffindbar.
    expect(find.text('82,4'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
    semantics.dispose();
  });

  for (final (value, kerned) in [
    ('82,4', [false, true, true, false]),
    ('1:24', [true, true, false, false]),
    ('1.136', [true, true, false, false, false]),
    ('312', [false, false, false]),
  ]) {
    testWidgets('Trennzeichen-Kerning in „$value“', (tester) async {
      await _pump(
        tester,
        GainerReadout(
          value: value,
          size: GainerReadoutSize.xl,
          semanticsLabel: value,
        ),
      );
      // −0,16 × 44 pt: Ziffer vor dem Trennzeichen und das Zeichen selbst.
      expect(_spacing(_number(tester, value)), [
        for (final on in kerned) on ? moreOrLessEquals(-7.04) : 0,
      ]);
    });
  }

  testWidgets('beginnt die Zahl gekernt, steht sie trotzdem bündig', (
    tester,
  ) async {
    // Flutter rückt eine Zeile, deren erstes Zeichen gesperrt ist, um die
    // halbe Laufweite vor; die Anzeige schiebt sie zurück.
    double shift(String value) {
      final transform = find.ancestor(
        of: find.text(value),
        matching: find.byType(Transform),
      );
      if (transform.evaluate().isEmpty) return 0;
      return tester
          .widget<Transform>(transform.first)
          .transform
          .getTranslation()
          .x;
    }

    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerReadout(
            value: '1:24',
            size: GainerReadoutSize.xl,
            semanticsLabel: '1 Minute 24 Sekunden',
          ),
          GainerReadout(
            value: '82,4',
            size: GainerReadoutSize.xl,
            semanticsLabel: '82,4',
          ),
        ],
      ),
    );
    expect(shift('1:24'), moreOrLessEquals(3.52));
    expect(shift('82,4'), 0);
  });

  testWidgets('Kerning folgt der gekappten Textgröße', (tester) async {
    await _pump(
      tester,
      const GainerReadout(
        value: '1:24',
        size: GainerReadoutSize.xl,
        semanticsLabel: '1 Minute 24 Sekunden',
      ),
      textScale: 2,
    );
    // Gekappt auf 1,3: −0,16 × 44 × 1,3.
    expect(_spacing(_number(tester, '1:24')).first, moreOrLessEquals(-9.152));
  });

  for (final (size, fontSize, capped) in [
    (GainerReadoutSize.hero, 64.0, true),
    (GainerReadoutSize.xl, 44.0, true),
    (GainerReadoutSize.l, 36.0, true),
    (GainerReadoutSize.m, 22.0, true),
    (GainerReadoutSize.s, 17.0, false),
  ]) {
    testWidgets('${size.name}: $fontSize pt, Textgröße 2,0 '
        '${capped ? 'gekappt auf 1,3' : 'voll'}', (tester) async {
      await _pump(
        tester,
        GainerReadout(
          value: '82,4',
          unit: 'kg',
          size: size,
          semanticsLabel: '82,4 Kilogramm',
        ),
        textScale: 2,
      );
      final number = _number(tester, '82,4');
      expect(number.text.style?.fontSize, fontSize);
      expect(number.text.style?.fontFamily, GainerFonts.mono);
      expect(
        number.textScaler.scale(fontSize),
        moreOrLessEquals(fontSize * (capped ? 1.3 : 2)),
      );
      // Die Einheit wird mitgekappt.
      final unit = tester.widget<RichText>(
        find.descendant(of: find.text('kg'), matching: find.byType(RichText)),
      );
      expect(
        unit.textScaler.scale(10),
        moreOrLessEquals(10 * (capped ? 1.3 : 2)),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Einheit: 40 % der Zahl, mindestens 11 pt, Sekundärtext, auf '
      'der Grundlinie', (tester) async {
    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerReadout(
            value: '82,4',
            unit: 'kg',
            size: GainerReadoutSize.hero,
            semanticsLabel: '82,4 Kilogramm',
          ),
          GainerReadout(
            value: '75',
            unit: 'kg',
            size: GainerReadoutSize.m,
            semanticsLabel: '75 Kilogramm',
          ),
        ],
      ),
    );
    const colors = GainerColors.light;
    final units = tester.widgetList<Text>(find.text('kg')).toList();
    expect(units.first.style?.fontSize, moreOrLessEquals(25.6));
    expect(units.last.style?.fontSize, 11);
    expect(units.first.style?.color, colors.secondaryText);
    expect(units.first.style?.fontFamily, GainerFonts.mono);
    expect(units.first.style?.fontWeight, FontWeight.w500);
    // Gleiche Grundlinie: Die Unterkante des Einheitentexts liegt auf der
    // Grundlinie der Zahl, nicht mittig.
    final number = tester.getRect(find.text('82,4'));
    final unit = tester.getRect(find.text('kg').first);
    expect(unit.left, greaterThan(number.right));
    expect(unit.center.dy, greaterThan(number.center.dy));
  });

  testWidgets('Platzhalter: Gewicht 400 in Platzhalterfarbe', (tester) async {
    await _pump(
      tester,
      const GainerReadout(
        value: '82,5',
        unit: 'kg',
        size: GainerReadoutSize.hero,
        semanticsLabel: 'zuletzt 82,5 Kilogramm',
        placeholder: true,
      ),
    );
    final style = _number(tester, '82,5').text.style!;
    expect(style.fontWeight, FontWeight.w400);
    expect(style.color, GainerColors.light.placeholderText);
  });

  testWidgets('eigene Farbe gilt für Zahl und Einheit', (tester) async {
    await _pump(
      tester,
      const GainerReadout(
        value: '312',
        unit: 'kcal',
        size: GainerReadoutSize.xl,
        semanticsLabel: '312 Kilokalorien über Ziel',
        color: Color(0xFF00FF00),
      ),
    );
    expect(_number(tester, '312').text.style?.color, const Color(0xFF00FF00));
    expect(
      tester.widget<Text>(find.text('kcal')).style?.color,
      const Color(0xFF00FF00),
    );
  });

  group('Wertwechsel', () {
    Widget readout(String value, {bool animate = true}) => GainerReadout(
      value: value,
      unit: 'kcal',
      size: GainerReadoutSize.xl,
      semanticsLabel: '$value Kilokalorien',
      animate: animate,
    );

    testWidgets('blendet in 120 ms über, ohne Hochzählen', (tester) async {
      await _pump(tester, readout('1.136'));
      // Erster Aufbau ohne Animation.
      expect(find.text('1.136'), findsOneWidget);
      expect(
        tester
            .widget<FadeTransition>(
              find
                  .ancestor(
                    of: find.text('1.136'),
                    matching: find.byType(FadeTransition),
                  )
                  .first,
            )
            .opacity
            .value,
        1,
      );
      await _pump(tester, readout('1.000'));
      await tester.pump(const Duration(milliseconds: 60));
      // Beide Werte stehen kurz übereinander, kein Zwischenwert.
      expect(find.text('1.136'), findsOneWidget);
      expect(find.text('1.000'), findsOneWidget);
      expect(find.textContaining('1.0'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 61));
      expect(find.text('1.136'), findsNothing);
      expect(find.text('1.000'), findsOneWidget);
    });

    testWidgets('Timer (animate: false) wechseln sofort', (tester) async {
      await _pump(tester, readout('1:24', animate: false));
      await _pump(tester, readout('1:23', animate: false));
      expect(find.text('1:24'), findsNothing);
      expect(find.text('1:23'), findsOneWidget);
    });

    testWidgets('bei reduzierter Bewegung sofort', (tester) async {
      await _pump(tester, readout('1.136'), disableAnimations: true);
      await _pump(tester, readout('1.000'), disableAnimations: true);
      expect(find.text('1.136'), findsNothing);
      expect(find.text('1.000'), findsOneWidget);
    });
  });

  testWidgets('„1.136 kcal“ bei 2,0 auf 320 pt ohne Überlauf', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 288,
        child: GainerReadout(
          value: '1.136',
          unit: 'kcal',
          size: GainerReadoutSize.xl,
          semanticsLabel: '1.136 Kilokalorien übrig',
        ),
      ),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final number = tester.getRect(find.text('1.136'));
    final unit = tester.getRect(find.text('kcal'));
    expect(unit.right, lessThanOrEqualTo(16 + 288));
    expect(number.left, greaterThanOrEqualTo(16));
    // Passt ohne Verkleinern: gekappt auf 1,3, nicht vom FittedBox
    // geschrumpft (Zeilenhöhe 1 × 44 pt × 1,3).
    expect(number.height, moreOrLessEquals(44 * 1.3, epsilon: 0.5));
  });

  testWidgets('eigene Größe: 96 pt, gekappt wie hero, Einheit 40 %', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerReadout(
        value: '150',
        unit: 'bpm',
        size: GainerReadoutSize.hero,
        fontSize: 96,
        semanticsLabel: '150 Schläge pro Minute',
      ),
      textScale: 2,
    );
    final number = _number(tester, '150');
    expect(number.text.style?.fontSize, 96);
    expect(number.textScaler.scale(96), moreOrLessEquals(96 * 1.3));
    final unit = tester.widget<Text>(find.text('bpm'));
    expect(unit.style?.fontSize, moreOrLessEquals(38.4));
  });

  group('Hilfen für eigene Anzeigen', () {
    test('kernedSpan rückt Ziffer und Trennzeichen zusammen', () {
      const style = TextStyle(fontSize: 64);
      final span = GainerReadout.kernedSpan('82,4', -10, style: style);
      expect(span.style, style);
      expect(span.toPlainText(), '82,4');
      final spacing = <double>[];
      span.visitChildren((child) {
        if (child is TextSpan && child.text != null) {
          for (var i = 0; i < child.text!.length; i++) {
            spacing.add(child.style?.letterSpacing ?? 0);
          }
        }
        return true;
      });
      expect(spacing, [0, -10, -10, 0]);
    });

    testWidgets('kerningFor nutzt die skalierte Schriftgröße', (tester) async {
      late double kerning;
      await _pump(
        tester,
        Builder(
          builder: (context) {
            kerning = GainerReadout.kerningFor(
              context,
              GainerTypography.readoutHero,
            );
            return const SizedBox();
          },
        ),
        textScale: 1.2,
      );
      expect(kerning, moreOrLessEquals(-0.16 * 64 * 1.2));
    });

    testWidgets('GainerReadoutTextController setzt die Eingabe gekernt', (
      tester,
    ) async {
      final controller = GainerReadoutTextController(text: '82,4');
      addTearDown(controller.dispose);
      await _pump(
        tester,
        CupertinoTextField(
          controller: controller,
          style: GainerTypography.readoutHero,
        ),
      );
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText)),
        style: GainerTypography.readoutHero,
        withComposing: false,
      );
      final spacing = <double>[];
      span.visitChildren((child) {
        if (child is TextSpan && child.text != null) {
          for (var i = 0; i < child.text!.length; i++) {
            spacing.add(child.style?.letterSpacing ?? 0);
          }
        }
        return true;
      });
      expect(spacing.first, 0);
      expect(spacing[1], moreOrLessEquals(-0.16 * 64));
    });
  });
}
