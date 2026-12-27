part of 'nutrition_screen_cupertino.dart';

const _savedFoodsLabel = 'Gespeicherte Lebensmittel';
const _libraryLabel = 'Bibliothek';
const _newSavedFoodLabel = 'Neues Lebensmittel';
const _ownSavedFoodTitle = 'Eigenes Lebensmittel';
const _editSavedFoodTitle = 'Lebensmittel bearbeiten';
const _createOwnFoodLabel = 'Eigenes Lebensmittel anlegen';
const _removeSavedFoodLabel = 'Entfernen';
const _restoreSavedFoodLabel = 'Wiederherstellen';

/// Anzahl mit Tausenderpunkt („1.000“).
String _formatCount(int count) => formatNutritionNumber(count.toDouble());

/// Aktionen im Kontext-Sheet eines gespeicherten Lebensmittels.
enum _SavedFoodAction { edit, category, remove }

/// Abläufe rund um gespeicherte Lebensmittel: Lesezeichen im Mengenschritt,
/// Kategorie, Formular, Entfernen und Wiederherstellen. Bestätigungen mit
/// Aktion zeigt der Screen selbst; das ViewModel meldet hier keinen Erfolg.
extension _SavedFoodFlows on _NutritionScreenState {
  /// Auswahl für den Mengenschritt mit der Standardmenge des Lebensmittels.
  _FoodChoice _savedChoice(StoredSavedFood food, {String? scannedBarcode}) =>
      _FoodChoice.saved(
        food,
        widget.viewModel.savedFoodAmount(food.id),
        scannedBarcode: scannedBarcode,
      );

  StoredSavedFood? _savedById(String id) =>
      widget.viewModel.savedFoods.where((food) => food.id == id).firstOrNull;

  /// Das aktive gespeicherte Lebensmittel zur Auswahl [food]; daran hängt,
  /// ob das Lesezeichen gefüllt ist.
  StoredSavedFood? _savedMatchFor(_FoodChoice food) => matchingSavedFood(
    widget.viewModel.savedFoods,
    name: food.name,
    brand: food.brand,
    savedFoodId: food.savedFoodId,
    blsCode: food.catalogCode,
    barcode: food.source?.barcode,
    fromBls: food.source?.provider?.trim().startsWith('BLS') ?? false,
  );

