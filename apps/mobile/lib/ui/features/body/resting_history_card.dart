import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_tracking.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../cardio/cardio_progress_charts.dart';

/// Ruhepuls und HRV der letzten 30 Tage als eine kompakte Gruppe im Körper-Tab:
/// Liniendiagramm mit den letzten Werten und, wenn möglich, dem Einstieg in die
/// HRV-Messung.
class RestingHistoryCard extends StatelessWidget {
  const RestingHistoryCard({
    required this.entries,
    required this.today,
    this.onMeasure,
    this.days = 30,
    super.key,
  });

  /// Ruhewerte mit Datum, ältester zuerst (`BodyTrackingSnapshot.restingEntries`).
  final List<RestingEntry> entries;

  /// Heutiges Datum (lokal); das Diagramm reicht [days] Tage zurück.
  final DateTime today;
  final VoidCallback? onMeasure;
  final int days;

  @override
  Widget build(BuildContext context) {
    final from = DateTime(today.year, today.month, today.day - (days - 1));
    final visible = [
      for (final entry in entries)
        if (_date(entry.localDate) case final date?
            when !date.isBefore(from) && !date.isAfter(today))
          (date: date, entry: entry),
    ];
    return GainerGroupedSection(
      // Kennung für Ruhepuls und HRV (Spec 4.3: höchstens zwei Wörter).
      header: 'Ruhewerte',
      footer: visible.isEmpty
          ? 'Eine HRV-Messung mit Pulsgurt zeigt hier deinen Verlauf.'
          : null,
      children: [
        if (visible.isNotEmpty) _history(context, from, visible),
        if (onMeasure != null)
          GainerListRow(
            key: const ValueKey('body-open-hrv'),
            title: 'HRV messen',
            subtitle: '1 bis 5 Minuten',
            leadingIcon: CupertinoIcons.waveform_path_ecg,
            showChevron: true,
            onTap: onMeasure,
          ),
      ],
    );
  }

  Widget _history(
    BuildContext context,
    DateTime from,
    List<({DateTime date, RestingEntry entry})> visible,
  ) {
    final colors = GainerDesign.colorsOf(context);
    final brightness = MediaQuery.platformBrightnessOf(context);
    // HRV in Textfarbe, die zweite Reihe (Ruhepuls) in Stahlblau und
    // gestrichelt: Die Reihen unterscheiden sich auch ohne Farbe (Spec 3.4).
    final hrvColor = colors.primaryText;
    final rateColor = GainerStatusColors.info(
      brightness,
      highContrast: MediaQuery.highContrastOf(context),
    );
    double x(DateTime date) =>
        date.difference(from).inDays.clamp(0, days - 1) / (days - 1);
    final hrv = [
      for (final item in visible)
        if (item.entry.restingHrvMs != null)
          ChartPoint(x(item.date), item.entry.restingHrvMs!.toDouble()),
    ];
    final rate = [
      for (final item in visible)
        if (item.entry.restingHeartRateBpm != null)
          ChartPoint(x(item.date), item.entry.restingHeartRateBpm!.toDouble()),
    ];
    final latest = visible.last;
    final labelStyle = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    final latestHrv = latest.entry.restingHrvMs;
    final latestRate = latest.entry.restingHeartRateBpm;
    return Padding(
      key: const ValueKey('resting-history'),
      padding: const EdgeInsets.all(GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: GainerSpacing.m,
            runSpacing: GainerSpacing.xxs,
            children: [
              _Legend(
                key: const ValueKey('resting-legend-solid'),
                color: hrvColor,
                text: latestHrv == null ? 'HRV –' : 'HRV $latestHrv ms',
              ),
              _Legend(
                key: const ValueKey('resting-legend-dashed'),
                color: rateColor,
                dashed: true,
                text: latestRate == null
                    ? 'Ruhepuls –'
                    : 'Ruhepuls $latestRate bpm',
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.s),
          CardioLineChart(
            height: 120,
            series: [
              if (hrv.isNotEmpty) ChartSeries(points: hrv, color: hrvColor),
              if (rate.isNotEmpty)
                ChartSeries(points: rate, color: rateColor, dashed: true),
            ],
            gridColor: colors.separator,
            labelStyle: labelStyle,
            semanticLabel: [
              'Verlauf von HRV und Ruhepuls der letzten $days Tage, '
                  '${visible.length} Messungen',
              if (latestHrv != null) 'zuletzt HRV $latestHrv ms',
              if (latestRate != null) 'Ruhepuls $latestRate bpm',
            ].join(', '),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  formatGermanDate(from, today: today),
                  style: labelStyle,
                ),
              ),
              Flexible(
                child: Text(
                  latest.entry.isPending
                      ? 'wartet auf Check-in'
                      : 'zuletzt ${formatGermanDate(latest.date, today: today)}',
                  textAlign: TextAlign.right,
                  style: labelStyle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

DateTime? _date(String localDate) {
  final parsed = DateTime.tryParse(localDate);
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.text,
    this.dashed = false,
    super.key,
  });

  final Color color;
  final String text;

  /// Gestrichelte Reihe wie der Ruhepuls im Diagramm.
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Wie die Linie im Diagramm: ein Stück Linie, durchgezogen oder
        // gestrichelt, mit dem letzten Punkt als 6 × 6-Quadrat (Spec 3.4).
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size(18, 6),
            painter: _LegendSwatch(color: color, dashed: dashed),
          ),
        ),
        const SizedBox(width: GainerSpacing.xxs),
        Flexible(
          child: Text(
            text,
            style: GainerTypography.label.copyWith(color: colors.primaryText),
          ),
        ),
      ],
    );
  }
}

class _LegendSwatch extends CustomPainter {
  const _LegendSwatch({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final mid = size.height / 2;
    final lineEnd = size.width - size.height;
    // Striche 3 pt mit 2 pt Lücke, durchgezogen eine Linie (2 pt).
    if (dashed) {
      for (var x = 0.0; x < lineEnd; x += 5) {
        canvas.drawRect(
          Rect.fromLTRB(x, mid - 1, (x + 3).clamp(0, lineEnd), mid + 1),
          paint,
        );
      }
    } else {
      canvas.drawRect(Rect.fromLTRB(0, mid - 1, lineEnd, mid + 1), paint);
    }
    canvas.drawRect(Rect.fromLTWH(lineEnd, 0, size.height, size.height), paint);
  }

  @override
  bool shouldRepaint(_LegendSwatch oldDelegate) =>
      color != oldDelegate.color || dashed != oldDelegate.dashed;
}
