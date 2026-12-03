import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Schriftrollen aus Spec 4.2: Alte Namen behalten Größe und Gewicht, nur die
/// Familie wechselt auf Geist; neue Rollen tragen Zeilenhöhe und Laufweite.
void main() {
  test('Familien heißen wie in der pubspec', () {
    expect(GainerFonts.sans, 'Geist');
    expect(GainerFonts.mono, 'GeistMono');
  });

  group('alte Rollen: gleiche Größe und gleiches Gewicht', () {
    for (final (name, style, size, weight, family) in [
      (
        'largeTitle',
        GainerTypography.largeTitle,
        34.0,
        FontWeight.w700,
        'Geist',
      ),
      ('title', GainerTypography.title, 17.0, FontWeight.w600, 'Geist'),
      ('cardTitle', GainerTypography.cardTitle, 17.0, FontWeight.w600, 'Geist'),
      ('body', GainerTypography.body, 17.0, FontWeight.w400, 'Geist'),
      ('value', GainerTypography.value, 17.0, FontWeight.w400, 'Geist'),
      ('label', GainerTypography.label, 13.0, FontWeight.w400, 'Geist'),
      ('caption', GainerTypography.caption, 12.0, FontWeight.w400, 'Geist'),
      ('timer', GainerTypography.timer, 17.0, FontWeight.w600, 'GeistMono'),
    ]) {
      test(name, () {
        expect(style.fontSize, size);
        expect(style.fontWeight, weight);
        expect(style.fontFamily, family);
        // Keine neue Zeilenhöhe oder Laufweite: Metriken bleiben stabil.
        expect(style.height, isNull);
        expect(style.letterSpacing, isNull);
        expect(style.inherit, isFalse);
        expect(style.color, isNull, reason: 'Farbe kommt aus GainerColors');
      });
    }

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
  });

  group('neue Rollen', () {
    for (final (name, style, size, line, weight, family, spacing) in [
      (
        'display',
        GainerTypography.display,
        30.0,
        34.0,
        FontWeight.w600,
        'Geist',
        -0.6,
      ),
      (
        'titleLarge',
        GainerTypography.titleLarge,
        24.0,
        28.0,
        FontWeight.w600,
        'Geist',
        -0.24,
      ),
      (
        'titleMedium',
        GainerTypography.titleMedium,
        19.0,
        24.0,
        FontWeight.w600,
        'Geist',
        null,
      ),
      (
        'headline',
        GainerTypography.headline,
        17.0,
        22.0,
        FontWeight.w600,
        'Geist',
        null,
      ),
      (
        'button',
        GainerTypography.button,
        17.0,
        22.0,
        FontWeight.w600,
        'Geist',
        null,
      ),
      (
        'buttonCompact',
        GainerTypography.buttonCompact,
        16.0,
        20.0,
        FontWeight.w600,
        'Geist',
        null,
      ),
      (
        'meta',
        GainerTypography.meta,
        15.0,
        20.0,
        FontWeight.w400,
        'Geist',
        null,
      ),
      (
        'footnote',
        GainerTypography.footnote,
        13.0,
        18.0,
        FontWeight.w500,
        'Geist',
        null,
      ),
      (
        'tabLabel',
        GainerTypography.tabLabel,
        11.0,
        13.0,
        FontWeight.w600,
        'Geist',
        null,
      ),
      (
        'kennung',
        GainerTypography.kennung,
        12.0,
        16.0,
        FontWeight.w500,
        'GeistMono',
        0.72,
      ),
      (
        'readoutHero',
        GainerTypography.readoutHero,
        64.0,
        64.0,
        FontWeight.w600,
        'GeistMono',
        null,
      ),
      (
        'readoutXL',
        GainerTypography.readoutXL,
        44.0,
        44.0,
        FontWeight.w600,
        'GeistMono',
        null,
      ),
      (
        'readoutL',
        GainerTypography.readoutL,
        36.0,
        36.0,
        FontWeight.w600,
        'GeistMono',
        null,
      ),
      (
        'readoutM',
        GainerTypography.readoutM,
        22.0,
        26.0,
        FontWeight.w600,
        'GeistMono',
        null,
      ),
      (
        'readoutMPlaceholder',
        GainerTypography.readoutMPlaceholder,
        22.0,
        26.0,
        FontWeight.w400,
        'GeistMono',
        null,
      ),
      (
        'readoutS',
        GainerTypography.readoutS,
        17.0,
        22.0,
        FontWeight.w600,
        'GeistMono',
        null,
      ),
      (
        'scaleLabel',
        GainerTypography.scaleLabel,
        11.0,
        13.0,
        FontWeight.w500,
        'GeistMono',
        null,
      ),
    ]) {
      test(name, () {
        expect(style.fontSize, size);
        expect(style.fontSize! * style.height!, closeTo(line, 1e-9));
        expect(style.fontWeight, weight);
        expect(style.fontFamily, family);
        expect(style.letterSpacing, spacing);
        expect(style.inherit, isFalse);
        expect(style.color, isNull);
      });
    }

    test('neue Namen kollidieren nicht mit alten', () {
      expect(GainerTypography.headline, isNot(same(GainerTypography.title)));
      expect(
        GainerTypography.display,
        isNot(same(GainerTypography.largeTitle)),
      );
    });
  });

  group('Einheit neben einer Anzeige', () {
    test('40 % der Zahl in Geist Mono 500', () {
      final unit = GainerTypography.unit(GainerTypography.readoutHero);
      expect(unit.fontSize, closeTo(25.6, 1e-9));
      expect(unit.fontFamily, 'GeistMono');
      expect(unit.fontWeight, FontWeight.w500);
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
