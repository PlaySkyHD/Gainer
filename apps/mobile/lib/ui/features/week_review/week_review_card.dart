import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/week_review.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'week_review_strip.dart';
import 'week_review_tiles.dart';
import 'week_review_view_model.dart';
import 'week_review_visuals.dart';

/// Ersatz für die Kacheln, wenn die Woche nur Cardio, Schritte oder Wasser
/// hat.
const weekReviewCardFallback = 'Cardio, Schritte und Wasser ansehen';

/// Karte „Deine Woche“ oben in der Übersicht von heute: Zeitraum der
/// Vorwoche, bis zu vier Kennzahl-Kacheln und der Trainingsstreifen. Tippen
/// irgendwo öffnet das Sheet, × blendet die Karte für diese Woche aus.
/// VoiceOver liest die Karte als eine Taste mit den Sätzen der
/// Zusammenfassung, × als eigene.
class WeekReviewCard extends StatelessWidget {
  const WeekReviewCard({
    required this.model,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  final WeekReviewViewModel model;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final review = model.previousWeek;
    if (review == null) return const SizedBox.shrink();
    final label = weekReviewCardLabel(
      spokenPeriod: spokenWeekRange(review.weekStart, today: model.today),
      summary: model.summaryOf(review),
      fallback: weekReviewCardFallback,
      review: review,
    );
    return Stack(
      children: [
        GainerPressable(
          key: const ValueKey('week-review-card'),
          onTap: onOpen,
          minSize: 0,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
          semanticLabel: label,
          child: GainerCard(
            child: _CardContent(
              period: formatWeekRange(review.weekStart, today: model.today),
              review: review,
              tiles: weekReviewTiles(review, model.weightUnit),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: GainerToolbarButton(
            key: const ValueKey('week-review-dismiss'),
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Wochenrückschau ausblenden',
            compact: true,
            onPressed: onDismiss,
          ),
        ),
      ],
    );
  }
}

class _CardContent extends StatelessWidget {
  const _CardContent({
    required this.period,
    required this.review,
    required this.tiles,
  });

  final String period;
  final WeekReview review;
  final List<WeekReviewTile> tiles;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final showStrip = review.training != null && weekReviewHasDays(review);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Rechts bleibt Platz für ×, das über der Karte liegt.
        Padding(
          padding: const EdgeInsets.only(right: GainerSpacing.l),
          child: Text(
            'Deine Woche',
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.xxs),
        Text(
          period,
          style: GainerTypography.meta.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: GainerSpacing.s),
        if (tiles.isEmpty)
          Text(
            weekReviewCardFallback,
            key: const ValueKey('week-review-card-fallback'),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
          )
        else
          WeekReviewTileGrid(tiles: tiles),
        if (showStrip) ...[
          const SizedBox(height: GainerSpacing.s),
          WeekReviewStrip(rows: [weekReviewTrainingRow(review)]),
        ],
      ],
    );
  }
}
