part of 'nutrition_screen_cupertino.dart';

/// Tageskarte: Kalorien als Ring wie in der Übersicht (übrig in der Mitte,
/// gegessen und Ziel daneben), darunter Protein, Kohlenhydrate und Fett in
/// ganzen Gramm, sekundär Ballaststoffe und Salz. Ohne Ziele nur die
/// Ist-Werte und der Weg zu den Zielen.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.totals,
    required this.target,
    required this.onManage,
    required this.onDayKind,
  });

  final NutritionTotals totals;
  final NutritionDayTargetResult? target;
  final VoidCallback onManage;
  final VoidCallback onDayKind;

  /// Ab dieser Schriftgröße passen Ring mit Zahlen daneben und drei
  /// Makrospalten nicht mehr in voller Größe.
  static const _stackThreshold = 1.25;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final goal = target?.target;
    final kind = target?.kind;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > _stackThreshold;
    final macros = _macros(colors, goal);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: _energySemantics(goal),
              excludeSemantics: true,
              child: _energy(colors, goal, stacked: stacked),
            ),
            const SizedBox(height: GainerSpacing.l),
            Column(
              key: const ValueKey('nutrition-day-macros'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: stacked
                  ? _stackedMacros(colors, macros)
                  : _columnMacros(colors, macros),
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
  String _energySemantics(NutritionDayTarget? goal) {
    final eaten = totals.kilocalories.roundToDouble();
    if (goal == null) return 'Tageskalorien ${_fmtKcal(eaten)} Kilokalorien';
    final remaining = goal.kilocalories.roundToDouble() - eaten;
    return [
      'Tageskalorien ${_fmtKcal(eaten)} von '
          '${_fmtKcal(goal.kilocalories)} Kilokalorien',
      remaining >= 0
          ? '${_fmtKcal(remaining)} übrig'
          : '${_fmtKcal(-remaining)} über dem Ziel',
    ].join(', ');
  }

  Widget _energy(
    GainerColors colors,
    NutritionDayTarget? goal, {
    required bool stacked,
  }) {
    final eaten = totals.kilocalories.roundToDouble();
    final diameter = stacked ? 208.0 : 148.0;
    if (goal == null) {
      return Center(
        child: _CalorieRing(
          progress: 0,
          showKnob: false,
          exceeded: false,
          value: _fmtKcal(eaten),
          label: 'kcal gegessen',
          diameter: diameter,
        ),
      );
    }
    final target = goal.kilocalories.roundToDouble();
    final remaining = target - eaten;
    final ring = _CalorieRing(
      progress: target <= 0 ? 0 : (eaten / target).clamp(0.0, 1.0),
      showKnob: true,
      exceeded: remaining < 0,
      value: _fmtKcal(remaining.abs()),
      label: remaining < 0 ? 'kcal über' : 'kcal übrig',
      diameter: diameter,
    );
    final eatenFigure = _Figure(
      key: const ValueKey('nutrition-kcal-eaten'),
      value: _fmtKcal(eaten),
      label: 'gegessen',
    );
    final goalFigure = _Figure(
      key: const ValueKey('nutrition-kcal-goal'),
      value: _fmtKcal(target),
      label: 'Ziel',
    );
    if (stacked) {
      return Column(
        children: [
          ring,
          const SizedBox(height: GainerSpacing.s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: eatenFigure),
              const SizedBox(width: GainerSpacing.s),
              Expanded(child: goalFigure),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: eatenFigure),
        ring,
        Expanded(child: goalFigure),
      ],
    );
  }

  List<_MacroSpec> _macros(GainerColors colors, NutritionDayTarget? goal) => [
    _MacroSpec(
      name: 'Protein',
      consumed: totals.proteinGrams,
      goal: goal?.proteinGrams,
      tint: colors.protein,
    ),
    _MacroSpec(
      name: 'Kohlenhydrate',
      consumed: totals.carbohydrateGrams,
      goal: goal?.carbohydrateGrams,
      tint: colors.carbohydrate,
    ),
    _MacroSpec(
      name: 'Fett',
      consumed: totals.fatGrams,
      goal: goal?.fatGrams,
      tint: colors.fat,
    ),
    _MacroSpec(
      name: 'Ballaststoffe',
      consumed: totals.fiberGrams,
      goal: target?.effectiveFiberGrams,
      minimum: true,
      secondary: true,
    ),
    _MacroSpec(
      name: 'Salz',
      consumed: totals.saltGrams,
      goal: target?.effectiveSaltGrams,
      barColor: colors.secondaryText,
      secondary: true,
      // Bei 6 g Obergrenze zählt das Zehntel.
      decimals: 1,
    ),
  ];

  /// Große Schrift: eine Zeile je Wert, damit Namen und Zahlen in voller
  /// Größe stehen statt abgeschnitten oder verkleinert.
  List<Widget> _stackedMacros(GainerColors colors, List<_MacroSpec> macros) => [
    for (final (index, macro) in macros.indexed) ...[
      if (index > 0) const SizedBox(height: GainerSpacing.s),
      _macroBody(colors, macro, stacked: true),
    ],
  ];

  List<Widget> _columnMacros(GainerColors colors, List<_MacroSpec> macros) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, macro) in macros.take(3).indexed) ...[
          if (index > 0) const SizedBox(width: GainerSpacing.m),
          Expanded(child: _macroBody(colors, macro)),
        ],
      ],
    ),
    const SizedBox(height: GainerSpacing.m),
    // Ballaststoffe (Mindestziel) und Salz (Obergrenze) sekundär und
    // zentriert in eigener Zeile, je so breit wie eine Makrospalte.
    LayoutBuilder(
      builder: (context, constraints) {
        final column = (constraints.maxWidth - 2 * GainerSpacing.m) / 3;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: column, child: _macroBody(colors, macros[3])),
            const SizedBox(width: GainerSpacing.m),
            SizedBox(width: column, child: _macroBody(colors, macros[4])),
          ],
        );
      },
    ),
  ];

  /// [_MacroSpec.minimum] markiert Mindestziele: Über dem Ziel gibt es keine
  /// Warnfarbe. [_MacroSpec.tint] färbt Punkt und Balken eines Makros; der
  /// Text bleibt in Textfarbe. [_MacroSpec.barColor] färbt nur den Balken
  /// (z. B. Salz neutral). Ohne erfassten Wert steht „nicht erfasst“ statt
  /// eines leeren Balkens, der wie 0 aussähe.
  Widget _macroBody(
    GainerColors colors,
    _MacroSpec macro, {
    bool stacked = false,
  }) {
    final _MacroSpec(
      :name,
      :consumed,
      :goal,
      :minimum,
      :tint,
      :barColor,
      :secondary,
      :decimals,
    ) = macro;
    String grams(double value) => _formatNumber(value, decimals: decimals);
    final missing = consumed == null;
    final text = missing
        ? 'nicht erfasst'
        : goal == null
        ? '${grams(consumed)} g'
        : '${grams(consumed)} / ${grams(goal)} g';
    final valueStyle = secondary || missing
        ? GainerTypography.label.copyWith(color: colors.secondaryText)
        : GainerTypography.value.copyWith(
            color: colors.primaryText,
            fontWeight: FontWeight.w600,
          );
    final valueText = Text(
      text,
      maxLines: stacked ? null : 1,
      style: valueStyle,
    );
    return Semantics(
      label: missing
          ? '$name nicht erfasst'
          : goal == null
          ? '$name, ${grams(consumed)} g'
          : '$name, ${grams(consumed)} von ${grams(goal)} g',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (tint != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tint,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 8),
                ),
                const SizedBox(width: GainerSpacing.xxs),
              ],
              Flexible(
                child: Text(
                  name,
                  maxLines: stacked ? null : 1,
                  overflow: stacked ? null : TextOverflow.ellipsis,
                  style: GainerTypography.caption.copyWith(
                    color: colors.secondaryText,
                    fontWeight: secondary ? null : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          // Gestapelt steht die Zahl in voller Größe; in Spalten darf sie bei
          // langen Zielwerten minimal verkleinern statt umzubrechen.
          if (stacked)
            valueText
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: valueText,
            ),
          if (goal != null && !missing) ...[
            const SizedBox(height: GainerSpacing.xxs),
            GainerProgressBar(
              consumed: consumed,
              target: goal,
              height: secondary ? 3 : 4,
              warnWhenExceeded: !minimum,
              color: tint ?? barColor,
            ),
          ],
        ],
      ),
    );
  }
}

