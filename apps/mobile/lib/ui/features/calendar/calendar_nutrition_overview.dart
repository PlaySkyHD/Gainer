import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../nutrition/macro_remaining.dart';
import '../nutrition/nutrition_day_kind.dart';
import 'calendar_format.dart';
import 'calendar_view_model.dart';

/// Ernährung eines Tages für den schnellen Blick, in der kompakten Form von
/// [GainerNutritionSummary]: Ring mit den übrigen Kalorien, darunter gegessen
/// und Ziel, daneben je Makro der Rest mit Balken. Ohne Ziel gibt es keinen
/// Ring, nur die gegessene Menge. Die ganze Karte öffnet den Essen-Tab.
class CalendarNutritionOverview extends StatelessWidget {
  const CalendarNutritionOverview({
    required this.nutrition,
    required this.onTap,
    this.onDayKind,
    super.key,
  });

  final CalendarNutrition nutrition;
  final VoidCallback onTap;

  /// Öffnet „Zählt als“; der Chip erscheint nur mit Ruhetag-Ziel.
  final VoidCallback? onDayKind;

  /// Ab dieser Textgröße oder unter dieser Breite steht die Tagesart unter
  /// dem Titel, damit „Ruhetag · manuell“ nicht gekürzt wird.
  static const _stackScale = 1.2;
  static const _narrowWidth = 360.0;

