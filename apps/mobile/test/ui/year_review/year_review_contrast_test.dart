import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

void main() {
  for (final surface in YearReviewSurface.values) {
    test('Text auf ${surface.name} ist lesbar', () {
      double ratio({required bool highContrast}) => contrastRatio(
        surface.foreground(highContrast: highContrast),
        surface.background,
      );

      expect(ratio(highContrast: false), greaterThanOrEqualTo(4.5));
      expect(ratio(highContrast: true), greaterThanOrEqualTo(7));
      if (surface.isDark) {
        // Limette trägt dort Tage und Tasten.
        expect(
          contrastRatio(GainerYearReviewColors.lime, surface.background),
          greaterThanOrEqualTo(7),
        );
      }
    });
  }
}
