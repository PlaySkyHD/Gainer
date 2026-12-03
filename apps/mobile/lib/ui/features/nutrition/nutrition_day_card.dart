part of 'nutrition_screen_cupertino.dart';

/// Panel Tagesziel in derselben Darstellung wie die Übersicht
/// ([GainerNutritionSummary], Spec 9.4, R5 D.1, D.2): Kalorienbogen mit den
/// übrigen Kalorien in der Mitte, gegessen und Ziel daneben (ab Textgröße
/// 1,3 die Leitskala), darunter Protein, Kohlenhydrate und Fett als
/// farbige Makrobalken in ganzen Gramm, zuletzt eine Nebenzeile für
/// Ballaststoffe und Salz. Ab Textgröße 1,15 oder wenn drei Spalten nicht
/// passen, stehen die Makros als Zeilen. Ohne Ziele nur die Ist-Werte und
/// der Weg zu den Zielen.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.totals,
    required this.target,
    this.complete = _MacroCompleteness.none,
    required this.onManage,
    required this.onDayKind,
  });

  final NutritionTotals totals;

  /// Welche Makros alle Einträge des Tages kennen; nur dann steht der Rest
  /// („noch 60 g“) unter der Skala.
  final _MacroCompleteness complete;
  NutritionDayTarget? get _goal => target?.target;
  final NutritionDayTargetResult? target;
  final VoidCallback onManage;
  final VoidCallback onDayKind;

  @override
  Widget build(BuildContext context) {
    final goal = _goal;
    final kind = target?.kind;
    // Das Panel hebt sich beim Drücken hervor. Der Tagesart-Chip steht über
    // ihm statt darin: Ein gehaltener Druck auf den Chip würde sonst auch das
    // Panel hervorheben, weil beide Gesten den Zeiger bekommen.
    final card = GainerPressable(
      key: const ValueKey('nutrition-target-card'),
      onTap: onManage,
      semanticHint: goal == null
          ? 'Tagesziele festlegen'
          : 'Tagesziele verwalten',
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      minSize: 0,
      child: GainerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerNutritionSummary(
              key: const ValueKey('nutrition-day-summary'),
              eaten: _fmtKcal(_eaten),
              target: goal == null ? null : _fmtKcal(_target(goal)),
              remaining: goal == null ? null : _fmtKcal(_remaining(goal).abs()),
              exceeded: goal != null && _remaining(goal) < 0,
              progress: goal == null ? 0 : _progress(goal),
              macros: _macros(goal),
              secondary: _secondary(),
              ringKey: const ValueKey('nutrition-kcal-ring'),
              centreKey: const ValueKey('nutrition-kcal-centre'),
            ),
            if (goal == null) ...[
              const SizedBox(height: GainerSpacing.m),
              const _SetTargetsCue(),
            ],
          ],
        ),
      ),
    );
    // Tagesart nur, wenn es ein Ruhetag-Ziel gibt.
    if (kind == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: NutritionDayKindChip(
            kind: kind,
            manual: target!.manual,
            onTap: onDayKind,
          ),
        ),
        const SizedBox(height: GainerSpacing.xxs),
        card,
      ],
    );
  }

  /// Ganze Kilokalorien, damit „übrig“ zu den angezeigten Zahlen passt.
  double get _eaten => totals.kilocalories.roundToDouble();
  double _target(NutritionDayTarget goal) => goal.kilocalories.roundToDouble();
  double _remaining(NutritionDayTarget goal) => _target(goal) - _eaten;
  double _progress(NutritionDayTarget goal) {
    final target = _target(goal);
    return target <= 0 ? 0 : _eaten / target;
  }

  /// Wert „105 / 165 g“ bzw. „105 g“ ohne Ziel; ohne erfassten Wert „nicht
  /// erfasst“ statt einer leeren Skala, die wie 0 aussähe.
  static String _value(double? consumed, double? goal, {int decimals = 0}) {
    if (consumed == null) return 'nicht erfasst';
    String grams(double value) => _formatNumber(value, decimals: decimals);
    return goal == null
        ? '${grams(consumed)} g'
        : '${grams(consumed)} / ${grams(goal)} g';
  }

  /// Makros in fester Reihenfolge, jedes ausdrücklich mit seiner
  /// Domänenfarbe (R5 D.2), nicht nur über die Position.
  List<GainerMacroValue> _macros(NutritionDayTarget? goal) => [
    for (final (macro, name, consumed, target, known) in [
      (
        GainerMacro.protein,
        'Protein',
        totals.proteinGrams,
        goal?.proteinGrams,
        complete.protein,
      ),
      (
        GainerMacro.carbohydrate,
        'Kohlenhydrate',
        totals.carbohydrateGrams,
        goal?.carbohydrateGrams,
        complete.carbohydrate,
      ),
      (GainerMacro.fat, 'Fett', totals.fatGrams, goal?.fatGrams, complete.fat),
    ])
      GainerMacroValue(
        macro: macro,
        name: name,
        value: _value(consumed, target),
        target: consumed == null || target == null || target <= 0
            ? null
            : consumed / target,
        exceeded: macroOverTarget(consumed: consumed, target: target),
        remaining: macroRemainingCaption(
          consumed: consumed,
          target: target,
          complete: known,
        ),
      ),
  ];

  /// Ballaststoffe (Mindestziel) und Salz (Obergrenze, mit Zehntel) als
  /// ruhige Nebenzeile.
  String _secondary() => [
    'Ballaststoffe ${_value(totals.fiberGrams, target?.effectiveFiberGrams)}',
    'Salz ${_value(totals.saltGrams, target?.effectiveSaltGrams, decimals: 1)}',
  ].join(' · ');
}

/// „Tagesziele festlegen“ im Panel ohne Ziel: Aktionssymbol und Beschriftung
/// in 500 wie eine Zeilenaktion (Spec 3.4, R5 E #6). Tippen nimmt das ganze
/// Panel an, deshalb ist der Hinweis selbst kein zweiter Knopf.
class _SetTargetsCue extends StatelessWidget {
  const _SetTargetsCue();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ExcludeSemantics(
      child: Row(
        children: [
          const GainerActionGlyph(CupertinoIcons.add),
          const SizedBox(width: GainerSpacing.xs),
          Flexible(
            child: Text(
              'Tagesziele festlegen',
              style: GainerTypography.body.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ob alle Einträge eines Tages Protein, Kohlenhydrate und Fett kennen.
/// Fehlt der Wert bei einem Eintrag, wäre die Tagessumme nur eine Teilsumme.
class _MacroCompleteness {
  const _MacroCompleteness({
    required this.protein,
    required this.carbohydrate,
    required this.fat,
  });

  static const none = _MacroCompleteness(
    protein: false,
    carbohydrate: false,
    fat: false,
  );

  factory _MacroCompleteness.of(List<NutritionEntry> entries) =>
      _MacroCompleteness(
        protein: entries.every((e) => e.per100Grams.proteinGrams != null),
        carbohydrate: entries.every(
          (e) => e.per100Grams.carbohydrateGrams != null,
        ),
        fat: entries.every((e) => e.per100Grams.fatGrams != null),
      );

  final bool protein;
  final bool carbohydrate;
  final bool fat;
}
