part of 'nutrition_screen_cupertino.dart';

/// Wie viele zuletzt verwendete Lebensmittel die Startseite zeigt; mehr
/// stehen unter „Alle anzeigen“.
const _composerRecentLimit = 5;

/// „360 kcal je 100 g“, davor die Marke, danach das Stückgewicht. Die Quelle
/// (Lizenz) steht im Mengenschritt.
String _foodSubtitle(NutritionFood food) => _per100Subtitle(
  brand: food.brand,
  per100Grams: food.per100Grams,
  pieceGrams: food.pieceGrams,
);

String _per100Subtitle({
  required String? brand,
  required NutritionTotals per100Grams,
  required double? pieceGrams,
}) => [
  ?brand,
  '${_fmtKcal(per100Grams.kilocalories)} kcal je 100 g',
  if (pieceGrams case final grams?) '1 Stück = ${_fmtGrams(grams)} g',
].join(' · ');

/// BLS-Code eines Katalogtreffers und ID eines gespeicherten Lebensmittels,
/// aus dem eine Auswahl stammt.
typedef _ChoiceLink = ({String? catalogCode, String? savedFoodId});

const _ChoiceLink _noLink = (catalogCode: null, savedFoodId: null);

/// Im Mengenschritt gewähltes Lebensmittel: ein Treffer aus Suche oder
/// Barcode oder ein zuletzt verwendetes, auch manuell erfasstes (ohne
/// [source]). [preset] ist die gewohnte Menge, mit der der Schritt beginnt;
/// ohne sie beginnt er bei 100 g bzw. 1 Stück.
class _FoodChoice {
  const _FoodChoice({
    required this.name,
    required this.brand,
    required this.per100Grams,
    required this.source,
    this.pieceGrams,
    this.preset,
    this.link = _noLink,
  });

  factory _FoodChoice.food(NutritionFood food, {RecentPortion? preset}) =>
      _FoodChoice(
        name: food.name,
        brand: food.brand,
        per100Grams: food.per100Grams,
        source: food.source,
        pieceGrams: food.pieceGrams,
        preset: preset,
        link: (catalogCode: food.catalogCode, savedFoodId: null),
      );

  /// Ein gespeichertes Lebensmittel mit seiner Standardmenge als Snapshot;
  /// [scannedBarcode] ist der Barcode des Scans, der es fand. Ohne
  /// Stückgewicht der Standardmenge gilt die erste Portion als Stück.
  factory _FoodChoice.saved(
    StoredSavedFood saved,
    SavedFoodAmount amount, {
    String? scannedBarcode,
  }) {
    final entry = saved.value.entryFood(scannedBarcode: scannedBarcode);
    return _FoodChoice(
      name: entry.name,
      brand: entry.brand,
      per100Grams: entry.per100Grams,
      source: entry.source,
      pieceGrams: amount.pieceGrams ?? saved.value.portions.firstOrNull?.grams,
      preset: RecentPortion(
        grams: amount.grams,
        pieces: amount.pieces,
        recency: 0,
      ),
      link: (catalogCode: saved.value.sourceCode, savedFoodId: saved.id),
    );
  }

  /// Zuletzt verwendet mit der gewohnten Menge in [meal] (ohne Mahlzeit die
  /// jüngste überhaupt).
  factory _FoodChoice.recent(RecentFood food, NutritionMeal? meal) =>
      _FoodChoice(
        name: food.name,
        brand: food.brand,
        per100Grams: food.per100Grams,
        source: food.source,
        pieceGrams: food.pieceGrams,
        preset: meal == null ? food.last : food.portionFor(meal),
      );

  final String name;
  final String? brand;
  final NutritionTotals per100Grams;

  /// Null für ein manuell erfasstes Lebensmittel; es wird wieder manuell
  /// eingetragen.
  final NutritionSource? source;
  final double? pieceGrams;
  final RecentPortion? preset;

  /// Verbindung zu Katalog und gespeicherten Lebensmitteln.
  final _ChoiceLink link;

