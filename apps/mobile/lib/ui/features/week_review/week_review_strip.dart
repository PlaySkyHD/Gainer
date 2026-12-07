import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../training/training_heatmap_card.dart' show trainingHeatmapColor;
import 'week_review_tiles.dart' show weekReviewStackedTextScale;
import 'week_review_visuals.dart';

/// Kantenlänge einer Zelle; wächst nicht mit der Schrift.
const _cell = 18.0;

/// Abstand zwischen Zeilenbeschriftung und Zellen; knapp, damit die
/// Spalten im Sheet ab 390 pt Bildschirmbreite 44 pt breit bleiben.
const _labelGap = GainerSpacing.xxs;

/// Stehen die Zeilenbeschriftungen über den Zeilen statt links? Ja über
/// Textskalierung 1,5 und bei tippbaren Spalten, die neben der Beschriftung
/// schmaler als 44 pt würden.
bool weekReviewStripStacked({
  required double width,
  required double labelWidth,
  required double textScale,
  required bool interactive,
}) {
  if (textScale > weekReviewStackedTextScale) return true;
  final columns = (width - labelWidth - _labelGap) / 7;
  return interactive && columns < GainerSizes.minHit;
}

/// Tagesstreifen Montag bis Sonntag: Zeilen mit Beschriftung links (ab
/// Textskalierung > 1,5 oder zu schmalen Spalten darüber) und Zellen in
/// fester Größe. Statisch, ohne Animation.
///
/// Mit [onSelect] ist jede Spalte eine Taste (mindestens 44 pt breit) mit
/// [spokenDays] als VoiceOver-Text; [selected] trägt den Auswahlring. Ohne
/// [onSelect] ist der Streifen reine Grafik ohne eigene Semantik.
class WeekReviewStrip extends StatelessWidget {
  const WeekReviewStrip({
    required this.rows,
    this.selected,
    this.onSelect,
    this.spokenDays = const [],
    super.key,
  });

  final List<WeekReviewStripRow> rows;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final List<String> spokenDays;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final labelStyle = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final labelWidth = _labelWidth(labelStyle, scaler);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = weekReviewStripStacked(
          width: constraints.maxWidth,
          labelWidth: labelWidth,
          textScale: scaler.scale(1),
          interactive: onSelect != null,
        );
        final inset = stacked ? 0.0 : labelWidth + _labelGap;
        final grid = ExcludeSemantics(
          child: _Grid(
            rows: rows,
            labelStyle: labelStyle,
            labelWidth: labelWidth,
            stacked: stacked,
          ),
        );
        final select = onSelect;
        if (select == null) return grid;
        return Stack(
          children: [
            grid,
            Positioned.fill(
              left: inset,
              child: _Columns(
                selected: selected,
                onSelect: select,
                spokenDays: spokenDays,
              ),
            ),
          ],
        );
      },
    );
  }

  double _labelWidth(TextStyle style, TextScaler scaler) {
    var width = 0.0;
    for (final row in rows) {
      final painter = TextPainter(
        text: TextSpan(text: row.label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.width > width) width = painter.width;
      painter.dispose();
    }
    return width.ceilToDouble();
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.rows,
    required this.labelStyle,
    required this.labelWidth,
    required this.stacked,
  });

  final List<WeekReviewStripRow> rows;
  final TextStyle labelStyle;
  final double labelWidth;
  final bool stacked;

  Widget _line({required Widget? label, required List<Widget> cells}) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      if (!stacked) ...[
        SizedBox(width: labelWidth, child: label),
        const SizedBox(width: _labelGap),
      ],
      for (final cell in cells) Expanded(child: Center(child: cell)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(
          label: null,
          cells: [
            for (final letter in weekReviewWeekdayLetters)
              Text(letter, style: labelStyle),
          ],
        ),
        for (final row in rows) ...[
          if (stacked)
            Padding(
              padding: const EdgeInsets.only(top: GainerSpacing.xxs),
              child: Text(row.label, style: labelStyle),
            ),
          Padding(
            key: ValueKey('week-review-strip-${row.area.name}'),
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: _line(
              label: Text(row.label, style: labelStyle),
              cells: [for (final cell in row.cells) WeekReviewCellView(cell)],
            ),
          ),
        ],
      ],
    );
  }
}

/// Spalten als Tasten über dem Raster, mit Auswahlring.
class _Columns extends StatelessWidget {
  const _Columns({
    required this.selected,
    required this.onSelect,
    required this.spokenDays,
  });

  final int? selected;
  final ValueChanged<int> onSelect;
  final List<String> spokenDays;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < 7; index++)
          Expanded(
            child: Semantics(
              key: ValueKey('week-review-day-$index'),
              button: true,
              selected: index == selected,
              label: index < spokenDays.length ? spokenDays[index] : null,
              onTap: () => onSelect(index),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(index),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(GainerRadii.field),
                    border: index == selected
                        ? Border.all(color: colors.primaryText, width: 2)
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Eine Zelle: Form nach [WeekReviewCellShape], Stufe als Akzent-Abstufung.
class WeekReviewCellView extends StatelessWidget {
  const WeekReviewCellView(this.cell, {super.key});

  final WeekReviewCell cell;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(_cell * 0.25);
    final decoration = switch (cell.shape) {
      WeekReviewCellShape.filled => BoxDecoration(
        color: trainingHeatmapColor(
          colors,
          cell.level,
          highContrast: highContrast,
        ),
        borderRadius: radius,
      ),
      WeekReviewCellShape.outline => BoxDecoration(
        border: Border.all(color: colors.accent, width: 2),
        borderRadius: radius,
      ),
      WeekReviewCellShape.neutral => BoxDecoration(
        color: colors.secondaryText.withValues(alpha: 0.45),
        borderRadius: radius,
      ),
      WeekReviewCellShape.empty => BoxDecoration(
        border: Border.all(color: colors.separator),
        borderRadius: radius,
      ),
    };
    return SizedBox.square(
      key: ValueKey('week-review-cell-${cell.shape.name}-${cell.level}'),
      dimension: _cell,
      child: DecoratedBox(decoration: decoration),
    );
  }
}
