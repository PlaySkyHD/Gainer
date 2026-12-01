part of 'nutrition_screen_cupertino.dart';

/// Tageskarte in derselben Darstellung wie die Übersicht
/// ([GainerNutritionSummary]): Ring mit übrigen Kalorien, gegessen und Ziel
/// daneben, darunter Protein, Kohlenhydrate und Fett in ganzen Gramm und eine
/// Nebenzeile für Ballaststoffe und Salz. Ohne Ziele nur die Ist-Werte und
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
  /// („noch 60 g“) unter dem Balken.
  final _MacroCompleteness complete;
  NutritionDayTarget? get _goal => target?.target;
  final NutritionDayTargetResult? target;
  final VoidCallback onManage;
  final VoidCallback onDayKind;

  /// Breite, die der längste Makroname („Kohlenhydrate“) bei Textgröße 1
  /// braucht. Passen drei Spalten nicht, stapelt die Karte: Ring oben, ein
  /// Makro je Zeile, damit kein Name abgeschnitten wird.
  static const _macroColumnWidth = 92.0;
  static const _ringDiameter = 132.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final goal = _goal;
    final kind = target?.kind;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Die Karte gibt beim Drücken leicht nach. Der Tagesart-Chip steht über
    // ihr statt darin: Ein gehaltener Druck auf den Chip würde sonst auch die
    // Karte hineindrücken, weil beide Gesten den Zeiger bekommen.
    final card = GainerPressable(
      key: const ValueKey('nutrition-target-card'),
      onTap: onManage,
      semanticHint: goal == null
          ? 'Tagesziele festlegen'
          : 'Tagesziele verwalten',
      effect: GainerPressEffect.scale,
      minSize: 0,
      child: GainerCard(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final column = (constraints.maxWidth - 2 * GainerSpacing.s) / 3;
            final stacked =
                column < _macroColumnWidth * scale ||
                !_captionsFit(context, _macros(colors, goal), column);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stacked)
                  _stackedSummary(colors, goal)
                else
                  GainerNutritionSummary(
                    key: const ValueKey('nutrition-day-summary'),
                    eaten: _fmtKcal(_eaten),
                    target: goal == null ? null : _fmtKcal(_target(goal)),
                    remaining: goal == null
                        ? null
                        : _fmtKcal(_remaining(goal).abs()),
                    exceeded: goal != null && _remaining(goal) < 0,
                    progress: goal == null ? 0 : _progress(goal),
                    macros: _macros(colors, goal),
                    secondary: _secondary(),
                    ringDiameter: _ringDiameter,
                    ringKey: const ValueKey('nutrition-kcal-ring'),
                    centreKey: const ValueKey('nutrition-kcal-centre'),
                  ),
                if (goal == null) ...[
                  const SizedBox(height: GainerSpacing.m),
                  Text(
                    'Tagesziele festlegen',
                    textAlign: TextAlign.center,
                    style: GainerTypography.body.copyWith(
                      color: colors.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            );
          },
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
    return target <= 0 ? 0 : (_eaten / target).clamp(0.0, 1.0);
  }

  /// Wert „105 / 165 g“ bzw. „105 g“ ohne Ziel; ohne erfassten Wert „nicht
  /// erfasst“ statt eines leeren Balkens, der wie 0 aussähe.
  static String _value(double? consumed, double? goal, {int decimals = 0}) {
    if (consumed == null) return 'nicht erfasst';
    String grams(double value) => _formatNumber(value, decimals: decimals);
    return goal == null
        ? '${grams(consumed)} g'
        : '${grams(consumed)} / ${grams(goal)} g';
  }

  List<GainerMacroValue> _macros(
    GainerColors colors,
    NutritionDayTarget? goal,
  ) => [
    for (final (name, consumed, target, color, known) in [
      (
        'Protein',
        totals.proteinGrams,
        goal?.proteinGrams,
        colors.protein,
        complete.protein,
      ),
      (
        'Kohlenhydrate',
        totals.carbohydrateGrams,
        goal?.carbohydrateGrams,
        colors.carbohydrate,
        complete.carbohydrate,
      ),
      ('Fett', totals.fatGrams, goal?.fatGrams, colors.fat, complete.fat),
    ])
      GainerMacroValue(
        name: name,
        color: color,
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

  /// Ob jeder Rest („123 g über Ziel“) einzeilig in eine Spalte passt; die
  /// feste Spaltenbreite misst nur den längsten Namen.
  static bool _captionsFit(
    BuildContext context,
    List<GainerMacroValue> macros,
    double column,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    for (final macro in macros) {
      final text = macro.remaining;
      if (text == null) continue;
      final painter = TextPainter(
        text: TextSpan(text: text, style: GainerTypography.caption),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width > column) return false;
    }
    return true;
  }

  /// Ballaststoffe (Mindestziel) und Salz (Obergrenze, mit Zehntel) als
  /// ruhige Nebenzeile.
  String _secondary() => [
    'Ballaststoffe ${_value(totals.fiberGrams, target?.effectiveFiberGrams)}',
    'Salz ${_value(totals.saltGrams, target?.effectiveSaltGrams, decimals: 1)}',
  ].join(' · ');

  /// Große Schrift oder schmaler Bildschirm: Ring oben, gegessen und Ziel
  /// darunter, dann ein Makro je Zeile in voller Größe. Ring und Balken sind
  /// dieselben Bausteine wie in [GainerNutritionSummary].
  Widget _stackedSummary(GainerColors colors, NutritionDayTarget? goal) {
    final eaten = _Figure(
      key: const ValueKey('nutrition-kcal-eaten'),
      value: _fmtKcal(_eaten),
      label: 'kcal gegessen',
    );
    final macros = _macros(colors, goal);
    return Column(
      key: const ValueKey('nutrition-day-summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (goal != null) ...[
          Center(
            child: GainerCalorieRing(
              key: const ValueKey('nutrition-kcal-ring'),
              centreKey: const ValueKey('nutrition-kcal-centre'),
              progress: _progress(goal),
              exceeded: _remaining(goal) < 0,
              value: _fmtKcal(_remaining(goal).abs()),
              label: _remaining(goal) < 0 ? 'kcal zu viel' : 'kcal übrig',
              diameter: 208,
            ),
          ),
          const SizedBox(height: GainerSpacing.s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: eaten),
              const SizedBox(width: GainerSpacing.s),
              Expanded(
                child: _Figure(
                  key: const ValueKey('nutrition-kcal-goal'),
                  value: _fmtKcal(_target(goal)),
                  label: 'kcal Ziel',
                ),
              ),
            ],
          ),
        ] else
          eaten,
        const SizedBox(height: GainerSpacing.m),
        Column(
          key: const ValueKey('nutrition-day-macros'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, macro) in macros.indexed) ...[
              if (index > 0) const SizedBox(height: GainerSpacing.s),
              _StackedMacro(macro: macro),
            ],
          ],
        ),
        const SizedBox(height: GainerSpacing.s),
        Text(
          _secondary(),
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ],
    );
  }
}

