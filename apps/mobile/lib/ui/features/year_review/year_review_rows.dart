import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../training/body_map.dart';
import 'year_review_graphics.dart';
import 'year_review_texts.dart';

/// Blendet eine Zeile mit [shown] (0 bis 1) ein und schiebt sie nach oben.
class _RisingRow extends StatelessWidget {
  const _RisingRow({required this.shown, required this.child});

  final double shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: shown,
    child: Transform.translate(
      offset: Offset(0, 16 * (1 - shown)),
      child: child,
    ),
  );
}

/// Körperkarte mit den drei stärksten Muskeln und ihren Sätzen.
class YearMusclesGraphic extends StatelessWidget {
  const YearMusclesGraphic({
    required this.card,
    required this.mapHeight,
    required this.progress,
    super.key,
  });

  final YearMusclesCard card;
  final double mapHeight;
  final double progress;

  /// Deckkraft der Limette vom stärksten zum drittstärksten Muskel.
  static const _strengths = [1.0, 0.62, 0.36];

  @override
  Widget build(BuildContext context) {
    // Die Körperkarte liest ihre Grundfarben aus dem Kontext; auf Nacht gilt
    // die dunkle Palette.
    return GainerDesign.window(
      context: context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: mapHeight),
            child: BodyMap(
              fills: {
                for (final (index, (:muscle, sets: _)) in card.top.indexed)
                  muscle: GainerYearReviewColors.lime.withValues(
                    alpha:
                        _strengths[index] *
                        staggered(progress, index, card.top.length),
                  ),
              },
            ),
          ),
          const SizedBox(height: GainerSpacing.m),
          for (final (index, (:muscle, :sets)) in card.top.indexed)
            _RisingRow(
              shown: staggered(progress, index, card.top.length),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: _MuscleRow(
                  muscle: muscle,
                  sets: sets,
                  strength: _strengths[index],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MuscleRow extends StatelessWidget {
  const _MuscleRow({
    required this.muscle,
    required this.sets,
    required this.strength,
  });

  final Muscle muscle;
  final double sets;
  final double strength;

  @override
  Widget build(BuildContext context) {
    final color = YearReviewSurface.night.foregroundOf(context);
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: GainerYearReviewColors.lime.withValues(alpha: strength),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: GainerSpacing.xs),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: GainerSpacing.xs,
            children: [
              Text(
                muscle.label,
                style: GainerTypography.headline.copyWith(color: color),
              ),
              Text(
                formatMuscleSets(sets),
                style: GainerTypography.headline.copyWith(
                  color: color,
                  fontWeight: FontWeight.w400,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bis zu fünf Übungen „40 → 50 kg“ mit einem Balken: voll ist das letzte
/// Gewicht, kräftig der Zuwachs.
class YearWeightsGraphic extends StatelessWidget {
  const YearWeightsGraphic({
    required this.card,
    required this.unit,
    required this.color,
    required this.progress,
    super.key,
  });

  final YearWeightsCard card;
  final WeightUnit unit;
  final Color color;
  final double progress;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, row) in card.rows.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xs),
          child: _row(row, staggered(progress, index, card.rows.length)),
        ),
    ],
  );

  Widget _row(YearWeightGain row, double shown) => _RisingRow(
    shown: shown,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: GainerSpacing.s,
          children: [
            Text(
              row.name,
              style: GainerTypography.headline.copyWith(color: color),
            ),
            Text(
              '${formatReviewWeight(row.fromKg, unit)} → '
              '${formatReviewWeight(row.toKg, unit)} ${unit.label}',
              style: GainerTypography.titleLarge.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 6,
          child: CustomPaint(
            painter: _GainBarPainter(
              from: row.fromKg / row.toKg,
              shown: shown,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

class _GainBarPainter extends CustomPainter {
  const _GainBarPainter({
    required this.from,
    required this.shown,
    required this.color,
  });

  /// Anfang des Zuwachses, 0 bis 1.
  final double from;
  final double shown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final start = size.width * from;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, 0, start, size.height),
        Paint()..color = color.withValues(alpha: 0.25),
      )
      ..drawRect(
        Rect.fromLTWH(start, 0, (size.width - start) * shown, size.height),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_GainBarPainter old) =>
      old.shown != shown || old.from != from || old.color != color;
}

/// Stapel je Training mit der Zahl der Wiederholungen darunter.
class YearExerciseGraphic extends StatelessWidget {
  const YearExerciseGraphic({
    required this.card,
    required this.height,
    required this.color,
    required this.progress,
    super.key,
  });

  final YearExerciseCard card;
  final double height;
  final Color color;
  final double progress;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: YearStacksPainter(
            repetitions: card.repetitions,
            color: color,
            progress: progress,
          ),
        ),
      ),
      const SizedBox(height: GainerSpacing.xxs),
      Row(
        children: [
          for (final count in card.repetitions)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$count',
                  style: GainerTypography.headline.copyWith(
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Bis zu drei Tage: Tag groß, daneben Einheit und Umfang.
class YearSpecialDaysGraphic extends StatelessWidget {
  const YearSpecialDaysGraphic({
    required this.card,
    required this.surface,
    required this.progress,
    super.key,
  });

  final YearSpecialDaysCard card;
  final YearReviewSurface surface;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final color = surface.foregroundOf(context);
    final accent = surface.accentOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, day) in card.days.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: GainerSpacing.s),
            child: _RisingRow(
              shown: staggered(progress, index, card.days.length),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: GainerSpacing.m,
                children: [
                  Text(
                    '${day.day.day}. ${germanMonthShort(day.day.month)}',
                    style: GainerTypography.display.copyWith(
                      color: accent,
                      // Ein einzelner Tag trägt die Karte allein.
                      fontSize: card.days.length == 1 ? 72 : 44,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: card.days.length == 1 ? -3 : -1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.title,
                        style: GainerTypography.headline.copyWith(color: color),
                      ),
                      Text(
                        specialDayAmount(day),
                        style: GainerTypography.meta.copyWith(color: color),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Punkteverlauf mit erstem und letztem Monat darunter.
class YearBodyweightGraphic extends StatelessWidget {
  const YearBodyweightGraphic({
    required this.card,
    required this.height,
    required this.color,
    required this.progress,
    super.key,
  });

  final YearBodyweightCard card;
  final double height;
  final Color color;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final first = card.points.first.day;
    final last = card.points.last.day;
    final style = GainerTypography.meta.copyWith(color: color);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: YearWeightPainter(
              points: [
                for (final (:day, :weightKg) in card.points)
                  (day: first.daysUntil(day), weightKg: weightKg),
              ],
              color: color,
              progress: progress,
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.xs),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: GainerSpacing.m,
          children: [
            Text(germanMonthName(first.month), style: style),
            if (last.month != first.month)
              Text(germanMonthName(last.month), style: style),
          ],
        ),
      ],
    );
  }
}
