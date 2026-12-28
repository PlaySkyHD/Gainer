import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/theme.dart';
import 'year_review_graphics.dart';
import 'year_review_texts.dart';

/// Größe der Teilen-Karte in pt; dreifach ergibt sie 1080 × 1920 Pixel.
const yearShareCardSize = Size(360, 640);

/// Bildpunkte je pt des geteilten Bildes.
const yearSharePixelRatio = 3.0;

/// Karte „Gainer / 2026“, genau so wie auf dem geteilten Bild: Strahlenbild
/// und bis zu vier Zahlen, nie Körpergewicht, Übungen oder Kontodaten. Sie
/// folgt weder Textgröße noch Animationen.
class YearShareCard extends StatelessWidget {
  const YearShareCard({required this.year, required this.card, super.key});

  final int year;
  final YearClosingCard card;

  @override
  Widget build(BuildContext context) {
    const ink = GainerYearReviewColors.ink;
    final figures = card.figures;
    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.noScaling, boldText: false),
      child: Container(
        width: yearShareCardSize.width,
        height: yearShareCardSize.height,
        color: GainerYearReviewColors.lime,
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gainer',
              style: GainerTypography.titleLarge.copyWith(color: ink),
            ),
            Text(
              '$year',
              style: GainerTypography.largeTitle.copyWith(
                color: ink,
                fontSize: 84,
                height: 1,
                letterSpacing: -4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(child: YearRaysDisc(rays: card.rays)),
              ),
            ),
            for (var first = 0; first < figures.length; first += 2) ...[
              if (first > 0) const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _ShareFigure(figures[first])),
                  const SizedBox(width: 16),
                  Expanded(
                    child: first + 1 < figures.length
                        ? _ShareFigure(figures[first + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareFigure extends StatelessWidget {
  const _ShareFigure(this.figure);

  final YearFigure figure;

  @override
  Widget build(BuildContext context) {
    const ink = GainerYearReviewColors.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            yearFigureValue(figure),
            maxLines: 1,
            style: GainerTypography.largeTitle.copyWith(
              color: ink,
              height: 1.15,
              letterSpacing: -0.8,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Text(
          yearFigureLabel(figure),
          maxLines: 1,
          style: GainerTypography.meta.copyWith(
            color: ink,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