  /// Kompakter Ring für die Übersicht; bei großer Schrift wächst er mit,
  /// damit die übrigen Kalorien in der Mitte lesbar bleiben.
  static const _ringDiameter = 96.0;
  static const _largeRingDiameter = 128.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final narrow = MediaQuery.sizeOf(context).width < _narrowWidth;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > _stackScale || narrow;
    final summary = _Summary.of(nutrition);
    final chip = switch (nutrition.target?.kind) {
      final kind? => NutritionDayKindChip(
        kind: kind,
        manual: nutrition.target!.manual,
        onTap: onDayKind,
      ),
      null => null,
    };
    return Semantics(
      container: true,
      button: true,
      label: summary.semanticsLabel(nutrition),
      onTap: onTap,
      // Kein excludeSemantics: Der Chip ist ein eigener Knoten (siehe
      // NutritionDayKindChip) und muss für VoiceOver erreichbar bleiben. Der
      // übrige Karteninhalt steht schon in der Beschriftung.
      child: CupertinoButton(
        key: const ValueKey('calendar-nutrition-card'),
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        pressedOpacity: .7,
        onPressed: onTap,
        child: SizedBox(
          width: double.infinity,
          child: GainerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          'Ernährung',
                          style: GainerTypography.cardTitle.copyWith(
                            color: colors.primaryText,
                          ),
                        ),
                      ),
                    ),
                    if (chip != null && !stacked) ...[
                      Flexible(child: chip),
                      const SizedBox(width: GainerSpacing.xs),
                    ],
                    Icon(
                      CupertinoIcons.chevron_forward,
                      size: 16,
                      color: colors.placeholderText,
                    ),
                  ],
                ),
                // Bei großer Schrift steht die Tagesart in eigener Zeile.
                if (chip != null && stacked) ...[
                  const SizedBox(height: GainerSpacing.xs),
                  Align(alignment: Alignment.centerLeft, child: chip),
                ],
                const SizedBox(height: GainerSpacing.s),
                ExcludeSemantics(
                  child: _summary(
                    context,
                    summary,
                    ringDiameter: stacked && !narrow
                        ? _largeRingDiameter
                        : _ringDiameter,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(
    BuildContext context,
    _Summary summary, {
    required double ringDiameter,
  }) {
    final colors = GainerDesign.colorsOf(context);
    final macros = [
      _macro(
        'Protein',
        nutrition.proteinGrams,
        nutrition.targetProteinGrams,
        colors.protein,
        complete: nutrition.proteinComplete,
      ),
      _macro(
        'Kohlenhydrate',
        nutrition.carbohydrateGrams,
        nutrition.targetCarbohydrateGrams,
        colors.carbohydrate,
        complete: nutrition.carbohydrateComplete,
      ),
      _macro(
        'Fett',
        nutrition.fatGrams,
        nutrition.targetFatGrams,
        colors.fat,
        complete: nutrition.fatComplete,
      ),
    ];
    final target = nutrition.targetKilocalories;
    // Für den schnellen Blick: übrige Kalorien im Ring, je Makro nur der
    // Rest. Ballaststoffe, Salz und die Einzelwerte stehen im Essen-Tab.
    return GainerNutritionSummary(
      key: const ValueKey('calendar-nutrition-summary'),
      ringKey: const ValueKey('calendar-nutrition-ring'),
      centreKey: const ValueKey('calendar-nutrition-centre'),
      compact: true,
      ringDiameter: ringDiameter,
      eaten: calendarWholeNumber(summary.eaten),
      target: target == null ? null : calendarWholeNumber(target),
      remaining: target == null
          ? null
          : calendarWholeNumber(summary.remaining.abs()),
      exceeded: summary.exceeded,
      progress: summary.progress,
      macros: macros,
    );
  }

  /// „161 / 260 g“ in ganzen Gramm mit Balken zum Ziel und dem Rest
  /// („noch 99 g“), wenn alle Einträge das Makro kennen; ohne Ziel „161 g“
  /// ohne Balken, ohne erfassten Wert „nicht erfasst“.
  GainerMacroValue _macro(
    String name,
    double? value,
    double? target,
    Color color, {
    required bool complete,
  }) => GainerMacroValue(
    name: name,
    color: color,
    value: value == null ? 'nicht erfasst' : calendarGramsOf(value, target),
    target: target == null || target <= 0 ? null : (value ?? 0) / target,
    exceeded: macroOverTarget(consumed: value ?? 0, target: target),
    remaining: macroRemainingCaption(
      consumed: value,
      target: target,
      complete: complete,
    ),
  );
}

/// Werte für Ring und VoiceOver, aus ganzen Kilokalorien gerechnet, damit
/// „übrig“ zu den angezeigten Zahlen passt.
class _Summary {
  const _Summary({
    required this.eaten,
    required this.remaining,
    required this.progress,
    required this.exceeded,
  });

  factory _Summary.of(CalendarNutrition nutrition) {
    final eaten = nutrition.kilocalories.roundToDouble();
    final target = nutrition.targetKilocalories?.roundToDouble();
    if (target == null) {
      return _Summary(eaten: eaten, remaining: 0, progress: 0, exceeded: false);
    }
    final remaining = target - eaten;
    return _Summary(
      eaten: eaten,
      remaining: remaining,
      progress: target <= 0 ? 0 : (eaten / target).clamp(0.0, 1.0),
      exceeded: remaining < 0,
    );
  }

  final double eaten;

  /// Ziel minus gegessen; negativ, wenn das Ziel überschritten ist.
  final double remaining;
  final double progress;
  final bool exceeded;

  String semanticsLabel(CalendarNutrition nutrition) {
    final target = nutrition.targetKilocalories;
    String macro(
      String name,
      double? value,
      double? goal, {
      int decimals = 0,
      bool complete = false,
    }) => value == null
        ? '$name nicht erfasst'
        : [
            '$name ${calendarGrams(value, goal, decimals: decimals)}',
            ?macroRemainingCaption(
              consumed: value,
              target: goal,
              complete: complete,
            ),
          ].join(', ');
    final left = formatGermanNumber(remaining.abs(), maxDecimals: 0);
    return [
      'Ernährung: ${calendarKcal(eaten, null)} gegessen',
      if (target != null) ...[
        '$left kcal ${exceeded ? 'zu viel' : 'übrig'}',
        'Ziel ${calendarKcal(target, null)}',
      ],
      macro(
        'Protein',
        nutrition.proteinGrams,
        nutrition.targetProteinGrams,
        complete: nutrition.proteinComplete,
      ),
      macro(
        'Kohlenhydrate',
        nutrition.carbohydrateGrams,
        nutrition.targetCarbohydrateGrams,
        complete: nutrition.carbohydrateComplete,
      ),
      macro(
        'Fett',
        nutrition.fatGrams,
        nutrition.targetFatGrams,
        complete: nutrition.fatComplete,
      ),
      macro('Ballaststoffe', nutrition.fiberGrams, nutrition.targetFiberGrams),
      macro(
        'Salz',
        nutrition.saltGrams,
        nutrition.targetSaltGrams,
        decimals: 1,
      ),
    ].join(', ');
  }
}
