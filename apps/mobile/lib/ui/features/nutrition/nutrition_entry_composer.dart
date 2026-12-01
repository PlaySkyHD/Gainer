part of 'nutrition_screen_cupertino.dart';

/// Wie viele zuletzt verwendete Lebensmittel die Startseite zeigt; mehr
/// stehen unter „Alle anzeigen“.
const _composerRecentLimit = 5;

/// „360 kcal je 100 g“, davor die Marke, danach das Stückgewicht. Die Quelle
/// (Lizenz) steht im Mengenschritt.
String _foodSubtitle(NutritionFood food) => [
  ?food.brand,
  '${_fmtKcal(food.per100Grams.kilocalories)} kcal je 100 g',
  if (food.pieceGrams case final grams?) '1 Stück = ${_fmtGrams(grams)} g',
].join(' · ');

/// Große Schrift: Segmente und Spalten passen nicht mehr nebeneinander.
bool _largeText(BuildContext context, [double threshold = 1.15]) =>
    MediaQuery.textScalerOf(context).scale(1) > threshold;

/// Tagebuchzeile: Name, darunter Menge (und Marke), kcal rechts in eigener
/// Spalte. Bei sehr großer Schrift wandert kcal in den Untertitel, damit der
/// Name nicht mitten im Wort bricht.
GainerListRow _entryListRow(
  BuildContext context, {
  required String title,
  required double amountGrams,
  required double? pieceCount,
  required String? brand,
  required double kilocalories,
  Key? key,
}) {
  final kcal = '${_fmtKcal(kilocalories)} kcal';
  final subtitle = _entrySubtitle(amountGrams, pieceCount, brand);
  if (_largeText(context, 1.5)) {
    return GainerListRow(key: key, title: title, subtitle: '$subtitle · $kcal');
  }
  return GainerListRow(key: key, title: title, subtitle: subtitle, value: kcal);
}

/// Filter der Suche: Segment, bei großer Schrift Auswahl-Chips, die
/// umbrechen dürfen.
class _SourceFilter extends StatelessWidget {
  const _SourceFilter({
    required this.value,
    required this.onChanged,
    super.key,
  });

  static const _labels = {
    FoodSourceFilter.all: 'Alle',
    FoodSourceFilter.bls: 'Lebensmittel',
    FoodSourceFilter.openFoodFacts: 'Marken',
  };

  final FoodSourceFilter value;
  final ValueChanged<FoodSourceFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    if (!_largeText(context)) {
      return GainerSegmentedControl<FoodSourceFilter>(
        options: _labels,
        value: value,
        onChanged: onChanged,
      );
    }
    return Wrap(
      spacing: GainerSpacing.xs,
      runSpacing: GainerSpacing.xs,
      children: [
        for (final entry in _labels.entries)
          GainerChoiceChip(
            label: entry.value,
            selected: entry.key == value,
            expand: false,
            onTap: () => onChanged(entry.key),
          ),
      ],
    );
  }
}

/// „A“, „A und B“, „A, B und C“.
String _joinGerman(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} und ${items.last}';

/// Verständlicher Name der Datenquelle, z. B. für „BLS 4.0“ den
/// Bundeslebensmittelschlüssel.
String? _sourceName(NutritionSource source) {
  final provider = source.provider;
  if (provider == null) {
    return source.barcode == null ? null : 'Barcode ${source.barcode}';
  }
  if (provider.startsWith('BLS')) {
    return 'Bundeslebensmittelschlüssel ($provider)';
  }
  return provider;
}

/// Suchfeld mit Hintergrund. Als [launcher] ist es nur eine Fläche, die die
/// Suche öffnet; die Eingabe geschieht auf der Suchseite.
class _FoodSearchField extends StatelessWidget {
  const _FoodSearchField({
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.autofocus = false,
    super.key,
  });

  static const placeholder = 'Lebensmittel, Produkt oder Marke';

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Gesetzt: nur eine Fläche, die die Suche öffnet.
  final VoidCallback? onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final field = CupertinoSearchTextField(
      controller: controller,
      placeholder: _largeText(context) ? 'Suchen' : placeholder,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      backgroundColor: colors.elevatedSurface,
      borderRadius: BorderRadius.circular(GainerRadii.field),
      itemColor: colors.secondaryText,
      padding: const EdgeInsetsDirectional.fromSTEB(5.5, 11, 5.5, 11),
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
    );
    final launch = onTap;
    if (launch == null) return field;
    return GainerPressable(
      onTap: launch,
      semanticLabel: 'Lebensmittel suchen',
      minSize: 0,
      effect: GainerPressEffect.scale,
      child: IgnorePointer(child: ExcludeSemantics(child: field)),
    );
  }
}