/// Ein Wert der Tageskarte: Name, Verzehr und Ziel samt Darstellung.
class _MacroSpec {
  const _MacroSpec({
    required this.name,
    required this.consumed,
    required this.goal,
    this.minimum = false,
    this.tint,
    this.barColor,
    this.secondary = false,
    this.decimals = 0,
  });

  final String name;
  final double? consumed;
  final double? goal;
  final bool minimum;
  final Color? tint;
  final Color? barColor;

  /// Ballaststoffe und Salz: kleiner und ruhiger als die drei Makros.
  final bool secondary;
  final int decimals;
}

/// Große Zahl mit kleiner Beschriftung darunter, neben dem Ring.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, super.key});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: GainerTypography.title.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: colors.primaryText,
            ),
          ),
        ),
        Text(
          label,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ],
    );
  }
}

/// Offener Ring (270°, Lücke unten) mit Punkt am Ende des Fortschritts, wie
/// in der Übersicht.
class _CalorieRing extends StatelessWidget {
  const _CalorieRing({
    required this.progress,
    required this.showKnob,
    required this.exceeded,
    required this.value,
    required this.label,
    required this.diameter,
  });

  static const _stroke = 10.0;

  final double progress;

  /// Punkt am Ende des Fortschritts; ohne Ziel gibt es keinen Fortschritt.
  final bool showKnob;
  final bool exceeded;
  final String value;
  final String label;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SizedBox.square(
      key: const ValueKey('nutrition-kcal-ring'),
      dimension: diameter,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress,
          showKnob: showKnob,
          track: colors.elevatedSurface,
          fill: exceeded ? colors.warning : colors.accent,
          knob: colors.surface,
          stroke: _stroke,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            _stroke + GainerSpacing.s,
            _stroke + GainerSpacing.s,
            _stroke + GainerSpacing.s,
            _stroke,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  key: const ValueKey('nutrition-kcal-centre'),
                  maxLines: 1,
                  style: GainerTypography.largeTitle.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  style: GainerTypography.label.copyWith(
                    color: exceeded ? colors.warning : colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.showKnob,
    required this.track,
    required this.fill,
    required this.knob,
    required this.stroke,
  });

  /// Beginn unten links, 270° im Uhrzeigersinn bis unten rechts.
  static const _start = math.pi * 3 / 4;
  static const _sweep = math.pi * 3 / 2;

  final double progress;
  final bool showKnob;
  final Color track;
  final Color fill;
  final Color knob;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final centre = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: centre, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, paint..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        _start,
        _sweep * progress,
        false,
        paint..color = fill,
      );
    }
    if (!showKnob) return;
    final angle = _start + _sweep * progress;
    canvas.drawCircle(
      centre + Offset(math.cos(angle), math.sin(angle)) * radius,
      stroke * .3,
      Paint()..color = progress > 0 ? knob : fill,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.showKnob != showKnob ||
      old.track != track ||
      old.fill != fill ||
      old.knob != knob ||
      old.stroke != stroke;
}
