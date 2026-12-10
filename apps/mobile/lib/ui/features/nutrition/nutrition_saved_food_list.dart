part of 'nutrition_screen_cupertino.dart';

/// Was eine Zeile der gespeicherten Lebensmittel kann: Tipp, „+“ (nur im
/// Hinzufügen-Sheet für eine Tagesmahlzeit) und die Mahlzeit für dessen
/// Ansage.
typedef _SavedRowActions = ({
  ValueChanged<StoredSavedFood> onOpen,
  ValueChanged<StoredSavedFood>? onQuickAdd,
  NutritionMeal? meal,
});

/// Liste der gespeicherten Lebensmittel im Hinzufügen-Sheet und in der
/// Bibliothek, Archiv und Abschnitt „Lebensmittel“ der Bibliothek.
extension _SavedFoodList on _NutritionScreenState {
  /// Seite „Gespeicherte Lebensmittel“ im Hinzufügen-Sheet: Tipp öffnet den
  /// Mengenschritt, „+“ trägt die Standardmenge ein (nur Tagesmahlzeiten).
  List<Widget> _savedTools(
    NutritionViewModel vm,
    FoodAddTarget target,
    _EntryActions actions,
  ) {
    final quickAdd = actions.onQuickAdd;
    return _savedFoodList(
      vm,
      _savedSearch,
      (
        onOpen: (food) => actions.onPick(_savedChoice(food)),
        onQuickAdd: quickAdd == null
            ? null
            : (food) => quickAdd(_savedChoice(food)),
        meal: target is DayMealTarget ? vm.selectedMeal : null,
      ),
      onCreate: () => unawaited(_createSavedFood(onCreated: actions.onPick)),
      onSearchAll: (query) => _searchAllFoods(query, actions.onSelectMode),
    );
  }

