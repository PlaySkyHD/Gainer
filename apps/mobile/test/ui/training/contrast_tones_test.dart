import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscle_volume.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/muscle_map_widgets.dart';
import 'package:gainer_mobile/ui/features/training/training_heatmap_card.dart';

import 'contrast_test_support.dart';

/// Kontrast der Bereichsfarben, die Rollen mischen (WCAG 2.2 AA), gerechnet
/// wie `gainer_contrast_test.dart` und über den echten Untergrund gemischt.
void main() {
  group('Hilfsfunktionen', () {
    test('Akzent, Warnung und Rot auf eigener Tönung erreichen 4,5:1', () {
      for (final MapEntry(key: name, value: (colors, _))
          in allPalettes.entries) {
        for (final (role, color) in [
          ('accent', colors.accent),
          ('warning', colors.warning),
          ('destructive', colors.destructive),
        ]) {
          expectReadableOnTint(
            color,
            roleTint(colors, color),
            colors,
            reason: '$name: $role',
          );
        }
      }
    });

    test('ruhige Grafik hält die Grafik-Schwelle und bleibt leiser', () {
      for (final MapEntry(key: name, value: (colors, highContrast))
          in allPalettes.entries) {
        final quiet = quietGraphic(colors, highContrast: highContrast);
        for (final under in [colors.background, colors.surface]) {
          expect(
            contrastRatio(quiet, under),
            greaterThanOrEqualTo(highContrast ? 4.5 : 3),
            reason: name,
          );
        }
        expect(
          contrastRatio(quiet, colors.surface),
          lessThan(contrastRatio(colors.secondaryText, colors.surface)),
          reason: name,
        );
      }
    });

    test('eine Skala steigt im Kontrast und beginnt an der Schwelle', () {
      for (final MapEntry(key: name, value: (colors, _))
          in allPalettes.entries) {
        final base = colors.elevatedSurface;
        final ramp = contrastRamp(
          [base, colors.accent, deepAccent(colors)],
          first: 3,
          count: 4,
        );
        expect(
          contrastRatio(ramp.first, base),
          greaterThanOrEqualTo(3),
          reason: name,
        );
        for (var i = 1; i < ramp.length; i++) {
          expect(
            contrastRatio(ramp[i], base),
            greaterThan(contrastRatio(ramp[i - 1], base)),
            reason: '$name Stufe $i',
          );
        }
        expect(ramp.last, deepAccent(colors), reason: name);
      }
    });
  });

  /// Benachbarte Stufen einer Skala müssen sich mindestens so unterscheiden.
  const neighbours = 1.2;

  group('Diagrammstufen (WCAG 1.4.11)', () {
    test('Heatmap: Trainingstage heben sich ab, Stufen steigen', () {
      for (final MapEntry(key: name, value: (colors, highContrast))
          in allPalettes.entries) {
        final threshold = highContrast ? 4.5 : 3.0;
        final empty = trainingHeatmapColor(
          colors,
          0,
          highContrast: highContrast,
        );
        expect(empty, colors.elevatedSurface, reason: name);
        final levels = [
          for (var level = 1; level <= 4; level++)
            trainingHeatmapColor(colors, level, highContrast: highContrast),
        ];
        // Ohne Werte neben den Kästchen trägt schon Stufe 1 die Aussage
        // „trainiert“: gegen leere Tage und gegen die Karte.
        for (final under in [empty, colors.surface]) {
          expect(
            contrastRatio(levels.first, under),
            greaterThanOrEqualTo(threshold),
            reason: '$name: Stufe 1',
          );
        }
        for (var i = 1; i < levels.length; i++) {
          expect(
            contrastRatio(levels[i], empty),
            greaterThan(contrastRatio(levels[i - 1], empty)),
            reason: '$name: Stufe ${i + 1} kräftiger',
          );
          expect(
            contrastRatio(levels[i], levels[i - 1]),
            greaterThanOrEqualTo(neighbours),
            reason: '$name: Stufe ${i + 1} unterscheidbar',
          );
        }
        expect(
          trainingHeatmapColor(colors, 9, highContrast: highContrast),
          levels.last,
          reason: name,
        );
      }
    });

    test('Muskelkarte: untrainiert < wenig < mittel < viel, in jeder '
        'Palette', () {
      for (final MapEntry(key: name, value: (colors, highContrast))
          in allPalettes.entries) {
        final threshold = highContrast ? 4.5 : 3.0;
        final silhouette = bodyMapSilhouetteColor(colors);
        final idle = muscleIdleColor(colors, highContrast: highContrast);
        Color level(MuscleLevel level) =>
            muscleLevelColor(level, colors, highContrast: highContrast)!;
        final scale = [
          idle,
          level(MuscleLevel.low),
          level(MuscleLevel.medium),
          level(MuscleLevel.high),
        ];
        // Die Umrisse untrainierter Muskeln bleiben zu sehen.
        expect(
          contrastRatio(idle, silhouette),
          greaterThanOrEqualTo(1.3),
          reason: '$name: untrainiert',
        );
        // Trainierte Muskeln heben sich vom Körper und den Fugen ab.
        for (final trained in [...scale.skip(1), level(MuscleLevel.veryHigh)]) {
          expect(
            contrastRatio(trained, silhouette),
            greaterThanOrEqualTo(threshold),
            reason: '$name: trainiert gegen Körper',
          );
        }
        for (var i = 1; i < scale.length; i++) {
          expect(
            contrastRatio(scale[i], silhouette),
            greaterThan(contrastRatio(scale[i - 1], silhouette)),
            reason: '$name: Stufe $i kräftiger als Stufe ${i - 1}',
          );
          expect(
            contrastRatio(scale[i], scale[i - 1]),
            greaterThanOrEqualTo(neighbours),
            reason: '$name: Stufe $i unterscheidbar',
          );
        }
        // Legende auf der Karte: trainierte Felder mit Grafik-Schwelle.
        for (final trained in scale.skip(1)) {
          expect(
            contrastRatio(trained, colors.surface),
            greaterThanOrEqualTo(threshold),
            reason: '$name: Legende',
          );
        }
      }
    });

    test('Übungseditor: Hilfsmuskeln heben sich ab, Hauptmuskeln stärker', () {
      for (final MapEntry(key: name, value: (colors, highContrast))
          in allPalettes.entries) {
        final silhouette = bodyMapSilhouetteColor(colors);
        final fills = roleFills(
          const [Muscle.chest],
          const [Muscle.triceps],
          colors,
          highContrast: highContrast,
        );
        final primary = fills[Muscle.chest]!;
        final secondary = fills[Muscle.triceps]!;
        expect(
          contrastRatio(secondary, silhouette),
          greaterThanOrEqualTo(highContrast ? 4.5 : 3.0),
          reason: name,
        );
        expect(
          contrastRatio(primary, silhouette),
          greaterThan(contrastRatio(secondary, silhouette)),
          reason: name,
        );
        expect(
          contrastRatio(primary, secondary),
          greaterThanOrEqualTo(neighbours),
          reason: name,
        );
      }
    });
  });
}
