import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/muscle_volume.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/resting_history_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_heart_rate_chart.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_progress_charts.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_day_kind.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/muscle_map_widgets.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';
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
          // „Steigt“ trägt ein ↑ davor (Text.rich), daher enthält statt gleich.
          final label = find.textContaining(analysisStatusLabel(status));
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

  group('Pulsdiagramm', () {
    for (final MapEntry(key: name, value: (brightness, highContrast))
        in pagePalettes.entries) {
      testWidgets('Zielbereich hat eine sichtbare Kante ($name)', (
        tester,
      ) async {
        const zone = CardioTargetZone(lowBpm: 120, highBpm: 140);
        final bpm = List.filled(120, 100);
        late GainerColors colors;
        await tester.pumpWidget(
          inPalette(
            Builder(
              builder: (context) {
                colors = GainerDesign.colorsOf(context);
                return RepaintBoundary(
                  child: ColoredBox(
                    color: colors.surface,
                    child: SizedBox(
                      width: 320,
                      child: CardioHeartRateChart(
                        heartRateBpm: bpm,
                        sampleIntervalSeconds: 5,
                        zone: zone,
                      ),
                    ),
                  ),
                );
              },
            ),
            brightness: brightness,
            highContrast: highContrast,
          ),
        );
        final chart = find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is CardioChartPainter,
        );
        final size = tester.getSize(chart);
        final range = cardioChartRange(bpm, zone);
        const top = 6.0;
        final plotHeight = size.height - 2 * top;
        final y =
            size.height -
            top -
            plotHeight * (zone.highBpm - range.low) / (range.high - range.low);
        final pixel = await pixelsOf(tester, chart);
        final x =
            CardioChartPainter.axisWidth +
            (size.width - CardioChartPainter.axisWidth) / 2;
        expect(
          maxContrastNear(
            pixel,
            center: Offset(x, y),
            against: colors.surface,
            dx: 6,
            dy: 2,
          ),
          greaterThanOrEqualTo(3),
        );
      });
    }
  });
}