  /// Suche und Liste; ohne gespeicherte Lebensmittel der leere Zustand.
  List<Widget> _savedFoodList(
    NutritionViewModel vm,
    TextEditingController search,
    _SavedRowActions actions, {
    required VoidCallback onCreate,
    ValueChanged<String>? onSearchAll,
  }) {
    if (vm.savedFoods.isEmpty) return _savedFoodsEmpty(onCreate);
    return [
      _FoodSearchField(
        key: const ValueKey('nutrition-saved-search'),
        controller: search,
        hint: 'In Gespeichert suchen',
      ),
      const SizedBox(height: GainerSpacing.m),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: search,
        builder: (context, value, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _savedFoodListBody(
            vm,
            value.text.trim(),
            actions,
            onCreate: onCreate,
            onSearchAll: onSearchAll,
          ),
        ),
      ),
    ];
  }

  List<Widget> _savedFoodListBody(
    NutritionViewModel vm,
    String query,
    _SavedRowActions actions, {
    required VoidCallback onCreate,
    ValueChanged<String>? onSearchAll,
  }) {
    if (query.isEmpty) return _savedFoodSections(vm, actions);
    final hits = searchSavedFoods(vm.savedFoods, query);
    if (hits.isEmpty) {
      return _savedFoodsNoHits(query, onCreate, onSearchAll);
    }
    return [
      GainerGroupedSection(
        children: [for (final food in hits) _savedFoodRow(vm, food, actions)],
      ),
    ];
  }

  /// Ohne Suche ein Abschnitt je nicht leerer Kategorie in
  /// Vertragsreihenfolge, innen alphabetisch.
  List<Widget> _savedFoodSections(
    NutritionViewModel vm,
    _SavedRowActions actions,
  ) {
    final byCategory = <SavedFoodCategory, List<StoredSavedFood>>{};
    for (final food in vm.savedFoods) {
      byCategory.putIfAbsent(food.value.category, () => []).add(food);
    }
    return [
      for (final category in SavedFoodCategory.values)
        if (byCategory[category] case final foods?) ...[
          GainerGroupedSection(
            key: ValueKey('saved-food-section-${category.name}'),
            header: category.label,
            children: [
              for (final food in foods) _savedFoodRow(vm, food, actions),
            ],
          ),
          const SizedBox(height: GainerSpacing.m),
        ],
    ];
  }

  /// Zeile: Name, „Eigenes · Marke · Standardmenge · kcal“ und im
  /// Hinzufügen-Sheet „+“. Wischen entfernt nach Rückfrage, langes Drücken
  /// öffnet das Kontext-Sheet; beides auch als VoiceOver-Aktion.
  Widget _savedFoodRow(
    NutritionViewModel vm,
    StoredSavedFood food,
    _SavedRowActions actions,
  ) {
    final choice = _savedChoice(food);
    final name = food.value.name;
    final quickAdd = actions.onQuickAdd;
    final meal = actions.meal;
    final canSave = vm.canSave;
    final own = food.value.origin == SavedFoodOrigin.own;
    return _SwipeRow(
      key: ValueKey('saved-food-swipe-${food.id}'),
      label: _removeSavedFoodLabel,
      confirm: () async {
        final confirmed = await _confirmRemoveSavedFood(name);
        if (confirmed) unawaited(GainerHaptics.delete());
        return confirmed;
      },
      onSwiped: () => _archiveSavedFood(food),
      child: GainerListRow(
        key: ValueKey('saved-food-$name'),
        title: name,
        subtitle: own
            ? 'Eigenes · ${choice.presetSubtitle}'
            : choice.presetSubtitle,
        prominent: true,
        showChevron: quickAdd == null || meal == null,
        trailing: _savedQuickAddKey(vm, food, choice, actions),
        onTap: canSave ? () => actions.onOpen(food) : null,
        onLongPress: () => unawaited(_savedFoodActions(food)),
      ),
    );
  }

  /// Tonale Werkzeugtaste „+“ wie in „Zuletzt verwendet“; nur mit
  /// Mahlzeit-Ziel.
  Widget? _savedQuickAddKey(
    NutritionViewModel vm,
    StoredSavedFood food,
    _FoodChoice choice,
    _SavedRowActions actions,
  ) {
    final quickAdd = actions.onQuickAdd;
    final meal = actions.meal;
    if (quickAdd == null || meal == null) return null;
    final name = food.value.name;
    return _ToolKey(
      key: ValueKey('saved-food-add-$name'),
      icon: CupertinoIcons.add,
      semanticLabel:
          '$name, ${choice.presetAmountSpoken}, '
          '${_toMealPhrase(meal)} hinzufügen',
      onPressed: vm.canSave ? () => quickAdd(food) : null,
    );
  }

  /// Gespeicherte Treffer in Suche und Barcode-Seite; ein Tipp öffnet den
  /// Mengenschritt mit der Standardmenge.
  Widget _savedFoodResults(
    List<StoredSavedFood> foods,
    ValueChanged<_FoodChoice> onSelect, {
    String? header,
    String? scannedBarcode,
  }) {
    final canSave = widget.viewModel.canSave;
    return GainerGroupedSection(
      key: ValueKey('nutrition-saved-results-${header ?? ''}'),
      header: header,
      children: [
        for (final food in foods)
          GainerListRow(
            key: ValueKey('nutrition-saved-hit-${food.value.name}'),
            title: food.value.name,
            subtitle: _savedChoice(food).presetSubtitle,
            prominent: true,
            showChevron: true,
            onTap: canSave
                ? () => onSelect(
                    _savedChoice(food, scannedBarcode: scannedBarcode),
                  )
                : null,
          ),
      ],
    );
  }

  List<Widget> _savedFoodsEmpty(VoidCallback onCreate) => [
    const SizedBox(height: GainerSpacing.l),
    Icon(
      CupertinoIcons.bookmark,
      size: 40,
      color: GainerDesign.colorsOf(context).secondaryText,
    ),
    const SizedBox(height: GainerSpacing.s),
    Text(
      'Noch nichts gespeichert',
      key: const ValueKey('nutrition-saved-empty'),
      textAlign: TextAlign.center,
      style: GainerTypography.titleLarge.copyWith(
        color: GainerDesign.colorsOf(context).primaryText,
      ),
    ),
    _hint(
      'Tippe im Mengenschritt auf das Lesezeichen, um ein Lebensmittel '
      'zu merken, oder lege ein eigenes an.',
    ),
    const SizedBox(height: GainerSpacing.s),
    _createOwnFoodSection(onCreate),
  ];

  List<Widget> _savedFoodsNoHits(
    String query,
    VoidCallback onCreate,
    ValueChanged<String>? onSearchAll,
  ) => [
    Text(
      'Keine Treffer in deinen gespeicherten Lebensmitteln',
      key: const ValueKey('nutrition-saved-no-hits'),
      textAlign: TextAlign.center,
      style: GainerTypography.body.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    ),
    const SizedBox(height: GainerSpacing.m),
    if (onSearchAll != null) ...[
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('nutrition-saved-search-all'),
            leadingIcon: CupertinoIcons.search,
            title: 'In allen Lebensmitteln suchen',
            showChevron: true,
            onTap: () => onSearchAll(query),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
    ],
    _createOwnFoodSection(onCreate),
  ];

  Widget _createOwnFoodSection(VoidCallback onCreate) => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('nutrition-saved-create'),
        leadingIcon: CupertinoIcons.add,
        title: _createOwnFoodLabel,
        isAction: true,
        onTap: onCreate,
      ),
    ],
  );

  /// Abschnitt „Lebensmittel“ zuoberst in der Bibliothek.
  List<Widget> _libraryFoodSection(NutritionViewModel vm) => [
    const GainerSectionHeader(title: 'Lebensmittel'),
    const SizedBox(height: GainerSpacing.xs),
    GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('library-food-new'),
          title: 'Neues Lebensmittel anlegen',
          leadingIcon: CupertinoIcons.add,
          isAction: true,
          onTap: () => unawaited(_createSavedFood()),
        ),
        GainerListRow(
          key: const ValueKey('library-food-saved'),
          title: _savedFoodsLabel,
          leadingIcon: CupertinoIcons.bookmark,
          value: _formatCount(vm.savedFoods.length),
          showChevron: true,
          onTap: () => unawaited(_openSavedFoodLibrary()),
        ),
        GainerListRow(
          key: const ValueKey('library-food-archived'),
          title: 'Archiviert',
          leadingIcon: CupertinoIcons.archivebox,
          value: _formatCount(vm.archivedSavedFoods.length),
          showChevron: true,
          onTap: () => unawaited(_openArchivedFoods()),
        ),
      ],
    ),
  ];

  /// Fehler einer Aktion an gespeicherten Lebensmitteln auf den Seiten der
  /// Bibliothek.
  Widget? _savedFoodError(NutritionViewModel vm) => switch (vm.errorMessage) {
    final message?
        when vm.errorOperation == NutritionErrorOperation.savedFood =>
      GainerErrorText(
        message,
        padding: const EdgeInsets.symmetric(vertical: 6),
      ),
    _ => null,
  };

  /// Liste in der Bibliothek: ohne „+“ je Zeile (kein Mahlzeit-Ziel); ein
  /// Tipp öffnet „Lebensmittel bearbeiten“.
  Future<void> _openSavedFoodLibrary() {
    final vm = widget.viewModel;
    vm.dismissActionError();
    return Navigator.of(context).push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => _Owned<TextEditingController>(
          create: TextEditingController.new,
          release: (controller) => controller.dispose(),
          builder: (context, search) => AnimatedBuilder(
            animation: vm,
            builder: (context, _) => GainerScaffold(
              title: _savedFoodsLabel,
              trailing: [
                GainerToolbarButton(
                  key: const ValueKey('library-food-add'),
                  icon: CupertinoIcons.add,
                  semanticLabel: _newSavedFoodLabel,
                  onPressed: () => unawaited(_createSavedFood()),
                ),
              ],
              children: [
                ?_savedFoodError(vm),
                ..._savedFoodList(vm, search, (
                  onOpen: (food) => unawaited(_editSavedFood(food)),
                  onQuickAdd: null,
                  meal: null,
                ), onCreate: () => unawaited(_createSavedFood())),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// „Archiviert“: Wiederherstellen per Wischen (Akzentfarbe, ohne
  /// Rückfrage) oder Kontext-Sheet per Tipp bzw. langem Drücken.
  Future<void> _openArchivedFoods() {
    final vm = widget.viewModel;
    vm.dismissActionError();
    return Navigator.of(context).push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => AnimatedBuilder(
          animation: vm,
          builder: (context, _) => GainerScaffold(
            title: 'Archiviert',
            children: [
              ?_savedFoodError(vm),
              if (vm.archivedSavedFoods.isEmpty)
                _hint('Keine archivierten Lebensmittel.')
              else
                GainerGroupedSection(
                  children: [
                    for (final food in vm.archivedSavedFoods)
                      _archivedFoodRow(food),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _archivedFoodRow(StoredSavedFood food) => _SwipeRow(
    key: ValueKey('archived-food-swipe-${food.id}'),
    label: _restoreSavedFoodLabel,
    accent: true,
    confirm: () async {
      unawaited(GainerHaptics.confirm());
      return true;
    },
    onSwiped: () => _restoreSavedFood(food),
    child: GainerListRow(
      key: ValueKey('archived-food-${food.value.name}'),
      title: food.value.name,
      subtitle: [?food.value.brand, food.value.category.label].join(' · '),
      prominent: true,
      // Ohne Tipp-Aktion nimmt die Zeile auch kein langes Drücken an.
      onTap: () => unawaited(_archivedFoodActions(food)),
      onLongPress: () => unawaited(_archivedFoodActions(food)),
    ),
  );
}

/// Listenzeile, die sich nach links wischen lässt: rot zum Entfernen, in
/// Akzentfarbe zum Wiederherstellen. VoiceOver erreicht dasselbe über die
/// Aktion [label]. Nach dem Wischen verschwindet die Zeile; schlägt
/// [onSwiped] fehl, kehrt sie zurück, statt als weggewischte Zeile im Baum
/// zu bleiben.
class _SwipeRow extends StatefulWidget {
  const _SwipeRow({
    required this.label,
    required this.confirm,
    required this.onSwiped,
    required this.child,
    this.accent = false,
    super.key,
  });

  final String label;
  final Future<bool> Function() confirm;
  final Future<bool> Function() onSwiped;
  final Widget child;
  final bool accent;

  @override
  State<_SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<_SwipeRow> {
  var _gone = false;
  var _attempt = 0;

  Future<void> _swiped() async {
    setState(() => _gone = true);
    final done = await widget.onSwiped();
    if (!done && mounted) {
      setState(() {
        _gone = false;
        _attempt++;
      });
    }
  }

  Future<void> _viaSemantics() async {
    if (await widget.confirm()) await widget.onSwiped();
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox.shrink();
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      container: true,
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.label): _viaSemantics,
      },
      child: Dismissible(
        key: ValueKey(_attempt),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => widget.confirm(),
        onDismissed: (_) => unawaited(_swiped()),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: GainerSpacing.m),
          decoration: BoxDecoration(
            color: widget.accent ? colors.accentFill : colors.destructiveFill,
            borderRadius: BorderRadius.circular(GainerRadii.panel),
          ),
          child: Text(
            widget.label,
            style: GainerTypography.body.copyWith(
              color: widget.accent
                  ? colors.onAccentFill
                  : colors.onDestructiveFill,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