  /// Lesezeichen im Kopf des Mengenschritts: leer „Merken“, gefüllt „Nicht
  /// mehr merken“. Bei einem gespeicherten bietet VoiceOver zusätzlich
  /// „Bearbeiten“; danach zeigt der Mengenschritt über [onReplace] die neuen
  /// Werte.
  Widget _bookmarkButton(
    _FoodChoice food,
    ValueChanged<_FoodChoice> onReplace,
  ) {
    final vm = widget.viewModel;
    final match = _savedMatchFor(food);
    final button = GainerToolbarButton(
      key: const ValueKey('nutrition-amount-bookmark'),
      icon: match != null
          ? CupertinoIcons.bookmark_fill
          : CupertinoIcons.bookmark,
      semanticLabel: match != null ? 'Nicht mehr merken' : 'Merken',
      onPressed: vm.canSave ? () => unawaited(_toggleBookmark(food)) : null,
    );
    if (match == null) return button;
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Bearbeiten'): () =>
              unawaited(_editFromAmount(match, food, onReplace)),
        },
        child: button,
      ),
    );
  }

  /// „Bearbeiten“ im Mengenschritt; nach „Sichern“ ersetzt die neue Fassung
  /// über [onReplace] die Auswahl, Menge und Uhrzeit bleiben. Ein gescannter
  /// Barcode der bisherigen [choice] bleibt, solange das Lebensmittel ihn
  /// noch trägt.
  Future<void> _editFromAmount(
    StoredSavedFood food,
    _FoodChoice choice,
    ValueChanged<_FoodChoice> onReplace,
  ) async {
    final id = await _openSavedFoodForm(
      title: _editSavedFoodTitle,
      initial: savedFoodFormInputOf(food.value),
      id: food.id,
    );
    if (id == null || !mounted) return;
    final updated = _savedById(id);
    if (updated == null) return;
    final barcode = choice.source?.barcode;
    onReplace(
      _savedChoice(
        updated,
        scannedBarcode: updated.value.barcodes.contains(barcode)
            ? barcode
            : null,
      ),
    );
  }

  Future<void> _toggleBookmark(_FoodChoice food) async {
    final match = _savedMatchFor(food);
    if (match == null) {
      await _bookmark(food);
    } else {
      await _unbookmark(match);
    }
  }

  /// Merkt [food] mit angezeigten Werten, Herkunft, Code bzw. Barcode und
  /// zugeordneter Kategorie. Unplausible Katalogwerte öffnen das Formular
  /// mit Fehlern; ohne „Sichern“ entsteht nichts.
  Future<void> _bookmark(_FoodChoice food) async {
    final vm = widget.viewModel;
    if (food.savedFoodId case final id?
        when vm.archivedSavedFoods.any((item) => item.id == id)) {
      // Eben entfernt: dasselbe Lebensmittel kehrt zurück.
      if (!await vm.restoreSavedFood(id)) {
        vm.reportRejected(NutritionErrorOperation.savedFood);
      } else if (mounted) {
        _confirmBookmark(id);
      }
      return;
    }
    final input = savedFoodFormInputForSelection(
      name: food.name,
      brand: food.brand,
      per100Grams: food.per100Grams,
      source: food.source,
      blsCode: food.catalogCode,
      pieceGrams: food.pieceGrams,
    );
    final check = checkSavedFoodForm(input);
    final String? id;
    if (check.food case final value?) {
      id = await vm.saveSavedFood(value);
    } else {
      id = await _openSavedFoodForm(
        title: _editSavedFoodTitle,
        initial: input,
        showErrors: true,
      );
    }
    if (id == null) {
      // Eine abgewiesene Mutation nennt ihren Grund; Abbrechen bleibt still.
      vm.reportRejected(NutritionErrorOperation.savedFood);
    } else if (mounted) {
      _confirmBookmark(id);
    }
  }

  void _confirmBookmark(String id) {
    final food = _savedById(id);
    if (food == null) return;
    unawaited(
      showGainerConfirmation(
        context,
        'In „Gespeichert“ unter ${food.value.category.label}',
        action: GainerConfirmationAction(
          label: 'Ändern',
          onPressed: () => _changeSavedCategory(id),
        ),
      ),
    );
  }

  /// Erneutes Tippen auf das Lesezeichen archiviert ohne Rückfrage;
  /// „Rückgängig“ holt das Lebensmittel zurück.
  Future<void> _unbookmark(StoredSavedFood food) async {
    final vm = widget.viewModel;
    if (!await vm.archiveSavedFood(food.id)) {
      vm.reportRejected(NutritionErrorOperation.savedFood);
      return;
    }
    if (!mounted) return;
    unawaited(
      showGainerConfirmation(
        context,
        'Nicht mehr gespeichert',
        kind: GainerConfirmationKind.deleted,
        action: GainerConfirmationAction(
          label: _undoLabel,
          onPressed: () => _undoUnbookmark(food.id),
        ),
      ),
    );
  }

  /// „Rückgängig“ nach dem Entfernen des Lesezeichens; eine Abweisung nennt
  /// ihren Grund, die Taste bleibt für einen weiteren Versuch.
  Future<bool> _undoUnbookmark(String id) async {
    final vm = widget.viewModel;
    final restored = await vm.restoreSavedFood(id);
    if (!restored) vm.reportRejected(NutritionErrorOperation.savedFood);
    return restored;
  }

  /// Wählt eine neue Kategorie; liefert true, wenn sie gilt.
  Future<bool> _changeSavedCategory(String id) async {
    final food = _savedById(id);
    if (food == null) return false;
    final category = await _chooseSavedCategory(food.value);
    if (category == null || !mounted) return false;
    if (category == food.value.category) return true;
    final vm = widget.viewModel;
    final saved = await vm.saveSavedFood(
      savedFoodWithCategory(food.value, category),
      id: id,
    );
    if (saved == null) {
      vm.reportRejected(NutritionErrorOperation.savedFood);
      return false;
    }
    if (!mounted) return false;
    unawaited(
      showGainerConfirmation(
        context,
        'In „Gespeichert“ unter ${category.label}',
      ),
    );
    return true;
  }

  Future<SavedFoodCategory?> _chooseSavedCategory(SavedFood food) =>
      showGainerActionSheet<SavedFoodCategory>(
        context: context,
        title: 'Kategorie für „${food.name}“',
        groups: [
          [
            for (final category in SavedFoodCategory.values)
              GainerSheetAction<SavedFoodCategory>(
                label: category.label,
                icon: category == food.category
                    ? CupertinoIcons.checkmark
                    : CupertinoIcons.tag,
                value: category,
              ),
          ],
        ],
      );

  /// Formular „Eigenes Lebensmittel“; [barcode] füllt das erste Barcodefeld
  /// vor. Nach „Sichern“ erhält [onCreated] die Auswahl für den
  /// Mengenschritt, solange das Hinzufügen-Sheet offen ist.
  Future<void> _createSavedFood({
    ValueChanged<_FoodChoice>? onCreated,
    String? barcode,
  }) async {
    final generation = _entrySheetGeneration;
    final id = await _openSavedFoodForm(
      title: _ownSavedFoodTitle,
      initial: SavedFoodFormInput(
        name: '',
        nutrients: const {},
        barcodes: [?barcode],
      ),
    );
    if (id == null || !mounted || onCreated == null) return;
    if (generation != _entrySheetGeneration || _closeEntrySheet == null) return;
    final food = _savedById(id);
    if (food == null) return;
    onCreated(_savedChoice(food, scannedBarcode: barcode));
  }

  Future<void> _editSavedFood(StoredSavedFood food) => _openSavedFoodForm(
    title: _editSavedFoodTitle,
    initial: savedFoodFormInputOf(food.value),
    id: food.id,
  );

  /// „Anzeigen“ bei einem vergebenen Barcode: das andere Lebensmittel.
  void _showSavedFood(String id) {
    final food = _savedById(id);
    if (food != null) unawaited(_editSavedFood(food));
  }

  /// Vollbild über Sheet oder Bibliothek; liefert die ID des gesicherten
  /// Lebensmittels, beim Abbrechen null. Fehler aus dem Formular (etwa von
  /// „Etikett scannen“) gehören zu ihm und bleiben danach nicht stehen.
  Future<String?> _openSavedFoodForm({
    required String title,
    required SavedFoodFormInput initial,
    String? id,
    bool showErrors = false,
  }) async {
    final vm = widget.viewModel;
    vm.dismissActionError();
    final beforeForm = vm.captureMark;
    final saved = await _pushSavedFoodForm(
      title: title,
      initial: initial,
      id: id,
      showErrors: showErrors,
    );
    vm
      ..abandonCapture(since: beforeForm)
      ..dismissActionError();
    return saved;
  }

  Future<String?> _pushSavedFoodForm({
    required String title,
    required SavedFoodFormInput initial,
    String? id,
    bool showErrors = false,
  }) {
    final vm = widget.viewModel;
    return Navigator.of(context, rootNavigator: true).push<String>(
      CupertinoPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _SavedFoodForm(
          title: title,
          initial: initial,
          id: id,
          showErrors: showErrors,
          viewModel: vm,
          onScanLabel: _scanLabelForForm,
          onShowFood: _showSavedFood,
        ),
      ),
    );
  }

  /// „Etikett scannen“ im Formular: Einwilligung, Bildquelle und Scan wie im
  /// Hinzufügen-Sheet; die gelesenen Werte je 100 g füllen nur die Felder.
  Future<Map<SavedFoodNutrient, double>?> _scanLabelForForm(
    BuildContext formContext,
  ) async {
    final vm = widget.viewModel;
    if (!await ensureAiConsent(formContext, vm.aiConsent) || !mounted) {
      return null;
    }
    final useCamera = await _chooseCaptureSource();
    if (useCamera == null || !mounted) return null;
    final finished = await vm.scanLabel(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: useCamera,
      renewConsent: _renewConsent(vm),
    );
    // Ein aufgegebener Scan darf die Meldung eines neueren nicht löschen.
    if (!finished) return null;
    final draft = vm.takeLabelDraft();
    if (draft == null) return null;
    return {
      for (final (nutrient, field) in [
        (SavedFoodNutrient.kcal, draft.kilocalories),
        (SavedFoodNutrient.protein, draft.proteinGrams),
        (SavedFoodNutrient.carbs, draft.carbohydrateGrams),
        (SavedFoodNutrient.fat, draft.fatGrams),
        (SavedFoodNutrient.fiber, draft.fiberGrams),
        (SavedFoodNutrient.salt, draft.saltGrams),
      ])
        nutrient: ?field.per100Grams,
    };
  }

  Future<bool> _confirmRemoveSavedFood(String name) => confirmGainerDelete(
    context,
    title: '„$name“ aus Gespeichert entfernen?',
    message: 'Einträge und Gerichte bleiben unverändert.',
    deleteLabel: _removeSavedFoodLabel,
  );

  /// Entfernt nach bestätigter Rückfrage (archiviert); liefert true bei
  /// Erfolg.
  Future<bool> _archiveSavedFood(StoredSavedFood food) async {
    final vm = widget.viewModel;
    final archived = await vm.archiveSavedFood(food.id);
    if (!archived) vm.reportRejected(NutritionErrorOperation.savedFood);
    return archived;
  }

  Future<bool> _restoreSavedFood(StoredSavedFood food) async {
    final vm = widget.viewModel;
    final restored = await vm.restoreSavedFood(food.id);
    if (!restored) vm.reportRejected(NutritionErrorOperation.savedFood);
    if (restored && mounted) {
      unawaited(
        showGainerConfirmation(
          context,
          '„${food.value.name}“ wiederhergestellt',
        ),
      );
    }
    return restored;
  }

  /// Kontext-Sheet einer Zeile: Bearbeiten, Kategorie ändern, Entfernen.
  Future<void> _savedFoodActions(StoredSavedFood food) async {
    final action = await showGainerActionSheet<_SavedFoodAction>(
      context: context,
      title: food.value.name,
      groups: const [
        [
          GainerSheetAction(
            label: 'Bearbeiten',
            icon: CupertinoIcons.pencil,
            value: _SavedFoodAction.edit,
          ),
          GainerSheetAction(
            label: 'Kategorie ändern',
            icon: CupertinoIcons.tag,
            value: _SavedFoodAction.category,
          ),
        ],
        [
          GainerSheetAction(
            label: _removeSavedFoodLabel,
            icon: CupertinoIcons.trash,
            value: _SavedFoodAction.remove,
            destructive: true,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _SavedFoodAction.edit:
        await _editSavedFood(food);
      case _SavedFoodAction.category:
        await _changeSavedCategory(food.id);
      case _SavedFoodAction.remove:
        if (await _confirmRemoveSavedFood(food.value.name)) {
          await _archiveSavedFood(food);
        }
      case null:
    }
  }

  /// Kontext-Sheet einer archivierten Zeile.
  Future<void> _archivedFoodActions(StoredSavedFood food) async {
    final restore = await showGainerActionSheet<bool>(
      context: context,
      title: food.value.name,
      groups: const [
        [
          GainerSheetAction(
            label: _restoreSavedFoodLabel,
            icon: CupertinoIcons.arrow_uturn_left,
            value: true,
          ),
        ],
      ],
    );
    if (restore == true && mounted) await _restoreSavedFood(food);
  }

  /// „In allen Lebensmitteln suchen“: die Suche mit derselben Eingabe.
  void _searchAllFoods(
    String query,
    ValueChanged<_NutritionEntryMode> onSelectMode,
  ) {
    final vm = widget.viewModel;
    _search.text = query;
    vm.setSearchSource(FoodSourceFilter.all);
    vm.searchLocalFoods(query);
    onSelectMode(_NutritionEntryMode.search);
  }

  /// Ohne Treffer: Titel mit Barcode und die Hauptaktion „Als eigenes
  /// Lebensmittel anlegen“, vorbelegt mit dem gescannten Barcode.
  List<Widget> _barcodeMissedTools(
    NutritionViewModel vm,
    ValueChanged<_FoodChoice> onSelect,
  ) {
    final colors = GainerDesign.colorsOf(context);
    final barcode = vm.scannedBarcode;
    return [
      // Ersetzt den Hinweis der Seite und wird wie dieser angesagt.
      Semantics(
        liveRegion: true,
        child: Text(
          vm.barcodeMissedOffline
              ? 'Offline nicht gefunden'
              : 'Produkt nicht gefunden',
          key: const ValueKey('nutrition-barcode-missed'),
          textAlign: TextAlign.center,
          style: GainerTypography.titleLarge.copyWith(
            color: colors.primaryText,
          ),
        ),
      ),
      if (barcode != null)
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.xxs),
          child: Text(
            'Barcode $barcode',
            key: const ValueKey('nutrition-barcode-missed-code'),
            textAlign: TextAlign.center,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
        ),
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('nutrition-barcode-create'),
        label: 'Als eigenes Lebensmittel anlegen',
        icon: CupertinoIcons.add,
        expand: true,
        onPressed: () => unawaited(
          _createSavedFood(
            barcode: barcode,
            onCreated: (choice) {
              vm.clearBarcode();
              onSelect(choice);
            },
          ),
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
    ];
  }
}

/// Gefülltes Lesezeichen an einem Suchtreffer, der schon gespeichert ist.
class _SavedMarker extends StatelessWidget {
  const _SavedMarker();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Gespeichert',
    child: Icon(
      CupertinoIcons.bookmark_fill,
      size: 18 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5),
      color: GainerDesign.colorsOf(context).accent,
    ),
  );
}
