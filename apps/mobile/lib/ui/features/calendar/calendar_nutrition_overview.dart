import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../nutrition/activity_adjustment_view.dart'
    show ActivityAdjustmentTexts;
import '../nutrition/macro_remaining.dart';
import '../nutrition/nutrition_day_kind.dart';
import 'calendar_format.dart';
import 'calendar_view_model.dart';

/// Panel „ERNÄHRUNG“ für den schnellen Blick (Spec 9.1) in der Form von
/// [GainerNutritionSummary]: Kalorienbogen mit „kcal übrig“ in der Mitte,
/// daneben gegessen und Ziel (ab Textgröße 1,3 Leitzahl und Leitskala),
/// darunter die Makros mit ihren Domänenfarben (R5 D.1, D.2). Ohne Ziel
/// gibt es keine Grafik, nur die gegessene Menge. Rechts im Kopf stehen
/// die Tagesart und ein Chevron; das ganze Panel öffnet den Essen-Tab.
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
  /// der Kennung, damit „Ruhetag · manuell“ nicht gekürzt wird.
  static const _stackScale = 1.2;
  static const _narrowWidth = 360.0;

  @override
  Widget build(BuildContext context) {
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
      label: summary.semanticsLabel(nutrition),
      // Kein excludeSemantics: Der Chip ist ein eigener Knoten (siehe
      // NutritionDayKindChip) und muss für VoiceOver erreichbar bleiben. Der
      // übrige Panelinhalt steht schon in der Beschriftung.
      child: GainerPressable(
        key: const ValueKey('calendar-nutrition-card'),
        onTap: onTap,
        minSize: 0,
        borderRadius: BorderRadius.circular(GainerRadii.panel),
        child: GainerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(chip: stacked ? null : chip),
              // Bei großer Schrift steht die Tagesart in eigener Zeile.
              if (chip != null && stacked) ...[
                const SizedBox(height: GainerSpacing.xs),
                Align(alignment: Alignment.centerLeft, child: chip),
              ],
              const SizedBox(height: GainerSpacing.s),
              ExcludeSemantics(child: _summary(summary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(_Summary summary) {
    final macros = [
      _macro(
        GainerMacro.protein,
        'Protein',
        nutrition.proteinGrams,
        nutrition.targetProteinGrams,
        complete: nutrition.proteinComplete,
      ),
      _macro(
        GainerMacro.carbohydrate,
        'Kohlenhydrate',
        nutrition.carbohydrateGrams,
        nutrition.targetCarbohydrateGrams,
        complete: nutrition.carbohydrateComplete,
      ),
      _macro(
        GainerMacro.fat,
        'Fett',
        nutrition.fatGrams,
        nutrition.targetFatGrams,
        complete: nutrition.fatComplete,
      ),
    ];
    final target = nutrition.targetKilocalories;
    // Für den schnellen Blick: übrige Kalorien als Leitzahl, je Makro nur
    // der Rest. Ballaststoffe, Salz und die Einzelwerte stehen im Essen-Tab.
    // Kompakt, damit der Protein-Rest im ersten Bildschirm über der
    // Tableiste steht (Council R4 N5); der Essen-Tab zeigt den großen Bogen.
    return GainerNutritionSummary(
      key: const ValueKey('calendar-nutrition-summary'),
      compact: true,
      ringKey: const ValueKey('calendar-nutrition-ring'),
      centreKey: const ValueKey('calendar-nutrition-centre'),
      eaten: calendarWholeNumber(summary.eaten),
      target: target == null ? null : calendarWholeNumber(target),
      remaining: target == null
          ? null
          : calendarWholeNumber(summary.remaining.abs()),
      exceeded: summary.exceeded,
      progress: summary.progress,
      macros: macros,
      targetNote: switch (nutrition.target?.activityAdjustmentKcal) {
        null || 0 => null,
        final kcal => 'inkl. ${ActivityAdjustmentTexts.signed(kcal)} Aktivität',
      },
    );
  }

  /// „161 / 260 g“ in ganzen Gramm mit Balken zum Ziel und dem Rest
  /// („noch 99 g“), wenn alle Einträge das Makro kennen; ohne Ziel „161 g“
  /// ohne Balken, ohne erfassten Wert „nicht erfasst“. [macro] wählt die
  /// Domänenfarbe ausdrücklich, nicht über die Position.
  GainerMacroValue _macro(
    GainerMacro macro,
    String name,
    double? value,
    double? target, {
    required bool complete,
  }) => GainerMacroValue(
    macro: macro,
    name: name,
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

/// Kopf des Panels: Kennung „ERNÄHRUNG“, rechts die Tagesart und ein
/// Chevron in `control`. Die Kennung steht schon in der Beschriftung des
/// Panels.
class _Header extends StatelessWidget {
  const _Header({this.chip});

  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final dayKind = chip;
    return Row(
      children: [
        const Expanded(
          child: ExcludeSemantics(child: GainerKennung('Ernährung')),
        ),
        if (dayKind != null) ...[
          Flexible(child: dayKind),
          const SizedBox(width: GainerSpacing.xs),
        ],
        Icon(CupertinoIcons.chevron_forward, size: 16, color: colors.control),
      ],
    );
  }
}

/// Werte für Skala und VoiceOver, aus ganzen Kilokalorien gerechnet, damit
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

  /// „inklusive plus 390 Kilokalorien Aktivität“; ohne Ausgleich nichts.
  static String? _activitySpoken(int kcal) => switch (kcal) {
    0 => null,
    > 0 => 'inklusive plus ${formatGermanNumber(kcal)} Kilokalorien Aktivität',
    _ => 'inklusive minus ${formatGermanNumber(-kcal)} Kilokalorien Aktivität',
  };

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
        '$left kcal ${exceeded ? 'über Ziel' : 'übrig'}',
        'Ziel ${calendarKcal(target, null)}',
        ?_activitySpoken(nutrition.target?.activityAdjustmentKcal ?? 0),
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
