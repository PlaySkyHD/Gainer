import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/gainer_scale.dart';
import 'package:gainer_mobile/ui/core/components/gainer_signal_surface.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'display_harness.dart';

const _width = 300.0;

Future<void> _pump(
  WidgetTester tester,
  Widget scale, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  bool disableAnimations = false,
  bool settle = true,
  GainerColorWorld world = GainerColorWorlds.standard,
}) async {
  await tester.pumpWidget(
    displayHarness(
      world: world,
      brightness: brightness,
      highContrast: highContrast,
      disableAnimations: disableAnimations,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: _width, child: scale),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Zeichenbefehle der Skala, aufgezeichnet auf einer Prüf-Leinwand.
class _Drawing {
  _Drawing(this.invocations);

  final List<RecordedInvocation> invocations;

  Iterable<(Rect, Paint)> _shapes() sync* {
    for (final call in invocations) {
      final name = call.invocation.memberName;
      final args = call.invocation.positionalArguments;
      if (name == #drawRect) {
        yield (args[0] as Rect, args[1] as Paint);
      } else if (name == #drawRRect) {
        yield ((args[0] as RRect).outerRect, args[1] as Paint);
      }
    }
  }

  /// `Paint` speichert Farben mit 32-Bit-Gleitkomma; verglichen wird
  /// deshalb der 8-Bit-Wert.
  List<Rect> filled(Color color) => [
    for (final (rect, paint) in _shapes())
      if (paint.style == PaintingStyle.fill &&
          paint.color.toARGB32() == color.toARGB32())
        rect,
  ];

  /// Flächen mit Verlauf (Shader statt Farbe).
  List<Rect> shaded() => [
    for (final (rect, paint) in _shapes())
      if (paint.style == PaintingStyle.fill && paint.shader != null) rect,
  ];

  List<Rect> stroked(Color color) => [
    for (final (rect, paint) in _shapes())
      if (paint.style == PaintingStyle.stroke &&
          paint.color.toARGB32() == color.toARGB32())
        rect,
  ];
}

_Drawing _draw(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(GainerScale),
    matching: find.byType(CustomPaint),
  );
  final paint = tester.widget<CustomPaint>(finder.first);
  final size = tester.getSize(finder.first);
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, size);
  return _Drawing(canvas.invocations);
}

Rect _union(List<Rect> rects) =>
    rects.reduce((value, rect) => value.expandToInclude(rect));

