import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'display_harness.dart';

/// Kalorienbogen (R5 D.1): 270°, unten offen, mit „kcal übrig“ in der Mitte.
void main() {
  const centre = Offset(96, 96);
  const start = 135 * math.pi / 180;
  const sweep = 270 * math.pi / 180;

  /// Zeichenbefehle des Bogens auf einer Prüf-Leinwand.
  List<RecordedInvocation> draw(WidgetTester tester) {
    final finder = find.descendant(
      of: find.byType(GainerCalorieArc),
      matching: find.byType(CustomPaint),
    );
    final paint = tester.widget<CustomPaint>(finder.first);
    final canvas = TestRecordingCanvas();
    paint.painter!.paint(canvas, tester.getSize(finder.first));
    return canvas.invocations;
  }

  Iterable<(Rect, double, double, Paint)> arcs(
    List<RecordedInvocation> calls,
  ) sync* {
    for (final call in calls) {
      if (call.invocation.memberName != #drawArc) continue;
      final args = call.invocation.positionalArguments;
      yield (
        args[0] as Rect,
        args[1] as double,
        args[2] as double,
        args[4] as Paint,
      );
    }
  }

  Iterable<(Offset, Offset, Paint)> lines(
    List<RecordedInvocation> calls,
  ) sync* {
    for (final call in calls) {
      if (call.invocation.memberName != #drawLine) continue;
      final args = call.invocation.positionalArguments;
      yield (args[0] as Offset, args[1] as Offset, args[2] as Paint);
    }
  }

  Future<void> pumpArc(
    WidgetTester tester,
    double progress, {
    GainerColorWorld world = GainerColorWorlds.standard,
    Brightness brightness = Brightness.light,
    bool highContrast = false,
  }) async {
    await tester.pumpWidget(
      displayHarness(
        world: world,
        brightness: brightness,
        highContrast: highContrast,
        child: Align(
          alignment: Alignment.topLeft,
          child: GainerCalorieArc(
            progress: progress,
            semanticsLabel: '1.264 von 2.400 Kilokalorien',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('feste Größe 192 × 172', (tester) async {
    await pumpArc(tester, 0.5);
    expect(tester.getSize(find.byType(GainerCalorieArc)), const Size(192, 172));
  });

  group('Zeiger überragt das Band um 4 pt', () {
    for (final progress in [0.0, 0.527, 1.0, 1.13]) {
      testWidgets('bei ${(progress * 100).toStringAsFixed(1)} %', (
        tester,
      ) async {
        await pumpArc(tester, progress);
        const colors = GainerColors.light;
        final needle = lines(draw(tester)).singleWhere(
          (line) =>
              line.$3.strokeWidth == 2 &&
              line.$3.color.toARGB32() == colors.needle.toARGB32(),
        );
        final (a, b, paint) = needle;
        expect(paint.strokeWidth, 2);
        final inner = math.min((a - centre).distance, (b - centre).distance);
        final outer = math.max((a - centre).distance, (b - centre).distance);
        expect(inner, lessThanOrEqualTo(76 - 4 + 0.01));
        expect(outer, greaterThanOrEqualTo(88 + 4 - 0.01));
        final angle = math.atan2(b.dy - centre.dy, b.dx - centre.dx);
        final shown = math.min(progress, 1.0);
        final expected = start + sweep * shown;
        expect(
          math.cos(angle),
          moreOrLessEquals(math.cos(expected), epsilon: 0.001),
        );
        expect(
          math.sin(angle),
          moreOrLessEquals(math.sin(expected), epsilon: 0.001),
        );
      });
    }
  });

  testWidgets('Spur 270° mit Band 12 pt, Füllung bis zum Wert', (tester) async {
    await pumpArc(tester, 0.527);
    const colors = GainerColors.light;
    final all = arcs(draw(tester)).toList();
    final track = all.firstWhere(
      (arc) => arc.$4.color.toARGB32() == colors.track.toARGB32(),
    );
    expect(track.$2, moreOrLessEquals(start));
    expect(track.$3, moreOrLessEquals(sweep));
    expect(track.$4.strokeWidth, 12);
    expect(track.$4.strokeCap, StrokeCap.butt);
    expect(track.$1, Rect.fromCircle(center: centre, radius: 82));
    final fill = all.firstWhere(
      (arc) => arc.$4.color.toARGB32() == colors.signal.toARGB32(),
    );
    expect(fill.$3, moreOrLessEquals(sweep * 0.527));
    // Teilstriche bei 0, 25, 50, 75 und 100 % in control.
    final ticks = lines(draw(tester))
        .where((line) => line.$3.color.toARGB32() == colors.control.toARGB32());
    expect(ticks, hasLength(5));
    for (final (a, b, _) in ticks) {
      final radii = [(a - centre).distance, (b - centre).distance]..sort();
      expect(radii.first, moreOrLessEquals(90, epsilon: 0.01));
      expect(radii.last, moreOrLessEquals(95, epsilon: 0.01));
    }
  });

  testWidgets('Kerbe nur über dem Ziel: Spur läuft 4 pt weiter, Füllung '
      'Warnung', (tester) async {
    const colors = GainerColors.light;
    await pumpArc(tester, 1.0);
    var track = arcs(
      draw(tester),
    ).firstWhere((arc) => arc.$4.color.toARGB32() == colors.track.toARGB32());
    expect(track.$3, moreOrLessEquals(sweep));

    await pumpArc(tester, 1.13);
    final all = arcs(draw(tester)).toList();
    track = all.firstWhere(
      (arc) => arc.$4.color.toARGB32() == colors.track.toARGB32(),
    );
    expect(track.$3, moreOrLessEquals(sweep + 4 / 82));
    final warning = all.firstWhere(
      (arc) => arc.$4.color.toARGB32() == colors.warning.toARGB32(),
    );
    expect(warning.$3, moreOrLessEquals(sweep));
    expect(warning.$4.shader, isNull);
    expect(find.byType(GainerSignalSurface), findsNothing);
  });

  testWidgets('unter dem Ziel eine Signalfläche (Fortschritt)', (tester) async {
    await pumpArc(tester, 0.5);
    final surface = tester.widget<GainerSignalSurface>(
      find.byType(GainerSignalSurface),
    );
    expect(surface.kind, GainerSignalKind.progress);
  });

  group('Verlauf nur bei style.gradient', () {
    for (final (label, world, brightness, hc, shaded) in [
      (
        'Mitternacht dunkel',
        GainerColorWorlds.mitternacht,
        Brightness.dark,
        false,
        true,
      ),
      (
        'Mitternacht dunkel HC',
        GainerColorWorlds.mitternacht,
        Brightness.dark,
        true,
        false,
      ),
      (
        'Mitternacht hell',
        GainerColorWorlds.mitternacht,
        Brightness.light,
        false,
        false,
      ),
      (
        'Graphit dunkel',
        GainerColorWorlds.signal,
        Brightness.dark,
        false,
        false,
      ),
    ]) {
      testWidgets(label, (tester) async {
        await pumpArc(
          tester,
          0.527,
          world: world,
          brightness: brightness,
          highContrast: hc,
        );
        final withShader = arcs(draw(tester))
            .where((arc) => arc.$4.shader != null);
        expect(withShader, shaded ? isNotEmpty : isEmpty);
      });
    }
  });

  testWidgets('hell: Füllung mit Tintenkontur an Innen- und Außenkante', (
    tester,
  ) async {
    await pumpArc(tester, 0.527);
    const colors = GainerColors.light;
    final edges = arcs(draw(tester)).where(
      (arc) =>
          arc.$4.style == PaintingStyle.stroke &&
          arc.$4.strokeWidth == 1 &&
          arc.$4.color.toARGB32() == colors.signalEdge.toARGB32(),
    );
    final radii = [for (final arc in edges) arc.$1.width / 2]..sort();
    expect(radii.first, lessThanOrEqualTo(76.5));
    expect(radii.last, greaterThanOrEqualTo(87.5));
  });

  testWidgets('dunkel ohne Kontur', (tester) async {
    await pumpArc(tester, 0.527, brightness: Brightness.dark);
    const colors = GainerColors.dark;
    final edges = arcs(draw(tester)).where(
      (arc) =>
          arc.$4.strokeWidth == 1 &&
          arc.$4.color.toARGB32() == colors.signalEdge.toARGB32(),
    );
    expect(edges, isEmpty);
  });

  testWidgets('Semantik: die Grafik liest nur ihr Label', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpArc(tester, 0.527);
    expect(
      find.bySemanticsLabel('1.264 von 2.400 Kilokalorien'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  group('Bewegung', () {
    double fillSweep(WidgetTester tester) {
      const colors = GainerColors.light;
      return arcs(draw(tester))
          .firstWhere(
            (arc) => arc.$4.color.toARGB32() == colors.signal.toARGB32(),
          )
          .$3;
    }

    testWidgets('einmal von 0 in 450 ms', (tester) async {
      await tester.pumpWidget(
        displayHarness(
          child: const Align(
            alignment: Alignment.topLeft,
            child: GainerCalorieArc(
              progress: 0.5,
              semanticsLabel: 'x',
              animateFromZero: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(fillSweep(tester), lessThan(sweep * 0.5));
      await tester.pump(const Duration(milliseconds: 400));
      expect(fillSweep(tester), moreOrLessEquals(sweep * 0.5, epsilon: 0.01));
    });

    testWidgets('bei reduzierter Bewegung sofort', (tester) async {
      await tester.pumpWidget(
        displayHarness(
          disableAnimations: true,
          child: const Align(
            alignment: Alignment.topLeft,
            child: GainerCalorieArc(
              progress: 0.5,
              semanticsLabel: 'x',
              animateFromZero: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fillSweep(tester), moreOrLessEquals(sweep * 0.5, epsilon: 0.001));
    });
  });

  group('Lage der Leitzahl im Bogen (echte Schriften)', () {
    setUpAll(loadGainerFonts);
    for (final width in [320.0, 393.0]) {
      for (final scale in [1.0, 1.29]) {
        for (final (rest, exceeded, word) in [
          ('1.136', false, 'kcal übrig'),
          ('9.999', false, 'kcal übrig'),
          ('120', true, 'über Ziel'),
        ]) {
          testWidgets('$rest auf $width pt bei $scale', (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(
              displayHarness(
                textScale: scale,
                padding: const EdgeInsets.all(32),
                child: SingleChildScrollView(
                  child: GainerNutritionSummary(
                    eaten: exceeded ? '2.520' : '1.264',
                    target: '2.400',
                    remaining: rest,
                    exceeded: exceeded,
                    progress: exceeded ? 1.05 : 0.527,
                    centreKey: const ValueKey('centre'),
                    macros: const [],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final arc = tester.getTopLeft(find.byType(GainerCalorieArc));
            final m = arc + centre;
            final number = tester.getRect(find.byKey(const ValueKey('centre')));
            final below = tester.getRect(
              exceeded
                  ? find.widgetWithText(GainerWarningText, word)
                  : find.text(word),
            );
            for (final rect in [number, below]) {
              for (final corner in [
                rect.topLeft,
                rect.topRight,
                rect.bottomLeft,
                rect.bottomRight,
              ]) {
                expect(
                  (corner - m).distance,
                  lessThanOrEqualTo(72),
                  reason: '$corner zu weit von $m',
                );
              }
            }
            // Die Mitte der Zahl steht 8 pt über M.
            expect(number.center.dy, moreOrLessEquals(m.dy - 8, epsilon: 1));
            expect(below.top, greaterThanOrEqualTo(number.bottom + 3.5));
          });
        }
      }
    }
  });

  group('kompakte Geometrie für die Übersicht (Council R4 N5)', () {
    const compact = GainerCalorieArcGeometry.compact;
    const m = Offset(84, 84);

    Future<void> pumpCompact(WidgetTester tester, double progress) async {
      await tester.pumpWidget(
        displayHarness(
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerCalorieArc(
              progress: progress,
              geometry: compact,
              semanticsLabel: '1.264 von 2.400 Kilokalorien',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    test('168 × 144, Band 10 auf Radius 70 um (84, 84)', () {
      expect(compact.size, const Size(168, 144));
      expect(compact.centre, m);
      expect(compact.radius, 70);
      expect(compact.band, 10);
      expect(compact.innerRadius, 65);
      expect(GainerCalorieArcGeometry.regular.size, GainerCalorieArc.size);
      expect(GainerCalorieArcGeometry.regular.centre, GainerCalorieArc.centre);
    });

    testWidgets('feste Größe und Spur auf der kompakten Geometrie', (
      tester,
    ) async {
      await pumpCompact(tester, 0.527);
      expect(
        tester.getSize(find.byType(GainerCalorieArc)),
        const Size(168, 144),
      );
      const colors = GainerColors.light;
      final track = arcs(
        draw(tester),
      ).firstWhere((arc) => arc.$4.color.toARGB32() == colors.track.toARGB32());
      expect(track.$4.strokeWidth, 10);
      expect(track.$1, Rect.fromCircle(center: m, radius: 70));
      final ticks = lines(
        draw(tester),
      ).where((line) => line.$3.color.toARGB32() == colors.control.toARGB32());
      expect(ticks, hasLength(5));
      for (final (a, b, _) in ticks) {
        final radii = [(a - m).distance, (b - m).distance]..sort();
        expect(radii.first, moreOrLessEquals(77, epsilon: 0.01));
        expect(radii.last, moreOrLessEquals(82, epsilon: 0.01));
        // Alles bleibt in der Box.
        for (final point in [a, b]) {
          expect(point.dy, lessThanOrEqualTo(144));
          expect(point.dy, greaterThanOrEqualTo(0));
        }
      }
    });

    for (final progress in [0.0, 0.527, 1.0, 1.13]) {
      testWidgets('Zeiger überragt das Band um 4 pt bei $progress', (
        tester,
      ) async {
        await pumpCompact(tester, progress);
        const colors = GainerColors.light;
        final (a, b, _) = lines(draw(tester)).singleWhere(
          (line) =>
              line.$3.strokeWidth == 2 &&
              line.$3.color.toARGB32() == colors.needle.toARGB32(),
        );
        final radii = [(a - m).distance, (b - m).distance]..sort();
        expect(radii.first, lessThanOrEqualTo(65 - 4 + 0.01));
        expect(radii.last, greaterThanOrEqualTo(75 + 4 - 0.01));
      });
    }

    testWidgets('Kerbe über dem Ziel: 4 pt Bogenlänge auf Radius 70', (
      tester,
    ) async {
      await pumpCompact(tester, 1.13);
      const colors = GainerColors.light;
      final track = arcs(
        draw(tester),
      ).firstWhere((arc) => arc.$4.color.toARGB32() == colors.track.toARGB32());
      expect(track.$3, moreOrLessEquals(sweep + 4 / 70));
    });
  });
}