  /// BLS-Code eines lokalen Katalogtreffers; daran erkennt das Lesezeichen
  /// ein gemerktes BLS-Lebensmittel.
  String? get catalogCode => link.catalogCode;

  /// Gesetzt, wenn die Auswahl aus „Gespeicherte Lebensmittel“ stammt.
  String? get savedFoodId => link.savedFoodId;

  /// Als Treffer mit Quelle; null für manuell erfasste.
  NutritionFood? get food => switch (source) {
    final source? => NutritionFood(
      name: name,
      brand: brand,
      per100Grams: per100Grams,
      source: source,
      pieceGrams: pieceGrams,
      catalogCode: catalogCode,
    ),
    null => null,
  };

  /// Startmenge in Stück: nur, wenn die gewohnte Menge in Stück erfasst war
  /// und das Stückgewicht bekannt ist.
  double? get presetPieces => switch ((preset?.pieces, pieceGrams)) {
    (final pieces?, _?) => pieces,
    _ => null,
  };

  /// Startmenge in Gramm der gewohnten Portion.
  double? get presetGrams => switch ((presetPieces, pieceGrams)) {
    (final pieces?, final grams?) => gramsForPieces(pieces, grams),
    _ => preset?.grams,
  };

  /// „Marke · 250 g · 158 kcal“ bzw. „2 Stück · 164 kcal“: genau das, womit
  /// der Mengenschritt beginnt und was „+“ einträgt.
  String get presetSubtitle {
    final kcal = per100Grams.scaled((presetGrams ?? 100) / 100).kilocalories;
    return [?brand, presetAmount, '${_fmtKcal(kcal)} kcal'].join(' · ');
  }

  /// Gewohnte Menge kurz: „250 g“ bzw. „2 Stück“.
  String get presetAmount => switch (presetPieces) {
    final pieces? => '${_formatNumber(pieces, decimals: 2)} Stück',
    null => '${_fmtGrams(presetGrams ?? 100)} g',
  };

  /// Gewohnte Menge für VoiceOver: „250 Gramm“ bzw. „2 Stück“.
  String get presetAmountSpoken => switch (presetPieces) {
    final pieces? => '${_formatNumber(pieces, decimals: 2)} Stück',
    null => '${_fmtGrams(presetGrams ?? 100)} Gramm',
  };
}

/// Zuletzt verwendete Lebensmittel für die Mahlzeit [meal]: zuerst die, die
/// schon in dieser Mahlzeit vorkamen (neueste zuerst), dann die übrigen.
List<RecentFood> _recentForMeal(List<RecentFood> foods, NutritionMeal? meal) {
  if (meal == null) return foods;
  final inMeal =
      [
        for (final food in foods)
          if (food.lastByMeal.containsKey(meal)) food,
      ]..sort(
        (a, b) =>
            a.lastByMeal[meal]!.recency.compareTo(b.lastByMeal[meal]!.recency),
      );
  return [
    ...inMeal,
    for (final food in foods)
      if (!food.lastByMeal.containsKey(meal)) food,
  ];
}

/// Große Schrift: Segmente und Spalten passen nicht mehr nebeneinander.
bool _largeText(BuildContext context, [double threshold = 1.15]) =>
    MediaQuery.textScalerOf(context).scale(1) > threshold;

/// Tagebuchzeile: Name als Inhaltszeile in 600 (R5 E #6), darunter Menge
/// (und Marke), kcal rechts in eigener Spalte. Bei sehr großer Schrift
/// wandert kcal in den Untertitel, damit der Name nicht mitten im Wort
/// bricht.
GainerListRow _entryListRow(
  BuildContext context, {
  required String title,
  required String subtitle,
  required double kilocalories,
  Key? key,
}) {
  final kcal = '${_fmtKcal(kilocalories)} kcal';
  if (_largeText(context, 1.5)) {
    return GainerListRow(
      key: key,
      title: title,
      subtitle: '$subtitle · $kcal',
      prominent: true,
    );
  }
  return GainerListRow(
    key: key,
    title: title,
    subtitle: subtitle,
    value: kcal,
    prominent: true,
  );
}

