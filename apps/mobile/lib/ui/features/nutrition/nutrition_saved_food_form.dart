part of 'nutrition_screen_cupertino.dart';

typedef _PortionControllers = ({
  TextEditingController label,
  TextEditingController grams,
});

/// Formular „Eigenes Lebensmittel“ bzw. „Lebensmittel bearbeiten“ als
/// Vollbild über Sheet oder Bibliothek. „Sichern“ ist erst bei gültigen
/// Werten aktiv; Fehler stehen am Feld, sobald es den Fokus verliert, und
/// nennen die Grenze. Liefert per `pop` die ID des gesicherten Lebensmittels.
class _SavedFoodForm extends StatefulWidget {
  const _SavedFoodForm({
    required this.title,
    required this.initial,
    required this.viewModel,
    required this.onScanLabel,
    required this.onShowFood,
    this.id,
    this.showErrors = false,
  });

  final String title;
  final SavedFoodFormInput initial;
  final NutritionViewModel viewModel;

  /// Liest ein Etikett; die Werte je 100 g füllen nur die Felder.
  final Future<Map<SavedFoodNutrient, double>?> Function(BuildContext context)
  onScanLabel;

  /// „Anzeigen“ bei einem vergebenen Barcode.
  final ValueChanged<String> onShowFood;

  /// Bestehendes Lebensmittel; null legt ein neues an.
  final String? id;

  /// Fehler gleich zeigen, etwa bei unplausiblen Katalogwerten.
  final bool showErrors;

  @override
  State<_SavedFoodForm> createState() => _SavedFoodFormState();
}

class _SavedFoodFormState extends State<_SavedFoodForm> {
  late final _name = TextEditingController(text: widget.initial.name);
  late final _brand = TextEditingController(text: widget.initial.brand);
  late final _nutrients = {
    for (final nutrient in SavedFoodNutrient.values)
      nutrient: TextEditingController(
        text: widget.initial.nutrients[nutrient] ?? '',
      ),
  };
  late final List<_PortionControllers> _portions = [
    for (final portion in widget.initial.portions) _portionRow(portion),
  ];
  late final List<TextEditingController> _barcodes = [
    for (final barcode in widget.initial.barcodes)
      TextEditingController(text: barcode),
  ];
  late SavedFoodCategory _category = widget.initial.category;

  /// Felder, die den Fokus einmal verloren haben; nur sie zeigen Fehler.
  final _touched = <String>{};
  late bool _showAll = widget.showErrors;
  bool _saving = false;
  String? _saveError;

  /// Vergebener Barcode: das andere Lebensmittel und die Zeile.
  ({int index, String id, String name})? _barcodeTaken;

  /// Grund, wenn „Barcode scannen“ scheiterte (etwa keine Kamera).
  String? _scanError;

  static _PortionControllers _portionRow(SavedFoodPortionInput portion) => (
    label: TextEditingController(text: portion.label),
    grams: TextEditingController(text: portion.grams),
  );

  @override
  void dispose() {
    for (final controller in [
      _name,
      _brand,
      ..._nutrients.values,
      for (final portion in _portions) ...[portion.label, portion.grams],
      ..._barcodes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  SavedFoodFormInput get _input => SavedFoodFormInput(
    name: _name.text,
    brand: _brand.text,
    category: _category,
    nutrients: {
      for (final MapEntry(:key, :value) in _nutrients.entries) key: value.text,
    },
    portions: [
      for (final portion in _portions)
        (label: portion.label.text, grams: portion.grams.text),
    ],
    barcodes: [for (final barcode in _barcodes) barcode.text],
    origin: (
      source: widget.initial.source,
      edited: widget.initial.valuesEditedByUser || _valuesChanged,
    ),
  );

  /// Name, Marke oder ein Wert je 100 g weichen von der Vorbelegung ab.
  bool get _valuesChanged {
    final initial = widget.initial;
    if (_name.text.trim() != initial.name.trim() ||
        _brand.text.trim() != initial.brand.trim()) {
      return true;
    }
    return SavedFoodNutrient.values.any(
      (nutrient) =>
          parseNutritionInput(_nutrients[nutrient]!.text) !=
          parseNutritionInput(initial.nutrients[nutrient] ?? ''),
    );
  }

  /// Ungesicherte Änderungen; Abbrechen fragt dann nach.
  bool get _dirty {
    final initial = widget.initial;
    final input = _input;
    return _valuesChanged ||
        input.category != initial.category ||
        !_samePortions(input.portions, initial.portions) ||
        !_sameTexts(input.barcodes, initial.barcodes);
  }

  static bool _samePortions(
    List<SavedFoodPortionInput> a,
    List<SavedFoodPortionInput> b,
  ) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].label.trim() == b[i].label.trim() &&
              a[i].grams.trim() == b[i].grams.trim(),
      ].every((same) => same);

  static bool _sameTexts(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i].trim() == b[i].trim()]
          .every((same) => same);

