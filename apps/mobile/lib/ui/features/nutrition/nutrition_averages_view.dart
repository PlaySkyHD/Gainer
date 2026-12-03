import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../domain/models/nutrition/nutrition_averages.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../training/contrast_tones.dart';

/// Anzeige-Format: deutsches Komma, Tausenderpunkt, keine Nullen am Ende.
String formatNutritionNumber(double value, {int decimals = 0}) {
  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final digits = parts.first;
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('.');
    grouped.write(digits[i]);
  }
  final fraction = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  final isZero = double.parse(fixed) == 0;
  return '${value < 0 && !isZero ? '-' : ''}$grouped'
      '${fraction.isEmpty ? '' : ',$fraction'}';
}

String _kcal(double value) => formatNutritionNumber(value);

/// Ohne erfassten Wert „nicht erfasst“ statt eines Strichs, der wie ein
/// fehlender Wert in der Anzeige aussähe.
String _grams(double? value) =>
    value == null ? 'nicht erfasst' : '${formatNutritionNumber(value)} g';

/// Achsenbeschriftung nach der Datumsregel: „1. Dez.“.
String _shortDate(String localDate) =>
    formatGermanDate(DateTime.parse(localDate));

/// Kompakte Zeile unter der Tageskarte: „Ø 7 Tage 2.140 kcal · Protein 150 g“.
///
/// Lädt die Werte lokal und neu, sobald sich der Tagesstand ([refreshKey])
/// ändert, damit neue Einträge sofort im Schnitt landen.
class NutritionAveragesEntry extends StatefulWidget {
  const NutritionAveragesEntry({
    required this.repository,
    required this.refreshKey,
    super.key,
  });

  final NutritionRepository repository;

  /// Wechselt, wenn sich Tagebuch oder Zielplan geändert haben.
  final Object refreshKey;

  @override
  State<NutritionAveragesEntry> createState() => _NutritionAveragesEntryState();
}

class _NutritionAveragesEntryState extends State<NutritionAveragesEntry> {
  NutritionAveragesOverview? _overview;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(NutritionAveragesEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      final overview = await widget.repository.readAverages(
        _today(widget.repository.clock()),
      );
      if (!mounted || generation != _generation) return;
      setState(() => _overview = overview);
    } catch (_) {
      // Der Schnitt ist eine Zusatzansicht; ohne Werte bleibt die Zeile leer.
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    if (overview == null) return const SizedBox.shrink();
    final colors = GainerDesign.colorsOf(context);
    final shown = overview.week.hasData ? overview.week : overview.month;
    final hasData = shown.hasData;
    final protein = shown.averageProteinGrams;
    final proteinText = protein == null ? '' : ' · Protein ${_grams(protein)}';
    final proteinSpoken = protein == null ? '' : ', Protein ${_grams(protein)}';
    final summary = hasData
        ? 'Ø ${shown.windowDays} Tage '
              '${_kcal(shown.averageKilocalories!)} kcal$proteinText'
        : 'Noch keine Einträge';
    // VoiceOver liest „Ø“ nicht verständlich vor; die Ansage schreibt aus.
    final spoken = hasData
        ? 'Durchschnitt der letzten ${shown.windowDays} Tage: '
              '${_kcal(shown.averageKilocalories!)} Kilokalorien$proteinSpoken'
        : 'Durchschnitt, noch keine Einträge';
    // Ruhige Verweiszeile unter dem Panel (Spec 9.4): Wert in `meta`, ein
    // Chevron in Steuerfarbe zeigt den Weg zur Durchschnittsseite.
    final card = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: GainerSizes.minHit),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.xxs,
          vertical: GainerSpacing.xs,
        ),
        child: Row(
          children: [
            Flexible(
              child: Text(
                summary,
                style: GainerTypography.meta.copyWith(
                  color: hasData ? colors.primaryText : colors.secondaryText,
                ),
              ),
            ),
            if (hasData) ...[
              const SizedBox(width: GainerSpacing.xxs),
              Icon(
                CupertinoIcons.chevron_forward,
                size: GainerDesign.glyph(context, 15),
                color: colors.control,
              ),
            ],
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.xxs),
      child: hasData
          ? GainerPressable(
              key: const ValueKey('nutrition-averages-entry'),
              onTap: () => showNutritionAverages(
                context,
                overview,
                initialDays: shown.windowDays,
              ),
              semanticLabel: spoken,
              borderRadius: BorderRadius.circular(GainerRadii.field),
              minSize: 0,
              child: card,
            )
          : Semantics(
              key: const ValueKey('nutrition-averages-entry'),
              label: spoken,
              excludeSemantics: true,
              child: card,
            ),
    );
  }
}

