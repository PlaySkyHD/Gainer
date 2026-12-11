import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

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

    Future<void> pumpBar(WidgetTester tester, {int? bpm}) async {
      await tester.pumpWidget(
        inPalette(
          SizedBox(
            width: width,
            child: CardioZoneBar(zone: zone, bpm: bpm),
          ),
          brightness: Brightness.light,
          highContrast: false,
        ),
      );
    }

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