  void _changed([String? _]) => setState(() {
    _saveError = null;
    _barcodeTaken = null;
  });

  String? _error(SavedFoodFormCheck check, String key) =>
      _showAll || _touched.contains(key) ? check.errors[key] : null;

  /// Ein Feld, das beim Verlassen seinen Fehler zeigt.
  Widget _field(String key, Widget child) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) {
      if (!focused) setState(() => _touched.add(key));
    },
    child: child,
  );

  Future<void> _save() async {
    final check = checkSavedFoodForm(_input);
    final food = check.food;
    if (food == null) {
      setState(() => _showAll = true);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
      _barcodeTaken = null;
    });
    final vm = widget.viewModel;
    final id = await vm.saveSavedFood(food, id: widget.id);
    if (!mounted) return;
    if (id != null) {
      Navigator.of(context).pop(id);
      return;
    }
    final rejection = vm.savedFoodRejection;
    final message = vm.failureMessage();
    // Die Meldung steht hier am Formular, nicht zusätzlich darunter.
    vm.dismissActionError();
    setState(() {
      _saving = false;
      if (rejection?.otherSavedFoodId case final other?) {
        _barcodeTaken = (
          index: _takenBarcodeIndex(other),
          id: other,
          name: rejection?.otherName ?? '',
        );
      } else {
        _saveError = message;
      }
    });
  }

  /// Zeile des Barcodes, den das andere Lebensmittel schon trägt.
  int _takenBarcodeIndex(String otherId) {
    final other = widget.viewModel.savedFoods
        .where((food) => food.id == otherId)
        .firstOrNull;
    final index = _barcodes.indexWhere(
      (barcode) => other?.value.barcodes.contains(barcode.text.trim()) ?? false,
    );
    return index < 0 ? 0 : index;
  }

  Future<void> _chooseCategory() async {
    final category = await showGainerActionSheet<SavedFoodCategory>(
      context: context,
      title: 'Kategorie',
      groups: [
        [
          for (final category in SavedFoodCategory.values)
            GainerSheetAction<SavedFoodCategory>(
              label: category.label,
              icon: category == _category
                  ? CupertinoIcons.checkmark
                  : CupertinoIcons.tag,
              value: category,
            ),
        ],
      ],
    );
    if (category == null || !mounted) return;
    setState(() => _category = category);
  }

  Future<void> _scanLabel() async {
    final values = await widget.onScanLabel(context);
    if (values == null || !mounted) return;
    setState(() {
      for (final MapEntry(:key, :value) in values.entries) {
        _nutrients[key]!.text = formatNutritionInput(value);
      }
      _saveError = null;
    });
  }

  void _addPortion() =>
      setState(() => _portions.add(_portionRow((label: '', grams: ''))));

  void _removePortion(int index) => setState(() {
    final removed = _portions.removeAt(index);
    removed.label.dispose();
    removed.grams.dispose();
  });

  void _addBarcode() => setState(() => _barcodes.add(TextEditingController()));

  /// „Barcode scannen“: füllt das erste leere Barcode-Feld oder hängt eines
  /// an; ein schon eingetragener Barcode kommt nicht doppelt dazu.
  Future<void> _scanBarcode() async {
    final vm = widget.viewModel;
    final scanned = await vm.scanBarcodeOnly();
    if (!mounted) return;
    if (scanned == null) {
      if (vm.errorOperation == NutritionErrorOperation.barcode) {
        final message = vm.errorMessage;
        // Die Meldung steht hier am Formular, nicht zusätzlich im Sheet.
        vm.dismissActionError();
        setState(() => _scanError = message);
      }
      return;
    }
    setState(() {
      _scanError = null;
      if (_barcodes.any((barcode) => barcode.text.trim() == scanned)) return;
      final empty = _barcodes.where((barcode) => barcode.text.trim().isEmpty);
      if (empty.firstOrNull case final field?) {
        field.text = scanned;
      } else if (_barcodes.length < SavedFoodLimits.maxBarcodes) {
        _barcodes.add(TextEditingController(text: scanned));
      }
    });
    _changed();
  }

  void _removeBarcode(int index) => setState(() {
    _barcodes.removeAt(index).dispose();
    _barcodeTaken = null;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.viewModel,
    builder: (context, _) {
      final check = checkSavedFoodForm(_input);
      return _FormPage(
        title: widget.title,
        closeKey: const ValueKey('saved-food-cancel'),
        closeLabel: 'Abbrechen',
        dirty: _dirty,
        saving: _saving,
        error: _formError(check),
        onSave: check.valid && !_saving ? _save : null,
        children: [
          ?_sourceLine(context),
          ..._basics(check),
          const SizedBox(height: GainerSpacing.l),
          ..._nutrientSection(check),
          const SizedBox(height: GainerSpacing.l),
          ..._portionSection(check),
          const SizedBox(height: GainerSpacing.l),
          ..._barcodeSection(check),
        ],
      );
    },
  );

  /// Fehler des ganzen Formulars: Speichern, Etikett oder Anzahlgrenzen.
  String? _formError(SavedFoodFormCheck check) {
    final vm = widget.viewModel;
    if (_saveError case final message?) return message;
    if (vm.errorOperation == NutritionErrorOperation.label) {
      return vm.errorMessage;
    }
    if (!_showAll) return null;
    return check.errors['form'];
  }

  /// „Quelle: Open Food Facts“ über den Feldern, nach einer Änderung der
  /// Werte mit „von dir geändert“; eigene Lebensmittel haben keine Quelle.
  Widget? _sourceLine(BuildContext context) {
    final source = widget.initial.source;
    final provider = source.provider;
    if (source.origin == SavedFoodOrigin.own || provider == null) return null;
    final edited = widget.initial.valuesEditedByUser || _valuesChanged;
    final name = _sourceName(
      NutritionSource(
        provider: edited ? '$provider$savedFoodEditedSuffix' : provider,
        basisGrams: 100,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.s),
      child: Text(
        'Quelle: $name',
        key: const ValueKey('saved-food-source'),
        style: GainerTypography.caption.copyWith(
          color: GainerDesign.colorsOf(context).secondaryText,
        ),
      ),
    );
  }

  List<Widget> _basics(SavedFoodFormCheck check) => [
    GainerGroupedSection(
      children: [
        _field(
          'name',
          GainerTextFieldRow(
            label: 'Name',
            placeholder: 'Lebensmittel',
            controller: _name,
            fieldKey: const ValueKey('saved-food-name'),
            errorText: _error(check, 'name'),
            onChanged: _changed,
          ),
        ),
        _field(
          'brand',
          GainerTextFieldRow(
            label: 'Marke',
            placeholder: 'Optional',
            controller: _brand,
            fieldKey: const ValueKey('saved-food-brand'),
            errorText: _error(check, 'brand'),
            onChanged: _changed,
          ),
        ),
        GainerListRow(
          key: const ValueKey('saved-food-category'),
          title: 'Kategorie',
          value: _category.label,
          showChevron: true,
          onTap: _chooseCategory,
        ),
      ],
    ),
  ];

  List<Widget> _nutrientSection(SavedFoodFormCheck check) {
    final vm = widget.viewModel;
    final online = vm.canSearchOnline;
    final scanning = vm.isOnlineOperation;
    return [
      GainerGroupedSection(
        header: 'Nährwerte je 100 g',
        children: [
          GainerListRow(
            key: const ValueKey('saved-food-label-scan'),
            leadingIcon: CupertinoIcons.doc_text_viewfinder,
            title: 'Etikett scannen',
            subtitle: online
                ? null
                : 'Etikett scannen braucht eine Verbindung.',
            enabled: online && !scanning,
            trailing: scanning ? const CupertinoActivityIndicator() : null,
            onTap: online && !scanning ? () => unawaited(_scanLabel()) : null,
          ),
          for (final nutrient in SavedFoodNutrient.values)
            _field(
              nutrient.errorKey,
              GainerTextFieldRow(
                label: nutrient.label,
                unit: nutrient.unit,
                placeholder: nutrient == SavedFoodNutrient.kcal
                    ? null
                    : 'Optional',
                controller: _nutrients[nutrient],
                keyboardType: _decimalKeyboard,
                fieldKey: ValueKey('saved-food-${nutrient.name}'),
                errorText: _error(check, nutrient.errorKey),
                onChanged: _changed,
              ),
            ),
        ],
      ),
      if (check.errors['macroSum'] case final message?
          when _showAll ||
              _touched.contains(SavedFoodNutrient.fat.errorKey) ||
              _touched.contains(SavedFoodNutrient.carbs.errorKey) ||
              _touched.contains(SavedFoodNutrient.protein.errorKey))
        GainerErrorText(
          message,
          padding: const EdgeInsets.only(top: GainerSpacing.xs),
        ),
    ];
  }

  List<Widget> _portionSection(SavedFoodFormCheck check) => [
    GainerGroupedSection(
      header: 'Portionen',
      footer:
          'Zum Beispiel „Becher“ mit 150 g. Wische nach links zum '
          'Entfernen.',
      children: [
        for (final (index, portion) in _portions.indexed)
          _removableRow(
            key: ObjectKey(portion.label),
            onRemove: () => _removePortion(index),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(
                  'portion.$index.label',
                  GainerTextFieldRow(
                    label: 'Bezeichnung',
                    placeholder: 'z. B. Becher',
                    controller: portion.label,
                    fieldKey: ValueKey('saved-food-portion-$index-label'),
                    errorText: _error(check, 'portion.$index.label'),
                    onChanged: _changed,
                  ),
                ),
                _field(
                  'portion.$index.grams',
                  GainerTextFieldRow(
                    label: 'Gewicht',
                    unit: 'g',
                    controller: portion.grams,
                    keyboardType: _decimalKeyboard,
                    fieldKey: ValueKey('saved-food-portion-$index-grams'),
                    errorText: _error(check, 'portion.$index.grams'),
                    onChanged: _changed,
                  ),
                ),
              ],
            ),
          ),
        if (_portions.length < SavedFoodLimits.maxPortions)
          GainerListRow(
            key: const ValueKey('saved-food-portion-add'),
            title: 'Portion hinzufügen',
            leadingIcon: CupertinoIcons.add,
            isAction: true,
            onTap: _addPortion,
          ),
      ],
    ),
    if (check.errors['portions'] case final message? when _showAll)
      GainerErrorText(message),
  ];

  List<Widget> _barcodeSection(SavedFoodFormCheck check) => [
    GainerGroupedSection(
      header: 'Barcodes',
      children: [
        for (final (index, barcode) in _barcodes.indexed)
          _removableRow(
            key: ObjectKey(barcode),
            onRemove: () => _removeBarcode(index),
            child: _barcodeField(check, index, barcode),
          ),
        if (_barcodes.length < SavedFoodLimits.maxBarcodes) ...[
          GainerListRow(
            key: const ValueKey('saved-food-barcode-scan'),
            title: 'Barcode scannen',
            leadingIcon: CupertinoIcons.barcode_viewfinder,
            isAction: true,
            onTap: () => unawaited(_scanBarcode()),
          ),
          GainerListRow(
            key: const ValueKey('saved-food-barcode-add'),
            title: 'Barcode hinzufügen',
            leadingIcon: CupertinoIcons.add,
            isAction: true,
            onTap: _addBarcode,
          ),
        ],
      ],
    ),
    if (_scanError case final message?) GainerErrorText(message),
    if (check.errors['barcodes'] case final message? when _showAll)
      GainerErrorText(message),
  ];

  Widget _barcodeField(
    SavedFoodFormCheck check,
    int index,
    TextEditingController barcode,
  ) {
    final taken = _barcodeTaken;
    final takenHere = taken != null && taken.index == index;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          'barcode.$index',
          GainerTextFieldRow(
            label: 'Barcode',
            controller: barcode,
            keyboardType: TextInputType.number,
            fieldKey: ValueKey('saved-food-barcode-$index'),
            errorText: takenHere
                ? 'Dieser Barcode gehört schon zu „${taken.name}“'
                : _error(check, 'barcode.$index'),
            onChanged: _changed,
          ),
        ),
        if (takenHere)
          GainerListRow(
            key: const ValueKey('saved-food-barcode-show'),
            title: 'Anzeigen',
            isAction: true,
            showChevron: true,
            onTap: () => widget.onShowFood(taken.id),
          ),
      ],
    );
  }

  /// Zeile, die sich nach links wischen und ohne Rückfrage entfernen lässt
  /// (sie ist erst nach „Sichern“ gespeichert); auch als VoiceOver-Aktion.
  Widget _removableRow({
    required Key key,
    required VoidCallback onRemove,
    required Widget child,
  }) => GainerSwipeToDelete(
    key: key,
    dismissKey: key,
    label: 'Entfernen',
    confirm: () async => true,
    onDeleted: onRemove,
    child: child,
  );
}