String _today(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

Future<void> showNutritionAverages(
  BuildContext context,
  NutritionAveragesOverview overview, {
  int initialDays = 7,
}) => showGainerSheet<void>(
  context: context,
  builder: (_) =>
      NutritionAveragesSheet(overview: overview, initialDays: initialDays),
);

/// Sheet „Durchschnitt“ mit Umschalter 7 Tage / 30 Tage.
class NutritionAveragesSheet extends StatefulWidget {
  const NutritionAveragesSheet({
    required this.overview,
    this.initialDays = 7,
    super.key,
  });

  final NutritionAveragesOverview overview;
  final int initialDays;

  @override
  State<NutritionAveragesSheet> createState() => _NutritionAveragesSheetState();
}

class _NutritionAveragesSheetState extends State<NutritionAveragesSheet> {
  late int _days = widget.initialDays;

  @override
  Widget build(BuildContext context) {
    final averages = _days == 7 ? widget.overview.week : widget.overview.month;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Durchschnitt'),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.m,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            children: [
              GainerSegmentedControl<int>(
                options: const {7: '7 Tage', 30: '30 Tage'},
                value: _days,
                onChanged: (value) => setState(() => _days = value),
              ),
              const SizedBox(height: GainerSpacing.m),
              if (!averages.hasData)
                _EmptyCard(days: averages.windowDays)
              else ...[
                _FigureCard(averages: averages),
                const SizedBox(height: GainerSpacing.m),
                // „Ø“ liest VoiceOver nicht verständlich, deshalb steht der
                // Bezug ausgeschrieben in der Fußnote. Die Makros tragen ihre
                // Farbmarke wie im Panel Tagesziel (R5 D.2).
                GainerGroupedSection(
                  header: 'Nährstoffe',
                  footer: 'Durchschnitt pro erfasstem Tag.',
                  children: [
                    _MacroRow(
                      label: 'Protein',
                      value: _grams(averages.averageProteinGrams),
                      macro: GainerMacro.protein,
                    ),
                    _MacroRow(
                      label: 'Kohlenhydrate',
                      value: _grams(averages.averageCarbohydrateGrams),
                      macro: GainerMacro.carbohydrate,
                    ),
                    _MacroRow(
                      label: 'Fett',
                      value: _grams(averages.averageFatGrams),
                      macro: GainerMacro.fat,
                    ),
                    _MacroRow(
                      label: 'Ballaststoffe',
                      value: _grams(averages.averageFiberGrams),
                    ),
                    _MacroRow(
                      label: 'Salz',
                      value: _grams(averages.averageSaltGrams),
                    ),
                  ],
                ),
                const SizedBox(height: GainerSpacing.m),
                _ChartCard(averages: averages),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Beschriftung links, Wert rechts. Bei großer Schrift steht der Wert unter
/// der Beschriftung, damit kein Wort mitten im Wort umbricht. Mit [macro]
/// steht die Farbmarke vor der Beschriftung (R5 D.2); VoiceOver liest sie
/// nicht.
class _MacroRow extends StatelessWidget {
  const _MacroRow({required this.label, required this.value, this.macro});

  final String label;
  final String value;
  final GainerMacro? macro;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final text = Text(
      label,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
    );
    final mark = macro;
    // Die Namen sind einzelne Wörter: Die Marke steht mittig zur Zeile.
    final labelText = mark == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GainerMacroDot(mark),
              const SizedBox(width: GainerMacroDot.gap),
              Flexible(child: text),
            ],
          );
    final valueText = Text(
      value,
      textAlign: TextAlign.right,
      style: GainerTypography.value.copyWith(color: colors.secondaryText),
    );
    // Eigener Knoten je Zeile: Sonst fasst VoiceOver alle Nährstoffe mit dem
    // Abschnittstitel zu einer einzigen Überschrift zusammen.
    return Semantics(
      container: true,
      label: '$label, $value',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.m,
            vertical: 11,
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [labelText, valueText],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: labelText),
                    const SizedBox(width: GainerSpacing.xs),
                    // „nicht erfasst“ ist länger als eine Zahl; beide Seiten
                    // dürfen umbrechen statt überzulaufen.
                    Flexible(child: valueText),
                  ],
                ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      child: Text(
        'Noch keine Einträge in den letzten $days Tagen.',
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
    );
  }
}

