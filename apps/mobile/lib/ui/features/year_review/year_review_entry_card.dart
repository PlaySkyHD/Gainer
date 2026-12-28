import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_controls.dart';
import 'year_review_graphics.dart';
import 'year_review_texts.dart';

/// Karte „Dein 2026 ist fertig.“ über „Deine Woche“ im Januar. Tippen öffnet
/// den Rückblick, × blendet sie auf diesem Gerät für dieses Jahr aus.
class YearReviewEntryCard extends StatelessWidget {
  const YearReviewEntryCard({
    required this.review,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  final YearReview review;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  static const _discSize = 72.0;

  @override
  Widget build(BuildContext context) {
    const surface = YearReviewSurface.lime;
    final color = surface.foregroundOf(context);
    final title = 'Dein ${review.year} ist fertig.';
    final subtitle = yearReviewEntrySubtitle(review);
    final days = review.cards.whereType<YearDaysCard>().first;
    return Stack(
      children: [
        GainerPressable(
          key: const ValueKey('year-review-card'),
          onTap: onOpen,
          effect: GainerPressEffect.press,
          fill: surface.background,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
          semanticLabel: '$title $subtitle',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 44, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GainerTypography.titleLarge.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: GainerSpacing.xxs),
                      Text(
                        subtitle,
                        style: GainerTypography.meta.copyWith(
                          color: color,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: GainerSpacing.s),
                SizedBox.square(
                  dimension: _discSize,
                  child: YearRaysDisc(rays: days.rays),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: YearReviewCloseButton(
            key: const ValueKey('year-review-dismiss'),
            surface: surface,
            semanticLabel: 'Jahresrückblick ausblenden',
            onPressed: onDismiss,
          ),
        ),
      ],
    );
  }
}