/// Untertitel einer Eintragszeile: Uhrzeit (nur Tagebuch), Menge und Marke.
String _entryRowSubtitle(
  double amountGrams,
  double? pieceCount,
  String? brand, {
  NutritionTime? localTime,
}) => [
  ?localTime?.format(),
  _entrySubtitle(amountGrams, pieceCount, brand),
].join(' · ');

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
/// Bundeslebensmittelschlüssel. Der Zusatz „von dir geändert“ eines
/// geänderten gespeicherten Lebensmittels steht hinter dem Namen.
String? _sourceName(NutritionSource source) {
  final provider = source.provider;
  if (provider == null) {
    return source.barcode == null ? null : 'Barcode ${source.barcode}';
  }
  if (!provider.startsWith('BLS')) return provider;
  final edited = provider.endsWith(savedFoodEditedSuffix);
  final version = edited
      ? provider.substring(0, provider.length - savedFoodEditedSuffix.length)
      : provider;
  return 'Bundeslebensmittelschlüssel ($version)'
      '${edited ? savedFoodEditedSuffix : ''}';
}

/// Suchfeld mit Hintergrund. Als Startfläche ([onTap]) öffnet es nur die
/// Suche; die Eingabe geschieht auf der Suchseite. Mit [barcode] steht rechts
/// im Feld ein Barcode-Knopf wie die Kachel; dessen `onPressed` null sperrt
/// ihn.
class _FoodSearchField extends StatelessWidget {
  const _FoodSearchField({
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.autofocus = false,
    this.barcode,
    this.hint = placeholder,
    super.key,
  });

  /// Kurz genug, dass er neben dem Barcode-Knopf ganz zu lesen ist.
  static const placeholder = 'Lebensmittel oder Marke';

  /// Platzhalter im Feld, etwa „In Gespeichert suchen“.
  final String hint;

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Gesetzt: nur eine Fläche, die die Suche öffnet.
  final VoidCallback? onTap;
  final bool autofocus;
  final ({VoidCallback? onPressed})? barcode;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final withBarcode = barcode != null && onTap != null;
    final field = CupertinoSearchTextField(
      controller: controller,
      placeholder: _largeText(context) ? 'Suchen' : hint,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      backgroundColor: colors.elevatedSurface,
      borderRadius: BorderRadius.circular(GainerRadii.field),
      itemColor: colors.secondaryText,
      // Rechts bleibt Platz für den Barcode-Knopf, damit der Platzhalter
      // nicht unter ihm verschwindet.
      padding: EdgeInsetsDirectional.fromSTEB(
        5.5,
        11,
        withBarcode ? GainerPressFeedback.minTouchTarget : 5.5,
        11,
      ),
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
    );
    final launch = onTap;
    if (launch == null) return field;
    final launcher = GainerPressable(
      onTap: launch,
      semanticLabel: 'Lebensmittel suchen',
      minSize: 0,
      // Das Feld hebt sich gedrückt hervor (Spec 7), es gibt nicht nach.
      borderRadius: BorderRadius.circular(GainerRadii.field),
      child: IgnorePointer(child: ExcludeSemantics(child: field)),
    );
    if (!withBarcode) return launcher;
    final onBarcode = barcode?.onPressed;
    final enabled = onBarcode != null;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [
        launcher,
        Semantics(
          key: const ValueKey('nutrition-search-barcode'),
          button: true,
          enabled: enabled,
          label: 'Barcode scannen',
          onTap: onBarcode,
          excludeSemantics: true,
          child: CupertinoButton(
            minimumSize: const Size.square(GainerPressFeedback.minTouchTarget),
            padding: EdgeInsets.zero,
            onPressed: onBarcode,
            child: Icon(
              CupertinoIcons.barcode_viewfinder,
              size: 22 * scale,
              color: enabled ? colors.accent : colors.disabledText,
            ),
          ),
        ),
      ],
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
    // Das Symbol wächst mit der Schrift (gedeckelt), damit es neben großem
    // Text nicht verloren wirkt und die Kacheln nicht zu hoch werden.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25);
    final icon = Icon(
      action.icon,
      size: 24 * scale,
      color: enabled ? colors.accent : colors.disabledText,
    );
    final label = Text(
      action.label,
      textAlign: TextAlign.center,
      style: GainerTypography.footnote.copyWith(
        color: enabled ? colors.primaryText : colors.disabledText,
      ),
    );
    final radius = BorderRadius.circular(GainerRadii.key);
    // Kachel als Taste (Spec 9.5): Feld mit Radius 12, gedrückt zum
    // Druckschatten; mit „Kontrast erhöhen“ trägt das Feld seine Kontur.
    return GainerPressable(
      key: action.key,
      onTap: action.onTap,
      semanticLabel: action.label,
      minSize: 0,
      effect: GainerPressEffect.press,
      fill: colors.elevatedSurface,
      border: Border.all(color: colors.fieldBorder),
      borderRadius: radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.xxs,
          vertical: GainerSpacing.s,
        ),
        // Symbole stehen oben auf einer Linie, auch wenn eine Beschriftung
        // zweizeilig umbricht.
        child: Column(children: [icon, const SizedBox(height: 6), label]),
      ),
    );
  }
}