class _FigureCard extends StatelessWidget {
  const _FigureCard({required this.averages});
  final NutritionAverages averages;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final kcal = _kcal(averages.averageKilocalories!);
    final secondary = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Leitzahl als Anzeige (Spec 4.3): Zahl mit Einheit in Mono, das
          // Wort darunter in Geist.
          GainerReadout(
            key: const ValueKey('nutrition-averages-kcal'),
            value: kcal,
            unit: 'kcal',
            size: GainerReadoutSize.xl,
            semanticsLabel: 'Durchschnitt $kcal Kilokalorien pro erfasstem Tag',
          ),
          ExcludeSemantics(
            child: Text('Ø pro erfasstem Tag', style: secondary),
          ),
          const SizedBox(height: GainerSpacing.xs),
          Text(
            '${averages.loggedDays} von ${averages.windowDays} Tagen erfasst',
            style: GainerTypography.body.copyWith(color: colors.primaryText),
          ),
          if (averages.hasTarget) ...[
            const SizedBox(height: GainerSpacing.xs),
            Text(
              'Ziel Ø ${_kcal(averages.averageTargetKilocalories!)} kcal',
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
            Text(
              '${averages.daysWithinTarget} von ${averages.daysWithTarget} '
              'Tagen im Zielbereich ±10 %',
              style: secondary,
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.averages});
  final NutritionAverages averages;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final secondary = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    final first = averages.days.first.localDate;
    final last = averages.days.last.localDate;
    final empty = averages.windowDays - averages.loggedDays;
    // Tage ohne Eintrag: ruhig, aber mit 3:1 (mit „Kontrast erhöhen“
    // 4,5:1) zu sehen, im Diagramm wie in der Legende.
    final highContrast = MediaQuery.highContrastOf(context);
    final emptyColor = quietGraphic(colors, highContrast: highContrast);
    // Balken (Spec 3.4): ruhiger Ton mit Grafikkontrast zum Panel, der Balken
    // des jüngsten Tags in Textfarbe.
    final barColor = toneAtContrast(
      [colors.surface, colors.primaryText],
      graphicContrast(highContrast: highContrast),
      against: [colors.background, colors.surface],
    );
    return GainerCard(
      header: const GainerPanelHeader(kennung: 'Tageskalorien'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: GainerSpacing.xxs),
          Semantics(
            label:
                'Kalorien pro Tag, ${averages.loggedDays} von '
                '${averages.windowDays} Tagen erfasst',
            excludeSemantics: true,
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: CustomPaint(
                key: const ValueKey('nutrition-averages-chart'),
                painter: NutritionDailyBarsPainter(
                  days: averages.days,
                  barColor: barColor,
                  currentColor: colors.primaryText,
                  emptyColor: emptyColor,
                  targetColor: colors.secondaryText,
                  surfaceColor: colors.surface,
                ),
              ),
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(_shortDate(first), style: secondary)),
              Flexible(child: Text(_shortDate(last), style: secondary)),
            ],
          ),
          const SizedBox(height: GainerSpacing.xs),
          Wrap(
            spacing: GainerSpacing.m,
            runSpacing: GainerSpacing.xxs,
            children: [
              _LegendItem(color: barColor, label: 'Kalorien'),
              if (averages.hasTarget)
                _LegendItem(
                  color: colors.secondaryText,
                  label: 'Ziel',
                  dashed: true,
                ),
              if (empty > 0)
                _LegendItem(
                  color: emptyColor,
                  label: empty == 1
                      ? '1 Tag nichts erfasst'
                      : '$empty Tage nichts erfasst',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: dashed ? 2 : 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: GainerSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: GainerTypography.caption.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }
}

/// Balken je Kalendertag. Tage ohne Einträge bekommen keinen Nullbalken,
/// sondern nur einen ruhigen Strich an der Grundlinie. Das Tagesziel ist eine
/// gestrichelte Linie je Tag und folgt Zielwechseln im Zeitraum; sie liegt in
/// einer schmalen Fuge in [surfaceColor] und bleibt so auch auf Balken über
/// dem Ziel sichtbar.
class NutritionDailyBarsPainter extends CustomPainter {
  const NutritionDailyBarsPainter({
    required this.days,
    required this.barColor,
    required this.emptyColor,
    required this.targetColor,
    required this.surfaceColor,
    this.currentColor,
  });

  final List<NutritionAverageDay> days;
  final Color barColor;

  /// Balken des jüngsten Tags im Zeitraum; ohne Angabe wie [barColor].
  final Color? currentColor;
  final Color emptyColor;
  final Color targetColor;
  final Color surfaceColor;

  /// Obere Grenze der y-Achse: größter Wert oder Ziel, mit Luft darüber.
  static double maxOf(List<NutritionAverageDay> days) {
    var maxValue = 0.0;
    for (final day in days) {
      maxValue = math.max(maxValue, day.kilocalories ?? 0);
      maxValue = math.max(maxValue, day.targetKilocalories ?? 0);
    }
    return maxValue <= 0 ? 1 : maxValue * 1.15;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || days.isEmpty) return;
    final gap = days.length > 14 ? 2.0 : 8.0;
    final barWidth = (size.width - gap * (days.length - 1)) / days.length;
    final maxValue = maxOf(days);
    double yOf(double value) => size.height - size.height * value / maxValue;
    final bar = Paint()..color = barColor;
    final current = Paint()..color = currentColor ?? barColor;
    final empty = Paint()..color = emptyColor;
    final target = Paint()
      ..color = targetColor
      ..strokeWidth = 1.5;
    final joint = Paint()
      ..color = surfaceColor
      ..strokeWidth = 4.5;
    for (var i = 0; i < days.length; i++) {
      final x = i * (barWidth + gap);
      final kcal = days[i].kilocalories;
      if (kcal == null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, size.height - 3, barWidth, 3),
            const Radius.circular(1.5),
          ),
          empty,
        );
      } else {
        final top = math.min(yOf(kcal), size.height - 2);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(x, top, x + barWidth, size.height),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          i == days.length - 1 ? current : bar,
        );
      }
      if (days[i].targetKilocalories case final goal?) {
        final y = yOf(goal);
        canvas.drawLine(Offset(x, y), Offset(x + barWidth, y), joint);
        // Gestrichelt: Strichlänge passt sich der Balkenbreite an.
        final dash = math.max(2.0, math.min(4.0, barWidth / 3));
        for (var dx = x; dx < x + barWidth; dx += dash * 2) {
          canvas.drawLine(
            Offset(dx, y),
            Offset(math.min(dx + dash, x + barWidth), y),
            target,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant NutritionDailyBarsPainter old) =>
      old.days != days ||
      old.barColor != barColor ||
      old.currentColor != currentColor ||
      old.emptyColor != emptyColor ||
      old.targetColor != targetColor ||
      old.surfaceColor != surfaceColor;
}