/// Ein Makro bei großer Schrift: Name und Wert ungekürzt, darunter der
/// Balken wie in der Zusammenfassung.
class _StackedMacro extends StatelessWidget {
  const _StackedMacro({required this.macro});

  final GainerMacroValue macro;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final fraction = macro.target;
    return Semantics(
      label: [
        '${macro.name} ${macro.value.replaceAll(' / ', ' von ')}',
        ?macro.remaining,
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: macro.color,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 8),
              ),
              const SizedBox(width: GainerSpacing.xxs),
              Flexible(
                child: Text(
                  macro.name,
                  style: GainerTypography.caption.copyWith(
                    color: colors.secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            macro.value,
            style: GainerTypography.body.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.primaryText,
            ),
          ),
          if (fraction != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            GainerProgressBar(
              consumed: fraction,
              target: 1,
              height: 4,
              warnWhenExceeded: false,
              color: macro.exceeded ? colors.warning : macro.color,
            ),
          ],
          if (macro.remaining case final text?) ...[
            const SizedBox(height: 2),
            Text(
              text,
              key: ValueKey('nutrition-macro-remaining-${macro.name}'),
              style: GainerTypography.caption.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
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

/// Große Zahl mit kleiner Beschriftung darunter.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, super.key});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: GainerTypography.title.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: colors.primaryText,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ],
      ),
    );
  }
}
