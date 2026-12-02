import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/check_in_scale.dart';

/// Breite der Skala auf einem 393-pt-iPhone: Seite 16 + Panel 16 je Seite.
const _width = 329.0;

Future<void> _pump(
  WidgetTester tester, {
  double? value,
  double? reference,
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.forBrightness(Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(393, 852),
          disableAnimations: reduceMotion,
        ),
        child: Center(
          child: SizedBox(
            width: _width,
            child: CheckInScale(value: value, reference: reference),
          ),
        ),
      ),
    ),
  );
}

double _needleCenter(WidgetTester tester) => tester
    .getCenter(find.byKey(const ValueKey('body-checkin-scale-needle')))
    .dx;

double _scaleLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('body-checkin-scale'))).dx;

void main() {
  group('Lage auf der Skala', () {
    test('ohne Eingabe und Vorwert keine Skala', () {
      expect(checkInScaleLayout(width: _width), isNull);
      expect(checkInScaleLayout(width: _width, value: 0), isNull);
      expect(checkInScaleLayout(width: _width, value: double.nan), isNull);
    });

    test('nur der Vorwert: Dreieck in der Mitte, kein Zeiger', () {
      final layout = checkInScaleLayout(width: _width, reference: 82.5)!;
      expect(layout.center, 82.5);
      expect(layout.markerX, _width / 2);
      expect(layout.needleX, isNull);
      expect(layout.edge, 0);
    });

    test('nur die Eingabe: Zeiger in der Mitte, kein Dreieck', () {
      final layout = checkInScaleLayout(width: _width, value: 81)!;
      expect(layout.center, 81);
      expect(layout.needleX, _width / 2);
      expect(layout.markerX, isNull);
    });

    test('beide Werte: Mitte zwischen beiden, 9 pt je 0,1 kg', () {
      final layout = checkInScaleLayout(
        width: _width,
        value: 82.4,
        reference: 82.5,
      )!;
      expect(layout.center, closeTo(82.45, 1e-9));
      // Der Vorwert liegt 0,1 kg rechts der Eingabe: 9 pt.
      expect(layout.markerX! - layout.needleX!, closeTo(9, 1e-9));
      expect(layout.needleX, closeTo(_width / 2 - 4.5, 1e-9));
      expect(layout.edge, 0);
    });

    test('Tippfehler 824 rechts außerhalb: Zeiger am rechten Rand', () {
      final layout = checkInScaleLayout(
        width: _width,
        value: 824,
        reference: 82.5,
      )!;
      expect(layout.edge, 1);
      expect(layout.needleX, _width - CheckInScale.edgeInset);
      // Der Vorwert bleibt in der Mitte und damit erkennbar.
      expect(layout.center, 82.5);
      expect(layout.markerX, _width / 2);
    });

    test('Tippfehler 8,24 links außerhalb: Zeiger am linken Rand', () {
      final layout = checkInScaleLayout(
        width: _width,
        value: 8.24,
        reference: 82.5,
      )!;
      expect(layout.edge, -1);
      expect(layout.needleX, CheckInScale.edgeInset);
    });

    test('der Ausschnitt folgt der Breite (320-pt-iPhone schmaler)', () {
      // 2,5 kg passen auf 329 pt (281 pt nutzbar), nicht auf 256 pt.
      expect(
        checkInScaleLayout(width: _width, value: 85, reference: 82.5)!.edge,
        0,
      );
      expect(
        checkInScaleLayout(width: 256, value: 85, reference: 82.5)!.edge,
        1,
      );
    });
  });

  group('Waagen-Skala', () {
    testWidgets('ohne Werte nimmt sie keinen Platz ein', (tester) async {
      await _pump(tester);
      expect(find.byKey(const ValueKey('body-checkin-scale')), findsNothing);
    });

    testWidgets('Zeiger auf der Eingabe, Dreieck auf dem Vorwert', (
      tester,
    ) async {
      await _pump(tester, value: 82.4, reference: 82.5);

      final left = _scaleLeft(tester);
      final marker = tester.getCenter(
        find.byKey(const ValueKey('body-checkin-scale-marker')),
      );
      expect(_needleCenter(tester) - left, closeTo(_width / 2 - 4.5, 0.01));
      expect(marker.dx - left, closeTo(_width / 2 + 4.5, 0.01));
      // Der Zeiger überragt die 14-pt-Hauptstriche um 8 pt.
      expect(
        tester
            .getSize(find.byKey(const ValueKey('body-checkin-scale-needle')))
            .height,
        GainerSizes.scaleNeedleHeight,
      );
      expect(
        find.byKey(const ValueKey('body-checkin-scale-arrow')),
        findsNothing,
      );
    });

    testWidgets('außerhalb steht der Zeiger am Rand mit Pfeil nach außen', (
      tester,
    ) async {
      await _pump(tester, value: 824, reference: 82.5);

      final arrow = find.byKey(const ValueKey('body-checkin-scale-arrow'));
      expect(arrow, findsOneWidget);
      final needle = _needleCenter(tester);
      // Spiegelung des Pfeils: 1 zeigt nach rechts, −1 nach links.
      double direction() => tester
          .widget<Transform>(
            find.descendant(of: arrow, matching: find.byType(Transform)),
          )
          .transform
          .storage[0];
      // Rechts außerhalb: der Pfeil steht rechts neben dem Zeiger.
      expect(tester.getCenter(arrow).dx, greaterThan(needle));
      expect(direction(), 1);

      await _pump(tester, value: 8.24, reference: 82.5);
      await tester.pumpAndSettle();
      expect(tester.getCenter(arrow).dx, lessThan(_needleCenter(tester)));
      expect(direction(), -1);
    });

    testWidgets('kein Signal und keine Semantik: wiederholt nur das Feld', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, value: 82.4, reference: 82.5);

      expect(find.byType(GainerSignalSurface), findsNothing);
      expect(
        find.ancestor(
          of: find.byType(CustomPaint).last,
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      // Nichts aus der Skala landet im Semantikbaum (keine Zahlen „82“).
      expect(find.bySemanticsLabel(RegExp(r'\d')), findsNothing);
      handle.dispose();
    });

    testWidgets('der Zeiger gleitet mit der Feder zum neuen Wert', (
      tester,
    ) async {
      await _pump(tester, value: 82.4, reference: 82.5);
      final before = _needleCenter(tester);

      await _pump(tester, value: 82.0, reference: 82.5);
      await tester.pump(const Duration(milliseconds: 40));
      final during = _needleCenter(tester);
      await tester.pumpAndSettle();
      final after = _needleCenter(tester);

      expect(after, lessThan(before));
      // Unterwegs zwischen altem und neuem Wert, ohne Überschwingen.
      expect(during, lessThan(before));
      expect(during, greaterThan(after));
    });

    testWidgets('mit „Bewegung reduzieren“ springt der Zeiger', (tester) async {
      await _pump(tester, value: 82.4, reference: 82.5, reduceMotion: true);
      await _pump(tester, value: 82.0, reference: 82.5, reduceMotion: true);
      await tester.pump();
      final now = _needleCenter(tester);
      await tester.pumpAndSettle();
      expect(_needleCenter(tester), now);
    });
  });
}
