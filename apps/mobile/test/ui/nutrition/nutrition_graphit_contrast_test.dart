// Kontraste der Flächen, die Essen in Graphit neu zusammensetzt (Spec 12.1,
// Punkt 1): Text ≥ 4,5:1, Grafik ≥ 3:1, in allen acht Paletten jeder Welt.
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../core/theme/color_math.dart';
import '../core/theme/palette_cases.dart';

void main() {
  for (final world in GainerColorWorlds.all) {
    for (final palette in paletteCases(world)) {
      final colors = palette.colors;
      final name = '${world.id}/${palette.name}';

      test('$name: gestrichelte Vorschlagskarte in `control` ≥ 3:1', () {
        // Die Karte liegt auf der Seite, ihre Kontur ist die einzige Kante.
        for (final ground in [colors.background, colors.surface]) {
          expect(
            contrast(colors.control, ground),
            greaterThanOrEqualTo(3),
            reason: name,
          );
        }
      });

      test('$name: Feldtasten (Schnellaktionen, „+“, Stück) lesbar', () {
        // Beschriftung und Symbol in Textfarbe auf dem Feld.
        expect(
          contrast(colors.primaryText, colors.elevatedSurface),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
        expect(
          contrast(colors.accent, colors.elevatedSurface),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      });

      test('$name: Signal-Werkzeugtaste „+“', () {
        // Tinten-Plus auf Signal; hell und in HC trägt die Taste ihre Kontur.
        expect(
          contrast(colors.onSignal, colors.signal),
          greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
          reason: name,
        );
        if (!palette.darkish || palette.highContrast) {
          expect(
            contrast(colors.signalEdge, colors.background),
            greaterThanOrEqualTo(3),
            reason: name,
          );
        }
      });

      test('$name: Balken der Durchschnittsseite (Spec 3.4)', () {
        final bar = toneAtContrast(
          [colors.surface, colors.primaryText],
          graphicContrast(highContrast: palette.highContrast),
          against: [colors.background, colors.surface],
        );
        expect(
          contrast(bar, colors.surface),
          greaterThanOrEqualTo(palette.highContrast ? 4.5 : 3),
          reason: name,
        );
        // Der aktuelle Balken in Textfarbe hebt sich von den übrigen ab.
        expect(
          contrast(colors.primaryText, bar),
          greaterThan(1.5),
          reason: name,
        );
      });
    }
  }
}
