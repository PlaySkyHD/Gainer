import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../core/theme/palette_cases.dart';
import '../training/contrast_test_support.dart';

/// Zonenbalken im Cardio-Live (R5 E #10): Spur über Zielbereich ± 20 bpm,
/// Zielband in Signalfarbe (Council R4 N3; hell und HC mit Tintenkontur),
/// Zeiger am Puls (am Rand mit Pfeil, wenn der Puls die Spur verlässt),
/// Grenzen als Beschriftung an den Bandkanten.
void main() {
  const zone = CardioTargetZone(lowBpm: 120, highBpm: 140);

  group('Geometrie', () {
    test('Spur reicht 20 bpm über das Band hinaus, das Band liegt mittig', () {
      final geometry = CardioZoneBarGeometry.of(zone, bpm: 132);

      expect(geometry.minBpm, 100);
      expect(geometry.maxBpm, 160);
      expect(geometry.bandStart, closeTo(1 / 3, 1e-9));
      expect(geometry.bandEnd, closeTo(2 / 3, 1e-9));
      expect(geometry.needle, closeTo(32 / 60, 1e-9));
      expect(geometry.overflow, CardioZoneOverflow.none);
    });

    test('über und unter dem Band, aber auf der Spur: Zeiger ohne Pfeil', () {
      final high = CardioZoneBarGeometry.of(zone, bpm: 152);
      expect(high.needle, closeTo(52 / 60, 1e-9));
      expect(high.overflow, CardioZoneOverflow.none);

      final low = CardioZoneBarGeometry.of(zone, bpm: 110);
      expect(low.needle, closeTo(10 / 60, 1e-9));
      expect(low.overflow, CardioZoneOverflow.none);

      // Genau am Spurende noch auf der Spur.
      expect(
        CardioZoneBarGeometry.of(zone, bpm: 100).overflow,
        CardioZoneOverflow.none,
      );
      expect(
        CardioZoneBarGeometry.of(zone, bpm: 160).overflow,
        CardioZoneOverflow.none,
      );
    });

    test('jenseits der Spur steht der Zeiger am Rand mit Pfeil', () {
      final below = CardioZoneBarGeometry.of(zone, bpm: 95);
      expect(below.needle, 0);
      expect(below.overflow, CardioZoneOverflow.below);

      final above = CardioZoneBarGeometry.of(zone, bpm: 175);
      expect(above.needle, 1);
      expect(above.overflow, CardioZoneOverflow.above);
    });

    test('ohne Puls kein Zeiger', () {
      final geometry = CardioZoneBarGeometry.of(zone);
      expect(geometry.needle, isNull);
      expect(geometry.overflow, CardioZoneOverflow.none);
    });
  });

  group('Beschriftung an den Bandkanten', () {
    test('mittig unter den Kanten, wenn Platz ist', () {
      final offsets = cardioZoneLabelOffsets(
        width: 300,
        bandStart: 1 / 3,
        bandEnd: 2 / 3,
        lowWidth: 20,
        highWidth: 24,
      );
      expect(offsets.low, closeTo(90, 1e-9));
      expect(offsets.high, closeTo(188, 1e-9));
    });

    test('ein schmales Band schiebt die Zahlen auseinander statt sie zu '
        'überlagern', () {
      final offsets = cardioZoneLabelOffsets(
        width: 300,
        bandStart: 140 / 300,
        bandEnd: 160 / 300,
        lowWidth: 30,
        highWidth: 30,
      );
      expect(offsets.low + 30, lessThanOrEqualTo(offsets.high - 4 + 1e-9));
      // Um die Bandmitte verteilt.
      expect(offsets.low + 30, closeTo(148, 1e-9));
      expect(offsets.high, closeTo(152, 1e-9));
    });

    test('bleibt in der Breite', () {
      final offsets = cardioZoneLabelOffsets(
        width: 100,
        bandStart: 0.05,
        bandEnd: 0.95,
        lowWidth: 30,
        highWidth: 30,
      );
      expect(offsets.low, 0);
      expect(offsets.high, 70);
    });
  });

  group('Zeichnung', () {
    const width = 300.0;

    Future<void> pumpBar(
      WidgetTester tester, {
      int? bpm,
      Brightness brightness = Brightness.light,
      bool highContrast = false,
      GainerColorWorld world = GainerColorWorlds.standard,
    }) async {
      await tester.pumpWidget(
        inPalette(
          SizedBox(
            width: width,
            child: CardioZoneBar(zone: zone, bpm: bpm),
          ),
          brightness: brightness,
          highContrast: highContrast,
          world: world,
        ),
      );
    }

    testWidgets('Spur 8 pt, Band in Signalfarbe, Zeiger 2 × 16 am Puls', (
      tester,
    ) async {
      await pumpBar(tester, bpm: 132);
      final colors = _colors(tester);
      final drawing = _draw(tester);

      final track = drawing.filled(colors.track).single;
      expect(track.width, width);
      expect(track.height, 8);
      expect(track.top, 4);

      final band = drawing.filled(colors.signal).single;
      expect(band.left, closeTo(width / 3, 0.01));
      expect(band.right, closeTo(width * 2 / 3, 0.01));
      expect(band.top, track.top);
      expect(band.bottom, track.bottom);

      final needle = drawing.filled(colors.needle).single;
      expect(needle.size, const Size(2, 16));
      expect(needle.center.dx, closeTo(width * 32 / 60, 0.01));
      // 4 pt Überstand je Seite über die Spur.
      expect(track.top - needle.top, 4);
      expect(needle.bottom - track.bottom, 4);
      expect(drawing.paths, isEmpty);
      // Je 1 pt Aussparung in der Panelfarbe trennt den Zeiger vom Band.
      final cutout = drawing.filled(colors.surface).single;
      expect(cutout.width, needle.width + 2);
      expect(cutout.center.dx, closeTo(needle.center.dx, 0.01));
      expect(cutout.top, track.top);
      expect(cutout.bottom, track.bottom);
      // Hell trägt das Band wie jede Signalfläche die Tintenkontur.
      final edge = drawing.stroked(colors.signalEdge).single;
      expect(colors.signalEdge, isNot(colors.signal));
      expect(edge.left, greaterThanOrEqualTo(band.left));
      expect(edge.right, lessThanOrEqualTo(band.right));
      expect(edge.top, greaterThanOrEqualTo(track.top));
      expect(edge.bottom, lessThanOrEqualTo(track.bottom));
    });

    testWidgets('das Band ist eine Signalfläche', (tester) async {
      await pumpBar(tester, bpm: 132);

      final surface = find.ancestor(
        of: find.descendant(
          of: find.byType(CardioZoneBar),
          matching: find.byType(CustomPaint),
        ),
        matching: find.byType(GainerSignalSurface),
      );
      expect(surface, findsOneWidget);
      expect(
        tester.widget<GainerSignalSurface>(surface).kind,
        GainerSignalKind.progress,
      );
      // Die Grenzzahlen gehören nicht dazu.
      expect(
        find.ancestor(
          of: find.byKey(CardioZoneBar.lowLabelKey),
          matching: find.byType(GainerSignalSurface),
        ),
        findsNothing,
      );
    });

    testWidgets('ohne Puls nur Spur und Band', (tester) async {
      await pumpBar(tester);
      final colors = _colors(tester);
      final drawing = _draw(tester);

      expect(drawing.filled(colors.signal), hasLength(1));
      expect(drawing.filled(colors.needle), isEmpty);
      expect(drawing.paths, isEmpty);
    });

    for (final (bpm, overflow) in [
      (95, CardioZoneOverflow.below),
      (175, CardioZoneOverflow.above),
    ]) {
      testWidgets('$bpm bpm: Zeiger am Rand mit Pfeil nach außen', (
        tester,
      ) async {
        await pumpBar(tester, bpm: bpm);
        final colors = _colors(tester);
        final drawing = _draw(tester);

        final needle = drawing.filled(colors.needle).single;
        final arrow = drawing.paths.single;
        expect(arrow.$2.color.toARGB32(), colors.needle.toARGB32());
        final bounds = arrow.$1.getBounds();
        if (overflow == CardioZoneOverflow.below) {
          expect(needle.left, 0);
          expect(bounds.left, greaterThan(needle.right));
        } else {
          expect(needle.right, width);
          expect(bounds.right, lessThan(needle.left));
        }
        // Der Pfeil ist 6 × 12, mittig auf der Spur, höher als sie und
        // kürzer als der Zeiger.
        expect(bounds.width, 6);
        expect(bounds.height, 12);
        expect(bounds.center.dy, 8);
      });
    }

    testWidgets('Grenzen „120“ und „140“ mittig unter den Bandkanten', (
      tester,
    ) async {
      await pumpBar(tester, bpm: 132);

      final low = find.byKey(CardioZoneBar.lowLabelKey);
      final high = find.byKey(CardioZoneBar.highLabelKey);
      expect(tester.widget<Text>(low).data, '120');
      expect(tester.widget<Text>(high).data, '140');
      final bar = tester.getRect(find.byType(CardioZoneBar));
      expect(tester.getCenter(low).dx - bar.left, closeTo(width / 3, 0.5));
      expect(tester.getCenter(high).dx - bar.left, closeTo(width * 2 / 3, 0.5));
      final track = tester.getRect(
        find.descendant(
          of: find.byType(CardioZoneBar),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(tester.getRect(low).top, greaterThanOrEqualTo(track.bottom));
      expect(
        tester.widget<Text>(low).style?.fontFamily,
        GainerTypography.scaleLabel.fontFamily,
      );
    });

    testWidgets('die Grafik schweigt für VoiceOver', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBar(tester, bpm: 132);

      expect(
        find.ancestor(
          of: find.byKey(CardioZoneBar.lowLabelKey),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      expect(find.bySemanticsLabel('120'), findsNothing);
      expect(find.bySemanticsLabel('140'), findsNothing);
      semantics.dispose();
    });

    testWidgets('Mitternacht dunkel: Band in Mint, ohne Kontur und Verlauf', (
      tester,
    ) async {
      await pumpBar(
        tester,
        bpm: 132,
        brightness: Brightness.dark,
        world: GainerColorWorlds.mitternacht,
      );
      final colors = _colors(tester);
      final drawing = _draw(tester);

      expect(colors.track, const Color(0xFF1E2A40));
      expect(drawing.filled(colors.track), hasLength(1));
      expect(drawing.filled(colors.signal), hasLength(1));
      expect(drawing.filled(colors.secondaryText), isEmpty);
      // Dunkel ist die Kontur gleich dem Signal und entfällt; der Verlauf
      // gehört nur Kalorienbogen und Pausenbalken (R5 D.8).
      expect(drawing.stroked(colors.signalEdge), isEmpty);
      expect(drawing.shaded(), isEmpty);
    });
  });

  test('Band und Zeiger halten 3:1 in allen Welten und Paletten', () {
    for (final (world, palette) in allPaletteCases()) {
      final c = palette.colors;
      final reason = '${world.id} $palette';
      // Das Band grenzt sich gegen die Spur ab: dunkel mit dem Signal
      // selbst, hell und HC mit seiner Tintenkontur; der Zeiger mit seinem
      // Überstand gegen die Fläche und auf der Spur.
      final band = c.signalEdge == c.signal
          ? contrastRatio(c.signal, c.track)
          : contrastRatio(c.signalEdge, c.track);
      expect(band, greaterThanOrEqualTo(3), reason: reason);
      expect(
        contrastRatio(c.needle, c.surface),
        greaterThanOrEqualTo(3),
        reason: reason,
      );
      expect(
        contrastRatio(c.needle, c.track),
        greaterThanOrEqualTo(3),
        reason: reason,
      );
    }
  });
}

GainerColors _colors(WidgetTester tester) =>
    GainerDesign.colorsOf(tester.element(find.byType(CardioZoneBar)));

/// Zeichenbefehle des Balkens, aufgezeichnet auf einer Prüf-Leinwand.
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
          paint.shader == null &&
          paint.color.toARGB32() == color.toARGB32())
        rect,
  ];

  /// Konturen (Strich statt Fläche) in [color].
  List<Rect> stroked(Color color) => [
    for (final (rect, paint) in _shapes())
      if (paint.style == PaintingStyle.stroke &&
          paint.color.toARGB32() == color.toARGB32())
        rect,
  ];

  /// Flächen mit Verlauf (Shader statt Farbe).
  List<Rect> shaded() => [
    for (final (rect, paint) in _shapes())
      if (paint.shader != null) rect,
  ];

  /// Gezeichnete Pfade (der Pfeil).
  List<(Path, Paint)> get paths => [
    for (final call in invocations)
      if (call.invocation.memberName == #drawPath)
        (
          call.invocation.positionalArguments[0] as Path,
          call.invocation.positionalArguments[1] as Paint,
        ),
  ];
}

_Drawing _draw(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(CardioZoneBar),
    matching: find.byType(CustomPaint),
  );
  final paint = tester.widget<CustomPaint>(finder.first);
  final size = tester.getSize(finder.first);
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, size);
  return _Drawing(canvas.invocations);
}