/// Abschnittstitel in Geist mit optionalem Verweis rechts, z. B.
/// „Zuletzt verwendet · Alle anzeigen ›“ (Spec 9.5, R5 D.3, E #6): Titel als
/// Überschrift, Verweis in 500 und Akzenttext mit Chevron.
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
    final label = actionLabel;
    // Titel und Verweis sind eigene Knoten; sonst läse VoiceOver eine
    // Überschrift, die zugleich Taste ist. Den Titel trennt
    // [GainerSectionTitle] selbst ab.
    final heading = GainerSectionTitle(title);
    final action = label == null
        ? null
        : Semantics(
            container: true,
            child: GainerTextAction(
              key: actionKey,
              label: label,
              chevron: true,
              onPressed: onAction,
            ),
          );
    // Bei großer Schrift steht der Verweis unter dem Titel, damit keiner
    // mitten im Wort bricht.
    final stacked = _largeText(context);
    return Padding(
      padding: EdgeInsets.only(
        left: GainerSpacing.xxs,
        bottom: action == null ? GainerSpacing.xs : 0,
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
    this.entryTime,
    this.onTimeChanged,
    this.busy = false,
  });

  final _FoodChoice food;

  /// Uhrzeit des neuen Eintrags; null bei einem Gerichtsbestandteil, der
  /// keine Uhrzeit hat.
  final NutritionTime? entryTime;
  final ValueChanged<NutritionTime>? onTimeChanged;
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
    final source = switch (food.source) {
      final value? => _sourceName(value),
      null => null,
    };
    return ListenableBuilder(
      listenable: Listenable.merge([grams, pieces]),
      builder: (context, _) => _content(context, source),
    );
  }

  /// Der Schritt für die aktuelle Eingabe; baut bei jeder Änderung neu.
  Widget _content(BuildContext context, String? source) {
    final colors = GainerDesign.colorsOf(context);
    final pieceGrams = food.pieceGrams;
    final amount = _amountGrams();
    final portion = amount == null
        ? null
        : food.per100Grams.scaled(amount / 100);
    final kcal = portion?.kilocalories;
    // Protein nur, wenn das Lebensmittel einen Wert hat.
    final knowsProtein = food.per100Grams.proteinGrams != null;
    final protein = portion?.proteinGrams;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                food.name,
                key: const ValueKey('nutrition-amount-food'),
                style: GainerTypography.titleLarge.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _per100Subtitle(
                  brand: food.brand,
                  per100Grams: food.per100Grams,
                  pieceGrams: food.pieceGrams,
                ),
                style: GainerTypography.meta.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.m),
        // Kalorien und Protein für diese Menge über der Zahl (Spec 9.5),
        // als Anzeigen in Mono.
        _AmountFigures(
          kcal: kcal == null ? null : _fmtKcal(kcal),
          protein: !knowsProtein || protein == null ? null : _fmtGrams(protein),
          showProtein: knowsProtein,
        ),
        // Übrige Makros dieser Menge mit Farbmarken (R5 D.2), nur bekannte;
        // Protein steht schon hervorgehoben darüber.
        if (_PortionMacros.knownIn(food.per100Grams).isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.s),
          _PortionMacros(per100Grams: food.per100Grams, portion: portion),
        ],
        // Koffein nur, wenn das Lebensmittel einen Wert kennt.
        _PortionCaffeine(per100Grams: food.per100Grams, portion: portion),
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
        _amountCard(context, amount),
        if (entryTime case final time?) ...[
          const SizedBox(height: GainerSpacing.s),
          GainerGroupedSection(
            children: [
              _EntryTimeRow(
                key: const ValueKey('nutrition-amount-time'),
                value: time,
                onChanged: onTimeChanged,
              ),
            ],
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        GainerPillButton(
          key: const ValueKey('nutrition-amount-add'),
          label: actionLabel,
          // Bei großer Schrift bricht die Beschriftung um; ein „+“ stünde
          // dann allein neben dem Text.
          icon: _largeText(context, 1.5) ? null : CupertinoIcons.add,
          expand: true,
          isLoading: busy,
          onPressed: amount == null ? null : onSubmit,
        ),
        if (source != null) ...[
          const SizedBox(height: GainerSpacing.m),
          Text(
            food.savedFoodId == null
                ? 'Quelle: $source'
                : 'Gespeichert · $source',
            key: const ValueKey('nutrition-amount-source'),
            textAlign: TextAlign.center,
            style: GainerTypography.caption.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ],
      ],
    );
  }

  /// Minus, die große Zahl mit ihrer Einheit und Plus, in Gramm oder Stück.
  Widget _amountCard(BuildContext context, double? amount) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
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
            semanticLabel: inPieces ? 'Ein Stück weniger' : '10 Gramm weniger',
            onStep: () => inPieces ? _stepPieces(-1) : _stepGrams(-10),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BigNumberField(
                  key: ValueKey(
                    inPieces ? 'piece-count-field' : 'nutrition-entry-amount',
                  ),
                  controller: inPieces ? pieces : grams,
                  semanticLabel: inPieces
                      ? 'Anzahl in Stück'
                      : 'Menge in Gramm',
                ),
                Text(
                  _unitLabel(amount),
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
            semanticLabel: inPieces ? 'Ein Stück mehr' : '10 Gramm mehr',
            onStep: () => inPieces ? _stepPieces(1) : _stepGrams(10),
          ),
        ],
      ),
    );
  }

  /// In Stück steht die Menge in Gramm gleich mit dabei; so bleibt der
  /// Schritt in beiden Einheiten gleich aufgebaut.
  String _unitLabel(double? amount) {
    if (!inPieces) return 'Gramm';
    if (amount == null) return 'Stück';
    return 'Stück · ${_fmtGrams(amount)} g';
  }
}