/// Eine Schnellaktion der Startseite: Symbol mit kurzer Beschriftung.
typedef _QuickAction = ({
  Key key,
  IconData icon,
  String label,
  VoidCallback? onTap,
});

/// Schnellaktionen als gleich breite Kacheln in einer Reihe; bei großer
/// Schrift im 2×2-Raster, damit die Beschriftung nicht bricht.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<_QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final grid = actions.length > 2 && _largeText(context);
    final perRow = grid ? 2 : actions.length;
    final rows = <List<_QuickAction>>[
      for (var start = 0; start < actions.length; start += perRow)
        actions.sublist(start, math.min(start + perRow, actions.length)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.xs),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (column, action) in row.indexed) ...[
                  if (column > 0) const SizedBox(width: GainerSpacing.xs),
                  Expanded(child: _QuickActionTile(action: action)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final _QuickAction action;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = action.onTap != null;
    return GainerPressable(
      key: action.key,
      onTap: action.onTap,
      semanticLabel: action.label,
      minSize: 0,
      effect: GainerPressEffect.scale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(GainerRadii.card),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.xxs,
            vertical: GainerSpacing.s,
          ),
          // Symbole stehen oben auf einer Linie, auch wenn eine Beschriftung
          // zweizeilig umbricht.
          child: Column(
            children: [
              Icon(
                action.icon,
                size: 24,
                color: enabled ? colors.accent : colors.placeholderText,
              ),
              const SizedBox(height: 6),
              Text(
                action.label,
                textAlign: TextAlign.center,
                style: GainerTypography.label.copyWith(
                  fontWeight: FontWeight.w600,
                  color: enabled ? colors.primaryText : colors.placeholderText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Abschnittsüberschrift mit optionalem Textknopf rechts, z. B.
/// „Zuletzt verwendet · Alle anzeigen“.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = actionLabel;
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
      ),
    );
    final action = label == null
        ? null
        : CupertinoButton(
            key: actionKey,
            padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
            minimumSize: const Size(44, 36),
            onPressed: onAction,
            child: Text(
              label,
              style: GainerTypography.body.copyWith(color: colors.accent),
            ),
          );
    // Bei großer Schrift steht der Textknopf unter dem Titel, damit keiner
    // mitten im Wort bricht.
    final stacked = _largeText(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: GainerSpacing.xxs,
        bottom: GainerSpacing.xxs,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, ?action],
            )
          : Row(
              children: [
                Expanded(child: heading),
                ?action,
              ],
            ),
    );
  }
}

/// Zweiter Schritt nach der Wahl eines Lebensmittels: die Menge steht groß im
/// Fokus, darunter die Kalorien für diese Menge (gleiche Rechnung wie der
/// spätere Eintrag) und „Hinzufügen“. Stück gibt es nur mit bekanntem
/// Stückgewicht.
class _AmountStep extends StatelessWidget {
  const _AmountStep({
    required this.food,
    required this.grams,
    required this.pieces,
    required this.inPieces,
    required this.onUnitChanged,
    required this.actionLabel,
    required this.onSubmit,
    this.busy = false,
  });

  final NutritionFood food;
  final TextEditingController grams;
  final TextEditingController pieces;
  final bool inPieces;
  final ValueChanged<bool> onUnitChanged;
  final String actionLabel;

  /// Null, wenn gerade nichts gespeichert werden kann.
  final VoidCallback? onSubmit;
  final bool busy;

  /// Gramm für die aktuelle Eingabe; null bei ungültiger Eingabe.
  double? _amountGrams() {
    final pieceGrams = food.pieceGrams;
    if (inPieces && pieceGrams != null) {
      final count = _parse(pieces.text);
      if (count == null || count <= 0) return null;
      return gramsForPieces(count, pieceGrams);
    }
    final value = _parse(grams.text);
    return value == null || value <= 0 ? null : value;
  }

