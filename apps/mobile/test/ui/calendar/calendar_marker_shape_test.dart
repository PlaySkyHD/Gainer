import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_month_grid.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_view_model.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../training/contrast_test_support.dart';

/// Kalenderpunkte unterscheiden sich nicht nur durch die Farbe (WCAG 1.4.1):
/// Jede Markierung hat eine eigene Form, gleich in Raster und Legende.
void main() {
  /// Welche Gerätepixel eines Punkts gezeichnet sind (Form ohne Farbe).
  Future<List<bool>> inkOf(
    WidgetTester tester,
    CalendarMarker marker,
    Brightness brightness,
  ) async {
    late Color background;
    await tester.pumpWidget(
      inPalette(
        Builder(
          builder: (context) {
            background = GainerDesign.colorsOf(context).surface;
            return RepaintBoundary(
              child: ColoredBox(
                color: background,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: CalendarMarkerDot(marker: marker),
                ),
              ),
            );
          },
        ),
        brightness: brightness,
        highContrast: false,
      ),
    );
    final dot = find.byType(CalendarMarkerDot);
    final size = tester.getSize(dot);
    expect(size, const Size(6, 6), reason: 'Punkt bleibt 6 × 6 pt');
    final pixels = await pixelsOf(tester, dot);
    return [
      for (var y = 0.0; y < size.height; y += 1 / pixels.ratio)
        for (var x = 0.0; x < size.width; x += 1 / pixels.ratio)
          contrastRatio(pixels.at(x, y), background) > 1.5,
    ];
  }

  for (final brightness in Brightness.values) {
    testWidgets('jede Markierung hat eine eigene Form (${brightness.name})', (
      tester,
    ) async {
      final shapes = {
        for (final marker in CalendarMarker.values)
          marker: await inkOf(tester, marker, brightness),
      };
      final markers = CalendarMarker.values;
      for (var i = 0; i < markers.length; i++) {
        for (var j = i + 1; j < markers.length; j++) {
          final a = shapes[markers[i]]!;
          final b = shapes[markers[j]]!;
          var different = 0;
          for (var k = 0; k < a.length; k++) {
            if (a[k] != b[k]) different++;
          }
          // Mindestens ein Zehntel der Fläche unterscheidet sich.
          expect(
            different,
            greaterThanOrEqualTo(a.length ~/ 10),
            reason: '${markers[i].name} und ${markers[j].name}',
          );
        }
      }
    });
  }
}
