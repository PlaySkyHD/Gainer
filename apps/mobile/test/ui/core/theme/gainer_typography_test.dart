import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Schriftrollen aus Spec 4.2: Ziffern fester Breite und die abgeleitete
/// Einheit neben Anzeigen. Größen und Gewichte zeigen die Goldens.
void main() {
  test('value und timer haben Ziffern fester Breite', () {
    expect(
      GainerTypography.value.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(
      GainerTypography.timer.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  group('Einheit neben einer Anzeige', () {
    test('40 % der Zahl', () {
      final unit = GainerTypography.unit(GainerTypography.readoutHero);
      expect(unit.fontSize, closeTo(25.6, 1e-9));
      expect(
        GainerTypography.unit(GainerTypography.readoutXL).fontSize,
        closeTo(17.6, 1e-9),
      );
    });

    test('mindestens 11 pt', () {
      expect(GainerTypography.unit(GainerTypography.readoutM).fontSize, 11);
      expect(GainerTypography.unit(GainerTypography.readoutS).fontSize, 11);
    });
  });
}
