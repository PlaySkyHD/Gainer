import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_progress_charts.dart';

import '../training/contrast_test_support.dart';
import '../training/training_test_support.dart';

/// Diagrammlinien der Cardio-Statistik: Lücken in den Daten bleiben offen,
/// ein einzelner Wert dazwischen geht nicht verloren.
void main() {
  group('Diagrammlinien', () {
    const width = 200.0;
    const height = 100.0;

    Future<Pixels> paintSeries(WidgetTester tester, ChartSeries series) async {
      const colors = GainerColors.light;
      await tester.pumpWidget(
        trainingTestApp(
          home: Center(
            child: RepaintBoundary(
              child: ColoredBox(
                color: colors.surface,
                child: SizedBox(
                  key: const ValueKey('chart'),
                  width: width,
                  child: CardioLineChart(
                    height: height,
                    series: [series],
                    gridColor: colors.surface,
                    labelStyle: GainerTypography.caption,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return pixelsOf(tester, find.byKey(const ValueKey('chart')));
    }

    /// Mitte der Zeichenfläche: links 6, rechts 6, oben und unten 8 pt.
    double xAt(double x) => 6 + (width - 12) * x;

    testWidgets('einzelner Punkt zwischen Lücken bleibt sichtbar', (
      tester,
    ) async {
      final line = GainerColors.light.primaryText;
      final pixels = await paintSeries(
        tester,
        ChartSeries(
          points: const [
            ChartPoint(0, 5),
            ChartPoint(0.5, 5),
            ChartPoint(1, 5),
          ],
          color: line,
          maxGap: 0.2,
        ),
      );
      const y = height / 2;
      expect(pixels.at(xAt(0), y), line);
      expect(pixels.at(xAt(0.5), y), line);
      // Zwischen den Punkten ist die Linie offen.
      expect(pixels.at(xAt(0.25), y), GainerColors.light.surface);
    });
  });
}