/// Kalorien und Protein der gewählten Menge als Anzeigen nebeneinander,
/// darunter ihre Namen in Geist. Ohne gültige Menge steht „–“.
class _AmountFigures extends StatelessWidget {
  const _AmountFigures({
    required this.kcal,
    required this.protein,
    required this.showProtein,
  });

  final String? kcal;
  final String? protein;
  final bool showProtein;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _AmountFigure(
            key: const ValueKey('nutrition-amount-kcal'),
            value: kcal,
            unit: 'kcal',
            label: 'Kalorien',
            spokenUnit: 'Kilokalorien',
          ),
        ),
        if (showProtein) ...[
          const SizedBox(width: GainerSpacing.m),
          Expanded(
            child: _AmountFigure(
              key: const ValueKey('nutrition-amount-protein'),
              value: protein,
              unit: 'g',
              label: 'Protein',
              spokenUnit: 'Gramm',
              macro: GainerMacro.protein,
            ),
          ),
        ],
      ],
    ),
  );
}

/// Übrige Makros der gewählten Menge (R5 D.2, Council R4): „■ Kohlenhydrate
/// 50 g  ■ Fett 12,5 g“ in `meta` Sekundärtext, vor jedem Namen die
/// Farbmarke ([GainerMacroDot]). Protein steht schon hervorgehoben neben den
/// Kalorien und fehlt hier, damit es nicht doppelt erscheint. Die Marken
/// trennen die Makros; ein „·“ dazwischen stünde beim Umbruch am
/// Zeilenende. Feste Reihenfolge, nur Makros, die das Lebensmittel kennt;
/// ohne gültige Menge steht „–“. Reicht die Breite nicht, bricht die Zeile
/// zwischen den Makros um, die Marke bleibt beim Namen.
///
/// VoiceOver liest die Zeile als ein Element ohne die Marken: „Makros dieser
/// Menge: Kohlenhydrate 50 Gramm, Fett 12,5 Gramm“.
class _PortionMacros extends StatelessWidget {
  const _PortionMacros({required this.per100Grams, required this.portion});

