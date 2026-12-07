import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'week_review_visuals.dart';

/// Ab dieser Textskalierung stehen die Kacheln untereinander.
const weekReviewStackedTextScale = 1.5;

/// Ist die Textskalierung über [weekReviewStackedTextScale]?
bool weekReviewStacked(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > weekReviewStackedTextScale;

/// Icon eines Bereichs, passend zu den Tabs der App (Hantel, Besteck,
/// Check-in) und den Bereichen Cardio und Wasser.
class WeekReviewAreaIcon extends StatelessWidget {
  const WeekReviewAreaIcon(this.area, {this.size = 20, super.key});

  final WeekReviewArea area;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = GainerDesign.colorsOf(context).accentText;
    final glyph = switch (area) {
      WeekReviewArea.training => GainerGlyph.dumbbell,
      WeekReviewArea.nutrition ||
      WeekReviewArea.calories ||
      WeekReviewArea.protein => GainerGlyph.forkKnife,
      _ => null,
    };
    if (glyph != null) {
      return GainerGlyphIcon(glyph, size: size, color: color);
    }
    final icon = switch (area) {
      WeekReviewArea.volume => CupertinoIcons.chart_bar_alt_fill,
      WeekReviewArea.weight => CupertinoIcons.gauge,
      WeekReviewArea.cardio => CupertinoIcons.heart,
      WeekReviewArea.steps => CupertinoIcons.hare,
      _ => CupertinoIcons.drop,
    };
    return ExcludeSemantics(
      child: Icon(icon, size: size, color: color),
    );
  }
}

/// Kacheln im 2×2-Raster; eine ungerade Zahl lässt die letzte Zelle leer.
/// Ab Textskalierung > 1,5 eine Spalte.
class WeekReviewTileGrid extends StatelessWidget {
  const WeekReviewTileGrid({required this.tiles, super.key});

  final List<WeekReviewTile> tiles;

  @override
  Widget build(BuildContext context) {
    final perRow = weekReviewStacked(context) ? 1 : 2;
    final rows = <Widget>[];
    for (var start = 0; start < tiles.length; start += perRow) {
      if (start > 0) rows.add(const SizedBox(height: GainerSpacing.xs));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var offset = 0; offset < perRow; offset++) ...[
                if (offset > 0) const SizedBox(width: GainerSpacing.xs),
                Expanded(
                  child: start + offset < tiles.length
                      ? WeekReviewTileView(tile: tiles[start + offset])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      key: const ValueKey('week-review-tiles'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// Eine Kachel: Icon, Leitzahl, Beschriftung, optional Skala und Zusatz.
class WeekReviewTileView extends StatelessWidget {
  const WeekReviewTileView({required this.tile, super.key});

  final WeekReviewTile tile;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final progress = tile.progress;
    final detail = tile.detail;
    return DecoratedBox(
      key: ValueKey('week-review-tile-${tile.area.name}'),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(GainerRadii.field),
      ),
      child: Padding(
        padding: const EdgeInsets.all(GainerSpacing.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WeekReviewAreaIcon(tile.area),
            const SizedBox(height: GainerSpacing.xxs),
            GainerReadout(
              value: tile.value,
              size: GainerReadoutSize.m,
              semanticsLabel: tile.value,
            ),
            Text(
              tile.label,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
            if (progress != null) ...[
              const SizedBox(height: GainerSpacing.xs),
              GainerProgressBar(
                consumed: progress,
                target: 1,
                warnWhenExceeded: false,
                animateFromZero: true,
              ),
            ],
            if (detail != null) ...[
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                detail,
                style: GainerTypography.footnote.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