void main() {
  final light = GainerColors.light;

  testWidgets('liest „1.264 von 2.400 Kilokalorien“, die Grafik schweigt', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const GainerScale(
        progress: 0.527,
        endLabel: '2.400 Ziel',
        semanticsLabel: '1.264 von 2.400 Kilokalorien',
      ),
    );
    expect(find.bySemanticsLabel('1.264 von 2.400 Kilokalorien'), findsOne);
    expect(find.bySemanticsLabel(RegExp('Ziel')), findsNothing);
    expect(find.text('2.400 Ziel'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    semantics.dispose();
  });

  group('Zeiger überragt die Spur um mindestens 4 pt', () {
    for (final (emphasis, track, needle) in [
      (GainerScaleEmphasis.lead, 8.0, 16.0),
      (GainerScaleEmphasis.secondary, 4.0, 12.0),
      (GainerScaleEmphasis.segmented, 4.0, 12.0),
      (GainerScaleEmphasis.macro, 6.0, 14.0),
    ]) {
      testWidgets(emphasis.name, (tester) async {
        await _pump(
          tester,
          GainerScale(
            progress: 0.5,
            emphasis: emphasis,
            fill: emphasis == GainerScaleEmphasis.macro ? light.protein : null,
            segments: emphasis == GainerScaleEmphasis.segmented ? 6 : null,
            semanticsLabel: 'Hälfte',
          ),
        );
        final drawing = _draw(tester);
        final spur = _union(drawing.filled(light.track));
        final zeiger = drawing.filled(light.needle).single;
        expect(spur.height, track);
        expect(zeiger.width, 2);
        expect(zeiger.height, needle);
        expect(spur.top - zeiger.top, greaterThanOrEqualTo(4));
        expect(zeiger.bottom - spur.bottom, greaterThanOrEqualTo(4));
        expect(zeiger.center.dx, moreOrLessEquals(_width / 2, epsilon: 1));
      });
    }
  });

  testWidgets(
    'Leitskala: Signal mit Tintenkontur, Teilstriche unter der Spur',
    (tester) async {
      await _pump(
        tester,
        const GainerScale(progress: 0.527, semanticsLabel: '52,7 Prozent'),
      );
      final drawing = _draw(tester);
      final spur = _union(drawing.filled(light.track));
      final fill = drawing.filled(light.signal).single;
      expect(fill.left, spur.left);
      expect(fill.right, moreOrLessEquals(_width * 0.527, epsilon: 0.5));
      // Hell: 1-px-Kontur in `signalEdge` um die Füllung.
      final contour = drawing.stroked(light.signalEdge).single;
      expect(contour.inflate(0.5), fill);
      // Teilstriche 1 × 5 in `control` bei 0, 25, 50, 75 und 100 %, 2 pt unter
      // der Spur, nie in ihr.
      final ticks = drawing.filled(light.control);
      expect(ticks, hasLength(5));
      for (final (index, tick) in ticks.indexed) {
        expect(tick.size, const Size(1, 5));
        expect(tick.top, spur.bottom + 2);
        expect(
          tick.center.dx,
          moreOrLessEquals(_width * index / 4, epsilon: 0.6),
        );
      }
    },
  );

  testWidgets('dunkel ohne sichtbare Kontur, HC mit Kontur in Weiß', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerScale(progress: 0.5, semanticsLabel: 'Hälfte'),
      brightness: Brightness.dark,
    );
    final dark = GainerColors.dark;
    expect(_draw(tester).stroked(dark.signalEdge), isEmpty);
    await _pump(
      tester,
      const GainerScale(progress: 0.5, semanticsLabel: 'Hälfte'),
      brightness: Brightness.dark,
      highContrast: true,
    );
    final contrast = GainerColors.darkHighContrast;
    expect(_draw(tester).stroked(contrast.signalEdge), hasLength(1));
  });

  testWidgets('Nebenskala: Füllung `macro`, keine Teilstriche, keine Kontur', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerScale(
        progress: 0.4,
        emphasis: GainerScaleEmphasis.secondary,
        semanticsLabel: 'Protein',
      ),
    );
    final drawing = _draw(tester);
    expect(drawing.filled(light.macro), hasLength(1));
    expect(drawing.filled(light.signal), isEmpty);
    expect(drawing.filled(light.control), isEmpty);
    expect(drawing.stroked(light.signalEdge), isEmpty);
  });

  for (final emphasis in [
    GainerScaleEmphasis.lead,
    GainerScaleEmphasis.secondary,
  ]) {
    testWidgets('über Ziel (${emphasis.name}): Warnfüllung, Kerbe, Zeiger am '
        'Ende', (tester) async {
      await _pump(
        tester,
        GainerScale(
          progress: 1.13,
          emphasis: emphasis,
          semanticsLabel: 'über Ziel',
        ),
      );
      final drawing = _draw(tester);
      final spur = _union(drawing.filled(light.track));
      final fill = drawing.filled(light.warning).single;
      final zeiger = drawing.filled(light.needle).single;
      expect(drawing.filled(light.signal), isEmpty);
      expect(drawing.stroked(light.signalEdge), isEmpty);
      expect(fill.left, spur.left);
      // Die Spur ragt 4 pt über Füllung und Zeiger hinaus.
      expect(spur.right - fill.right, 4);
      expect(zeiger.right, fill.right);
    });
  }

  testWidgets('Segmentskala: 6 Zellen mit 2 pt Lücke, Signal bis zum Zeiger', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerScale(
        progress: 0.5,
        emphasis: GainerScaleEmphasis.segmented,
        segments: 6,
        semanticsLabel: '1:30 von 3:00',
      ),
    );
    final drawing = _draw(tester);
    final cells = drawing.filled(light.track);
    expect(cells, hasLength(6));
    for (var i = 1; i < cells.length; i++) {
      expect(cells[i].left - cells[i - 1].right, moreOrLessEquals(2));
    }
    expect(cells.first.left, 0);
    expect(cells.last.right, moreOrLessEquals(_width));
    final fills = drawing.filled(light.signal);
    expect(fills, hasLength(3));
    expect(fills.last.right, moreOrLessEquals(cells[2].right));
    expect(drawing.filled(light.control), isEmpty);
  });

  group('Signal-Markierung', () {
    for (final (name, scale, marked) in [
      ('Leitskala', const GainerScale(progress: 0.3, semanticsLabel: 'x'), 1),
      (
        'Leitskala bei 0',
        const GainerScale(progress: 0, semanticsLabel: 'x'),
        1,
      ),
      (
        'Segmentskala',
        const GainerScale(
          progress: 0.3,
          emphasis: GainerScaleEmphasis.segmented,
          segments: 6,
          semanticsLabel: 'x',
        ),
        1,
      ),
      (
        'Nebenskala',
        const GainerScale(
          progress: 0.3,
          emphasis: GainerScaleEmphasis.secondary,
          semanticsLabel: 'x',
        ),
        0,
      ),
      ('über Ziel', const GainerScale(progress: 1.2, semanticsLabel: 'x'), 0),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, scale);
        final surfaces = tester.widgetList<GainerSignalSurface>(
          find.byType(GainerSignalSurface),
        );
        expect(surfaces, hasLength(marked));
        for (final surface in surfaces) {
          expect(surface.kind, GainerSignalKind.progress);
        }
      });
    }
  });

  group('Bewegung', () {
    double needleX(WidgetTester tester) =>
        _draw(tester).filled(GainerColors.light.needle).single.center.dx;

    testWidgets('Zeiger folgt mit kritisch gedämpfter Feder', (tester) async {
      await _pump(
        tester,
        const GainerScale(progress: 0.2, semanticsLabel: 'x'),
      );
      expect(needleX(tester), moreOrLessEquals(_width * 0.2, epsilon: 1));
      await _pump(
        tester,
        const GainerScale(progress: 0.8, semanticsLabel: 'x'),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 60));
      final between = needleX(tester);
      expect(between, greaterThan(_width * 0.2 + 1));
      expect(between, lessThan(_width * 0.8 - 1));
      // Ohne Nachschwingen: nie über das Ziel hinaus, nach etwa 300 ms da.
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(needleX(tester), lessThanOrEqualTo(_width * 0.8 + 0.5));
      }
      expect(needleX(tester), moreOrLessEquals(_width * 0.8, epsilon: 1));
      await tester.pumpAndSettle();
    });

    testWidgets('einmal von 0 in 450 ms', (tester) async {
      await _pump(
        tester,
        const GainerScale(
          progress: 0.6,
          semanticsLabel: 'x',
          animateFromZero: true,
        ),
        settle: false,
      );
      expect(needleX(tester), lessThan(2));
      await tester.pump(const Duration(milliseconds: 225));
      expect(needleX(tester), inExclusiveRange(2, _width * 0.6));
      await tester.pump(const Duration(milliseconds: 226));
      expect(needleX(tester), moreOrLessEquals(_width * 0.6, epsilon: 1));
    });

    testWidgets('bei reduzierter Bewegung sofort', (tester) async {
      await _pump(
        tester,
        const GainerScale(
          progress: 0.6,
          semanticsLabel: 'x',
          animateFromZero: true,
        ),
        disableAnimations: true,
        settle: false,
      );
      expect(needleX(tester), moreOrLessEquals(_width * 0.6, epsilon: 1));
      await _pump(
        tester,
        const GainerScale(progress: 0.1, semanticsLabel: 'x'),
        disableAnimations: true,
        settle: false,
      );
      await tester.pump();
      expect(needleX(tester), moreOrLessEquals(_width * 0.1, epsilon: 1));
    });
  });

  group('Makroskala (R5 D.2)', () {
    testWidgets('Füllung in der Makrofarbe, Spur 6 pt mit Radius 1', (
      tester,
    ) async {
      await _pump(
        tester,
        GainerScale(
          progress: 0.64,
          emphasis: GainerScaleEmphasis.macro,
          fill: light.carbohydrate,
          semanticsLabel: '',
        ),
      );
      final drawing = _draw(tester);
      final fill = drawing.filled(light.carbohydrate).single;
      expect(fill.width, moreOrLessEquals(_width * 0.64, epsilon: 1));
      expect(fill.height, 6);
      expect(drawing.filled(light.signal), isEmpty);
      expect(drawing.shaded(), isEmpty);
      // Keine Signalfläche: Makros sind Domänenfarben.
      expect(find.byType(GainerSignalSurface), findsNothing);
    });

    testWidgets('über Ziel: Warnung mit Kerbe', (tester) async {
      await _pump(
        tester,
        GainerScale(
          progress: 1.1,
          emphasis: GainerScaleEmphasis.macro,
          fill: light.fat,
          semanticsLabel: '',
        ),
      );
      final drawing = _draw(tester);
      expect(drawing.filled(light.fat), isEmpty);
      final warning = drawing.filled(light.warning).single;
      expect(warning.right, moreOrLessEquals(_width - GainerScale.notch));
    });
  });

  group('Verlauf (R5 D.8)', () {
    for (final (label, world, brightness, hc, emphasis, shaded) in [
      (
        'Pausenbalken Mitternacht dunkel',
        GainerColorWorlds.mitternacht,
        Brightness.dark,
        false,
        GainerScaleEmphasis.segmented,
        true,
      ),
      (
        'Pausenbalken Mitternacht dunkel HC',
        GainerColorWorlds.mitternacht,
        Brightness.dark,
        true,
        GainerScaleEmphasis.segmented,
        false,
      ),
      (
        'Pausenbalken Graphit dunkel',
        GainerColorWorlds.signal,
        Brightness.dark,
        false,
        GainerScaleEmphasis.segmented,
        false,
      ),
      (
        'Leitskala Mitternacht dunkel bleibt einfarbig',
        GainerColorWorlds.mitternacht,
        Brightness.dark,
        false,
        GainerScaleEmphasis.lead,
        false,
      ),
    ]) {
      testWidgets(label, (tester) async {
        await _pump(
          tester,
          GainerScale(
            progress: 0.5,
            emphasis: emphasis,
            segments: emphasis == GainerScaleEmphasis.segmented ? 6 : null,
            semanticsLabel: 'Pause',
          ),
          world: world,
          brightness: brightness,
          highContrast: hc,
        );
        final drawing = _draw(tester);
        if (shaded) {
          expect(drawing.shaded(), isNotEmpty);
        } else {
          expect(drawing.shaded(), isEmpty);
        }
      });
    }

    testWidgets('über Ziel ohne Verlauf', (tester) async {
      await _pump(
        tester,
        const GainerScale(
          progress: 1.2,
          emphasis: GainerScaleEmphasis.segmented,
          segments: 6,
          semanticsLabel: 'Pause',
        ),
        world: GainerColorWorlds.mitternacht,
        brightness: Brightness.dark,
      );
      expect(_draw(tester).shaded(), isEmpty);
    });
  });

  testWidgets('shouldRepaint vergleicht alle Felder', (tester) async {
    await _pump(tester, const GainerScale(progress: 0.3, semanticsLabel: 'x'));
    final first = tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(GainerScale),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    expect(first.shouldRepaint(first), isFalse);
    await _pump(
      tester,
      const GainerScale(progress: 0.3, semanticsLabel: 'x'),
      brightness: Brightness.dark,
    );
    final second = tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(GainerScale),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    expect(second.shouldRepaint(first), isTrue);
  });
}
