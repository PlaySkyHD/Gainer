import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/resting_history_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_progress_charts.dart';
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

  group('Statusfarben folgen „Kontrast erhöhen“', () {
    for (final MapEntry(key: name, value: (brightness, highContrast))
        in pagePalettes.entries) {
      testWidgets('Zonenstatus und Ruhepuls ($name)', (tester) async {
        late Color inZone;
        late Color below;
        await tester.pumpWidget(
          inPalette(
            Builder(
              builder: (context) {
                final colors = GainerDesign.colorsOf(context);
                inZone = cardioZoneColor(
                  context,
                  colors,
                  HeartRateZoneState.inZone,
                );
                below = cardioZoneColor(
                  context,
                  colors,
                  HeartRateZoneState.below,
                );
                return RestingHistoryCard(
                  today: DateTime(2026, 10, 20),
                  entries: const [
                    RestingEntry(
                      localDate: '2026-10-10',
                      restingHeartRateBpm: 61,
                      restingHrvMs: 44,
                    ),
                    RestingEntry(
                      localDate: '2026-10-20',
                      restingHeartRateBpm: 57,
                      restingHrvMs: 55,
                    ),
                  ],
                );
              },
            ),
            brightness: brightness,
            highContrast: highContrast,
          ),
        );
        expect(
          inZone,
          GainerStatusColors.success(brightness, highContrast: highContrast),
        );
        expect(
          below,
          GainerStatusColors.info(brightness, highContrast: highContrast),
        );
        final chart = tester.widget<CardioLineChart>(
          find.byType(CardioLineChart),
        );
        expect(
          chart.series.last.color,
          GainerStatusColors.info(brightness, highContrast: highContrast),
        );
      });
    }
  });
}
