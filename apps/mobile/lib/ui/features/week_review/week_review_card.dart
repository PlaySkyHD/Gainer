import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'week_review_view_model.dart';

/// Ersatz für die Zusammenfassung, wenn die Woche nur Cardio, Schritte oder
/// Wasser hat.
const weekReviewCardFallback = 'Cardio, Schritte und Wasser ansehen';

/// Karte „Deine Woche“ oben in der Übersicht von heute: Zeitraum und
/// Zusammenfassung der Vorwoche (höchstens drei Zeilen). Tippen öffnet das
/// Sheet, × blendet die Karte für diese Woche aus. VoiceOver liest die Karte
/// als eine Taste, × als eigene.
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
    final summary = model.summaryOf(review);
    final text = summary.isEmpty ? weekReviewCardFallback : summary.join(' ');
    final period = formatWeekRange(review.weekStart, today: model.today);
    final spoken = spokenWeekRange(review.weekStart, today: model.today);
    return Stack(
      children: [
        GainerPressable(
          key: const ValueKey('week-review-card'),
          onTap: onOpen,
          minSize: 0,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
          semanticLabel: 'Deine Woche, $spoken, $text',
          child: GainerCard(
            child: _CardContent(period: period, text: text),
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
  const _CardContent({required this.period, required this.text});

  final String period;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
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
        const SizedBox(height: GainerSpacing.xs),
        Text(
          text,
          key: const ValueKey('week-review-card-summary'),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: GainerTypography.body.copyWith(color: colors.primaryText),
        ),
      ],
    );
  }
}