  void _stepGrams(double delta) {
    final current = _parse(grams.text) ?? 0;
    // Auf das nächste Vielfache von 10 springen, dann in Zehnern.
    final base = delta > 0
        ? (current / 10).floor() * 10.0
        : (current / 10).ceil() * 10.0;
    final next = base + delta;
    if (next < 10) return;
    grams.text = _grams(next);
  }

  /// Ganze Stücke, unter 1 ein halbes; nie leer, nie unter ½.
  void _stepPieces(double delta) {
    final current = _parse(pieces.text) ?? 1;
    final next = current + delta;
    final value = next >= 1 ? next : 0.5;
    pieces.text = _formatNumber(value, decimals: 2);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final pieceGrams = food.pieceGrams;
    final source = _sourceName(food.source);
    return ListenableBuilder(
      listenable: Listenable.merge([grams, pieces]),
      builder: (context, _) {
        final amount = _amountGrams();
        final kcal = amount == null
            ? null
            : food.per100Grams.scaled(amount / 100).kilocalories;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: GainerSpacing.xxs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    key: const ValueKey('nutrition-amount-food'),
                    style: GainerTypography.title.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _foodSubtitle(food),
                    style: GainerTypography.label.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: GainerSpacing.m),
            if (pieceGrams != null) ...[
              GainerSegmentedControl<bool>(
                key: const ValueKey('nutrition-amount-unit'),
                options: const {false: 'Gramm', true: 'Stück'},
                value: inPieces,
                onChanged: onUnitChanged,
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            GainerCard(
              key: ValueKey(
                inPieces ? 'nutrition-entry-pieces' : 'nutrition-amount-card',
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: GainerSpacing.s,
                vertical: GainerSpacing.m,
              ),
              child: Row(
                children: [
                  GainerStepperButton(
                    key: ValueKey(inPieces ? 'piece-minus' : 'amount-minus'),
                    icon: CupertinoIcons.minus,
                    semanticLabel: inPieces
                        ? 'Ein Stück weniger'
                        : '10 Gramm weniger',
                    onStep: () => inPieces ? _stepPieces(-1) : _stepGrams(-10),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _BigNumberField(
                          key: ValueKey(
                            inPieces
                                ? 'piece-count-field'
                                : 'nutrition-entry-amount',
                          ),
                          controller: inPieces ? pieces : grams,
                          semanticLabel: inPieces
                              ? 'Anzahl in Stück'
                              : 'Menge in Gramm',
                        ),
                        // In Stück steht die Menge in Gramm gleich mit
                        // dabei; so bleibt der Schritt in beiden Einheiten
                        // gleich aufgebaut.
                        Text(
                          inPieces
                              ? (amount == null
                                    ? 'Stück'
                                    : 'Stück · ${_fmtGrams(amount)} g')
                              : 'Gramm',
                          key: const ValueKey('nutrition-amount-unit-label'),
                          textAlign: TextAlign.center,
                          style: GainerTypography.label.copyWith(
                            color: colors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GainerStepperButton(
                    key: ValueKey(inPieces ? 'piece-plus' : 'amount-plus'),
                    icon: CupertinoIcons.plus,
                    semanticLabel: inPieces
                        ? 'Ein Stück mehr'
                        : '10 Gramm mehr',
                    onStep: () => inPieces ? _stepPieces(1) : _stepGrams(10),
                  ),
                ],
              ),
            ),
            const SizedBox(height: GainerSpacing.s),
            GainerGroupedSection(
              children: [
                GainerListRow(
                  key: const ValueKey('nutrition-amount-kcal'),
                  title: 'Kalorien',
                  value: kcal == null ? '–' : '${_fmtKcal(kcal)} kcal',
                  valueColor: colors.primaryText,
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.l),
            GainerPillButton(
              key: const ValueKey('nutrition-amount-add'),
              label: actionLabel,
              icon: CupertinoIcons.add,
              expand: true,
              isLoading: busy,
              onPressed: amount == null ? null : onSubmit,
            ),
            if (source != null) ...[
              const SizedBox(height: GainerSpacing.m),
              Text(
                'Quelle: $source',
                key: const ValueKey('nutrition-amount-source'),
                textAlign: TextAlign.center,
                style: GainerTypography.caption.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Große, mittige Zahleneingabe für die Menge.
class _BigNumberField extends StatelessWidget {
  const _BigNumberField({
    required this.controller,
    required this.semanticLabel,
    super.key,
  });

  final TextEditingController controller;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.largeTitle.copyWith(
      fontSize: 40,
      fontWeight: FontWeight.w700,
      color: colors.primaryText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: CupertinoTextField.borderless(
          controller: controller,
          textAlign: TextAlign.center,
          keyboardType: _decimalKeyboard,
          padding: EdgeInsets.zero,
          style: style,
          placeholder: '0',
          placeholderStyle: style.copyWith(color: colors.placeholderText),
        ),
      ),
    );
  }
}

/// „Stück“ im Formular: erst eingeblendet, wenn die Menge in Stück erfasst
/// werden soll; mit gespeicherter Anzahl ist es schon offen. Die Anzahl
/// erscheint erst mit gültigem Gewicht pro Stück und beginnt dann bei 1, so
/// entsteht nie eine Anzahl ohne Gewicht. Ausschalten löscht nur die Anzahl;
/// das Gewicht pro Stück bleibt als Angabe zum Lebensmittel. Wer Gramm
/// tippt, gibt die Menge nicht mehr in Stück an; dann schließt es.
class _PieceDisclosure extends StatefulWidget {
  const _PieceDisclosure({
    required this.amount,
    required this.pieceGrams,
    required this.pieceCount,
    this.onChanged,
    super.key,
  });

  final TextEditingController amount;
  final TextEditingController pieceGrams;
  final TextEditingController pieceCount;
  final ValueChanged<String>? onChanged;

  @override
  State<_PieceDisclosure> createState() => _PieceDisclosureState();
}

class _PieceDisclosureState extends State<_PieceDisclosure> {
  late bool _open = widget.pieceCount.text.trim().isNotEmpty;

  bool get _weightValid => (_parse(widget.pieceGrams.text) ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    widget.pieceCount.addListener(_countChanged);
  }

  @override
  void dispose() {
    widget.pieceCount.removeListener(_countChanged);
    super.dispose();
  }

  /// Gramm getippt: Die Anzahl ist weg, also auch die Angabe in Stück.
  void _countChanged() {
    if (_open && _weightValid && widget.pieceCount.text.trim().isEmpty) {
      setState(() => _open = false);
    }
  }

  void _toggle(bool open) {
    setState(() => _open = open);
    if (open) {
      _startCount();
    } else {
      widget.pieceCount.clear();
    }
    widget.onChanged?.call(widget.pieceCount.text);
  }

  /// Mit gültigem Gewicht beginnt die Anzahl bei 1 und die Menge folgt.
  void _startCount() {
    if (!_weightValid || widget.pieceCount.text.trim().isNotEmpty) return;
    widget.pieceCount.text = '1';
    _syncPieceAmount(widget.amount, widget.pieceGrams, widget.pieceCount);
  }

  @override
  Widget build(BuildContext context) {
    void changed(String value) {
      setState(_startCount);
      _syncPieceAmount(widget.amount, widget.pieceGrams, widget.pieceCount);
      widget.onChanged?.call(value);
    }

    return GainerGroupedSection(
      footer: _open
          ? (_weightValid
                ? 'Menge = Anzahl × Gewicht pro Stück.'
                : 'Gib zuerst das Gewicht eines Stücks ein.')
          : null,
      children: [
        GainerListRow(
          key: const ValueKey('nutrition-piece-toggle'),
          title: 'In Stück angeben',
          trailing: CupertinoSwitch(value: _open, onChanged: _toggle),
          onTap: () => _toggle(!_open),
        ),
        if (_open) ...[
          GainerTextFieldRow(
            label: 'Gewicht pro Stück',
            unit: 'g',
            controller: widget.pieceGrams,
            keyboardType: _decimalKeyboard,
            fieldKey: const ValueKey('nutrition-piece-grams'),
            onChanged: changed,
          ),
          if (_weightValid)
            _PieceCountRow(
              key: const ValueKey('nutrition-piece-count'),
              controller: widget.pieceCount,
              onChanged: (value) {
                _syncPieceAmount(
                  widget.amount,
                  widget.pieceGrams,
                  widget.pieceCount,
                );
                widget.onChanged?.call(value);
              },
            ),
        ],
      ],
    );
  }
}
