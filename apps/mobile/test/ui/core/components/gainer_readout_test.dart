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

  testWidgets('kernt die Ziffer vor dem Trennzeichen und das Zeichen selbst', (
    tester,
  ) async {
    for (final (value, kerned) in [
      ('82,4', [false, true, true, false]),
      ('1:24', [true, true, false, false]),
      ('1.136', [true, true, false, false, false]),
      ('312', [false, false, false]),
    ]) {
      await _pump(
        tester,
        GainerReadout(
          value: value,
          size: GainerReadoutSize.xl,
          semanticsLabel: value,
        ),
      );
      // −0,16 × 44 pt.
      expect(_spacing(_number(tester, value)), [
        for (final on in kerned) on ? moreOrLessEquals(-7.04) : 0,
      ], reason: value);
    }
  });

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

  testWidgets('Textgröße 2,0: große Anzeigen und eigene Größen mit Einheit '
      'gekappt auf 1,3, kleine voll', (tester) async {
    for (final (size, fontSize, custom, capped) in [
      (GainerReadoutSize.m, 22.0, null, true),
      (GainerReadoutSize.hero, 96.0, 96.0, true),
      (GainerReadoutSize.s, 17.0, null, false),
    ]) {
      await _pump(
        tester,
        GainerReadout(
          value: '82,4',
          unit: 'kg',
          size: size,
          fontSize: custom,
          semanticsLabel: '82,4 Kilogramm',
        ),
        textScale: 2,
      );
      final factor = capped ? 1.3 : 2.0;
      final number = _number(tester, '82,4');
      expect(
        number.textScaler.scale(fontSize),
        moreOrLessEquals(fontSize * factor),
        reason: size.name,
      );
      final unit = tester.widget<RichText>(
        find.descendant(of: find.text('kg'), matching: find.byType(RichText)),
      );
      expect(
        unit.textScaler.scale(10),
        moreOrLessEquals(10 * factor),
        reason: size.name,
      );
      expect(tester.takeException(), isNull);
    }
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

  group('Hilfen für eigene Anzeigen', () {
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
