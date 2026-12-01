import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_day_kind.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';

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
        expect(
          contrastRatio(quiet, colors.surface),
          greaterThanOrEqualTo(highContrast ? 4.5 : 3),
          reason: name,
        );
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

  group('Getönte Etiketten', () {
    for (final MapEntry(key: name, value: (brightness, highContrast))
        in pagePalettes.entries) {
      testWidgets('Status der Analyse sind lesbar ($name)', (tester) async {
        for (final status in ExerciseProgressStatus.values) {
          await tester.pumpWidget(
            inPalette(
              AnalysisStatusBadge(status: status),
              brightness: brightness,
              highContrast: highContrast,
            ),
          );
          final label = find.text(analysisStatusLabel(status));
          final context = tester.element(label);
          expectReadableOnTint(
            tester.widget<Text>(label).style!.color!,
            fillAround(tester, label),
            GainerDesign.colorsOf(context),
            reason: '$name: ${status.name}',
          );
        }
      });

      testWidgets('Tagesart-Chip ist lesbar ($name)', (tester) async {
        await tester.pumpWidget(
          inPalette(
            NutritionDayKindChip(
              kind: NutritionDayKind.training,
              manual: true,
              onTap: () {},
            ),
            brightness: brightness,
            highContrast: highContrast,
          ),
        );
        final label = find.text('Trainingstag · manuell');
        expectReadableOnTint(
          tester.widget<Text>(label).style!.color!,
          fillAround(tester, label),
          GainerDesign.colorsOf(tester.element(label)),
          reason: name,
        );
      });
    }
  });
}