  final NutritionTotals per100Grams;

  /// Nährwerte der gewählten Menge; null ohne gültige Menge.
  final NutritionTotals? portion;

  static const _names = {
    GainerMacro.carbohydrate: 'Kohlenhydrate',
    GainerMacro.fat: 'Fett',
  };

  /// Gramm eines Makros in [totals]; null, wenn unbekannt.
  static double? _grams(NutritionTotals totals, GainerMacro macro) =>
      switch (macro) {
        GainerMacro.protein => totals.proteinGrams,
        GainerMacro.carbohydrate => totals.carbohydrateGrams,
        GainerMacro.fat => totals.fatGrams,
      };

  /// Makros der Zeile, die [per100Grams] kennt, in fester Reihenfolge; ohne
  /// Protein, das hervorgehoben darüber steht.
  static List<GainerMacro> knownIn(NutritionTotals per100Grams) => [
    for (final macro in _names.keys)
      if (_grams(per100Grams, macro) != null) macro,
  ];

  /// Gramm von [macro] in der gewählten Menge; null ohne gültige Menge.
  double? _portionGrams(GainerMacro macro) => switch (portion) {
    final totals? => _grams(totals, macro),
    null => null,
  };

  /// „Protein 25 Gramm“ bzw. „Protein keine gültige Menge“ für VoiceOver.
  String _spoken(GainerMacro macro) => switch (_portionGrams(macro)) {
    final grams? => '${_names[macro]} ${_fmtGrams(grams)} Gramm',
    null => '${_names[macro]} keine gültige Menge',
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.meta.copyWith(
      color: colors.secondaryText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final macros = knownIn(per100Grams);
    return Semantics(
      key: const ValueKey('nutrition-amount-macros'),
      container: true,
      label: 'Makros dieser Menge: ${macros.map(_spoken).join(', ')}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
        child: Wrap(
          spacing: GainerSpacing.m,
          runSpacing: GainerSpacing.xxs,
          children: [for (final macro in macros) _item(context, macro, style)],
        ),
      ),
    );
  }

  /// Marke und „Protein 25 g“. Bricht der Text um, steht die Marke mittig
  /// zur ersten Zeile.
  Widget _item(BuildContext context, GainerMacro macro, TextStyle style) {
    final grams = _portionGrams(macro);
    final value = grams == null ? '–' : '${_fmtGrams(grams)} g';
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: (line - GainerMacroDot.size) / 2),
          child: GainerMacroDot(macro),
        ),
        const SizedBox(width: GainerMacroDot.gap),
        Flexible(child: Text('${_names[macro]} $value', style: style)),
      ],
    );
  }
}

/// „Koffein 80 mg“ der gewählten Menge in `meta` Sekundärtext; nur, wenn
/// das Lebensmittel einen Koffeinwert hat, sonst nichts. Ohne gültige Menge
/// steht „–“.
class _PortionCaffeine extends StatelessWidget {
  const _PortionCaffeine({required this.per100Grams, required this.portion});

  final NutritionTotals per100Grams;
  final NutritionTotals? portion;

  @override
  Widget build(BuildContext context) {
    if (per100Grams.caffeineMilligrams == null) return const SizedBox.shrink();
    final colors = GainerDesign.colorsOf(context);
    final milligrams = portion?.caffeineMilligrams;
    final value = milligrams == null ? '–' : '${_fmtKcal(milligrams)} mg';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.xxs,
        GainerSpacing.xs,
        GainerSpacing.xxs,
        0,
      ),
      child: Semantics(
        label: milligrams == null
            ? 'Koffein dieser Menge: keine gültige Menge'
            : 'Koffein dieser Menge: ${_fmtKcal(milligrams)} Milligramm',
        excludeSemantics: true,
        child: Text(
          'Koffein $value',
          key: const ValueKey('nutrition-amount-caffeine'),
          style: GainerTypography.meta.copyWith(
            color: colors.secondaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _AmountFigure extends StatelessWidget {
  const _AmountFigure({
    required this.value,
    required this.unit,
    required this.label,
    required this.spokenUnit,
    this.macro,
    super.key,
  });

  final String? value;
  final String unit;
  final String label;
  final String spokenUnit;

  /// Makro der Anzeige: seine Farbmarke steht vor dem Namen, wie in der
  /// Makrozeile darunter.
  final GainerMacro? macro;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final number = value;
    final name = Text(
      label,
      style: GainerTypography.footnote.copyWith(color: colors.secondaryText),
    );
    final mark = macro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GainerReadout(
          value: number ?? '–',
          unit: number == null ? null : unit,
          size: GainerReadoutSize.s,
          semanticsLabel: number == null
              ? '$label: keine gültige Menge'
              : '$label $number $spokenUnit',
        ),
        ExcludeSemantics(
          child: mark == null
              ? name
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GainerMacroDot(mark),
                    const SizedBox(width: GainerMacroDot.gap),
                    Flexible(child: name),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Große, mittige Zahleneingabe für die Menge. Ein Tipp in das noch nicht
/// fokussierte Feld markiert die ganze Zahl, sodass „80“ die Vorgabe ersetzt
/// statt „10080“ zu ergeben; weitere Tipps setzen den Cursor wie gewohnt.
class _BigNumberField extends StatefulWidget {
  const _BigNumberField({
    required this.controller,
    required this.semanticLabel,
    super.key,
  });

  final TextEditingController controller;
  final String semanticLabel;

  @override
  State<_BigNumberField> createState() => _BigNumberFieldState();
}

class _BigNumberFieldState extends State<_BigNumberField> {
  final _focus = FocusNode();
  bool _hadFocus = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  /// Erst nach dem Frame markieren: Der Tipp setzt den Cursor beim Loslassen
  /// und würde eine sofortige Markierung überschreiben.
  void _onFocus() {
    final gained = _focus.hasFocus && !_hadFocus;
    _hadFocus = _focus.hasFocus;
    if (!gained) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focus.hasFocus) return;
      final text = widget.controller.text;
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: text.length,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Die Menge ist eine Anzeige (Spec 9.5): Geist Mono 44 pt, wie jede
    // Anzeige höchstens auf das 1,3-Fache vergrößert.
    final style = GainerTypography.readoutXL.copyWith(
      color: colors.primaryText,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: GainerReadout.maxTextScale,
      child: MergeSemantics(
        child: Semantics(
          label: widget.semanticLabel,
          child: CupertinoTextField.borderless(
            controller: widget.controller,
            focusNode: _focus,
            textAlign: TextAlign.center,
            keyboardType: _decimalKeyboard,
            padding: EdgeInsets.zero,
            style: style,
            cursorColor: colors.primaryText,
            placeholder: '0',
            placeholderStyle: style.copyWith(
              color: colors.placeholderText,
              fontWeight: FontWeight.w400,
            ),
          ),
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

  /// Zuletzt gesehene Menge; eine Änderung nur der Auswahl ist kein Tippen.
  /// In [initState] gesetzt, damit schon die erste Änderung zählt.
  late String _amountText;

  bool get _weightValid => (_parse(widget.pieceGrams.text) ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    _amountText = widget.amount.text;
    widget.amount.addListener(_amountChanged);
  }

  @override
  void dispose() {
    widget.amount.removeListener(_amountChanged);
    super.dispose();
  }

  /// Gramm getippt: Ohne gültige Anzahl ist die Menge ein Feld in Gramm, und
  /// wer dort tippt, gibt sie nicht mehr in Stück an. Eine geleerte Anzahl
  /// allein schließt nichts, sonst verschwände das Feld beim Neutippen.
  /// Mit gültiger Anzahl setzt nur [_syncPieceAmount] die Menge.
  void _amountChanged() {
    final text = widget.amount.text;
    if (text == _amountText) return;
    _amountText = text;
    final countValid = (_parse(widget.pieceCount.text) ?? 0) > 0;
    if (_open && _weightValid && !countValid) {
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

    // Die Menge steht als Ergebniszeile oben im Formular; eine Formel braucht
    // es nicht.
    return GainerGroupedSection(
      footer: _open && !_weightValid
          ? 'Gib zuerst das Gewicht eines Stücks ein.'
          : null,
      children: [
        GainerListRow(
          key: const ValueKey('nutrition-piece-toggle'),
          title: 'In Stück angeben',
          trailing: GainerSwitch(value: _open, onChanged: _toggle),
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

/// „Menge“ im Formular: ein Feld in Gramm. In Stück ist die Menge das
/// Ergebnis aus Anzahl und Gewicht pro Stück; dann steht dort eine ruhige
/// Ergebniszeile „= 120 g“ statt eines Felds, das nach Eingabe aussieht. Die
/// Zeile behält ihren Platz, damit beim Tippen des Stückgewichts nichts
/// springt.
class _AmountFieldRow extends StatelessWidget {
  const _AmountFieldRow({
    required this.amount,
    required this.pieceGrams,
    required this.pieceCount,
    this.fieldKey,
    this.onChanged,
  });

  final TextEditingController amount;
  final TextEditingController pieceGrams;
  final TextEditingController pieceCount;
  final Key? fieldKey;
  final ValueChanged<String>? onChanged;

  /// Gramm aus Anzahl × Gewicht pro Stück; null, solange eins fehlt.
  double? get _pieceAmount {
    final grams = _parse(pieceGrams.text);
    final count = _parse(pieceCount.text);
    if (grams == null || count == null || grams <= 0 || count <= 0) {
      return null;
    }
    return gramsForPieces(count, grams);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([pieceGrams, pieceCount]),
    builder: (context, _) {
      final computed = _pieceAmount;
      if (computed != null) {
        return GainerListRow(
          key: const ValueKey('nutrition-piece-result'),
          title: 'Menge',
          value: '= ${_fmtGrams(computed)} g',
        );
      }
      return GainerTextFieldRow(
        label: 'Menge',
        unit: 'g',
        controller: amount,
        keyboardType: _decimalKeyboard,
        fieldKey: fieldKey,
        onChanged: (value) {
          // Wer Gramm tippt, gibt die Menge nicht mehr in Stück an.
          pieceCount.clear();
          onChanged?.call(value);
        },
      );
    },
  );
}

/// Zeile „Uhrzeit“ eines Ernährungseintrags; Antippen klappt die Zeitwahl
/// (24 Stunden, minutengenau) direkt darunter auf. Ohne [value] steht
/// [fallback] als Platzhalter da und die Wahl beginnt dort.
class _EntryTimeRow extends StatelessWidget {
  const _EntryTimeRow({
    required this.value,
    required this.onChanged,
    this.fallback,
    super.key,
  });

  final NutritionTime? value;
  final NutritionTime? fallback;
  final ValueChanged<NutritionTime>? onChanged;

  /// Beliebiger Kalendertag; die Zeile zeigt und liefert nur die Uhrzeit.
  static final _day = DateTime(2000);

  @override
  Widget build(BuildContext context) {
    final changed = onChanged;
    return GainerDateRow(
      title: 'Uhrzeit',
      mode: GainerDateMode.time,
      minuteStep: 1,
      value: value?.onDay(_day),
      anchor: fallback?.onDay(_day),
      placeholder: fallback?.format() ?? '',
      format: (picked) => NutritionTime.fromDateTime(picked).format(),
      onChanged: changed == null
          ? null
          : (picked) => changed(NutritionTime.fromDateTime(picked)),
    );
  }
}
