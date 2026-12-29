import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/nutrition/day_target.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/nutrition_averages.dart'
    show shiftLocalDate;
import '../../../domain/models/nutrition/rate_miss_hint.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/nutrition/saved_food_catalog.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';
import '../profile/caffeine_settings_section.dart';
import '../sharing/share_link_feature.dart';
import '../sharing/share_link_sheet.dart';
import '../training/training_schedule_sheet.dart';
import 'activity_adjustment_view.dart';
import 'caffeine_sheet.dart';
import 'energy_calculator_labels.dart';
import 'energy_calculator_sheet.dart';
import 'energy_calculator_view_model.dart';
import 'energy_derivation_sheet.dart';
import 'food_add_target.dart';
import 'macro_remaining.dart';
import 'meal_dictation_controller.dart';
import 'nutrition_averages_view.dart';
import 'nutrition_day_kind.dart';
import 'nutrition_day_templates.dart';
import 'nutrition_number_input.dart';
import 'nutrition_targets_editor.dart';
import 'nutrition_view_model.dart';
import 'nutrition_water_card.dart';
import 'saved_food_form_model.dart';

part 'nutrition_day_card.dart';
part 'nutrition_entry_composer.dart';
part 'nutrition_saved_food_form.dart';
part 'nutrition_saved_food_list.dart';
part 'nutrition_saved_foods.dart';

const _notRecognizedLabel = 'nicht erkannt';

const _confidenceNames = {
  'low': 'unsicher',
  'medium': 'mittel',
  'high': 'sicher',
};

const _addLabel = 'Hinzufügen';
const _addSeveralLabel = 'Mehrere hinzufügen';
const _addSeveralHint = 'Das Fenster bleibt nach jedem Eintrag offen.';
const _addSaltLabel = 'Salz hinzufügen';
const _recentLabel = 'Zuletzt verwendet';
const _undoLabel = 'Rückgängig';
const _trackWaterLabel = 'Wasser erfassen';

/// Nach so langer Zeit im Hintergrund zeigt das Tagebuch wieder heute.
const _returnToTodayAfter = Duration(minutes: 30);

/// Grund, wenn KI-Schätzung oder Etikett gesperrt sind. Die Online-Dienste
/// fehlen genau dann, wenn die App ohne Verbindung geöffnet wurde
/// ([NutritionViewModel.canSearchOnline]); der Barcode-Scan findet dann nur
/// gespeicherte Lebensmittel.
const _needsConnectionLabel = 'Nur mit Verbindung.';
const _saltName = 'Salz';
const _saltPer100 = NutritionTotals(
  kilocalories: 0,
  proteinGrams: 0,
  carbohydrateGrams: 0,
  fatGrams: 0,
  saltGrams: 100,
  fiberGrams: 0,
);

/// Übliche Mengen beim Selbstsalzen; 1 Teelöffel Salz wiegt etwa 6 g.
const _saltPresets = [
  (label: 'Prise', grams: 0.5),
  (label: 'Halber Teelöffel', grams: 3.0),
  (label: 'Teelöffel', grams: 6.0),
];

enum _NutritionEntryMode {
  choices,
  recent,
  saved,
  meals,
  manual,
  salt,
  search,
  barcode,
  estimate,
  label,
  amount,
}

extension on _NutritionEntryMode {
  String get title => switch (this) {
    _NutritionEntryMode.choices => 'Lebensmittel hinzufügen',
    _NutritionEntryMode.recent => _recentLabel,
    _NutritionEntryMode.saved => _savedFoodsLabel,
    _NutritionEntryMode.meals => 'Gespeicherte Gerichte',
    _NutritionEntryMode.manual => 'Manuell erfassen',
    _NutritionEntryMode.salt => _addSaltLabel,
    _NutritionEntryMode.search => 'Lebensmittel suchen',
    _NutritionEntryMode.barcode => 'Barcode',
    _NutritionEntryMode.estimate => 'Mahlzeit schätzen',
    _NutritionEntryMode.label => 'Etikett erfassen',
    _NutritionEntryMode.amount => 'Menge',
  };

  /// Die Seite hat eine eigene gefüllte Hauptaktion (Hinzufügen, Scannen,
  /// Schätzen); Listen und die Startseite haben keine.
  bool get hasOwnAction => switch (this) {
    _NutritionEntryMode.choices ||
    _NutritionEntryMode.recent ||
    _NutritionEntryMode.saved ||
    _NutritionEntryMode.meals ||
    _NutritionEntryMode.search => false,
    _ => true,
  };

  /// Braucht den Gainer-Dienst (KI); ohne Online-Anbindung ist der Weg
  /// gesperrt. Der Barcode-Scan findet offline gespeicherte Lebensmittel.
  bool get needsOnline => switch (this) {
    _NutritionEntryMode.estimate || _NutritionEntryMode.label => true,
    _ => false,
  };

  IconData get icon => switch (this) {
    _NutritionEntryMode.choices => CupertinoIcons.add,
    _NutritionEntryMode.recent => CupertinoIcons.clock,
    _NutritionEntryMode.saved => CupertinoIcons.bookmark,
    _NutritionEntryMode.meals => CupertinoIcons.book,
    _NutritionEntryMode.manual => CupertinoIcons.pencil,
    _NutritionEntryMode.salt => CupertinoIcons.circle_grid_hex,
    _NutritionEntryMode.search => CupertinoIcons.search,
    _NutritionEntryMode.barcode => CupertinoIcons.barcode_viewfinder,
    _NutritionEntryMode.estimate => CupertinoIcons.sparkles,
    _NutritionEntryMode.label => CupertinoIcons.doc_text_viewfinder,
    _NutritionEntryMode.amount => CupertinoIcons.number,
  };
}

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({
    super.key,
    required this.viewModel,
    this.training,
    this.visibility,
    this.isVisible,
    this.refresh,
    this.shareLinks,
  });
  final NutritionViewModel viewModel;

  /// Für „Rhythmus einrichten“ im Ziel-Editor; ohne fehlt der Link.
  final TrainingLogRepository? training;

  /// Meldet Tab-Wechsel; zusammen mit [isVisible] lädt der Tag neu, wenn der
  /// Tab sichtbar wird (Training beendet, Rhythmus geändert).
  final Listenable? visibility;
  final bool Function()? isVisible;

  /// Löst Neuladen aus, solange der Tab sichtbar ist (z. B. Sync-Ende).
  final Listenable? refresh;

  /// Teilen-Links des Kontos; ohne Wert fehlt „Tag als Link teilen“.
  final ShareLinkFeature? shareLinks;

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final _name = TextEditingController();
  final _brand = TextEditingController();
  final _amount = TextEditingController(text: '100');
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _salt = TextEditingController();
  final _fiber = TextEditingController();
  final _caffeine = TextEditingController();
  final _pieceGrams = TextEditingController();
  final _pieceCount = TextEditingController();
  final _addPieces = TextEditingController();
  final _search = TextEditingController();

  /// „In Gespeichert suchen“ in der Liste der gespeicherten Lebensmittel.
  final _savedSearch = TextEditingController();
  final _estimateText = TextEditingController();
  final _saltAmount = TextEditingController();
  MealDictationController? _dictation;

  /// Wahr, solange „Mahlzeit schätzen“ das Diktat beendet und anfragt.
  final _estimating = ValueNotifier<bool>(false);
  Timer? _localSearch;
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  /// Zeitpunkt, zu dem die App in den Hintergrund ging; null, solange sie
  /// sichtbar ist oder nur inaktiv war (Face ID, Mitteilungen).
  DateTime? _hiddenAt;

  /// Schließt das offene Hinzufügen-Sheet; null, wenn keines offen ist.
  VoidCallback? _closeEntrySheet;

  /// „Mehrere hinzufügen“: Das Sheet bleibt nach jedem Eintrag offen.
  bool _addingMultiple = false;

  /// Im Mengenschritt gewähltes Lebensmittel und ob die Menge in Stück
  /// gilt.
  _FoodChoice? _pickedFood;
  bool _amountInPieces = false;

  /// Im Mengenschritt gewählte Uhrzeit; null zeigt und speichert die
  /// vorbelegte ([NutritionViewModel.newEntryTime]).
  NutritionTime? _entryTime;

  /// Führt nach einem Eintrag im Modus „Mehrere hinzufügen“ zurück zur
  /// Seite, auf der das Lebensmittel gewählt wurde.
  VoidCallback? _afterMultipleSave;

  /// Zählt geleerte Formulare „Manuell“, damit ihr Zustand neu beginnt.
  int _manualForm = 0;
  bool _wasVisible = true;

  /// Erfolgreich entfernte Einträge, die die Liste sofort nicht mehr zeigt.
  /// Das Wischen entfernt in `confirmDismiss`; wechselt der Tag währenddessen,
  /// zeigt der Snapshot die Zeile noch, bis der neue Tag geladen ist. Eine
  /// verwaiste Dismissible-Zeile im Baum wäre ein Fehler.
  final Set<String> _removedEntryIds = {};

  bool get _visible => widget.isVisible?.call() ?? true;

  /// [NutritionViewModel.statusId] der zuletzt gesehenen Statusmeldung.
  /// Beim Erzeugen gilt der aktuelle Stand als gesehen, damit ein neuer
  /// State keine alte Bestätigung wiederholt.
  late int _shownStatusId;

  /// Erfolge und Löschungen bestätigt eine kurze Pille mit Haptik und
  /// Ansage, auch in der „Bibliothek“ und in Editoren. Hinweise
  /// stehen beim Werkzeug im Hinzufügen-Sheet.
  void _onStatus() {
    final vm = widget.viewModel;
    if (vm.statusId == _shownStatusId) return;
    _shownStatusId = vm.statusId;
    final message = vm.statusMessage;
    if (message == null || !mounted) return;
    final kind = switch (vm.statusKind) {
      NutritionStatusKind.success => GainerConfirmationKind.success,
      NutritionStatusKind.removal => GainerConfirmationKind.deleted,
      NutritionStatusKind.info => null,
    };
    if (kind == null) return;
    // Das Rückgängig gilt genau dieser Meldung; die nächste Aktion setzt den
    // Status des ViewModels zurück.
    final undo = vm.statusUndo;
    showGainerConfirmation(
      context,
      message,
      kind: kind,
      action: undo == null
          ? null
          : GainerConfirmationAction(
              label: _undoLabel,
              onPressed: () => _undoAdded(undo),
            ),
    );
  }

  /// „Rückgängig“ in der Bestätigung: entfernt genau die eben angelegten
  /// Einträge. Ein abgewiesener oder fehlgeschlagener Versuch nennt seinen
  /// Grund im Tagebuch; „Rückgängig“ bleibt dann für einen weiteren Versuch.
  Future<bool> _undoAdded(NutritionUndo undo) async {
    final vm = widget.viewModel;
    if (await vm.undoAdded(undo)) return true;
    vm.reportRejected(NutritionErrorOperation.diary);
    return false;
  }

  void _onVisibility() {
    final visible = _visible;
    if (visible && !_wasVisible) _reload();
    _wasVisible = visible;
  }

  void _onRefresh() {
    if (_visible) _reload();
  }

  /// Lädt neu; hat inzwischen ein neuer Tag begonnen, wandert „heute“ mit.
  void _reload() {
    if (!widget.viewModel.checkToday()) widget.viewModel.load();
  }

  void _onHide() => _hiddenAt = widget.viewModel.repository.clock();

  void _onResume() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    final longPause =
        hiddenAt != null &&
        widget.viewModel.repository.clock().difference(hiddenAt) >=
            _returnToTodayAfter;
    if (longPause && _returnToToday()) {
      _scheduleMidnight();
      return;
    }
    // Nach der Rückkehr in die App kann ein neuer Tag begonnen haben.
    if (_visible) {
      _reload();
    } else {
      widget.viewModel.checkToday();
    }
    _scheduleMidnight();
  }

  /// Wie die Übersicht: nach längerer Pause wieder heute, außer ein Sheet
  /// oder Vollbild liegt offen über dem Tagebuch.
  bool _returnToToday() {
    if (_closeEntrySheet != null) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    if (Navigator.of(context, rootNavigator: true).canPop()) return false;
    return widget.viewModel.returnToToday();
  }

  /// Weckt kurz nach Mitternacht, damit „heute“ mitwandert, auch wenn die App
  /// über Nacht geöffnet bleibt.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnight = Timer(next.difference(now), () {
      if (!mounted) return;
      widget.viewModel.checkToday();
      _scheduleMidnight();
    });
  }

  @override
  void didUpdateWidget(NutritionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.visibility, widget.visibility)) {
      oldWidget.visibility?.removeListener(_onVisibility);
      widget.visibility?.addListener(_onVisibility);
    }
    if (!identical(oldWidget.viewModel, widget.viewModel)) {
      oldWidget.viewModel.removeListener(_onStatus);
      _shownStatusId = widget.viewModel.statusId;
      widget.viewModel.addListener(_onStatus);
    }
    if (!identical(oldWidget.refresh, widget.refresh)) {
      oldWidget.refresh?.removeListener(_onRefresh);
      widget.refresh?.addListener(_onRefresh);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.visibility?.addListener(_onVisibility);
    widget.refresh?.addListener(_onRefresh);
    _shownStatusId = widget.viewModel.statusId;
    widget.viewModel.addListener(_onStatus);
    _lifecycle = AppLifecycleListener(onHide: _onHide, onResume: _onResume);
    _wasVisible = _visible;
    _scheduleMidnight();
    widget.viewModel.load();
    if (widget.viewModel.dictation case final platform?) {
      _dictation = MealDictationController(
        platform: platform,
        text: _estimateText,
      );
    }
  }

  @override
  void dispose() {
    widget.visibility?.removeListener(_onVisibility);
    widget.refresh?.removeListener(_onRefresh);
    widget.viewModel.removeListener(_onStatus);
    _dictation?.dispose();
    _estimating.dispose();
    _localSearch?.cancel();
    _lifecycle.dispose();
    _midnight?.cancel();
    for (final controller in [
      _name,
      _brand,
      _amount,
      _kcal,
      _protein,
      _carbs,
      _fat,
      _salt,
      _fiber,
      _caffeine,
      _pieceGrams,
      _pieceCount,
      _addPieces,
      _search,
      _savedSearch,
      _estimateText,
      _saltAmount,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.viewModel,
    builder: (context, _) {
      final vm = widget.viewModel;
      final snapshot = vm.snapshot;
      final dayView = GainerScaffold(
        title: 'Ernährung',
        // Eingeklappt steht die Tages-Pille allein; der Titel daneben würde
        // wie ein Brotkrumen wirken.
        collapsedTitle: false,
        leading: GainerDayNavigator(
          pillKey: const ValueKey('nutrition-date-pill'),
          label: gainerDayLabel(
            DateTime.parse(vm.localDate),
            DateTime.parse(_dateString(vm.repository.clock())),
          ),
          onPrevious: () => _shiftDay(-1),
          onNext: () => _shiftDay(1),
          onPick: () => _pickDay(context),
        ),
        trailing: [
          // VoiceOver erreicht „Mehrere hinzufügen“ über die Zeile auf der
          // Startseite des Sheets.
          GestureDetector(
            onLongPress: () {
              GainerHaptics.confirm();
              _offerMultipleAdd(null);
            },
            // Die eine Signaltaste des Tages (Spec 9.4): Signal mit
            // Tinten-Plus, hell mit Kontur.
            child: _ToolKey(
              key: const ValueKey('nutrition-add-food'),
              icon: CupertinoIcons.add,
              semanticLabel: 'Lebensmittel hinzufügen',
              tone: _ToolKeyTone.signal,
              onPressed: () {
                // Heute nach Tageszeit, damit das Abendessen nicht im
                // Frühstück vom Morgen landet.
                vm.preselectMealForNow();
                _openEntry();
              },
            ),
          ),
          GainerMenuButton(
            buttonKey: const ValueKey('nutrition-more-menu'),
            icon: CupertinoIcons.ellipsis,
            semanticLabel: 'Weitere Aktionen',
            items: _menuItems(snapshot),
          ),
        ],
        children: [
          if (vm.errorMessage != null &&
              vm.errorOperation == NutritionErrorOperation.day) ...[
            // Ladefehler: kein eigener Tipp, also keine Haptik.
            GainerErrorText(
              vm.errorMessage!,
              haptic: false,
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
            GainerPillButton(
              label: 'Tagebuch erneut laden',
              icon: CupertinoIcons.refresh,
              variant: GainerPillVariant.tonal,
              expand: true,
              onPressed: vm.load,
            ),
          ],
          if (snapshot == null && vm.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CupertinoActivityIndicator()),
            ),
          if (snapshot != null) ..._dayChildren(context, vm, snapshot),
          if (vm.isSaving || vm.isOnlineOperation)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CupertinoActivityIndicator()),
            ),
        ],
      );
      if (vm.errorMessage == null ||
          vm.errorOperation != NutritionErrorOperation.diary) {
        return dayView;
      }
      // Fehler des Tagebuchs bleiben oberhalb der Liste sichtbar, auch wenn
      // der Nutzer nach unten scrollt.
      return Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: GainerErrorText(
                vm.errorMessage!,
                padding: const EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: dayView,
            ),
          ),
        ],
      );
    },
  );

  List<Widget> _dayChildren(
    BuildContext context,
    NutritionViewModel vm,
    NutritionSnapshot snapshot,
  ) {
    // Entfernte Einträge, die der Snapshot nicht mehr enthält, sind erledigt.
    _removedEntryIds.removeWhere(
      (id) => !snapshot.day.entries.any((entry) => entry.entryId == id),
    );
    final visibleEntries = [
      for (final entry in snapshot.day.entries)
        if (!_removedEntryIds.contains(entry.entryId)) entry,
    ];
    final hint = vm.recalculationHint;
    final calculator = vm.energyCalculator;
    final showsToday = vm.localDate == _dateString(vm.repository.clock());
    return [
      _DayCard(
        totals: snapshot.day.totals,
        complete: _MacroCompleteness.of(snapshot.day.entries),
        target: snapshot.dayTarget,
        onManage: _editTargets,
        onDayKind: () => _chooseDayKind(snapshot),
      ),
      ?_activityAdjustmentRow(snapshot, showsToday: showsToday),
      ?_caffeineRow(vm),
      // Der Hinweis gehört zum heutigen Ziel und steht unter der Karte, nicht
      // in ihr: Die Karte gibt als Ganzes beim Drücken nach.
      if (hint != null && calculator != null && showsToday)
        if (hint.rateMiss case final miss?)
          _RateMissHintSection(
            hint: miss,
            onApply: _applyRateMissHint,
            onDismiss: _dismissRecalculationHint,
          )
        else
          _RecalculationHintSection(
            hint: hint,
            onOpen: () => _recalculateFromHint(calculator, hint),
            onDismiss: _dismissRecalculationHint,
          ),
      if (vm.preferences.waterEnabled) _waterCard(context, vm),
      if (snapshot.suggestedTemplate case final template?)
        _templateSuggestion(vm, template),
      NutritionAveragesEntry(repository: vm.repository, refreshKey: snapshot),
      for (final meal in NutritionMeal.values)
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.l),
          child: _MealSection(
            key: ValueKey('meal-${meal.name}'),
            meal: meal,
            entries: visibleEntries
                .where((entry) => entry.meal == meal)
                .toList(),
            onAdd: () {
              vm.selectMeal(meal);
              _openEntry();
            },
            onAddMultiple: () => _offerMultipleAdd(meal),
            // „Wie gestern“ nur in leeren Mahlzeiten von heute und nicht neben
            // dem Vorschlag einer Tagesvorlage.
            previous: snapshot.suggestedTemplate == null
                ? snapshot.previousMeals[meal]
                : null,
            today: vm.localDate,
            onCopyPrevious: vm.canSave
                ? (title) => _copyPreviousMeal(vm, meal, title)
                : null,
            onEdit: _editEntry,
            onRemove: _removeEntry,
            onConfirmRemove: (entry) => confirmGainerDelete(
              context,
              title: 'Eintrag löschen?',
              message: '„${entry.productName}“ wird aus dem Tagebuch entfernt.',
            ),
            onMoveTo: (entries, orderedIds) =>
                _applyEntryOrder(meal, entries, orderedIds),
          ),
        ),
    ];
  }

  Widget _waterCard(BuildContext context, NutritionViewModel vm) => Padding(
    padding: const EdgeInsets.only(top: GainerSpacing.s),
    child: NutritionWaterCard(
      amountMl: vm.waterMl,
      goalMl: vm.preferences.waterGoalMl,
      // Die Menge in der Karte ändert sich; die Haptik macht den Tipp spürbar.
      onAdd: (ml) async {
        if (await vm.addWater(ml)) await GainerHaptics.confirm();
      },
      error: vm.errorOperation == NutritionErrorOperation.water
          ? vm.errorMessage
          : null,
      onEdit: () => showWaterAmountSheet(
        context,
        currentMl: vm.waterMl,
        onSave: (amountMl) => _saveWater(context, vm, amountMl),
        goalMl: vm.preferences.waterGoalMl,
        onGoalSave: (goalMl) => vm.repository.preferences.update(
          (current) => current.copyWith(waterGoalMl: goalMl),
        ),
      ),
    ),
  );

  /// Speichert die Wassermenge aus dem Sheet. Liefert die Fehlermeldung oder
  /// null bei Erfolg.
  Future<String?> _saveWater(
    BuildContext context,
    NutritionViewModel vm,
    int amountMl,
  ) async {
    if (!await vm.setWater(amountMl)) {
      return vm.errorMessage ?? 'Speichern nicht möglich.';
    }
    if (context.mounted) {
      final reset = amountMl == 0;
      unawaited(
        showGainerConfirmation(
          context,
          reset ? 'Wasser zurückgesetzt.' : 'Wasser gesichert.',
          kind: reset
              ? GainerConfirmationKind.deleted
              : GainerConfirmationKind.success,
        ),
      );
    }
    return null;
  }

  Widget _templateSuggestion(
    NutritionViewModel vm,
    NutritionDayTemplate template,
  ) => Padding(
    padding: const EdgeInsets.only(top: GainerSpacing.s),
    child: GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('nutrition-template-suggestion'),
          title: 'Vorlage „${template.name}“ übernehmen',
          subtitle: templateSummary(template),
          leadingIcon: CupertinoIcons.doc_on_doc,
          trailing: GainerPillButton(
            label: _applyLabel,
            variant: GainerPillVariant.tonal,
            onPressed: vm.canSave
                ? () => _applySuggestedTemplate(vm, template)
                : null,
          ),
        ),
      ],
    ),
  );

  /// Übernimmt die Mahlzeit vom Vortag; das Ergebnis erscheint in der
  /// Karte, die Pille bestätigt es. Ist die Mahlzeit dort inzwischen leer,
  /// sagt das Tagebuch es.
  Future<void> _copyPreviousMeal(
    NutritionViewModel vm,
    NutritionMeal meal,
    String title,
  ) async {
    final phrase = '${title[0].toLowerCase()}${title.substring(1)}';
    // „Wie gestern“ → „Gestern“, „Wie am Freitag“ → „Am Freitag“.
    final day = title.substring(title.indexOf(' ') + 1);
    final copied = await vm.copyPreviousMeal(
      meal,
      successMessage: '${_mealName(meal)} $phrase übernommen.',
      emptyMessage:
          '${day[0].toUpperCase()}${day.substring(1)} steht unter '
          '${_mealName(meal)} nichts mehr.',
    );
    if (!copied) vm.reportRejected(NutritionErrorOperation.diary);
  }

  Future<void> _applySuggestedTemplate(
    NutritionViewModel vm,
    NutritionDayTemplate template,
  ) async {
    if (!await vm.applyTemplate(template.templateId)) {
      vm.reportRejected(NutritionErrorOperation.diary);
    }
  }

  /// Entfernt den Eintrag. Liefert false, wenn er bleibt; dann steht die
  /// Meldung im Tagebuch.
  Future<bool> _removeEntry(NutritionEntry entry) async {
    final vm = widget.viewModel;
    final removed = await vm.removeEntry(entry.entryId);
    if (!removed) {
      vm.reportRejected(NutritionErrorOperation.diary);
    } else if (mounted) {
      setState(() => _removedEntryIds.add(entry.entryId));
    }
    return removed;
  }

  /// Ordnet die Einträge einer Mahlzeit per Einzelschritten in [targetIds]
  /// um. Jeder Schritt ist ein `moveEntry` wie bisher beim Nach-oben-Schieben.
  Future<void> _applyEntryOrder(
    NutritionMeal meal,
    List<NutritionEntry> entries,
    List<String> targetIds,
  ) async {
    final current = [for (final entry in entries) entry.entryId];
    for (var target = 0; target < targetIds.length; target++) {
      final id = targetIds[target];
      final from = current.indexOf(id);
      if (from == target) continue;
      current
        ..removeAt(from)
        ..insert(target, id);
      final moved = await widget.viewModel.moveEntry(id, meal, target);
      if (!moved) {
        // Weitere Schritte würden auf einer falschen Reihenfolge aufbauen.
        widget.viewModel.reportRejected(NutritionErrorOperation.diary);
        return;
      }
      if (!mounted) return;
    }
  }

  /// Pull-down-Menü der Seitenaktionen (…): Vorlagen, Ziele und Gerichte.
  /// Was im Zustand nicht geht, bleibt mit Grund deaktiviert.
  List<GainerMenuItem> _menuItems(NutritionSnapshot? snapshot) {
    final hasEntries = snapshot?.day.entries.isNotEmpty ?? false;
    final hasTemplates = snapshot?.templates.isNotEmpty ?? false;
    return [
      GainerMenuItem(
        label: 'Tag als Vorlage speichern',
        icon: CupertinoIcons.square_arrow_down,
        subtitle: hasEntries ? null : 'Der Tag hat noch keine Einträge.',
        onPressed: hasEntries ? () => unawaited(_saveDayAsTemplate()) : null,
      ),
      GainerMenuItem(
        label: 'Aus Vorlage befüllen',
        icon: CupertinoIcons.doc_on_doc,
        subtitle: hasTemplates ? null : 'Noch keine Vorlage gespeichert.',
        onPressed: hasTemplates ? () => unawaited(_applyTemplate()) : null,
      ),
      if (widget.shareLinks case final shareLinks?)
        GainerMenuItem(
          key: const ValueKey('nutrition-menu-share-link'),
          label: 'Tag als Link teilen',
          icon: CupertinoIcons.link,
          onPressed: () => unawaited(
            showDayShareLinkSheet(
              context,
              feature: shareLinks,
              localDate: widget.viewModel.localDate,
            ),
          ),
        ),
      GainerMenuItem(
        label: 'Ziele',
        icon: CupertinoIcons.scope,
        onPressed: () => unawaited(_editTargets()),
      ),
      GainerMenuItem(
        label: _libraryLabel,
        icon: CupertinoIcons.slider_horizontal_3,
        onPressed: () => unawaited(_openPlanning()),
      ),
      // Der einzige Schalter der Ernährung steht direkt im Menü, mit Haken
      // wie in iOS-Auswahlmenüs; das Tagesziel setzt das Wasser-Sheet.
      GainerMenuItem(
        key: const ValueKey('nutrition-menu-water'),
        label: _trackWaterLabel,
        icon: CupertinoIcons.drop,
        checked: widget.viewModel.preferences.waterEnabled,
        onPressed: () => unawaited(_toggleWater()),
      ),
    ];
  }

  /// Schaltet „Wasser erfassen“ um. Ausschalten blendet nur die Karte aus;
  /// die Bestätigung sagt, dass die Mengen bleiben. Lehnt der lokale
  /// Speicher ab, steht der Fehler über dem Tagebuch.
  Future<void> _toggleWater() async {
    final vm = widget.viewModel;
    vm.dismissActionError();
    final enabled = !vm.preferences.waterEnabled;
    try {
      await vm.repository.preferences.update(
        (current) => current.copyWith(waterEnabled: enabled),
      );
    } on Object {
      vm.reportInputError(
        '„Wasser erfassen“ ließ sich nicht umstellen. Bitte versuche es '
        'erneut.',
        operation: NutritionErrorOperation.diary,
      );
      return;
    }
    if (!mounted) return;
    unawaited(
      showGainerConfirmation(
        context,
        enabled
            ? 'Wasser wird erfasst.'
            : 'Wasser ausgeblendet. Erfasste Mengen bleiben.',
      ),
    );
  }

  /// Öffnet den Ziel-Editor; gespeichert wird mit Wirkung ab heute.
  Future<void> _editTargets() async {
    final vm = widget.viewModel;
    vm.dismissActionError();
    final current = await vm.repository.currentTargets();
    final projection = await vm.repository.readProjection();
    final calculator = vm.energyCalculator;
    final hasBodyGoal = await calculator?.hasActiveGoal() ?? false;
    if (!mounted) return;
    final training = widget.training;
    await showNutritionTargetsEditor(
      context,
      current: current,
      hasSchedule: projection.schedule != null,
      onSetUpSchedule: training == null
          ? null
          : () => showTrainingScheduleSheet(context, repository: training),
      recalculation: calculator == null
          ? null
          : (
              run: () => unawaited(_recalculateTargets(calculator)),
              hasBodyGoal: hasBodyGoal,
            ),
      healthAccess: vm.healthAccess,
      onSave: (input) async =>
          await vm.saveTargets(
            training: input.training,
            restDay: input.restDay,
            saltGrams: input.saltGrams,
            fiberGrams: input.fiberGrams,
            activityAdjustment: input.activityAdjustment,
          )
          ? null
          : vm.failureMessage(),
    );
  }

  /// Derselbe Rechner wie am Körperziel; nach der Übernahme gilt das neue
  /// Ziel sofort.
  Future<void> _recalculateTargets(EnergyCalculatorFeature calculator) async {
    final adopted = await showEnergyCalculatorSheet(
      context,
      feature: calculator,
    );
    if (adopted && mounted) _reload();
  }

  /// Der Rechner als Neuberechnung: aktuelle Vorschläge, große Sprünge
  /// begrenzt. Nach der Übernahme prüft das Neuladen den Hinweis neu.
  Future<void> _recalculateFromHint(
    EnergyCalculatorFeature calculator,
    RecalculationHint hint,
  ) async {
    widget.viewModel.dismissActionError();
    final adopted = await showEnergyCalculatorSheet(
      context,
      feature: calculator,
      recalculation: hint,
    );
    if (adopted && mounted) _reload();
  }

  Future<void> _applyRateMissHint() async {
    final delta = await widget.viewModel.applyRateMissHint();
    if (delta == null || !mounted) return;
    unawaited(
      showGainerConfirmation(
        context,
        'Ziel um ${EnergyDerivationRecord.signedKcal(delta)} kcal angepasst.',
      ),
    );
  }

  Future<void> _dismissRecalculationHint() async {
    if (!await widget.viewModel.dismissRecalculationHint() || !mounted) return;
    unawaited(
      showGainerConfirmation(
        context,
        'Hinweis für ${RecalculationHints.snoozeDays} Tage ausgeblendet.',
      ),
    );
  }

  /// Gespeicherte Herleitung einer berechneten Zielphase, nur lesend.
  Future<void> _showDerivation(EnergyDerivationRecord record) =>
      showEnergyDerivationSheet(
        context,
        record: record,
        weightUnit:
            widget
                .viewModel
                .energyCalculator
                ?.personalData
                .state
                .value
                .weightUnit ??
            WeightUnit.kg,
      );

  /// Zeile „Aktivitätsausgleich“ unter der Karte, nicht im drückbaren Panel,
  /// damit sich die Gesten nicht überlagern; ausgeschaltet keine Zeile.
  Widget? _activityAdjustmentRow(
    NutritionSnapshot snapshot, {
    required bool showsToday,
  }) {
    final target = snapshot.dayTarget;
    if (target == null || target.activityAdjustment.isOff) return null;
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.s),
      child: NutritionActivityAdjustmentRow(
        adjustment: target.activityAdjustment,
        onTap: () => showActivityAdjustmentSheet(
          context,
          target: target,
          isToday: showsToday,
          todayActiveEnergyKcal: snapshot.activeEnergyKcal,
          onOpenTargets: () => unawaited(_editTargets()),
        ),
      ),
    );
  }

  /// Zeile „Koffein“ unter dem Panel Tagesziel, wie die Hinweise unter der
  /// Karte statt in ihr: Die Karte gibt als Ganzes beim Drücken nach. Null,
  /// wenn weder der Tag noch der Vortag Koffein enthält.
  Widget? _caffeineRow(NutritionViewModel vm) {
    final curve = vm.caffeineCurve;
    if (curve == null || !curve.visible) return null;
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.s),
      child: NutritionCaffeineRow(curve: curve, onTap: () => _openCaffeine(vm)),
    );
  }

  /// Koffein-Sheet des Tags; „Einstellungen“ führt zur Seite „Koffein“.
  Future<void> _openCaffeine(NutritionViewModel vm) {
    final personalData = vm.personalData;
    return showCaffeineSheet(
      context,
      viewModel: vm,
      onOpenSettings: personalData == null
          ? null
          : () => openCaffeineSettings(context, personalData),
    );
  }

  Future<void> _chooseDayKind(NutritionSnapshot snapshot) async {
    final result = await showDayKindSheet(
      context,
      automatic: snapshot.automaticDayKind,
      current: snapshot.day.dayKind,
    );
    if (!result.changed || !mounted) return;
    final vm = widget.viewModel;
    if (!await vm.setDayKind(result.kind)) {
      vm.reportRejected(NutritionErrorOperation.diary);
    }
  }

  Future<void> _saveDayAsTemplate() async {
    final vm = widget.viewModel;
    final templates = vm.snapshot?.templates ?? const <NutritionDayTemplate>[];
    final choice = await showSaveTemplateSheet(context, templates: templates);
    if (!mounted) return;
    switch (choice) {
      case SaveAsNewTemplate(:final name, :final dayKind):
        if (!await vm.saveDayAsTemplate(name: name, dayKind: dayKind)) {
          vm.reportRejected(NutritionErrorOperation.planning);
        }
      case OverwriteTemplate(:final templateId):
        if (!await vm.saveDayAsTemplate(overwriteId: templateId)) {
          vm.reportRejected(NutritionErrorOperation.planning);
        }
      case null:
    }
  }

  Future<void> _applyTemplate() async {
    final vm = widget.viewModel;
    final snapshot = vm.snapshot;
    if (snapshot == null || snapshot.templates.isEmpty) return;
    final template = await showChooseTemplateSheet(
      context,
      templates: snapshot.templates,
    );
    if (template == null || !mounted) return;
    var mode = TemplateApplyMode.append;
    if (snapshot.day.entries.isNotEmpty) {
      final chosen = await askTemplateApplyMode(context);
      if (chosen == null || !mounted) return;
      mode = chosen;
    }
    if (!await vm.applyTemplate(template.templateId, mode: mode)) {
      vm.reportRejected(NutritionErrorOperation.diary);
    }
  }

  /// Öffnet den gemeinsamen Hinzufügen-Dialog als Sheet. Für [DayMealTarget]
  /// schreibt er Einträge in die gewählte Mahlzeit und liefert `null`. Für
  /// [MealDraftTarget] liefert er das bestätigte Lebensmittel als Draft zurück
  /// und verändert keinen Ernährungstag; Abbrechen liefert `null`.
  Future<FoodComponentDraft?> _openEntry({
    FoodAddTarget target = const DayMealTarget(),
    bool multiple = false,
  }) {
    final vm = widget.viewModel;
    vm.dismissActionError();
    _entrySheetGeneration++;
    _addingMultiple = multiple && target is DayMealTarget;
    final navigation = _EntryNavigation();
    // Ohne feste Höhe: Listen und Formulare nutzen 90 % des Bildschirms, der
    // Mengenschritt nur so viel, wie er braucht.
    return showGainerSheet<FoodComponentDraft>(
      context: context,
      respectPopScope: true,
      builder: (sheetContext) {
        _closeEntrySheet = () => Navigator.of(sheetContext).pop();
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            // Beim Hinzufügen mehrerer geht es nach jedem Eintrag zurück zur
            // Suche oder Liste, bereit für das nächste Lebensmittel.
            _afterMultipleSave = () => setSheetState(() {
              navigation.mode = navigation.pickedFrom;
            });
            return AnimatedBuilder(
              animation: vm,
              // iOS reicht Berührungen der Kamera an die App darunter weiter.
              builder: (context, _) => PopScope(
                canPop: !vm.cameraOpen,
                child: AbsorbPointer(
                  absorbing: vm.cameraOpen,
                  child: _entrySheetContent(
                    context,
                    sheetContext,
                    setSheetState,
                    vm,
                    target,
                    navigation,
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(_resetEntrySheet);
  }

  /// Inhalt des Hinzufügen-Sheets für die aktuelle Seite in [navigation].
  Widget _entrySheetContent(
    BuildContext context,
    BuildContext sheetContext,
    StateSetter setSheetState,
    NutritionViewModel vm,
    FoodAddTarget target,
    _EntryNavigation navigation,
  ) {
    void selectMode(_NutritionEntryMode next) => setSheetState(() {
      vm.dismissActionError();
      navigation.mode = next;
    });
    void pickFood(_FoodChoice food) => setSheetState(() {
      vm.dismissActionError();
      _prepareAmount(food);
      // Die angezeigte Uhrzeit gilt beim Speichern, auch wenn der Schritt
      // länger offen bleibt.
      if (target is DayMealTarget) _entryTime = vm.newEntryTime;
      // Eine Auswahl im Mengenschritt (etwa ein später Barcode-Treffer)
      // behält die Seite, zu der „Zurück“ führt.
      if (navigation.mode != _NutritionEntryMode.amount) {
        navigation.pickedFrom = navigation.mode;
      }
      navigation.mode = _NutritionEntryMode.amount;
    });
    // Die neue Fassung nach „Bearbeiten“ behält die Eingaben im Mengenschritt.
    void replaceFood(_FoodChoice food) => setSheetState(() {
      vm.dismissActionError();
      _replacePickedFood(food);
    });
    final mode = navigation.mode;
    final amount = mode == _NutritionEntryMode.amount;
    final dayMeal = target is DayMealTarget;
    final actions = _EntryActions(
      onSelectMode: selectMode,
      onPick: pickFood,
      // „+“ in „Zuletzt verwendet“ trägt nur in Tagesmahlzeiten ohne
      // Mengenschritt ein; Bestandteile eines Gerichts gehen über die Menge.
      onQuickAdd: dayMeal ? (food) => unawaited(_quickAdd(food)) : null,
      onMultiple: dayMeal
          ? (value) => setSheetState(() => _addingMultiple = value)
          : null,
      onUnitChanged: (inPieces) =>
          setSheetState(() => _setAmountUnit(inPieces)),
      onTimeChanged: (time) => setSheetState(() => _entryTime = time),
    );
    return _EntrySheetSize(
      fitContent: amount,
      child: Column(
        mainAxisSize: amount ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _entryHeader(
            sheetContext,
            target,
            mode,
            multiple: _addingMultiple,
            onBack: () => selectMode(
              amount ? navigation.pickedFrom : _NutritionEntryMode.choices,
            ),
            action: _entryHeaderAction(mode, pickFood, replaceFood),
          ),
          // Die Mahlzeit wird auf der Startseite gewählt; Unterseiten zeigen
          // nur ihr Werkzeug.
          if (dayMeal && mode == _NutritionEntryMode.choices)
            _mealSegment(context, vm),
          Flexible(
            fit: amount ? FlexFit.loose : FlexFit.tight,
            child: _entryPage(context, sheetContext, vm, target, mode, actions),
          ),
        ],
      ),
    );
  }

  /// Bereitet den Mengenschritt vor: ein zuletzt verwendetes Lebensmittel
  /// mit seiner gewohnten Menge und Einheit, sonst mit bekanntem Stückgewicht
  /// 1 Stück, sonst 100 g.
  void _prepareAmount(_FoodChoice food) {
    _pickedFood = food;
    _entryTime = null;
    if (food.presetGrams case final grams?) {
      final pieces = food.presetPieces;
      _amountInPieces = pieces != null;
      _amount.text = _grams(grams);
      if (pieces != null) {
        _addPieces.text = _formatNumber(pieces, decimals: 2);
      } else {
        _addPieces.clear();
      }
      return;
    }
    _amountInPieces = food.pieceGrams != null;
    _amount.text = '100';
    if (_amountInPieces) {
      _addPieces.text = '1';
    } else {
      _addPieces.clear();
    }
  }

  /// Ersetzt im Mengenschritt das gewählte Lebensmittel durch seine neue
  /// Fassung. Menge, Einheit und Uhrzeit bleiben; entfällt das Stückgewicht,
  /// steht die bisherige Stückmenge in Gramm.
  void _replacePickedFood(_FoodChoice food) {
    if (food.pieceGrams == null) _setAmountUnit(false);
    _pickedFood = food;
  }

  /// Wechselt zwischen Gramm und Stück und rechnet die Menge mit, damit die
  /// Eingabe nicht verloren geht.
  void _setAmountUnit(bool inPieces) {
    final pieceGrams = _pickedFood?.pieceGrams;
    if (inPieces == _amountInPieces || pieceGrams == null) return;
    _amountInPieces = inPieces;
    if (inPieces) {
      _addPieces.text = '1';
    } else {
      final count = _parse(_addPieces.text);
      if (count != null && count > 0) {
        _amount.text = _grams(gramsForPieces(count, pieceGrams));
      }
      _addPieces.clear();
    }
  }

  /// Inhalt einer Seite des Eintrags-Sheets: Startseite mit Suche und
  /// Schnellaktionen oder das Werkzeug des gewählten Wegs.
  Widget _entryPage(
    BuildContext context,
    BuildContext sheetContext,
    NutritionViewModel vm,
    FoodAddTarget target,
    _NutritionEntryMode mode,
    _EntryActions actions,
  ) {
    // Was unter die Kopfzeile scrollt, blendet am oberen Rand aus, statt
    // angeschnitten unter der Mahlzeitwahl zu stehen. Ungescrollt liegt dort
    // nur der Innenabstand.
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Maske: nur die Deckkraft zählt.
        colors: const [CupertinoColors.transparent, CupertinoColors.black],
        stops: [
          0,
          bounds.height <= 0 ? 1 : math.min(1, GainerSpacing.s / bounds.height),
        ],
      ).createShader(bounds),
      child: _entryList(context, sheetContext, vm, target, mode, actions),
    );
  }

  Widget _entryList(
    BuildContext context,
    BuildContext sheetContext,
    NutritionViewModel vm,
    FoodAddTarget target,
    _NutritionEntryMode mode,
    _EntryActions actions,
  ) {
    return ListView(
      // Jede Seite beginnt oben, auch nach Scrollen auf der Startseite.
      key: ValueKey('nutrition-entry-page-${mode.name}'),
      // Der Mengenschritt bestimmt die Höhe des Sheets selbst.
      shrinkWrap: mode == _NutritionEntryMode.amount,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.m,
        GainerSpacing.m,
        GainerSpacing.l,
      ),
      children: mode == _NutritionEntryMode.choices
          ? _composerChildren(
              vm,
              target,
              onSelectMode: actions.onSelectMode,
              onPick: actions.onPick,
              onQuickAdd: actions.onQuickAdd,
              onMultiple: actions.onMultiple,
            )
          : _entryChildren(
              context,
              vm,
              mode,
              target,
              (draft) => Navigator.of(sheetContext).pop(draft),
              actions,
            ),
    );
  }

  /// Beim Schließen des Sheets beginnt das nächste Öffnen leer: Startseite,
  /// leere Suche ohne alte Treffer, 100 g und eine neue Schätzung.
  void _resetEntrySheet() {
    _closeEntrySheet = null;
    _afterMultipleSave = null;
    _addingMultiple = false;
    _pickedFood = null;
    _amountInPieces = false;
    if (!mounted) return;
    _localSearch?.cancel();
    _dictation?.cancel();
    _estimateText.clear();
    _saltAmount.clear();
    _search.clear();
    _savedSearch.clear();
    _clearManualFields();
    _addPieces.clear();
    widget.viewModel
      ..abandonCapture()
      ..clearEstimateDraft()
      ..resetFoodSearch();
  }

  /// Nach erfolgreichem Speichern in eine Mahlzeit schließt das Sheet. Beim
  /// Hinzufügen mehrerer bleibt es offen und ist bereit für das nächste.
  void _closeAfterSave(bool saved) {
    // Nur ein tatsächlich gespeicherter Eintrag schließt; ein abgewiesener
    // Tipp (läuft schon ein Speichern oder der Tageswechsel) oder ein Fehler
    // lässt das Sheet offen.
    if (!saved) return;
    if (!_addingMultiple) {
      _closeEntrySheet?.call();
      return;
    }
    _localSearch?.cancel();
    _search.clear();
    _amount.text = '100';
    _addPieces.clear();
    widget.viewModel.resetFoodSearch();
  }

  /// Langes Drücken auf „Hinzufügen“: mehrere Einträge nacheinander, ohne
  /// dass das Sheet jedes Mal schließt.
  Future<void> _offerMultipleAdd(NutritionMeal? meal) async {
    final choice = await showGainerActionSheet<bool>(
      context: context,
      title: meal == null ? _addLabel : _mealName(meal),
      groups: const [
        [
          GainerSheetAction(
            label: _addSeveralLabel,
            icon: CupertinoIcons.square_stack,
            value: true,
            hint: _addSeveralHint,
          ),
        ],
      ],
    );
    if (choice != true || !mounted) return;
    if (meal != null) {
      widget.viewModel.selectMeal(meal);
    } else {
      widget.viewModel.preselectMealForNow();
    }
    await _openEntry(multiple: true);
  }

  /// Werkzeugtaste rechts im Kopf: „+“ für ein neues Lebensmittel in der
  /// Liste der gespeicherten, das Lesezeichen im Mengenschritt.
  Widget? _entryHeaderAction(
    _NutritionEntryMode mode,
    ValueChanged<_FoodChoice> onPick,
    ValueChanged<_FoodChoice> onReplace,
  ) => switch (mode) {
    _NutritionEntryMode.saved => GainerToolbarButton(
      key: const ValueKey('nutrition-saved-new'),
      icon: CupertinoIcons.add,
      semanticLabel: _newSavedFoodLabel,
      onPressed: () => unawaited(_createSavedFood(onCreated: onPick)),
    ),
    _NutritionEntryMode.amount => switch (_pickedFood) {
      final food? => _bookmarkButton(food, onReplace),
      null => null,
    },
    _ => null,
  };

  Widget _entryHeader(
    BuildContext sheetContext,
    FoodAddTarget target,
    _NutritionEntryMode mode, {
    required VoidCallback onBack,
    bool multiple = false,
    Widget? action,
  }) {
    final atChoices = mode == _NutritionEntryMode.choices;
    final title = switch (target) {
      _ when !atChoices => mode.title,
      MealDraftTarget() => 'Bestandteil hinzufügen',
      _ => _addLabel,
    };
    // „Fertig“ schließt das Hinzufügen mehrerer ab, gefüllt wie andere
    // Abschlüsse im Kopf. Seiten mit eigener Hauptaktion (Menge, Formular,
    // Scan) behalten ihre einzige gefüllte Kapsel; „Zurück“ führt zur Liste
    // mit „Fertig“.
    final done = multiple && !mode.hasOwnAction
        ? GainerPillButton(
            key: const ValueKey('nutrition-entry-done'),
            label: 'Fertig',
            onPressed: () => Navigator.of(sheetContext).pop(),
          )
        : null;
    return GainerSheetHeader(
      title: title,
      trailing: switch ((action, done)) {
        (final tool?, final pill?) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tool,
            const SizedBox(width: GainerSpacing.xs),
            pill,
          ],
        ),
        (final tool?, null) => tool,
        (null, final pill) => pill,
      },
      leading: GainerToolbarButton(
        key: ValueKey(
          atChoices ? 'nutrition-entry-close' : 'nutrition-entry-options',
        ),
        icon: atChoices ? CupertinoIcons.xmark : CupertinoIcons.chevron_left,
        semanticLabel: atChoices ? 'Schließen' : 'Zurück',
        onPressed: atChoices ? () => Navigator.of(sheetContext).pop() : onBack,
      ),
    );
  }

  /// Mahlzeit als Segment; bei großer Schrift passen vier Segmente nicht,
  /// dann eine Zeile mit Auswahl.
  Widget _mealSegment(BuildContext context, NutritionViewModel vm) => Padding(
    padding: const EdgeInsets.fromLTRB(
      GainerSpacing.m,
      GainerSpacing.s,
      GainerSpacing.m,
      0,
    ),
    child: _largeText(context)
        ? GainerGroupedSection(
            children: [
              GainerListRow(
                key: const ValueKey('nutrition-entry-meal'),
                // Eine Zeile Text, die an Wortgrenzen umbricht.
                title: 'Mahlzeit: ${_mealName(vm.selectedMeal)}',
                leadingIcon: _mealIcon(vm.selectedMeal),
                showChevron: true,
                onTap: () async {
                  final meal = await _chooseMealValue();
                  if (meal != null) vm.selectMeal(meal);
                },
              ),
            ],
          )
        : GainerSegmentedControl<NutritionMeal>(
            options: {
              for (final meal in NutritionMeal.values)
                meal: _mealShortName(meal),
            },
            value: vm.selectedMeal,
            onChanged: vm.selectMeal,
          ),
  );

  /// Startseite: Suche zuerst (mit Barcode im Feld), darunter Schnellaktionen,
  /// gleich danach die zuletzt verwendeten Lebensmittel, dann ruhige Zeilen
  /// für Gerichte und Salz und zuletzt der Schalter „Mehrere hinzufügen“.
  /// Mehrteilige Schätzung, Etikett und gespeicherte Gerichte gibt es nur für
  /// Tagesmahlzeiten.
  List<Widget> _composerChildren(
    NutritionViewModel vm,
    FoodAddTarget target, {
    required ValueChanged<_NutritionEntryMode> onSelectMode,
    required ValueChanged<_FoodChoice> onPick,
    required ValueChanged<_FoodChoice>? onQuickAdd,
    required ValueChanged<bool>? onMultiple,
  }) {
    final online = vm.canSearchOnline;
    final day = target is DayMealTarget;
    final meal = day ? vm.selectedMeal : null;
    final recent = _recentForMeal(
      vm.snapshot?.recentFoods ?? const <RecentFood>[],
      meal,
    );
    final quick = [
      (mode: _NutritionEntryMode.barcode, label: 'Barcode'),
      if (day) (mode: _NutritionEntryMode.estimate, label: 'KI-Schätzung'),
      if (day) (mode: _NutritionEntryMode.label, label: 'Etikett scannen'),
      (mode: _NutritionEntryMode.manual, label: 'Manuell'),
    ];
    // Kachel und Knopf im Suchfeld öffnen gleich die Kamera, auch offline:
    // Dann findet der Scan gespeicherte Lebensmittel.
    final scanBarcode = vm.isOnlineOperation
        ? null
        : () => _startBarcodeScan(vm, onSelectMode, onPick);
    return [
      // Scheitert „+“ in „Zuletzt verwendet“, steht der Grund hier.
      if (vm.errorMessage case final message?
          when vm.errorOperation == NutritionErrorOperation.entry)
        GainerErrorText(
          message,
          padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
        ),
      _FoodSearchField(
        key: const ValueKey('nutrition-mode-search'),
        onTap: () => onSelectMode(_NutritionEntryMode.search),
        barcode: (onPressed: scanBarcode),
      ),
      const SizedBox(height: GainerSpacing.s),
      ..._quickActionTiles(
        quick,
        online: online,
        scanBarcode: scanBarcode,
        onSelectMode: onSelectMode,
      ),
      // „Zuletzt verwendet“ direkt nach Suche und Wegen: das häufigste Ziel
      // („wie immer“) steht auch bei großer Schrift im ersten Ausschnitt.
      if (recent.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.l),
        _SectionTitle(
          title: _recentLabel,
          actionLabel: recent.length > _composerRecentLimit
              ? 'Alle anzeigen'
              : null,
          actionKey: const ValueKey('nutrition-mode-recent'),
          onAction: () => onSelectMode(_NutritionEntryMode.recent),
        ),
        _recentResults(
          recent.take(_composerRecentLimit).toList(),
          meal,
          onPick,
          onQuickAdd: onQuickAdd,
        ),
      ],
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('nutrition-mode-saved'),
            leadingIcon: _NutritionEntryMode.saved.icon,
            title: _savedFoodsLabel,
            value: _formatCount(vm.savedFoods.length),
            showChevron: true,
            onTap: () => onSelectMode(_NutritionEntryMode.saved),
          ),
          if (day)
            GainerListRow(
              key: const ValueKey('nutrition-mode-meals'),
              leadingIcon: _NutritionEntryMode.meals.icon,
              title: _NutritionEntryMode.meals.title,
              showChevron: true,
              onTap: () => onSelectMode(_NutritionEntryMode.meals),
            ),
          GainerListRow(
            key: const ValueKey('nutrition-mode-salt'),
            leadingIcon: _NutritionEntryMode.salt.icon,
            title: _saltName,
            subtitle: 'Selbst gesalzen, z. B. eine Prise',
            showChevron: true,
            onTap: () => onSelectMode(_NutritionEntryMode.salt),
          ),
        ],
      ),
      // Ein Modus für ganze Einkäufe oder Mahlzeiten; seltener als ein
      // einzelner Eintrag, deshalb am Ende. Eingeschaltet zeigt der Kopf
      // „Fertig“.
      if (onMultiple != null) ...[
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('nutrition-add-several'),
              leadingIcon: CupertinoIcons.square_stack,
              title: _addSeveralLabel,
              subtitle: _addingMultiple ? _addSeveralHint : null,
              trailing: GainerSwitch(
                value: _addingMultiple,
                onChanged: onMultiple,
              ),
              onTap: () => onMultiple(!_addingMultiple),
            ),
          ],
        ),
      ],
    ];
  }

  /// Kacheln der Startseite; darunter steht, welche Wege eine
  /// Online-Anbindung brauchen, wenn sie fehlt.
  List<Widget> _quickActionTiles(
    List<({_NutritionEntryMode mode, String label})> quick, {
    required bool online,
    required VoidCallback? scanBarcode,
    required ValueChanged<_NutritionEntryMode> onSelectMode,
  }) {
    final locked = [
      for (final item in quick)
        if (item.mode.needsOnline && !online) item.label,
    ];
    return [
      _QuickActions(
        actions: [
          for (final item in quick)
            (
              key: ValueKey('nutrition-mode-${item.mode.name}'),
              icon: item.mode.icon,
              label: item.label,
              onTap: _quickActionTap(
                item.mode,
                online: online,
                scanBarcode: scanBarcode,
                onSelectMode: onSelectMode,
              ),
            ),
        ],
      ),
      if (locked.isNotEmpty)
        Padding(
          key: const ValueKey('nutrition-mode-offline'),
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.xxs,
            GainerSpacing.xs,
            GainerSpacing.xxs,
            0,
          ),
          child: Text(
            '${_joinGerman(locked)}: $_needsConnectionLabel',
            style: GainerTypography.label.copyWith(
              color: GainerDesign.colorsOf(context).secondaryText,
            ),
          ),
        ),
    ];
  }

  /// Ohne Online-Anbindung würde der Weg erst nach Scan oder Foto scheitern;
  /// die Kachel ist dann aus, der Grund steht unter den Kacheln.
  VoidCallback? _quickActionTap(
    _NutritionEntryMode mode, {
    required bool online,
    required VoidCallback? scanBarcode,
    required ValueChanged<_NutritionEntryMode> onSelectMode,
  }) {
    if (!online && mode.needsOnline) return null;
    if (mode == _NutritionEntryMode.barcode) return scanBarcode;
    return () => onSelectMode(mode);
  }

  List<Widget> _entryChildren(
    BuildContext context,
    NutritionViewModel vm,
    _NutritionEntryMode mode,
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
    _EntryActions actions,
  ) => [
    if (vm.errorMessage != null &&
        vm.errorOperation != null &&
        vm.errorOperation != NutritionErrorOperation.day)
      GainerErrorText(
        vm.errorMessage!,
        padding: const EdgeInsets.symmetric(vertical: 6),
      ),
    if (vm.statusMessage case final message? when _showsNotice(vm, mode))
      Semantics(liveRegion: true, child: _notice(context, message)),
    ..._entryTools(context, vm, mode, target, onDraft, actions),
    if ((vm.isSaving || vm.isOnlineOperation) &&
        mode != _NutritionEntryMode.amount)
      const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CupertinoActivityIndicator()),
      ),
  ];

  /// Der Mengenschritt zeigt das Lebensmittel selbst; ein Hinweis der
  /// vorigen Seite („Produkt gefunden …“) wäre dort doppelt, ebenso neben dem
  /// Titel „Produkt nicht gefunden“ der Barcode-Seite.
  bool _showsNotice(NutritionViewModel vm, _NutritionEntryMode mode) =>
      vm.statusKind == NutritionStatusKind.info &&
      mode != _NutritionEntryMode.amount &&
      !(mode == _NutritionEntryMode.barcode && vm.barcodeMissed);

  List<Widget> _entryTools(
    BuildContext context,
    NutritionViewModel vm,
    _NutritionEntryMode mode,
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
    _EntryActions actions,
  ) {
    return switch (mode) {
      _NutritionEntryMode.manual => [
        ..._foodFormGroups(
          (
            name: _name,
            brand: _brand,
            amount: _amount,
            kcal: _kcal,
            protein: _protein,
            carbs: _carbs,
            fat: _fat,
            salt: _salt,
            fiber: _fiber,
            caffeine: _caffeine,
            pieceGrams: _pieceGrams,
            pieceCount: _pieceCount,
          ),
          nameKey: const ValueKey('nutrition-entry-name'),
          brandKey: const ValueKey('nutrition-entry-brand'),
          amountKey: const ValueKey('nutrition-entry-amount'),
          kcalKey: const ValueKey('nutrition-entry-kcal'),
          // Ein geleertes Formular beginnt auch mit geschlossenem „Stück“.
          pieceKey: ValueKey('nutrition-manual-pieces-$_manualForm'),
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerPillButton(
          key: const ValueKey('nutrition-entry-save'),
          label: target is DayMealTarget ? _addLabel : _applyLabel,
          expand: true,
          onPressed: target is DayMealTarget && !vm.canSave
              ? null
              : () => _addManual(target, onDraft),
        ),
      ],
      _NutritionEntryMode.recent => _recentTools(
        vm,
        target,
        actions.onPick,
        actions.onQuickAdd,
      ),
      _NutritionEntryMode.saved => _savedTools(vm, target, actions),
      _NutritionEntryMode.meals => _mealTools(vm),
      _NutritionEntryMode.search => _searchTools(
        vm,
        target,
        actions.onPick,
        actions.onQuickAdd,
      ),
      _NutritionEntryMode.barcode => _barcodeTools(
        vm,
        actions.onPick,
        actions.onSelectMode,
      ),
      _NutritionEntryMode.amount => _amountTools(
        vm,
        target,
        onDraft,
        actions.onUnitChanged,
        actions.onTimeChanged,
      ),
      _NutritionEntryMode.estimate => _estimateTools(vm, actions.onSelectMode),
      _NutritionEntryMode.salt => _saltTools(target, onDraft),
      _NutritionEntryMode.label => [
        const GainerGroupedSection(
          footer: 'Du prüfst alle Werte, bevor etwas gespeichert wird.',
          children: [
            GainerListRow(
              leadingIcon: CupertinoIcons.doc_text_viewfinder,
              title: 'Nährwerttabelle fotografieren',
              subtitle: 'Gerade und gut lesbar, mit Kalorien und Makros.',
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerPillButton(
          label: 'Etikett fotografieren',
          icon: CupertinoIcons.camera,
          expand: true,
          isLoading: vm.isOnlineOperation,
          onPressed: vm.isOnlineOperation || !vm.canSearchOnline
              ? null
              : _scanLabel,
        ),
        if (!vm.canSearchOnline) _hint(_needsConnectionLabel),
      ],
      _NutritionEntryMode.choices => const [],
    };
  }

  /// Mengenschritt für das gewählte Lebensmittel.
  List<Widget> _amountTools(
    NutritionViewModel vm,
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
    ValueChanged<bool> onUnitChanged,
    ValueChanged<NutritionTime> onTimeChanged,
  ) {
    final food = _pickedFood;
    if (food == null) return const [];
    final day = target is DayMealTarget;
    return [
      _AmountStep(
        food: food,
        grams: _amount,
        pieces: _addPieces,
        inPieces: _amountInPieces && food.pieceGrams != null,
        onUnitChanged: onUnitChanged,
        // Der Knopf nennt das Ziel, damit klar ist, wohin der Eintrag geht.
        actionLabel: day ? _addToMealLabel(vm.selectedMeal) : _applyLabel,
        entryTime: day ? _entryTime ?? vm.newEntryTime : null,
        onTimeChanged: onTimeChanged,
        busy: vm.isSaving,
        onSubmit: day && !vm.canSave
            ? null
            : () => _submitFood(food, target, onDraft),
      ),
    ];
  }

  /// Ergebniszeilen von „Zuletzt“, Suche und Barcode. Antippen führt zum
  /// Mengenschritt.
  /// [isSaved] markiert gespeicherte Treffer mit einem gefüllten
  /// Lesezeichen.
  Widget _foodResults(
    List<NutritionFood> foods,
    ValueChanged<_FoodChoice> onSelect, {
    String? header,
    bool Function(NutritionFood food)? isSaved,
  }) => GainerGroupedSection(
    header: header,
    children: [
      for (final food in foods)
        GainerListRow(
          title: food.name,
          subtitle: _foodSubtitle(food),
          prominent: true,
          showChevron: true,
          trailing: (isSaved?.call(food) ?? false)
              ? const _SavedMarker()
              : null,
          onTap: widget.viewModel.canSave
              ? () => onSelect(_FoodChoice.food(food))
              : null,
        ),
    ],
  );

  /// Zeilen von „Zuletzt verwendet“: Der Untertitel nennt die gewohnte Menge
  /// in [meal] mit ihren Kalorien. Ein Tipp auf die Zeile öffnet den
  /// Mengenschritt mit genau dieser Menge (für eine andere Menge); „+“
  /// ([onQuickAdd], nur in Tagesmahlzeiten) trägt sie ohne Zwischenschritt
  /// ein.
  Widget _recentResults(
    List<RecentFood> foods,
    NutritionMeal? meal,
    ValueChanged<_FoodChoice> onSelect, {
    ValueChanged<_FoodChoice>? onQuickAdd,
  }) {
    final canSave = widget.viewModel.canSave;
    return GainerGroupedSection(
      children: [
        for (final food in foods)
          _recentRow(
            _FoodChoice.recent(food, meal),
            meal,
            onSelect,
            onQuickAdd,
            canSave: canSave,
          ),
      ],
    );
  }

  GainerListRow _recentRow(
    _FoodChoice choice,
    NutritionMeal? meal,
    ValueChanged<_FoodChoice> onSelect,
    ValueChanged<_FoodChoice>? onQuickAdd, {
    required bool canSave,
  }) {
    final quickMeal = onQuickAdd == null ? null : meal;
    final quickAdd = canSave ? () => onQuickAdd!(choice) : null;
    return GainerListRow(
      key: ValueKey('nutrition-recent-${choice.name}'),
      title: choice.name,
      subtitle: choice.presetSubtitle,
      prominent: true,
      // Mit „+“ kein Pfeil daneben; die Zeile führt weiter zur Menge.
      showChevron: quickMeal == null,
      trailing: quickMeal == null
          ? null
          // Tonale Werkzeugtaste: trägt die gewohnte Menge ohne
          // Mengenschritt ein (Spec 9.5).
          : _ToolKey(
              key: ValueKey('nutrition-recent-add-${choice.name}'),
              icon: CupertinoIcons.add,
              semanticLabel:
                  '${choice.name}, ${choice.presetAmountSpoken}, '
                  '${_toMealPhrase(quickMeal)} hinzufügen',
              onPressed: quickAdd,
            ),
      onTap: canSave ? () => onSelect(choice) : null,
    );
  }

  /// Mahlzeit, deren gewohnte Mengen gelten; null für Gerichte und Vorlagen.
  NutritionMeal? _recentMeal(NutritionViewModel vm, FoodAddTarget target) =>
      target is DayMealTarget ? vm.selectedMeal : null;

  List<Widget> _recentTools(
    NutritionViewModel vm,
    FoodAddTarget target,
    ValueChanged<_FoodChoice> onSelect,
    ValueChanged<_FoodChoice>? onQuickAdd,
  ) {
    final meal = _recentMeal(vm, target);
    final foods = _recentForMeal(
      vm.snapshot?.recentFoods ?? const <RecentFood>[],
      meal,
    );
    return [
      if (foods.isEmpty)
        _hint('Noch keine zuletzt verwendeten Lebensmittel.')
      else
        _recentResults(foods, meal, onSelect, onQuickAdd: onQuickAdd),
    ];
  }

  /// Gespeicherte Gerichte im Hinzufügen-Sheet: „+“ fügt das Gericht in
  /// Standardportion zur gewählten Mahlzeit hinzu (wie „+“ in „Zuletzt
  /// verwendet“), ein Tipp auf die Zeile öffnet die Portion, langes Drücken
  /// das Kontext-Sheet mit „Bearbeiten“.
  List<Widget> _mealTools(NutritionViewModel vm) {
    final meals = [
      for (final meal
          in vm.snapshot?.meals ?? const <({String id, ReusableMeal value})>[])
        if (meal.value.status == 'Active') meal,
    ];
    return [
      // Scheitert „+“, steht der Grund hier.
      if (vm.errorMessage case final message?
          when vm.errorOperation == NutritionErrorOperation.entry)
        GainerErrorText(
          message,
          padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
        ),
      GainerGroupedSection(
        children: [
          for (final meal in meals)
            _savedMealRow(vm, meal.id, meal.value, canSave: vm.canSave),
          GainerListRow(
            key: const ValueKey('reusable-meal-new'),
            title: 'Neues Gericht anlegen',
            leadingIcon: CupertinoIcons.add,
            isAction: true,
            onTap: () => _editReusableMeal(),
          ),
        ],
      ),
    ];
  }

  /// Zeile eines gespeicherten Gerichts mit „+“ als tonaler Werkzeugtaste.
  GainerListRow _savedMealRow(
    NutritionViewModel vm,
    String id,
    ReusableMeal meal, {
    required bool canSave,
  }) => GainerListRow(
    key: ValueKey('reusable-meal-${meal.name}'),
    title: meal.name,
    subtitle: _reusableMealSummary(meal),
    prominent: true,
    trailing: _ToolKey(
      key: ValueKey('reusable-meal-add-${meal.name}'),
      icon: CupertinoIcons.add,
      semanticLabel:
          '${meal.name}, ${_portionLabel(meal.standardPortion)}, '
          '${_toMealPhrase(vm.selectedMeal)} hinzufügen',
      onPressed: canSave
          ? () => unawaited(_quickAddReusableMeal(id, meal))
          : null,
    ),
    onTap: () => _addReusableMeal(id, meal),
    onLongPress: () => unawaited(_savedMealActions(vm, id, meal)),
  );

  /// „+“ bei einem gespeicherten Gericht: Standardportion in die gewählte
  /// Mahlzeit, ohne Portionsschritt. Die Bestätigung nennt Gericht, Portion
  /// und Mahlzeit und bietet „Rückgängig“ an; ohne „Mehrere hinzufügen“
  /// schließt das Sheet.
  Future<void> _quickAddReusableMeal(String id, ReusableMeal meal) async {
    final vm = widget.viewModel;
    final target = vm.selectedMeal;
    final saved = await vm.addReusableMeal(
      id,
      target,
      feedback: NutritionAddFeedback(
        message:
            '${meal.name} · ${_portionLabel(meal.standardPortion)} '
            '${_toMealPhrase(target)} hinzugefügt.',
        undoable: true,
      ),
    );
    if (!mounted) return;
    if (!saved) vm.reportRejected(NutritionErrorOperation.entry);
    _closeAfterSave(saved);
  }

  /// Kontext-Sheet eines gespeicherten Gerichts im Hinzufügen-Sheet, wie
  /// in der „Bibliothek“.
  Future<void> _savedMealActions(
    NutritionViewModel vm,
    String id,
    ReusableMeal meal,
  ) async {
    final action = await _chooseReusableMealAction(context, meal);
    if (!mounted) return;
    switch (action) {
      case _ReusableMealAction.add:
        await _addReusableMeal(id, meal);
      case _ReusableMealAction.edit:
        await _editReusableMeal(id: id, existing: meal);
      case _ReusableMealAction.archive:
        await _archiveReusableMeal(vm, id, meal.name);
      case null:
    }
  }

  /// Eine Trefferliste für Lebensmittel (BLS) und Marken (Open Food Facts).
  /// Der Filter beschränkt sie auf eine Quelle; Marken kommen erst auf
  /// ausdrücklichen Wunsch dazu, weil Open Food Facts Suchanfragen begrenzt.
  /// Vor der Eingabe stehen die zuletzt verwendeten Lebensmittel da.
  List<Widget> _searchTools(
    NutritionViewModel vm,
    FoodAddTarget target,
    ValueChanged<_FoodChoice> onSelect,
    ValueChanged<_FoodChoice>? onQuickAdd,
  ) {
    final query = _search.text.trim();
    final meal = _recentMeal(vm, target);
    final recent = _recentForMeal(
      vm.snapshot?.recentFoods ?? const <RecentFood>[],
      meal,
    );
    return [
      _FoodSearchField(
        key: const ValueKey('nutrition-entry-search'),
        controller: _search,
        autofocus: true,
        onChanged: (query) => _scheduleLocalSearch(vm, query),
        onSubmitted: (query) => _searchFoods(vm, query),
      ),
      if (query.length >= 2)
        ..._searchResults(vm, onSelect, query)
      else if (recent.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.l),
        const _SectionTitle(title: _recentLabel),
        _recentResults(recent, meal, onSelect, onQuickAdd: onQuickAdd),
      ],
    ];
  }

  List<Widget> _searchResults(
    NutritionViewModel vm,
    ValueChanged<_FoodChoice> onSelect,
    String query,
  ) {
    final source = vm.searchSource;
    final showOnline = source != FoodSourceFilter.bls;
    final onlineCurrent = vm.onlineSearchQuery == query;
    final hits = _searchHits(vm, query);
    final canStartOnline =
        showOnline &&
        vm.canSearchOnline &&
        !onlineCurrent &&
        !vm.isOnlineOperation;
    // Nur der Filter „Marken“ braucht den Hinweis; in „Alle“ genügen die
    // Lebensmittel.
    final needsInternet =
        source == FoodSourceFilter.openFoodFacts && !vm.canSearchOnline;
    final noHits =
        hits.saved.isEmpty &&
        !canStartOnline &&
        !vm.isOnlineOperation &&
        !needsInternet;
    return [
      const SizedBox(height: GainerSpacing.s),
      _SourceFilter(
        key: const ValueKey('nutrition-search-source'),
        value: source,
        onChanged: (value) => _selectSearchSource(vm, value, query),
      ),
      if (hits.saved.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.m),
        _savedFoodResults(hits.saved, onSelect, header: 'Gespeichert'),
      ],
      if (hits.foods.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.m),
        _foodResults(
          hits.foods,
          onSelect,
          header:
              source != FoodSourceFilter.openFoodFacts && vm.localResultsPartial
              ? 'Teiltreffer'
              : null,
          isSaved: hits.isSaved,
        ),
      ] else if (noHits) ...[
        const SizedBox(height: GainerSpacing.m),
        _hint('Keine Treffer.'),
      ],
      // Treffer zuerst; die Markensuche ergänzt sie auf Wunsch.
      ..._onlineSearchTools(
        vm,
        query,
        needsInternet: needsInternet,
        canStart: canStartOnline,
      ),
    ];
  }

  /// Treffer für [query] im gewählten Filter. Unter „Alle“ stehen bis zu fünf
  /// gespeicherte Treffer zuerst, und Katalog-Treffer mit gleichem BLS-Code
  /// bzw. Barcode wie einer davon erscheinen nur dort; ein gespeichertes
  /// Lebensmittel außerhalb dieser fünf (umbenannt oder weiter hinten)
  /// verdeckt seinen Katalog-Treffer nicht. [isSaved] markiert gespeicherte
  /// Katalog-Treffer.
  ({
    List<StoredSavedFood> saved,
    List<NutritionFood> foods,
    bool Function(NutritionFood food)? isSaved,
  })
  _searchHits(NutritionViewModel vm, String query) {
    final source = vm.searchSource;
    final all = source == FoodSourceFilter.all;
    final catalog = [
      if (source != FoodSourceFilter.openFoodFacts) ...vm.localResults,
      if (source != FoodSourceFilter.bls && vm.onlineSearchQuery == query)
        ...vm.searchResults,
    ];
    bool isSaved(NutritionFood food) =>
        savedCatalogDuplicate(
          vm.savedFoods,
          blsCode: food.catalogCode,
          barcode: food.source.barcode,
        ) !=
        null;
    if (!all) {
      return (saved: const [], foods: catalog, isSaved: isSaved);
    }
    final saved = searchSavedFoods(vm.savedFoods, query).take(5).toList();
    return (
      saved: saved,
      foods: [
        for (final food in catalog)
          if (savedCatalogDuplicate(
                saved,
                blsCode: food.catalogCode,
                barcode: food.source.barcode,
              ) ==
              null)
            food,
      ],
      isSaved: isSaved,
    );
  }

  List<Widget> _onlineSearchTools(
    NutritionViewModel vm,
    String query, {
    required bool needsInternet,
    required bool canStart,
  }) => [
    if (needsInternet) ...[
      const SizedBox(height: GainerSpacing.m),
      _hint('Markensuche braucht Internet.'),
    ] else if (canStart) ...[
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('nutrition-search-online'),
        label: 'Auch Markenprodukte suchen',
        icon: CupertinoIcons.globe,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: () => _searchFoods(vm, query),
      ),
      Padding(
        padding: const EdgeInsets.only(top: GainerSpacing.xs),
        child: Text(
          'Aus Open Food Facts',
          textAlign: TextAlign.center,
          style: GainerTypography.caption.copyWith(
            color: GainerDesign.colorsOf(context).secondaryText,
          ),
        ),
      ),
    ],
  ];

  /// „Marken“ heißt: Open Food Facts zeigen. Für die aktuelle Eingabe wird
  /// dann online gesucht, falls das noch nicht geschehen ist.
  void _selectSearchSource(
    NutritionViewModel vm,
    FoodSourceFilter value,
    String query,
  ) {
    vm.setSearchSource(value);
    if (value == FoodSourceFilter.openFoodFacts &&
        vm.canSearchOnline &&
        vm.onlineSearchQuery != query &&
        query.length >= 2) {
      _searchFoods(vm, query);
    }
  }

  /// Lokale Treffer folgen der Eingabe mit kurzer Pause, damit nicht jeder
  /// Tastendruck eine Suche startet.
  void _scheduleLocalSearch(NutritionViewModel vm, String query) {
    _localSearch?.cancel();
    _localSearch = Timer(
      const Duration(milliseconds: 150),
      () => vm.searchLocalFoods(query),
    );
  }

  /// Barcode-Seite nach einem Scan: Ein Treffer steht als „Gefunden“ da (nach
  /// „Zurück“ aus dem Mengenschritt). Ohne Treffer nennt sie „Produkt nicht
  /// gefunden“ bzw. „Offline nicht gefunden“ mit dem Barcode und bietet
  /// „Als eigenes Lebensmittel anlegen“, „Erneut scannen“ und „Manuell
  /// erfassen“ an; nach einem Fehler nur die beiden letzten. Sonst steht da
  /// ein Knopf zum Scannen.
  List<Widget> _barcodeTools(
    NutritionViewModel vm,
    ValueChanged<_FoodChoice> onSelect,
    ValueChanged<_NutritionEntryMode> onSelectMode,
  ) {
    final failed =
        vm.errorOperation == NutritionErrorOperation.barcode &&
        vm.errorMessage != null;
    final found = vm.barcodeFood;
    final saved = vm.barcodeSavedFood;
    final canScan = !vm.isOnlineOperation;
    void scan() => _lookupBarcode(vm, onFound: onSelect);
    final missed = vm.barcodeMissed && !vm.isOnlineOperation;
    return [
      if (saved != null) ...[
        _savedFoodResults(
          [saved],
          onSelect,
          header: 'Gefunden',
          scannedBarcode: vm.scannedBarcode,
        ),
        const SizedBox(height: GainerSpacing.l),
      ] else if (found != null) ...[
        _foodResults(
          [found],
          (_) => onSelect(_barcodeChoice(vm, found)),
          header: 'Gefunden',
        ),
        const SizedBox(height: GainerSpacing.l),
      ],
      if (missed) ..._barcodeMissedTools(vm, onSelect),
      if (missed || (failed && !vm.isOnlineOperation))
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('nutrition-barcode-retry'),
              leadingIcon: CupertinoIcons.barcode_viewfinder,
              title: 'Erneut scannen',
              enabled: canScan,
              onTap: canScan ? scan : null,
            ),
            GainerListRow(
              key: const ValueKey('nutrition-barcode-manual'),
              leadingIcon: _NutritionEntryMode.manual.icon,
              title: 'Manuell erfassen',
              showChevron: true,
              onTap: () => onSelectMode(_NutritionEntryMode.manual),
            ),
          ],
        )
      else
        _barcodeScanButton(
          vm,
          found: found != null || saved != null,
          onPressed: canScan ? scan : null,
        ),
      _hint(
        vm.canSearchOnline
            ? 'Gesucht wird in deinen gespeicherten Lebensmitteln und in '
                  'Open Food Facts.'
            : 'Ohne Verbindung sucht der Scan nur in deinen gespeicherten '
                  'Lebensmitteln.',
      ),
    ];
  }

  /// Knopf zum Scannen; nach einem Treffer tonal als „Erneut scannen“.
  Widget _barcodeScanButton(
    NutritionViewModel vm, {
    required bool found,
    required VoidCallback? onPressed,
  }) {
    final String label;
    if (found) {
      label = 'Erneut scannen';
    } else if (_addingMultiple) {
      label = 'Nächsten Barcode scannen';
    } else {
      label = 'Barcode scannen';
    }
    return GainerPillButton(
      key: const ValueKey('nutrition-barcode-scan'),
      label: label,
      icon: CupertinoIcons.barcode_viewfinder,
      variant: found ? GainerPillVariant.tonal : GainerPillVariant.filled,
      expand: true,
      isLoading: vm.isOnlineOperation,
      onPressed: onPressed,
    );
  }

  /// Zählt geöffnete Hinzufügen-Sheets; ein Scan, der nach dem Schließen
  /// endet, darf das nächste Sheet nicht verändern.
  int _entrySheetGeneration = 0;

  /// Kachel „Barcode“: zur Barcode-Seite und, sobald sie steht, gleich die
  /// Kamera öffnen. Ein Treffer führt direkt in den Mengenschritt, ein
  /// Abbruch zurück zur Startseite. Nur dieser Tipp startet die Kamera von
  /// selbst, nie die Rückkehr auf die Seite.
  void _startBarcodeScan(
    NutritionViewModel vm,
    ValueChanged<_NutritionEntryMode> onSelectMode,
    ValueChanged<_FoodChoice> onPick,
  ) {
    vm.clearBarcode();
    onSelectMode(_NutritionEntryMode.barcode);
    final generation = _entrySheetGeneration;
    // Die Kamera startet erst nach dem Seitenwechsel, nicht mitten im
    // Übergang.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _entrySheetGeneration) return;
      _lookupBarcode(
        vm,
        onFound: onPick,
        onCancel: () => onSelectMode(_NutritionEntryMode.choices),
      );
    });
  }

  /// Ein Treffer ist ein Erfolg, „nicht gefunden“ eine Warnung; beides ist
  /// spürbar. Ein Treffer öffnet über [onFound] den Mengenschritt (mit der
  /// gewohnten Menge, wenn das Produkt zuletzt verwendet wurde); ein
  /// abgebrochener Scan ruft [onCancel]. Fehler meldet `GainerErrorText` auf
  /// der Barcode-Seite, ohne Haptik.
  Future<void> _lookupBarcode(
    NutritionViewModel vm, {
    required ValueChanged<_FoodChoice> onFound,
    VoidCallback? onCancel,
  }) async {
    final generation = _entrySheetGeneration;
    bool stillOpen() =>
        mounted &&
        generation == _entrySheetGeneration &&
        _closeEntrySheet != null;
    final looked = await vm.lookupBarcode();
    if (!stillOpen()) return;
    if (!looked) {
      final failed = vm.errorOperation == NutritionErrorOperation.barcode;
      if (!failed) onCancel?.call();
      return;
    }
    if (vm.barcodeSavedFood case final saved?) {
      await GainerHaptics.success();
      if (!stillOpen() || vm.barcodeSavedFood != saved) return;
      onFound(_savedChoice(saved, scannedBarcode: vm.scannedBarcode));
      return;
    }
    final food = vm.barcodeFood;
    if (food == null) {
      await GainerHaptics.warning();
      return;
    }
    await GainerHaptics.success();
    if (!stillOpen() || vm.barcodeFood != food) return;
    onFound(_barcodeChoice(vm, food));
  }

  /// Ein gescanntes Produkt, das zuletzt verwendet wurde, beginnt mit seiner
  /// gewohnten Menge; sonst mit 100 g bzw. 1 Stück.
  _FoodChoice _barcodeChoice(NutritionViewModel vm, NutritionFood food) {
    final barcode = food.source.barcode;
    final recent = barcode == null
        ? null
        : vm.snapshot?.recentFoods
              .where((item) => item.source?.barcode == barcode)
              .firstOrNull;
    return _FoodChoice.food(food, preset: recent?.portionFor(vm.selectedMeal));
  }

  /// Selbst gesalzen: Schnellwahl oder eigene Menge. Salz ist ein Eintrag mit
  /// 0 kcal und 100 g Salz pro 100 g, zählt also nur zum Tagessalz.
  List<Widget> _saltTools(
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
  ) => [
    ValueListenableBuilder<TextEditingValue>(
      valueListenable: _saltAmount,
      builder: (context, value, _) {
        final grams = _parse(value.text);
        final valid = grams != null && grams > 0 && grams <= 100;
        final empty = value.text.trim().isEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerGroupedSection(
              children: [
                for (final preset in _saltPresets)
                  GainerListRow(
                    key: ValueKey('nutrition-salt-${preset.grams}'),
                    title: preset.label,
                    value: '${_fmtGrams(preset.grams)} g',
                    selected: grams == preset.grams,
                    onTap: () => _saltAmount.text = _grams(preset.grams),
                  ),
              ],
            ),
            const SizedBox(height: GainerSpacing.m),
            GainerGroupedSection(
              children: [
                GainerTextFieldRow(
                  label: 'Eigene Menge',
                  placeholder: 'z. B. 2',
                  unit: 'g',
                  controller: _saltAmount,
                  keyboardType: _decimalKeyboard,
                  fieldKey: const ValueKey('nutrition-salt-amount'),
                  errorText: !empty && !valid
                      ? 'Bitte 0,1 bis 100 g eingeben.'
                      : null,
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.l),
            GainerPillButton(
              key: const ValueKey('nutrition-salt-add'),
              label: valid
                  ? '${_fmtGrams(grams)} g Salz hinzufügen'
                  : _addSaltLabel,
              expand: true,
              onPressed: valid ? () => _addSalt(grams, target, onDraft) : null,
            ),
          ],
        );
      },
    ),
  ];

  Future<void> _addSalt(
    double grams,
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
  ) async {
    switch (target) {
      case DayMealTarget():
        final saved = await widget.viewModel.addManualEntry(
          productName: _saltName,
          amountGrams: grams,
          per100Grams: NutritionTotals(
            kilocalories: _saltPer100.kilocalories,
            proteinGrams: _saltPer100.proteinGrams,
            carbohydrateGrams: _saltPer100.carbohydrateGrams,
            fatGrams: _saltPer100.fatGrams,
            saltGrams: _saltPer100.saltGrams,
          ),
          feedback: NutritionAddFeedback(undoable: _addingMultiple),
        );
        if (saved) _saltAmount.clear();
        _closeAfterSave(saved);
      case MealDraftTarget():
        final accepted = _commitDraft(
          FoodComponentDraft(
            name: _saltName,
            brand: null,
            amountGrams: grams,
            per100Grams: _saltPer100,
            source: null,
          ),
          onDraft,
        );
        if (accepted) _saltAmount.clear();
    }
  }

  /// Baut neu, sobald sich das Diktat ändert; ohne Diktat einmal mit null.
  Widget _withDictation(
    Widget Function(MealDictationController? dictation) builder,
  ) {
    final dictation = _dictation;
    if (dictation == null) return builder(null);
    return ListenableBuilder(
      listenable: dictation,
      builder: (context, _) => builder(dictation),
    );
  }

  List<Widget> _estimateTools(
    NutritionViewModel vm,
    ValueChanged<_NutritionEntryMode> onSelectMode,
  ) => [
    _withDictation(
      (dictation) => GainerGroupedSection(
        footer: switch (dictation) {
          MealDictationController(isListening: true) => 'Ich höre zu. Nenne Lebensmittel und Mengen und tippe dann auf Stopp.',
          MealDictationController(:final message?) => message,
          _ => 'Gespeichert wird erst, was du im Vorschlag bestätigst.',
        },
        children: [
          _MealDescriptionInput(
            controller: _estimateText,
            dictation: dictation,
            dictationEnabled: !vm.isOnlineOperation,
          ),
        ],
      ),
    ),
    const SizedBox(height: GainerSpacing.l),
    _estimateActions(vm),
    if (!vm.canSearchOnline) _hint(_needsConnectionLabel),
    if (vm.mealEstimateDraft case final estimate?)
      ..._estimateProposal(vm, estimate, onSelectMode),
  ];

  /// „Foto“ und „Schätzen“ nebeneinander; Schätzen braucht eine Beschreibung,
  /// das Foto nicht. Bei großer Schrift untereinander.
  Widget _estimateActions(NutritionViewModel vm) => ListenableBuilder(
    listenable: Listenable.merge([_estimateText, _estimating]),
    builder: (context, _) {
      final busy = vm.isOnlineOperation || _estimating.value;
      final described = _estimateText.text.trim().isNotEmpty;
      final photo = GainerPillButton(
        key: const ValueKey('nutrition-estimate-photo'),
        label: 'Foto',
        icon: CupertinoIcons.camera,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: busy || !vm.canSearchOnline ? null : _captureMealEstimate,
      );
      final estimate = GainerPillButton(
        key: const ValueKey('nutrition-estimate-run'),
        label: 'Schätzen',
        icon: CupertinoIcons.sparkles,
        expand: true,
        isLoading: busy,
        onPressed: busy || !vm.canSearchOnline || !described
            ? null
            : () => _runEstimate(vm),
      );
      final stacked = _largeText(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked) ...[
            estimate,
            const SizedBox(height: GainerSpacing.xs),
            photo,
          ] else
            Row(
              children: [
                Expanded(child: photo),
                const SizedBox(width: GainerSpacing.xs),
                Expanded(child: estimate),
              ],
            ),
        ],
      );
    },
  );

  Future<void> _runEstimate(NutritionViewModel vm) async {
    // Das Beenden des Diktats dauert bis zu 2 s; in der Zeit
    // darf ein zweiter Tipp keine zweite Anfrage starten.
    _estimating.value = true;
    try {
      await _dictation?.finish();
      if (!mounted || !await ensureAiConsent(context, vm.aiConsent)) return;
      if (!mounted) return;
      await vm.estimateMeal(
        _estimateText.text,
        renewConsent: _renewConsent(vm),
      );
    } finally {
      if (mounted) _estimating.value = false;
    }
  }

  List<Widget> _estimateProposal(
    NutritionViewModel vm,
    MealEstimateDraft estimate,
    ValueChanged<_NutritionEntryMode> onSelectMode,
  ) => [
    const SizedBox(height: GainerSpacing.l),
    GainerSectionHeader(title: 'Vorschlag prüfen · ${estimate.provider}'),
    const SizedBox(height: GainerSpacing.xs),
    // Das „+“ am Zeilenende zeigt, dass ein Tipp den Bestandteil einträgt.
    GainerGroupedSection(
      children: [
        for (var index = 0; index < estimate.components.length; index++)
          GainerListRow(
            title: estimate.components[index].name,
            subtitle: _estimateSubtitle(estimate.components[index]),
            trailing: const _AddGlyph(),
            onTap: vm.canSave
                ? () => vm.confirmEstimatedComponent(estimate.components[index])
                : null,
          ),
      ],
    ),
    // Selbst gesalzenes Essen schätzt die KI nicht; hier geht es direkt
    // zur Salz-Schnellwahl.
    if (!estimate.components.any((item) => item.name == _saltName)) ...[
      const SizedBox(height: GainerSpacing.m),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('nutrition-estimate-add-salt'),
            leadingIcon: _NutritionEntryMode.salt.icon,
            title: 'Selbst gesalzen?',
            subtitle: _addSaltLabel,
            showChevron: true,
            onTap: () => onSelectMode(_NutritionEntryMode.salt),
          ),
        ],
      ),
    ],
    const SizedBox(height: GainerSpacing.m),
    GainerPillButton(
      label: 'Schätzung verwerfen',
      variant: GainerPillVariant.destructive,
      expand: true,
      onPressed: () => _discardEstimate(vm),
    ),
  ];

  /// Eine neue Schätzung lädt erneut hoch; deshalb fragt Verwerfen nach.
  Future<void> _discardEstimate(NutritionViewModel vm) async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Schätzung verwerfen?',
      message: 'Noch nicht übernommene Bestandteile gehen verloren.',
      deleteLabel: 'Verwerfen',
    );
    if (confirmed && mounted) vm.discardEstimate();
  }

  /// „350 g · 890 kcal · ~12 g Ballaststoffe · ~3,5 g Salz · mittel“;
  /// Ballaststoffe und Salz nur, wenn geschätzt.
  String _estimateSubtitle(NutritionEstimateComponent item) {
    final salt = item.totals.saltGrams;
    final fiber = item.totals.fiberGrams;
    return [
      if (item.pieceCount case final count?)
        '${_formatNumber(count, decimals: 2)} Stk',
      '${_fmtGrams(item.amountGrams)} g',
      '${_fmtKcal(item.totals.kilocalories)} kcal',
      if (fiber != null && item.name != _saltName)
        '~${_fmtGrams(fiber)} g Ballaststoffe',
      if (salt != null && item.name != _saltName) '~${_fmtGrams(salt)} g Salz',
      _confidenceNames[item.confidence.toLowerCase()] ?? item.confidence,
      ?item.sourceHost,
    ].join(' · ');
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: GainerSpacing.s),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: GainerTypography.label.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    ),
  );

  /// Übernimmt ein gefundenes Lebensmittel in das [target]. Ein zuletzt
  /// verwendetes manuelles Lebensmittel bleibt ohne Quelle.
  Future<void> _submitFood(
    _FoodChoice food,
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
  ) async {
    final pieces = _parse(_addPieces.text);
    final pieceGrams = food.pieceGrams;
    if (pieces != null && pieceGrams == null) {
      widget.viewModel.reportInputError(
        'Für „${food.name}“ ist kein Stückgewicht bekannt. Gib die Menge in g ein.',
        operation: NutritionErrorOperation.entry,
      );
      return;
    }
    final grams = _parse(_amount.text);
    if (pieces == null && grams == null) {
      widget.viewModel.reportInputError(
        'Bitte eine Menge in g eingeben.',
        operation: NutritionErrorOperation.entry,
      );
      return;
    }
    final amount = pieces != null && pieceGrams != null
        ? gramsForPieces(pieces, pieceGrams)
        : grams!;
    switch (target) {
      case DayMealTarget():
        final saved = await _addToDay(
          food,
          amountGrams: amount,
          pieces: pieces,
          // Unverändert gilt die angezeigte, vorbelegte Uhrzeit.
          localTime: _entryTime,
          feedback: NutritionAddFeedback(undoable: _addingMultiple),
        );
        final multiple = _addingMultiple;
        _closeAfterSave(saved);
        if (saved && multiple) _afterMultipleSave?.call();
      case MealDraftTarget():
        _commitDraft(
          FoodComponentDraft(
            name: food.name,
            brand: food.brand,
            amountGrams: amount,
            per100Grams: food.per100Grams,
            source: food.source,
            pieceGrams: pieceGrams,
            pieceCount: pieces,
          ),
          onDraft,
        );
    }
  }

  /// Trägt [food] in die gewählte Mahlzeit ein; ein manuell erfasstes
  /// bleibt ohne Quelle. [feedback] bestimmt Bestätigung und Rückgängig.
  Future<bool> _addToDay(
    _FoodChoice food, {
    required double amountGrams,
    required double? pieces,
    required NutritionAddFeedback feedback,
    NutritionTime? localTime,
  }) => switch (food.food) {
    final found? => widget.viewModel.addFood(
      found,
      amountGrams: amountGrams,
      pieceCount: pieces,
      localTime: localTime,
      feedback: feedback,
    ),
    null => widget.viewModel.addManualEntry(
      productName: food.name,
      brand: food.brand,
      amountGrams: amountGrams,
      per100Grams: food.per100Grams,
      pieces: (grams: food.pieceGrams, count: pieces),
      localTime: localTime,
      feedback: feedback,
    ),
  };

  /// „+“ in „Zuletzt verwendet“: genau die Menge aus der Zeile in die
  /// gewählte Mahlzeit, ohne Mengenschritt. Die Bestätigung nennt Eintrag,
  /// Menge und Mahlzeit, gibt Haptik und bietet „Rückgängig“ an; ohne
  /// „Mehrere hinzufügen“ schließt das Sheet, sonst bleibt es auf der Liste.
  Future<void> _quickAdd(_FoodChoice food) async {
    final grams = food.presetGrams;
    if (grams == null) return;
    final meal = widget.viewModel.selectedMeal;
    final saved = await _addToDay(
      food,
      amountGrams: grams,
      pieces: food.presetPieces,
      feedback: NutritionAddFeedback(
        message:
            '${food.name} · ${food.presetAmount} '
            '${_toMealPhrase(meal)} hinzugefügt.',
        undoable: true,
      ),
    );
    if (!mounted) return;
    _closeAfterSave(saved);
  }

  /// Gibt einen gültigen Draft an den Aufrufer zurück. Bei ungültigen Werten
  /// bleibt der Dialog offen und zeigt den Fehler; der Entwurf bleibt
  /// unverändert.
  bool _commitDraft(
    FoodComponentDraft draft,
    ValueChanged<FoodComponentDraft> onDraft,
  ) {
    final problem = draft.validate();
    if (problem != null) {
      widget.viewModel.reportInputError(
        problem,
        operation: NutritionErrorOperation.entry,
      );
      return false;
    }
    onDraft(draft);
    return true;
  }

  void _searchFoods(NutritionViewModel vm, String query) {
    final value = query.trim();
    // Absenden zeigt die lokalen Treffer sofort, ohne auf die Pause zu warten.
    _localSearch?.cancel();
    vm.searchLocalFoods(value);
    if (!vm.canSearchOnline) return;
    if (value.length < 2) {
      vm.reportInputError(
        'Bitte mindestens zwei Zeichen eingeben.',
        operation: NutritionErrorOperation.search,
      );
      return;
    }
    vm.searchFoods(value);
  }

  Future<void> _openPlanning() {
    final vm = widget.viewModel;
    vm.dismissActionError();
    return Navigator.of(context).push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => AnimatedBuilder(
          animation: vm,
          builder: (context, _) => GainerScaffold(
            title: _libraryLabel,
            children: _planningChildren(context, vm),
          ),
        ),
      ),
    );
  }

  List<Widget> _planningChildren(BuildContext context, NutritionViewModel vm) =>
      [
        if (vm.errorMessage != null &&
            (vm.errorOperation == NutritionErrorOperation.planning ||
                vm.errorOperation == NutritionErrorOperation.savedFood))
          GainerErrorText(
            vm.errorMessage!,
            padding: const EdgeInsets.symmetric(vertical: 6),
          ),
        ..._libraryFoodSection(vm),
        const SizedBox(height: GainerSpacing.l),
        const GainerSectionHeader(title: 'Gerichte'),
        const SizedBox(height: GainerSpacing.xs),
        GainerGroupedSection(
          children: [
            GainerListRow(
              title: 'Neues Gericht anlegen',
              leadingIcon: CupertinoIcons.add,
              isAction: true,
              onTap: () => _editReusableMeal(),
            ),
            ..._mealRows(vm),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        const GainerSectionHeader(title: 'Tagesvorlagen'),
        const SizedBox(height: GainerSpacing.xs),
        _templatesSection(vm),
        const SizedBox(height: GainerSpacing.l),
        const GainerSectionHeader(title: 'Ziele'),
        const SizedBox(height: GainerSpacing.xs),
        _TargetsSummary(
          target: vm.snapshot?.targetSchedule?.targetOn(
            _dateString(vm.repository.clock()),
          ),
          onEdit: _editTargets,
          onDerivation: _showDerivation,
        ),
      ];

  /// Vorlagen und direkt darüber das Speichern des angezeigten Tags; ohne
  /// Einträge bleibt die Zeile mit Grund deaktiviert.
  Widget _templatesSection(NutritionViewModel vm) {
    final templates = vm.snapshot?.templates ?? const <NutritionDayTemplate>[];
    final hasEntries = vm.snapshot?.day.entries.isNotEmpty ?? false;
    final day = DateTime.parse(vm.localDate);
    final today = vm.repository.clock();
    final isToday = vm.localDate == _dateString(today);
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('day-template-save'),
          title: isToday
              ? 'Heute als Vorlage speichern'
              : '${formatGermanRelativeDate(day, today: today, weekday: true)} '
                    'als Vorlage speichern',
          subtitle: hasEntries ? null : 'Der Tag hat noch keine Einträge.',
          leadingIcon: CupertinoIcons.add,
          isAction: true,
          enabled: hasEntries,
          onTap: hasEntries ? _saveDayAsTemplate : null,
        ),
        for (final template in templates)
          NutritionDayTemplateRow(
            key: ValueKey('day-template-row-${template.templateId}'),
            template: template,
            onOpen: () => _openTemplate(template),
            onDelete: () => _deleteTemplate(vm, template),
          ),
      ],
    );
  }

  Future<void> _deleteTemplate(
    NutritionViewModel vm,
    NutritionDayTemplate template,
  ) async {
    if (!await vm.deleteTemplate(template.templateId)) {
      vm.reportRejected(NutritionErrorOperation.planning);
    }
  }

  /// Nur aktive Gerichte: Archivierte lassen sich weder übernehmen noch
  /// bearbeiten oder wiederherstellen und blieben sonst als tote Zeilen stehen.
  List<Widget> _mealRows(NutritionViewModel vm) => [
    for (final meal
        in vm.snapshot?.meals ?? const <({String id, ReusableMeal value})>[])
      if (meal.value.status == 'Active')
        _ReusableMealRow(
          meal: meal.value,
          onAdd: () => _addReusableMeal(meal.id, meal.value),
          onEdit: () => _editReusableMeal(id: meal.id, existing: meal.value),
          onArchive: () => _archiveReusableMeal(vm, meal.id, meal.value.name),
        ),
  ];

  /// Archivieren lässt sich nicht rückgängig machen; deshalb fragt es nach.
  Future<void> _archiveReusableMeal(
    NutritionViewModel vm,
    String id,
    String name,
  ) async {
    final confirmed = await confirmGainerDelete(
      context,
      title: '„$name“ archivieren?',
      message: 'Das Gericht verschwindet aus der Liste. Bereits eingetragene Mahlzeiten bleiben unverändert.',
      deleteLabel: 'Archivieren',
    );
    if (!confirmed || !mounted) return;
    if (!await vm.archiveReusableMeal(id)) {
      vm.reportRejected(NutritionErrorOperation.planning);
    }
  }

  /// Bearbeitet eine Vorlage: Name, Tagesart und Einträge je Mahlzeit. Der
  /// Entwurf bleibt lokal, bis „Sichern“ ihn speichert.
  Future<void> _openTemplate(NutritionDayTemplate template) async {
    // Der Entwurf lebt im State der Route. Sie schließt erst, wenn das
    // Speichern gelang; sonst bleibt der Entwurf mit Meldung offen.
    await Navigator.of(context, rootNavigator: true).push<void>(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _Owned<_TemplateDraft>(
          create: () => _TemplateDraft(template),
          release: (draft) => draft.dispose(),
          builder: (context, draft) => StatefulBuilder(
            builder: (context, setPageState) =>
                _templateEditorPage(context, setPageState, draft, template),
          ),
        ),
      ),
    );
  }

  Future<void> _saveTemplate(
    BuildContext pageContext,
    StateSetter setPageState,
    _TemplateDraft draft,
    NutritionDayTemplate template,
  ) async {
    final vm = widget.viewModel;
    setPageState(() {
      draft.saveError = null;
      draft.saving = true;
    });
    final saved = await vm.updateTemplate(
      template.templateId,
      name: draft.name.text.trim(),
      dayKind: draft.dayKind,
      entries: List.of(draft.entries),
    );
    if (!pageContext.mounted) return;
    if (saved) {
      Navigator.pop(pageContext);
    } else {
      setPageState(() {
        draft.saving = false;
        draft.saveError = vm.failureMessage();
      });
    }
  }

  Widget _templateEditorPage(
    BuildContext context,
    StateSetter setPageState,
    _TemplateDraft draft,
    NutritionDayTemplate template,
  ) => _FormPage(
    title: 'Vorlage bearbeiten',
    closeKey: const ValueKey('day-template-close'),
    error: draft.saveError,
    dirty: draft.changed,
    saving: draft.saving,
    onSave: draft.canSave && !draft.saving
        ? () => _saveTemplate(context, setPageState, draft, template)
        : null,
    children: [
      GainerGroupedSection(
        children: [
          GainerTextFieldRow(
            label: 'Name',
            controller: draft.name,
            fieldKey: const ValueKey('day-template-name'),
            onChanged: (_) => setPageState(() {}),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      GainerSegmentedControl<String>(
        key: const ValueKey('day-template-kind'),
        options: const {
          'none': 'Jeder Tag',
          'training': 'Training',
          'rest': 'Ruhe',
        },
        value: draft.dayKind?.name ?? 'none',
        onChanged: (value) => setPageState(
          () => draft.dayKind = switch (value) {
            'training' => NutritionDayKind.training,
            'rest' => NutritionDayKind.rest,
            _ => null,
          },
        ),
      ),
      for (final meal in NutritionMeal.values) ...[
        const SizedBox(height: GainerSpacing.l),
        _MealHeader(
          title: _mealName(meal),
          value: '${_fmtKcal(draft.kilocaloriesOf(meal))} kcal',
        ),
        const SizedBox(height: GainerSpacing.xs),
        GainerGroupedSection(
          children: [
            for (final entry in draft.entriesOf(meal))
              _templateEntryRow(context, setPageState, draft, entry),
            _AddRow(
              key: ValueKey('day-template-add-${meal.name}'),
              label: _addLabel,
              onPressed: draft.entries.length >= maxEntriesPerDay
                  ? null
                  : () => _addTemplateEntry(draft, meal, setPageState),
            ),
          ],
        ),
      ],
      const SizedBox(height: GainerSpacing.m),
      Text(
        draft.entries.isEmpty
            ? 'Eine Vorlage braucht mindestens einen Eintrag.'
            : 'Änderungen ändern keine Tage, auf die die Vorlage schon angewendet wurde.',
        textAlign: TextAlign.center,
        style: GainerTypography.caption.copyWith(
          color: GainerDesign.colorsOf(context).secondaryText,
        ),
      ),
    ],
  );

  Widget _templateEntryRow(
    BuildContext context,
    StateSetter setPageState,
    _TemplateDraft draft,
    NutritionEntry entry,
  ) {
    void remove() => setPageState(() => draft.remove(entry.entryId));
    Future<bool> confirmRemove() => confirmGainerDelete(
      context,
      title: 'Eintrag entfernen?',
      message: '„${entry.productName}“ wird aus der Vorlage entfernt.',
      deleteLabel: 'Entfernen',
    );
    return GainerSwipeToDelete(
      dismissKey: ValueKey('day-template-entry-swipe-${entry.entryId}'),
      label: 'Entfernen',
      confirm: confirmRemove,
      onDeleted: remove,
      child: _ContextRow(
        onTap: () => _editTemplateEntry(draft, entry, setPageState),
        onLongPress: () async {
          final action = await showGainerActionSheet<_EntryAction>(
            context: context,
            title: entry.productName,
            groups: const [
              [
                GainerSheetAction(
                  label: 'Andere Mahlzeit',
                  icon: CupertinoIcons.arrow_up_arrow_down,
                  value: _EntryAction.move,
                ),
              ],
              [
                GainerSheetAction(
                  label: 'Entfernen',
                  icon: CupertinoIcons.trash,
                  value: _EntryAction.remove,
                  destructive: true,
                ),
              ],
            ],
          );
          if (!context.mounted) return;
          switch (action) {
            case _EntryAction.move:
              final meal = await _chooseMealValue();
              if (meal != null) {
                setPageState(() => draft.moveTo(entry.entryId, meal));
              }
            case _EntryAction.remove:
              if (await confirmRemove()) remove();
            case null:
          }
        },
        child: _entryListRow(
          context,
          key: ValueKey('day-template-entry-${entry.entryId}'),
          title: entry.productName,
          subtitle: _entryRowSubtitle(
            entry.amountGrams,
            entry.pieceCount,
            entry.brand,
          ),
          kilocalories: entry.totals.kilocalories,
        ),
      ),
    );
  }

  /// Gleicher Dialog wie bei Mahlzeiten, Ergebnis landet nur im Entwurf.
  Future<void> _addTemplateEntry(
    _TemplateDraft draft,
    NutritionMeal meal,
    StateSetter setPageState,
  ) async {
    final food = await _openEntry(target: const MealDraftTarget());
    if (food == null || !mounted) return;
    try {
      final entry = food.toEntry(
        entryId: widget.viewModel.repository.ids(),
        meal: meal,
        position: draft.entriesOf(meal).length,
      );
      setPageState(() => draft.add(entry));
    } catch (error) {
      widget.viewModel.reportInputError(
        error.toString(),
        operation: NutritionErrorOperation.planning,
      );
    }
  }

  Future<void> _editTemplateEntry(
    _TemplateDraft draft,
    NutritionEntry entry,
    StateSetter setPageState,
  ) async {
    try {
      final updated = await _editFoodSheet(
        ReusableMealComponent(
          componentId: entry.entryId,
          position: entry.position,
          name: entry.productName,
          brand: entry.brand,
          amountGrams: entry.amountGrams,
          per100Grams: entry.per100Grams,
          source: entry.source,
          pieceGrams: entry.pieceGrams,
          pieceCount: entry.pieceCount,
        ),
        'Eintrag bearbeiten',
      );
      if (updated == null || !mounted) return;
      setPageState(
        () => draft.replace(
          updated.toEntry(
            entryId: entry.entryId,
            meal: entry.meal,
            position: entry.position,
          ),
        ),
      );
    } catch (error) {
      widget.viewModel.reportInputError(
        error.toString(),
        operation: NutritionErrorOperation.planning,
      );
    }
  }

  /// Kalendertage statt 24 Stunden, sonst bleibt der Tag der Zeitumstellung
  /// hängen.
  Future<void> _shiftDay(int days) => widget.viewModel.selectDate(
    LocalDay.parse(widget.viewModel.localDate).addDays(days).toIso(),
  );

  Future<void> _pickDay(BuildContext context) async {
    final initial = DateTime.parse(widget.viewModel.localDate);
    final date = await showGainerDatePicker(
      context: context,
      title: 'Tag auswählen',
      initial: initial,
      maximum: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date != null && mounted) {
      await widget.viewModel.selectDate(_dateString(date));
    }
  }

  Future<void> _editEntry(NutritionEntry entry) async {
    var meal = entry.meal;
    var time = entry.localTime;
    String? editError;
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push<({NutritionMeal meal})>(
      CupertinoPageRoute<({NutritionMeal meal})>(
        fullscreenDialog: true,
        builder: (routeContext) => _Owned<_EntryEditControllers>(
          create: () => _EntryEditControllers(entry),
          release: (c) => c.dispose(),
          builder: (routeContext, c) => AnimatedBuilder(
            animation: widget.viewModel,
            builder: (routeContext, _) => StatefulBuilder(
              builder: (routeContext, setRouteState) => _FormPage(
                title: 'Eintrag bearbeiten',
                closeKey: const ValueKey('nutrition-edit-close'),
                error: editError,
                dirty:
                    meal != entry.meal || time != entry.localTime || c.changed,
                saving: widget.viewModel.isSaving,
                onSave: _isEntryEditBlocked(c)
                    ? null
                    : () => _saveEntryEdit(
                        routeContext,
                        c,
                        entry,
                        (meal: meal, time: time),
                        onError: (message) =>
                            setRouteState(() => editError = message),
                      ),
                children: _entryEditFields(
                  routeContext,
                  c,
                  entry,
                  (meal: meal, time: time),
                  refresh: () => setRouteState(() {}),
                  onMealChanged: (selected) =>
                      setRouteState(() => meal = selected),
                  onTimeChanged: (selected) =>
                      setRouteState(() => time = selected),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _isEntryEditBlocked(_EntryEditControllers c) =>
      _parse(c.amount.text) == null ||
      _parse(c.kcal.text) == null ||
      c.name.text.trim().isEmpty ||
      !widget.viewModel.canSave;

  Future<void> _saveEntryEdit(
    BuildContext routeContext,
    _EntryEditControllers c,
    NutritionEntry entry,
    ({NutritionMeal meal, NutritionTime? time}) placement, {
    required ValueChanged<String?> onError,
  }) async {
    final meal = placement.meal;
    final brand = c.brand.text.trim().isEmpty ? null : c.brand.text;
    onError(null);
    final saved = await widget.viewModel.updateEntry(
      entry.copyWith(
        meal: meal,
        productName: c.name.text,
        brand: brand,
        clearBrand: brand == null,
        amountGrams: _parse(c.amount.text)!,
        per100Grams: NutritionTotals(
          kilocalories: _parse(c.kcal.text)!,
          proteinGrams: _nullable(c.protein.text),
          carbohydrateGrams: _nullable(c.carbs.text),
          fatGrams: _nullable(c.fat.text),
          saltGrams: _nullable(c.salt.text),
          fiberGrams: _nullable(c.fiber.text),
          caffeineMilligrams: _nullable(c.caffeine.text),
        ),
        pieceGrams: _nullable(c.pieceGrams.text),
        pieceCount: _nullable(c.pieceCount.text),
        clearPieces: true,
        localTime: placement.time,
      ),
    );
    if (!routeContext.mounted) return;
    if (!saved) {
      // Die Meldung steht auf der Bearbeitungsseite selbst, nicht nur auf dem
      // Screen darunter.
      onError(widget.viewModel.failureMessage());
      return;
    }
    if (routeContext.mounted &&
        ModalRoute.of(routeContext)?.isCurrent == true) {
      Navigator.pop(routeContext, (meal: meal));
    }
  }

  List<Widget> _entryEditFields(
    BuildContext routeContext,
    _EntryEditControllers c,
    NutritionEntry entry,
    ({NutritionMeal meal, NutritionTime? time}) placement, {
    required VoidCallback refresh,
    required ValueChanged<NutritionMeal> onMealChanged,
    required ValueChanged<NutritionTime> onTimeChanged,
  }) => [
    if (widget.viewModel.isSaving)
      const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CupertinoActivityIndicator()),
      ),
    GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('nutrition-edit-meal'),
          title: 'Mahlzeit',
          value: _mealName(placement.meal),
          showChevron: true,
          onTap: () async {
            final selected = await _chooseMealValue();
            if (selected != null) onMealChanged(selected);
          },
        ),
        // Ein Eintrag aus einem Stand vor der Uhrzeit zeigt die
        // Standardzeit seiner Mahlzeit, die der Server ihm gibt.
        _EntryTimeRow(
          key: const ValueKey('nutrition-edit-time'),
          value: placement.time,
          fallback: NutritionTime.defaultFor(entry.meal),
          onChanged: onTimeChanged,
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.m),
    ..._foodFormGroups(
      c.fields,
      nameKey: const ValueKey('nutrition-edit-name'),
      amountKey: const ValueKey('nutrition-edit-amount'),
      kcalKey: const ValueKey('nutrition-edit-kcal'),
      onChanged: (_) => refresh(),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        0,
      ),
      child: Text(
        switch (entry.source) {
          null => 'Manuell erfasst.',
          final source =>
            'Quelle: ${_sourceName(source) ?? 'Lebensmittelkatalog'}',
        },
        style: GainerTypography.label.copyWith(
          color: GainerDesign.colorsOf(routeContext).secondaryText,
        ),
      ),
    ),
  ];

  Future<NutritionMeal?> _chooseMealValue() => _chooseFromSheet<NutritionMeal>(
    title: 'Mahlzeit auswählen',
    options: [
      for (final item in NutritionMeal.values)
        (label: _mealName(item), icon: _mealIcon(item), value: item),
    ],
  );

  Future<void> _editReusableMeal({String? id, ReusableMeal? existing}) async {
    // Lokaler Entwurf: bleibt bis „Sichern“ unverändert gegenüber dem
    // gespeicherten Gericht und berührt nie einen Ernährungstag.
    final components = <ReusableMealComponent>[...?existing?.components];
    String? saveError;
    var saving = false;
    // Die Controller leben im State der Route. Sie schließt erst, wenn das
    // Speichern gelang; sonst bleibt der Entwurf mit Meldung offen.
    await Navigator.of(context, rootNavigator: true).push<void>(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _Owned<_RecipeControllers>(
          create: () => (
            name: TextEditingController(text: existing?.name ?? ''),
            description: TextEditingController(
              text: existing?.description ?? '',
            ),
            preparation: TextEditingController(
              text: existing?.preparationNotes ?? '',
            ),
            portion: TextEditingController(
              text: _grams(existing?.standardPortion ?? 1),
            ),
          ),
          release: (c) {
            c.name.dispose();
            c.description.dispose();
            c.preparation.dispose();
            c.portion.dispose();
          },
          builder: (context, c) => StatefulBuilder(
            builder: (context, setDialogState) => _recipeEditorPage(
              context,
              setDialogState,
              _RecipeEditorState(
                existing: existing,
                name: c.name,
                description: c.description,
                preparation: c.preparation,
                portion: c.portion,
                components: components,
                saveError: saveError,
                saving: saving,
                onInvalid: (message) =>
                    setDialogState(() => saveError = message),
                save: (value) async {
                  final vm = widget.viewModel;
                  setDialogState(() {
                    saveError = null;
                    saving = true;
                  });
                  final saved = await vm.saveReusableMeal(
                    id: id,
                    meal: value,
                    operation: NutritionErrorOperation.planning,
                  );
                  if (!context.mounted) return;
                  if (saved) {
                    Navigator.pop(context);
                  } else {
                    setDialogState(() {
                      saving = false;
                      saveError = vm.failureMessage();
                    });
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _recipeEditorPage(
    BuildContext context,
    StateSetter setDialogState,
    _RecipeEditorState editor,
  ) {
    final existing = editor.existing;
    final name = editor.name;
    final description = editor.description;
    final preparation = editor.preparation;
    final portion = editor.portion;
    final components = editor.components;
    final saveError = editor.saveError;
    final saving = editor.saving;
    final onInvalid = editor.onInvalid;
    final save = editor.save;
    void refresh() => setDialogState(() {});
    final totalKcal = components.fold<double>(
      0,
      (sum, item) => sum + item.totals.kilocalories,
    );
    return _FormPage(
      title: existing == null ? 'Neues Gericht' : 'Gericht bearbeiten',
      closeKey: const ValueKey('nutrition-recipe-close'),
      error: saveError,
      saving: saving,
      dirty:
          name.text != (existing?.name ?? '') ||
          description.text != (existing?.description ?? '') ||
          preparation.text != (existing?.preparationNotes ?? '') ||
          portion.text != _grams(existing?.standardPortion ?? 1) ||
          !_sameComponents(components, existing?.components ?? const []),
      onSave: _canSaveRecipe(name, portion, components) && !saving
          ? () {
              // Die Validierung des Modells kann werfen; der Editor bleibt mit
              // dem Entwurf und der Meldung offen.
              try {
                final value = _reusableMealFromDraft(
                  name: name,
                  description: description,
                  preparation: preparation,
                  portion: portion,
                  components: components,
                );
                save(value);
              } catch (error) {
                onInvalid(
                  error is NutritionValidationException
                      ? error.fields.values.join('\n')
                      : error.toString(),
                );
              }
            }
          : null,
      children: [
        GainerGroupedSection(
          children: [
            GainerTextFieldRow(
              label: 'Name',
              placeholder: 'Gerichtsname',
              controller: name,
              fieldKey: const ValueKey('nutrition-recipe-name'),
              onChanged: (_) => refresh(),
            ),
            GainerTextFieldRow(
              label: 'Beschreibung',
              placeholder: 'Optional',
              controller: description,
              onChanged: (_) => refresh(),
            ),
            GainerTextFieldRow(
              label: 'Zubereitung',
              placeholder: 'Optional, z. B. 190 °C Heißluft, 26 Min.',
              controller: preparation,
              fieldKey: const ValueKey('nutrition-recipe-preparation'),
              maxLines: 8,
              minLines: 3,
              onChanged: (_) => refresh(),
            ),
            GainerTextFieldRow(
              label: 'Standardportion',
              unit: '×',
              controller: portion,
              keyboardType: _decimalKeyboard,
              onChanged: (_) => refresh(),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerSectionHeader(
          title: 'Bestandteile',
          trailing: components.isEmpty ? null : '${_fmtKcal(totalKcal)} kcal',
        ),
        const SizedBox(height: GainerSpacing.xs),
        GainerGroupedSection(
          footer: 'Änderungen ändern keine bereits eingetragenen Mahlzeiten.',
          children: [
            for (final component in components)
              _componentRow(context, setDialogState, components, component),
            _addComponentRow(setDialogState, components),
          ],
        ),
      ],
    );
  }

  Widget _componentRow(
    BuildContext context,
    StateSetter setDialogState,
    List<ReusableMealComponent> components,
    ReusableMealComponent component,
  ) {
    void remove() => setDialogState(
      () => components.removeWhere(
        (item) => item.componentId == component.componentId,
      ),
    );
    Future<bool> confirmRemove() => confirmGainerDelete(
      context,
      title: 'Bestandteil entfernen?',
      message: '„${component.name}“ wird aus dem Gericht entfernt.',
      deleteLabel: 'Entfernen',
    );
    return GainerSwipeToDelete(
      dismissKey: ValueKey('meal-component-swipe-${component.componentId}'),
      label: 'Entfernen',
      confirm: confirmRemove,
      onDeleted: remove,
      child: _ContextRow(
        onTap: () => _editComponent(component, components, setDialogState),
        onLongPress: () => _componentActions(
          context,
          setDialogState,
          components,
          component,
          confirmRemove: confirmRemove,
          remove: remove,
        ),
        child: _entryListRow(
          context,
          key: ValueKey('meal-component-${component.componentId}'),
          title: component.name,
          subtitle: _entryRowSubtitle(
            component.amountGrams,
            component.pieceCount,
            component.brand,
          ),
          kilocalories: component.totals.kilocalories,
        ),
      ),
    );
  }

  Future<void> _componentActions(
    BuildContext context,
    StateSetter setDialogState,
    List<ReusableMealComponent> components,
    ReusableMealComponent component, {
    required Future<bool> Function() confirmRemove,
    required VoidCallback remove,
  }) async {
    final action = await showGainerActionSheet<_EntryAction>(
      context: context,
      title: component.name,
      groups: [
        if (components.length > 1)
          const [
            GainerSheetAction(
              label: 'Verschieben',
              icon: CupertinoIcons.arrow_up_arrow_down,
              value: _EntryAction.move,
            ),
          ],
        const [
          GainerSheetAction(
            label: 'Entfernen',
            icon: CupertinoIcons.trash,
            value: _EntryAction.remove,
            destructive: true,
          ),
        ],
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case _EntryAction.move:
        final ids = await showGainerSheet<List<String>>(
          context: context,
          builder: (_) => _ReorderSheet(
            title: 'Bestandteile anordnen',
            items: [
              for (final item in components)
                (id: item.componentId, title: item.name),
            ],
          ),
        );
        if (ids == null) return;
        final byId = {for (final item in components) item.componentId: item};
        setDialogState(() {
          final ordered = [for (final id in ids) byId[id]!];
          components
            ..clear()
            ..addAll(ordered);
        });
      case _EntryAction.remove:
        if (await confirmRemove()) remove();
      case null:
    }
  }

  Widget _addComponentRow(
    StateSetter setDialogState,
    List<ReusableMealComponent> components,
  ) => _AddRow(
    key: const ValueKey('meal-component-add'),
    label: 'Bestandteil hinzufügen',
    onPressed: components.length >= 50
        ? null
        : () => _addComponent(components, setDialogState),
  );

  /// Öffnet denselben Dialog wie bei Mahlzeiten, aber mit Ziel Gerichtsentwurf.
  Future<void> _addComponent(
    List<ReusableMealComponent> components,
    StateSetter setDialogState,
  ) async {
    final draft = await _openEntry(target: const MealDraftTarget());
    if (draft == null || !mounted) return;
    try {
      final component = draft.toComponent(
        componentId: widget.viewModel.repository.ids(),
        position: components.length,
      );
      setDialogState(() => components.add(component));
    } catch (error) {
      widget.viewModel.reportInputError(
        error.toString(),
        operation: NutritionErrorOperation.planning,
      );
    }
  }

  /// Bearbeitet einen Bestandteil des Entwurfs in einem Sheet mit denselben
  /// Feldern wie die manuelle Erfassung.
  Future<void> _editComponent(
    ReusableMealComponent component,
    List<ReusableMealComponent> components,
    StateSetter setDialogState,
  ) async {
    try {
      final updated = await _editFoodSheet(component, 'Bestandteil bearbeiten');
      if (updated == null || !mounted) return;
      final index = components.indexWhere(
        (item) => item.componentId == component.componentId,
      );
      if (index < 0) return;
      setDialogState(
        () => components[index] = updated.toComponent(
          componentId: component.componentId,
          position: index,
        ),
      );
    } catch (error) {
      widget.viewModel.reportInputError(
        error.toString(),
        operation: NutritionErrorOperation.planning,
      );
    }
  }

  /// Sheet mit denselben Feldern wie die manuelle Erfassung; liefert die
  /// geänderten Werte oder null bei Abbruch.
  Future<FoodComponentDraft?> _editFoodSheet(
    ReusableMealComponent component,
    String title,
  ) async {
    return showGainerSheet<FoodComponentDraft>(
      context: context,
      heightFactor: 0.9,
      builder: (sheetContext) => _Owned<_IngredientControllers>(
        create: () => _IngredientControllers.fromComponent(component),
        release: (c) => c.dispose(),
        builder: (sheetContext, c) => StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final draft = _draftFrom(c, source: component.source);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GainerSheetHeader(
                  title: title,
                  trailing: GainerPillButton(
                    label: 'Sichern',
                    onPressed: draft.validate() == null
                        ? () => Navigator.of(sheetContext).pop(draft)
                        : null,
                  ),
                ),
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      GainerSpacing.m,
                      GainerSpacing.m,
                      GainerSpacing.m,
                      GainerSpacing.l,
                    ),
                    children: _foodFormGroups(
                      c.fields,
                      nameKey: const ValueKey('meal-component-name'),
                      amountKey: const ValueKey('meal-component-amount'),
                      kcalKey: const ValueKey('meal-component-kcal'),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  ReusableMeal _reusableMealFromDraft({
    required TextEditingController name,
    required TextEditingController description,
    required TextEditingController preparation,
    required TextEditingController portion,
    required List<ReusableMealComponent> components,
  }) => ReusableMeal(
    name: name.text,
    description: description.text.trim().isEmpty ? null : description.text,
    preparationNotes: preparation.text,
    standardPortion: _parse(portion.text)!,
    components: [
      for (var index = 0; index < components.length; index++)
        ReusableMealComponent(
          componentId: components[index].componentId,
          position: index,
          name: components[index].name,
          brand: components[index].brand,
          amountGrams: components[index].amountGrams,
          per100Grams: components[index].per100Grams,
          source: components[index].source,
          pieceGrams: components[index].pieceGrams,
          pieceCount: components[index].pieceCount,
        ),
    ],
  );

  bool _sameComponents(
    List<ReusableMealComponent> a,
    List<ReusableMealComponent> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  bool _canSaveRecipe(
    TextEditingController name,
    TextEditingController portion,
    List<ReusableMealComponent> components,
  ) =>
      name.text.trim().isNotEmpty &&
      (_parse(portion.text) ?? 0) >= .01 &&
      (_parse(portion.text) ?? 101) <= 100 &&
      components.isNotEmpty &&
      components.length <= 50;

  Future<void> _addReusableMeal(String id, ReusableMeal meal) async {
    // Der Controller lebt im State des Sheets. Es schließt erst, wenn die
    // Übernahme gelang; sonst bleibt es mit Meldung offen.
    String? saveError;
    var saving = false;
    await showGainerSheet<void>(
      context: context,
      builder: (sheetContext) => _Owned<TextEditingController>(
        create: () => TextEditingController(text: _grams(meal.standardPortion)),
        release: (scale) => scale.dispose(),
        builder: (sheetContext, scale) => StatefulBuilder(
          builder: (context, setSheetState) {
            final portion = _parse(scale.text);
            final valid = (portion ?? 0) >= .01 && (portion ?? 101) <= 100;
            return _reusableMealSheetBody(
              context,
              meal: meal,
              scale: scale,
              saveError: saveError,
              saving: saving,
              onChanged: () => setSheetState(() {}),
              onApply: valid && !saving
                  ? () => _submitReusableMeal(
                      context,
                      sheetContext,
                      id,
                      portion,
                      update: (error, isSaving) => setSheetState(() {
                        saveError = error;
                        saving = isSaving;
                      }),
                    )
                  : null,
            );
          },
        ),
      ),
    );
  }

  Widget _reusableMealSheetBody(
    BuildContext context, {
    required ReusableMeal meal,
    required TextEditingController scale,
    required String? saveError,
    required bool saving,
    required VoidCallback onChanged,
    required VoidCallback? onApply,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GainerSheetHeader(title: '${meal.name} übernehmen'),
      if (saveError case final message?)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
          child: GainerErrorText(message),
        ),
      // Lange Zubereitungen scrollen; Kopf und Button bleiben stehen.
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.m,
            GainerSpacing.m,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GainerGroupedSection(
                children: [
                  GainerTextFieldRow(
                    label: 'Portionen',
                    unit: '×',
                    controller: scale,
                    keyboardType: _decimalKeyboard,
                    onChanged: (_) => onChanged(),
                  ),
                ],
              ),
              if (meal.preparationNotes case final notes?) ...[
                const SizedBox(height: GainerSpacing.m),
                _preparationCard(notes),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
        child: GainerPillButton(
          label: _applyLabel,
          expand: true,
          isLoading: saving,
          onPressed: onApply,
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
    ],
  );

  /// Karte mit der vollen Zubereitung eines Gerichts, zum Kopieren auswählbar.
  Widget _preparationCard(String notes) => GainerGroupedSection(
    header: 'Zubereitung',
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.s,
        ),
        child: _SelectableNotes(
          notes,
          key: const ValueKey('nutrition-recipe-preparation-text'),
          style: GainerTypography.body.copyWith(
            color: GainerDesign.colorsOf(context).primaryText,
          ),
        ),
      ),
    ],
  );

  Future<void> _submitReusableMeal(
    BuildContext context,
    BuildContext sheetContext,
    String id,
    double? portion, {
    required void Function(String? error, bool saving) update,
  }) async {
    final vm = widget.viewModel;
    update(null, true);
    final added = await vm.addReusableMeal(
      id,
      vm.selectedMeal,
      portionScale: portion,
      feedback: NutritionAddFeedback(undoable: _addingMultiple),
    );
    if (!context.mounted) return;
    if (added) {
      Navigator.of(sheetContext).pop();
    } else {
      update(vm.failureMessage(), false);
    }
  }

  Future<T?> _chooseFromSheet<T>({
    required String title,
    required List<({String label, IconData icon, T value})> options,
  }) => showGainerActionSheet<T>(
    context: context,
    title: title,
    groups: [
      [
        for (final option in options)
          GainerSheetAction<T>(
            label: option.label,
            icon: option.icon,
            value: option.value,
          ),
      ],
    ],
  );

  Future<void> _addManual(
    FoodAddTarget target,
    ValueChanged<FoodComponentDraft> onDraft,
  ) async {
    final amount = _parse(_amount.text);
    final kcal = _parse(_kcal.text);
    if (amount == null || kcal == null) {
      widget.viewModel.reportInputError(
        'Menge und Kalorien müssen gültige Zahlen sein.',
        operation: NutritionErrorOperation.entry,
      );
      return;
    }
    switch (target) {
      case DayMealTarget():
        final saved = await widget.viewModel.addManualEntry(
          productName: _name.text,
          brand: _brand.text.trim().isEmpty ? null : _brand.text,
          amountGrams: amount,
          per100Grams: NutritionTotals(
            kilocalories: kcal,
            proteinGrams: _nullable(_protein.text),
            carbohydrateGrams: _nullable(_carbs.text),
            fatGrams: _nullable(_fat.text),
            saltGrams: _nullable(_salt.text),
            fiberGrams: _nullable(_fiber.text),
            caffeineMilligrams: _nullable(_caffeine.text),
          ),
          pieces: (
            grams: _nullable(_pieceGrams.text),
            count: _nullable(_pieceCount.text),
          ),
          feedback: NutritionAddFeedback(undoable: _addingMultiple),
        );
        if (!mounted) return;
        // Beim Schließen leert _resetEntrySheet; nur im Mehrfachmodus bleibt
        // das Sheet offen und braucht ein leeres Formular.
        if (saved && _addingMultiple) _clearManualFields();
        _closeAfterSave(saved);
      case MealDraftTarget():
        final accepted = _commitDraft(
          FoodComponentDraft(
            name: _name.text,
            brand: _brand.text.trim().isEmpty ? null : _brand.text,
            amountGrams: amount,
            per100Grams: NutritionTotals(
              kilocalories: kcal,
              proteinGrams: _nullable(_protein.text),
              carbohydrateGrams: _nullable(_carbs.text),
              fatGrams: _nullable(_fat.text),
              saltGrams: _nullable(_salt.text),
              fiberGrams: _nullable(_fiber.text),
              caffeineMilligrams: _nullable(_caffeine.text),
            ),
            source: null,
            pieceGrams: _nullable(_pieceGrams.text),
            pieceCount: _nullable(_pieceCount.text),
          ),
          onDraft,
        );
        if (accepted) _clearManualFields();
    }
  }

  /// Leert das Formular „Manuell“ für den nächsten Eintrag: alle Felder leer,
  /// Menge zurück auf 100.
  void _clearManualFields() {
    _manualForm++;
    for (final controller in [
      _name,
      _brand,
      _kcal,
      _protein,
      _carbs,
      _fat,
      _salt,
      _fiber,
      _caffeine,
      _pieceGrams,
      _pieceCount,
    ]) {
      controller.clear();
    }
    _amount.text = '100';
  }

  Future<void> _scanLabel() async {
    // Mit erteilter KI-Zustimmung geht es direkt zur Bildquelle.
    final vm = widget.viewModel;
    if (!await ensureAiConsent(context, vm.aiConsent) || !mounted) return;
    final useCamera = await _chooseCaptureSource();
    if (useCamera == null || !mounted) return;
    await vm.scanLabel(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: useCamera,
      renewConsent: _renewConsent(vm),
    );
    if (mounted && widget.viewModel.labelDraft != null) {
      await _reviewLabelDraft();
    }
  }

  Future<void> _reviewLabelDraft() async {
    final draft = widget.viewModel.labelDraft!;
    // Über dem Hinzufügen-Sheet, das auf dem Root-Navigator liegt. Die
    // Controller leben im State der Route; das Ergebnis kommt per `pop`.
    final accepted = await Navigator.of(context, rootNavigator: true)
        .push<_LabelResult>(
          CupertinoPageRoute<_LabelResult>(
            fullscreenDialog: true,
            builder: (context) => _Owned<_LabelControllers>(
              create: () => (
                name: TextEditingController(),
                amount: TextEditingController(text: '100'),
                recipeName: TextEditingController(),
                target: _LabelTargetDraft(),
              ),
              release: (c) {
                c.name.dispose();
                c.amount.dispose();
                c.recipeName.dispose();
              },
              builder: (context, c) => StatefulBuilder(
                builder: (context, setDialogState) => _labelDraftPage(
                  context,
                  setDialogState,
                  draft,
                  name: c.name,
                  amount: c.amount,
                  recipeName: c.recipeName,
                  target: c.target,
                ),
              ),
            ),
          ),
        );
    if (accepted != null && accepted.target == 'diary' && mounted) {
      await widget.viewModel.confirmLabelDraft(
        productName: accepted.name,
        amountGrams: accepted.amountGrams,
      );
    } else if (accepted != null && accepted.target == 'meal' && mounted) {
      await widget.viewModel.confirmLabelAsReusableMeal(
        productName: accepted.name,
        amountGrams: accepted.amountGrams,
        mealName: accepted.recipeName.trim().isEmpty
            ? accepted.name
            : accepted.recipeName,
      );
    } else {
      widget.viewModel.discardLabelDraft();
    }
  }

  Widget _labelDraftPage(
    BuildContext context,
    StateSetter setDialogState,
    NutritionLabelScanDraft draft, {
    required TextEditingController name,
    required TextEditingController amount,
    required TextEditingController recipeName,
    required _LabelTargetDraft target,
  }) {
    void refresh() => setDialogState(() {});
    return _FormPage(
      title: 'Vorschlag prüfen',
      closeKey: const ValueKey('nutrition-label-close'),
      closeLabel: 'Verwerfen',
      dirty: true,
      discardTitle: 'Vorschlag verwerfen?',
      discardMessage: 'Die erkannten Werte gehen verloren. Ein neuer Scan lädt das Bild erneut hoch.',
      onSave:
          draft.confirmedPer100Grams == null ||
              name.text.trim().isEmpty ||
              (_parse(amount.text) ?? 0) <= 0
          ? null
          : () => Navigator.pop<_LabelResult>(context, (
              target: target.value,
              name: name.text,
              amountGrams: _parse(amount.text) ?? 0,
              recipeName: recipeName.text,
            )),
      children: [
        // Kopf als Kennung; die erkannte Portion steht in der Fußnote.
        GainerGroupedSection(
          header: 'Erkannt',
          footer: _labelDraftFooter(draft.servingMassGrams),
          children: [
            GainerListRow(title: 'Gelesen', value: _labelBasis(draft.basis)),
            GainerListRow(
              title: 'Kalorien',
              value: _labelValue(draft.kilocalories, _fmtKcal, 'kcal'),
            ),
            GainerListRow(
              title: 'Protein',
              value: _labelValue(draft.proteinGrams, _fmtGrams, 'g'),
            ),
            GainerListRow(
              title: 'Kohlenhydrate',
              value: _labelValue(draft.carbohydrateGrams, _fmtGrams, 'g'),
            ),
            GainerListRow(
              title: 'Fett',
              value: _labelValue(draft.fatGrams, _fmtGrams, 'g'),
            ),
            GainerListRow(
              title: 'Ballaststoffe',
              value: _labelValue(draft.fiberGrams, _fmtGrams, 'g'),
            ),
            GainerListRow(
              title: 'Salz',
              value: _labelValue(draft.saltGrams, _fmtGrams, 'g'),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          children: [
            GainerTextFieldRow(
              label: 'Produktname',
              controller: name,
              onChanged: (_) => refresh(),
            ),
            GainerTextFieldRow(
              label: 'Menge',
              unit: 'g',
              controller: amount,
              keyboardType: _decimalKeyboard,
              onChanged: (_) => refresh(),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          children: [
            GainerListRow(
              title: 'Speicherziel',
              value: target.value == 'diary'
                  ? 'Tagebucheintrag'
                  : 'Gespeichertes Gericht',
              showChevron: true,
              onTap: () async {
                final choice = await _chooseTarget();
                if (choice != null) {
                  setDialogState(() => target.value = choice);
                }
              },
            ),
            if (target.value == 'meal')
              GainerTextFieldRow(
                label: 'Gerichtsname',
                placeholder: 'Optional',
                controller: recipeName,
              ),
          ],
        ),
      ],
    );
  }

  Future<String?> _chooseTarget() => _chooseFromSheet<String>(
    title: 'Speicherziel auswählen',
    options: const [
      (label: 'Tagebucheintrag', icon: CupertinoIcons.book, value: 'diary'),
      (
        label: 'Neues gespeichertes Gericht',
        icon: CupertinoIcons.square_stack_3d_up,
        value: 'meal',
      ),
    ],
  );

  Future<void> _captureMealEstimate() async {
    final vm = widget.viewModel;
    if (!await ensureAiConsent(context, vm.aiConsent) || !mounted) return;
    final useCamera = await _chooseCaptureSource();
    if (useCamera == null || !mounted) return;
    await vm.estimateMealFromImage(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: useCamera,
      renewConsent: _renewConsent(vm),
    );
  }

  Future<bool?> _chooseCaptureSource() => _chooseFromSheet<bool>(
    title: 'Bild auswählen',
    options: const [
      (
        label: 'Fotomediathek',
        icon: CupertinoIcons.photo_on_rectangle,
        value: false,
      ),
      (label: 'Kamera', icon: CupertinoIcons.camera, value: true),
    ],
  );

  /// Fragt erneut nach der KI-Zustimmung, wenn der Server sie vermisst.
  Future<bool> Function()? _renewConsent(NutritionViewModel vm) =>
      vm.aiConsent == null
      ? null
      : () async => mounted && await renewAiConsent(context, vm.aiConsent);
}

IconData _mealIcon(NutritionMeal meal) => switch (meal) {
  NutritionMeal.breakfast => CupertinoIcons.sunrise,
  NutritionMeal.lunch => CupertinoIcons.sun_max,
  NutritionMeal.dinner => CupertinoIcons.moon,
  NutritionMeal.snacks => CupertinoIcons.square_grid_2x2,
};

const _decimalKeyboard = TextInputType.numberWithOptions(decimal: true);
const _applyLabel = 'Übernehmen';

Widget _notice(BuildContext context, String text) {
  final colors = GainerDesign.colorsOf(context);
  return Container(
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: colors.elevatedSurface,
      borderRadius: BorderRadius.circular(GainerRadii.field),
    ),
    child: Text(
      text,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
    ),
  );
}

/// Fußnote der Etikett-Prüfung: Bezug der Werte und, falls erkannt, die
/// Portion („Werte pro 100 g · 30 g pro Portion.“).
String _labelDraftFooter(double? servingGrams) {
  final portion = servingGrams == null
      ? ''
      : ' · ${_fmtGrams(servingGrams)} g pro Portion';
  return 'Werte pro 100 g$portion. Der Scan allein speichert nichts.';
}

/// Felder eines Lebensmittels als zwei gruppierte Karten (Stammdaten und
/// Nährwerte pro 100 g). Gemeinsam genutzt von manueller Erfassung, Eintrags-
/// und Bestandteilbearbeitung.
/// Die Eingabefelder eines Lebensmittels.
typedef _FoodFields = ({
  TextEditingController name,
  TextEditingController brand,
  TextEditingController amount,
  TextEditingController kcal,
  TextEditingController protein,
  TextEditingController carbs,
  TextEditingController fat,
  TextEditingController salt,
  TextEditingController fiber,
  TextEditingController caffeine,
  TextEditingController pieceGrams,
  TextEditingController pieceCount,
});

List<Widget> _foodFormGroups(
  _FoodFields fields, {
  Key? nameKey,
  Key? brandKey,
  Key? amountKey,
  Key? kcalKey,
  Key? pieceKey,
  ValueChanged<String>? onChanged,
}) {
  final (
    :name,
    :brand,
    :amount,
    :kcal,
    :protein,
    :carbs,
    :fat,
    :salt,
    :fiber,
    :caffeine,
    :pieceGrams,
    :pieceCount,
  ) = fields;
  return [
    GainerGroupedSection(
      children: [
        GainerTextFieldRow(
          label: 'Name',
          placeholder: 'Lebensmittel',
          controller: name,
          fieldKey: nameKey,
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Marke',
          placeholder: 'Optional',
          controller: brand,
          fieldKey: brandKey,
          onChanged: onChanged,
        ),
        _AmountFieldRow(
          amount: amount,
          pieceGrams: pieceGrams,
          pieceCount: pieceCount,
          fieldKey: amountKey,
          onChanged: onChanged,
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.m),
    _PieceDisclosure(
      key: pieceKey,
      amount: amount,
      pieceGrams: pieceGrams,
      pieceCount: pieceCount,
      onChanged: onChanged,
    ),
    const SizedBox(height: GainerSpacing.m),
    GainerGroupedSection(
      header: 'Pro 100 g',
      children: [
        GainerTextFieldRow(
          label: 'Kalorien',
          unit: 'kcal',
          controller: kcal,
          keyboardType: _decimalKeyboard,
          fieldKey: kcalKey,
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Protein',
          unit: 'g',
          controller: protein,
          keyboardType: _decimalKeyboard,
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Kohlenhydrate',
          unit: 'g',
          controller: carbs,
          keyboardType: _decimalKeyboard,
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Fett',
          unit: 'g',
          controller: fat,
          keyboardType: _decimalKeyboard,
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Ballaststoffe',
          unit: 'g',
          controller: fiber,
          keyboardType: _decimalKeyboard,
          fieldKey: const ValueKey('nutrition-entry-fiber'),
          onChanged: onChanged,
        ),
        GainerTextFieldRow(
          label: 'Salz',
          unit: 'g',
          controller: salt,
          keyboardType: _decimalKeyboard,
          fieldKey: const ValueKey('nutrition-entry-salt'),
          onChanged: onChanged,
        ),
        _CaffeineFieldRow(controller: caffeine, onChanged: onChanged),
      ],
    ),
  ];
}

/// „Koffein (mg pro 100 g)“ unter Salz; meldet einen Wert außerhalb von 0
/// bis 100.000 mg direkt am Feld.
class _CaffeineFieldRow extends StatelessWidget {
  const _CaffeineFieldRow({required this.controller, this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final value = _nullable(controller.text);
      final invalid =
          controller.text.trim().isNotEmpty &&
          (value == null ||
              value < 0 ||
              value > NutritionTotals.maxCaffeineMilligramsPer100Grams);
      return GainerTextFieldRow(
        label: 'Koffein',
        unit: 'mg',
        controller: controller,
        keyboardType: _decimalKeyboard,
        fieldKey: const ValueKey('nutrition-entry-caffeine'),
        onChanged: onChanged,
        errorText: invalid ? caffeineLimitMessage : null,
      );
    },
  );
}

/// Setzt die Menge auf Anzahl × Gewicht pro Stück, sobald beides gültig ist.
void _syncPieceAmount(
  TextEditingController amount,
  TextEditingController pieceGrams,
  TextEditingController pieceCount,
) {
  final grams = _parse(pieceGrams.text);
  final count = _parse(pieceCount.text);
  if (grams == null || count == null || grams <= 0 || count <= 0) return;
  amount.text = _grams(gramsForPieces(count, grams));
}

/// Baut aus den Bearbeitungsfeldern einen (noch ungeprüften) Draft.
FoodComponentDraft _draftFrom(
  _IngredientControllers c, {
  NutritionSource? source,
}) => FoodComponentDraft(
  name: c.name.text,
  brand: c.brand.text.trim().isEmpty ? null : c.brand.text,
  amountGrams: _parse(c.amount.text) ?? 0,
  per100Grams: NutritionTotals(
    kilocalories: _parse(c.kcal.text) ?? 0,
    proteinGrams: _nullable(c.protein.text),
    carbohydrateGrams: _nullable(c.carbs.text),
    fatGrams: _nullable(c.fat.text),
    saltGrams: _nullable(c.salt.text),
    fiberGrams: _nullable(c.fiber.text),
    caffeineMilligrams: _nullable(c.caffeine.text),
  ),
  source: source,
  pieceGrams: _nullable(c.pieceGrams.text),
  pieceCount: _nullable(c.pieceCount.text),
);

/// Höhe des Hinzufügen-Sheets: 90 % des Bildschirms für Listen und
/// Formulare, beim Mengenschritt nur so hoch wie der Inhalt. Der Wechsel
/// gleitet, außer bei reduzierter Bewegung.
class _EntrySheetSize extends StatelessWidget {
  const _EntrySheetSize({required this.fitContent, required this.child});

  final bool fitContent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Abzüglich des Griffs, den der Sheet-Rahmen über den Inhalt setzt.
    final height = gainerSheetHeight(context, 0.9) - GainerSpacing.xs - 5;
    return GainerAnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      // Gleicher Baum in beiden Fällen, damit Felder ihren Zustand behalten.
      child: SizedBox(height: fitContent ? null : height, child: child),
    );
  }
}

/// Formularseite im Look der Sheets: X links, Titel, „Sichern“-Pille rechts
/// (aktiv, sobald [onSave] gesetzt ist). Das X schließt ohne Ergebnis.
class _FormPage extends StatelessWidget {
  const _FormPage({
    required this.title,
    required this.children,
    required this.onSave,
    this.error,
    this.closeKey,
    this.closeLabel = 'Schließen',
    this.dirty = false,
    this.saving = false,
    this.discardTitle = 'Änderungen verwerfen?',
    this.discardMessage = 'Deine Änderungen werden nicht gesichert.',
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;

  /// Ungesicherte Änderungen: Schließen fragt dann nach.
  final bool dirty;

  /// Das Sichern läuft; „Sichern“ zeigt den Ladezustand.
  final bool saving;
  final String discardTitle;
  final String discardMessage;

  Future<void> _close(BuildContext context) async {
    if (dirty) {
      final discard = await confirmGainerDelete(
        context,
        title: discardTitle,
        message: discardMessage,
        deleteLabel: 'Verwerfen',
      );
      if (!discard || !context.mounted) return;
    }
    Navigator.of(context).pop();
  }

  /// Meldung, wenn das Sichern scheiterte; die Seite bleibt dann offen.
  final String? error;
  final Key? closeKey;
  final String closeLabel;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    // Ungesicherte Änderungen gehen nicht durch eine Geste verloren.
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close(context);
    },
    child: CupertinoPageScaffold(
      backgroundColor: GainerDesign.colorsOf(context).background,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GainerSheetHeader(
                  title: title,
                  leading: GainerToolbarButton(
                    key: closeKey,
                    icon: CupertinoIcons.xmark,
                    semanticLabel: closeLabel,
                    onPressed: saving ? null : () => _close(context),
                  ),
                  trailing: GainerPillButton(
                    label: 'Sichern',
                    isLoading: saving,
                    onPressed: saving ? null : onSave,
                  ),
                ),
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      GainerSpacing.m,
                      GainerSpacing.m,
                      GainerSpacing.m,
                      GainerSpacing.l,
                    ),
                    children: [
                      if (error case final message?)
                        GainerErrorText(
                          message,
                          padding: const EdgeInsets.only(
                            bottom: GainerSpacing.s,
                          ),
                        ),
                      ...children,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Listenzeile mit Kontext-Sheet: hebt sich beim Drücken hervor, langes
/// Drücken gibt Haptik und ist für VoiceOver die Aktion „Optionen“.
class _ContextRow extends StatelessWidget {
  const _ContextRow({
    required this.child,
    required this.onTap,
    required this.onLongPress,
  });

  /// Zeile ohne eigenes `onTap`; Tippen läuft über [onTap].
  final GainerListRow child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => Semantics(
    // Eigener Knoten: Titel, Wert und die Aktion „Optionen“ gehören zur Zeile.
    container: true,
    child: GainerPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: child,
    ),
  );
}

/// Plus-Symbol am Zeilenende, das „Antippen übernimmt“ anzeigt.
class _AddGlyph extends StatelessWidget {
  const _AddGlyph();

  @override
  Widget build(BuildContext context) => Icon(
    CupertinoIcons.add_circled,
    // Wächst mit der Schrift wie ein SF Symbol im Text.
    size: 22 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5),
    color: GainerDesign.colorsOf(context).accent,
  );
}

/// Anordnung eines Mahlzeitkopfs, je nachdem, was nebeneinander passt.
enum _MealHeaderLayout {
  /// Name, Kalorien und Taste in einer Zeile ([GainerSectionHeader]).
  inline,

  /// Kalorien unter dem Namen, die Taste rechts daneben.
  valueBelow,

  /// Name allein in der ersten Zeile, darunter Kalorien und Taste.
  stacked,
}

/// Kopf einer Mahlzeit (R5 D.3, E #1, E #6): Name als Sans-Titel, rechts
/// die Kalorien in `meta` mit Ziffern fester Breite und ganz rechts die
/// optionale [action] („+“). Passen Name und Kalorien nicht neben die
/// Taste, rücken die Kalorien unter den Namen; passt auch der Name allein
/// nicht, stehen Kalorien und Taste in einer Zeile darunter. So bricht der
/// Name bei großer Schrift nicht mitten im Wort. Gemessen wird mit der
/// aktuellen Textgröße.
///
/// VoiceOver liest den Namen als Überschrift, Kalorien und Taste als eigene
/// Elemente.
class _MealHeader extends StatelessWidget {
  const _MealHeader({required this.title, required this.value, this.action});

  final String title;

  /// „380 kcal“.
  final String value;

  /// Werkzeugtaste ganz rechts (44 × 44).
  final Widget? action;

  static const _valueStyle = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        switch (_layoutFor(context, constraints.maxWidth)) {
          _MealHeaderLayout.inline => GainerSectionHeader(
            title: title,
            trailing: value,
            action: action,
          ),
          _MealHeaderLayout.valueBelow => _valueBelow(context),
          _MealHeaderLayout.stacked => _stacked(context),
        },
  );

  /// Wählt die Anordnung für die Breite [width] wie [GainerSectionHeader]:
  /// Der Wert nimmt dort höchstens die halbe Breite neben der Taste.
  _MealHeaderLayout _layoutFor(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final titleWidth = _width(title, GainerTypography.headline, scaler);
    final valueWidth = _width(
      value,
      GainerTypography.meta.merge(_valueStyle),
      scaler,
    );
    final keyWidth = action == null
        ? 0.0
        : GainerSizes.toolKey + GainerSpacing.xs;
    final beside = width - 2 * GainerSpacing.xxs - keyWidth;
    final inline =
        valueWidth <= beside / 2 &&
        titleWidth + GainerSpacing.xs + valueWidth <= beside;
    if (inline) return _MealHeaderLayout.inline;
    if (titleWidth <= beside) return _MealHeaderLayout.valueBelow;
    return _MealHeaderLayout.stacked;
  }

  static double _width(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Kalorien als eigener Knoten nach dem Titel, keine Überschrift (wie in
  /// [GainerSectionHeader]).
  Widget _value(BuildContext context) => Semantics(
    container: true,
    child: Text(
      value,
      style: GainerTypography.meta
          .merge(_valueStyle)
          .copyWith(color: GainerDesign.colorsOf(context).secondaryText),
    ),
  );

  /// Name und darunter die Kalorien, die Taste rechts mittig daneben.
  Widget _valueBelow(BuildContext context) {
    final end = action;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [GainerSectionTitle(title), _value(context)],
            ),
          ),
          if (end != null) ...[const SizedBox(width: GainerSpacing.xs), end],
        ],
      ),
    );
  }

  /// Name allein in der ersten Zeile, darunter Kalorien und Taste.
  Widget _stacked(BuildContext context) {
    final end = action;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSectionTitle(title),
          Row(
            children: [
              Expanded(child: _value(context)),
              if (end != null) ...[
                const SizedBox(width: GainerSpacing.xs),
                end,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// „+“ im Kopf einer Mahlzeit (R5 E #6): tonale Werkzeugtaste 44 × 44 mit
/// Radius 12, Feld `elevatedSurface`, Plus in Textfarbe, mit „Kontrast
/// erhöhen“ die Feldkontur. Keine Signalfläche: Die eine Signaltaste des
/// Tages bleibt das „+“ in der Leiste.
///
/// Tippen öffnet das Hinzufügen-Sheet mit dieser Mahlzeit; langes Drücken
/// bietet „Mehrere hinzufügen“, für VoiceOver als eigene Aktion. VoiceOver
/// liest „Zum Frühstück hinzufügen“.
class _MealAddKey extends StatelessWidget {
  const _MealAddKey({
    required this.semanticLabel,
    required this.onPressed,
    required this.onLongPress,
    super.key,
  });

  final String semanticLabel;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Eigener Knoten: Sonst fasst VoiceOver Titel, Kalorien und Taste zu
    // einer Überschrift zusammen, die zugleich Taste wäre.
    return Semantics(
      container: true,
      child: GainerPressable(
        onTap: onPressed,
        onLongPress: onLongPress,
        semanticLabel: semanticLabel,
        longPressLabel: _addSeveralLabel,
        effect: GainerPressEffect.press,
        fill: colors.elevatedSurface,
        border: Border.all(color: colors.fieldBorder),
        borderRadius: BorderRadius.circular(GainerRadii.toolKey),
        child: SizedBox.square(
          dimension: GainerSizes.toolKey,
          child: Icon(CupertinoIcons.add, size: 22, color: colors.accent),
        ),
      ),
    );
  }
}

/// Zeilenaktion „Hinzufügen“ am Ende einer Liste, etwa einer Mahlzeit in
/// der Tagesvorlage oder der Bestandteile eines Gerichts (Spec 3.4):
/// Aktionssymbol Plus im Rahmen, dahinter die Beschriftung in Geist 500 und
/// Textfarbe, leiser als die Einträge in 600 (R5 E #6).
class _AddRow extends StatelessWidget {
  const _AddRow({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = onPressed == null ? colors.disabledText : colors.accent;
    // Das Aktionssymbol steht im Text: Es wächst mit der Schrift und bleibt
    // bei großer Schrift vor dem ersten Wort, statt allein in einer Zeile.
    final text = Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: GainerSpacing.xs),
              child: GainerActionGlyph(CupertinoIcons.add, color: color),
            ),
          ),
          TextSpan(text: label),
        ],
      ),
      style: GainerTypography.body.copyWith(
        color: color,
        fontWeight: FontWeight.w500,
      ),
    );
    // Eigener Knoten, damit VoiceOver die Zeile nicht mit der Karte
    // zusammenfasst.
    return Semantics(
      container: true,
      child: GainerPressable(
        onTap: onPressed,
        semanticLabel: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GainerSpacing.m,
              vertical: GainerSpacing.xs,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: text,
            ),
          ),
        ),
      ),
    );
  }
}

/// „Wie gestern“, wenn [fromDate] der Vortag von [today] ist, sonst „Wie am
/// Montag“ (höchstens sechs Tage zurück, der Wochentag ist eindeutig).
String _previousTitle(String fromDate, String today) {
  if (fromDate == shiftLocalDate(today, -1)) return 'Wie gestern';
  final weekday = formatGermanLongDate(DateTime.parse(fromDate))
      .split(',')
      .first;
  return 'Wie am $weekday';
}

/// Mindestbreite der Zeile „Wie gestern“ für die Pille neben dem Text.
const _copyRowInlineWidth = 300.0;

/// Vorschlag in einer leeren Mahlzeit: dieselben Lebensmittel wie an einem
/// Vortag mit ihren Kalorien. Nur die Pille „Übernehmen“ trägt ein; die Zeile
/// selbst reagiert nicht, damit Scrollen oder ein Streiftipp nichts einträgt.
/// Bei großer Schrift steht die Pille unter dem Text.
class _CopyMealRow extends StatelessWidget {
  const _CopyMealRow({
    required this.title,
    required this.entries,
    required this.onCopy,
    super.key,
  });

  final String title;
  final List<NutritionEntry> entries;
  final ValueChanged<String>? onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final names = entries.map((entry) => entry.productName).join(', ');
    final kcal =
        '${_fmtKcal(entries.fold<double>(0, (sum, e) => sum + e.totals.kilocalories))} kcal';
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final subtitleStyle = GainerTypography.meta.copyWith(
      color: colors.secondaryText,
    );
    final texts = ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
          // Nur die Namen kürzen, die Kalorien bleiben immer lesbar; ist
          // daneben kein Platz, stehen sie in eigener Zeile.
          LayoutBuilder(
            builder: (context, constraints) {
              final namesText = Text(
                names,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: subtitleStyle,
              );
              final painter = TextPainter(
                text: TextSpan(text: ' · $kcal', style: subtitleStyle),
                textScaler: MediaQuery.textScalerOf(context),
                textDirection: TextDirection.ltr,
                maxLines: 1,
              )..layout();
              final kcalWidth = painter.width;
              painter.dispose();
              if (kcalWidth > constraints.maxWidth * 0.6) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    namesText,
                    Text(kcal, style: subtitleStyle),
                  ],
                );
              }
              return Row(
                children: [
                  Flexible(child: namesText),
                  Text(' · $kcal', style: subtitleStyle),
                ],
              );
            },
          ),
        ],
      ),
    );
    final pill = GainerPillButton(
      key: const ValueKey('nutrition-copy-meal'),
      label: _applyLabel,
      variant: GainerPillVariant.tonal,
      compact: true,
      onPressed: onCopy == null ? null : () => onCopy!(title),
    );
    final icon = Icon(
      CupertinoIcons.arrow_counterclockwise,
      size: 22,
      color: colors.accent,
    );
    // Gestrichelte Vorschlagskarte (Spec 9.4): Was hier steht, ist noch
    // nicht eingetragen; erst „Übernehmen“ macht Einträge daraus.
    return Semantics(
      container: true,
      label: '$title: $names, $kcal',
      child: CustomPaint(
        foregroundPainter: _DashedOutlinePainter(color: colors.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GainerSizes.minHit),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GainerSpacing.m,
              vertical: GainerSpacing.s,
            ),
            // Bei großer Schrift oder schmaler Karte steht die Taste unter
            // dem Text, damit Namen und Kalorien Platz behalten.
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  largeText || constraints.maxWidth < _copyRowInlineWidth
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        texts,
                        const SizedBox(height: GainerSpacing.xs),
                        pill,
                      ],
                    )
                  : Row(
                      children: [
                        ExcludeSemantics(child: icon),
                        const SizedBox(width: GainerSpacing.s),
                        Expanded(child: texts),
                        const SizedBox(width: GainerSpacing.xs),
                        pill,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gestrichelte 1-px-Kontur einer Vorschlagskarte: Strich 4, Lücke 3,
/// Radius 12 (Spec 9.4). Die Farbe ist `control` (≥ 3:1 zum Grund).
class _DashedOutlinePainter extends CustomPainter {
  const _DashedOutlinePainter({required this.color});

  final Color color;

  static const _dash = 4.0;
  static const _gap = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // Die Linie liegt innen an der Kante wie die 1-px-Kante eines Panels.
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          const Radius.circular(GainerRadii.panel),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += _dash + _gap) {
        canvas.drawPath(
          metric.extractPath(start, math.min(start + _dash, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutlinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Zustand und Rückrufe eines geöffneten Gericht-Editors.
class _RecipeEditorState {
  const _RecipeEditorState({
    required this.existing,
    required this.name,
    required this.description,
    required this.preparation,
    required this.portion,
    required this.components,
    required this.saveError,
    required this.saving,
    required this.onInvalid,
    required this.save,
  });

  final ReusableMeal? existing;
  final TextEditingController name;
  final TextEditingController description;
  final TextEditingController preparation;
  final TextEditingController portion;
  final List<ReusableMealComponent> components;
  final String? saveError;
  final bool saving;
  final ValueChanged<String> onInvalid;
  final Future<void> Function(ReusableMeal value) save;
}

class _EntryEditControllers {
  _EntryEditControllers(NutritionEntry entry)
    : name = TextEditingController(text: entry.productName),
      brand = TextEditingController(text: entry.brand ?? ''),
      amount = TextEditingController(text: _grams(entry.amountGrams)),
      kcal = TextEditingController(
        text: _grams(entry.per100Grams.kilocalories),
      ),
      protein = TextEditingController(
        text: _optionalGrams(entry.per100Grams.proteinGrams),
      ),
      carbs = TextEditingController(
        text: _optionalGrams(entry.per100Grams.carbohydrateGrams),
      ),
      fat = TextEditingController(
        text: _optionalGrams(entry.per100Grams.fatGrams),
      ),
      salt = TextEditingController(
        text: _optionalGrams(entry.per100Grams.saltGrams),
      ),
      fiber = TextEditingController(
        text: _optionalGrams(entry.per100Grams.fiberGrams),
      ),
      caffeine = TextEditingController(
        text: _optionalGrams(entry.per100Grams.caffeineMilligrams),
      ),
      pieceGrams = TextEditingController(
        text: _optionalGrams(entry.pieceGrams),
      ),
      pieceCount = TextEditingController(
        text: _optionalGrams(entry.pieceCount),
      ) {
    // Ausgangswerte sofort festhalten, nicht erst beim ersten Vergleich.
    _initial = [for (final controller in _all) controller.text];
  }

  final TextEditingController name;
  final TextEditingController brand;
  final TextEditingController amount;
  final TextEditingController kcal;
  final TextEditingController protein;
  final TextEditingController carbs;
  final TextEditingController fat;
  final TextEditingController salt;
  final TextEditingController fiber;
  final TextEditingController caffeine;
  final TextEditingController pieceGrams;
  final TextEditingController pieceCount;

  _FoodFields get fields => (
    name: name,
    brand: brand,
    amount: amount,
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    salt: salt,
    fiber: fiber,
    caffeine: caffeine,
    pieceGrams: pieceGrams,
    pieceCount: pieceCount,
  );

  List<TextEditingController> get _all => [
    name,
    brand,
    amount,
    kcal,
    protein,
    carbs,
    fat,
    salt,
    fiber,
    caffeine,
    pieceGrams,
    pieceCount,
  ];

  /// Texte beim Öffnen; [changed] vergleicht damit.
  late final List<String> _initial;

  /// Wurde ein Feld gegenüber dem Öffnen geändert?
  bool get changed {
    final all = _all;
    for (var i = 0; i < all.length; i++) {
      if (all[i].text != _initial[i]) return true;
    }
    return false;
  }

  void dispose() {
    for (final controller in _all) {
      controller.dispose();
    }
  }
}

/// Lokaler Entwurf einer Tagesvorlage im Editor.
class _TemplateDraft {
  _TemplateDraft(NutritionDayTemplate template)
    : name = TextEditingController(text: template.name),
      dayKind = template.dayKind,
      entries = [...template.entries],
      _original = template;

  final NutritionDayTemplate _original;
  final TextEditingController name;
  NutritionDayKind? dayKind;
  final List<NutritionEntry> entries;
  bool _entriesChanged = false;

  /// Meldung des letzten gescheiterten Sicherns.
  String? saveError;

  /// Das Sichern läuft; „Sichern“ ist dann gesperrt (kein Doppeltipp).
  bool saving = false;

  List<NutritionEntry> entriesOf(NutritionMeal meal) => [
    for (final entry in entries)
      if (entry.meal == meal) entry,
  ];

  double kilocaloriesOf(NutritionMeal meal) =>
      entriesOf(meal)
          .fold<double>(0, (sum, entry) => sum + entry.totals.kilocalories);

  /// Weicht der Entwurf von der gespeicherten Vorlage ab?
  bool get changed =>
      _entriesChanged ||
      name.text.trim() != _original.name ||
      dayKind != _original.dayKind;

  bool get canSave {
    final trimmed = name.text.trim();
    return changed &&
        trimmed.isNotEmpty &&
        trimmed.length <= NutritionDayTemplate.maxNameLength &&
        entries.isNotEmpty &&
        entries.length <= maxEntriesPerDay;
  }

  void add(NutritionEntry entry) {
    entries.add(entry);
    _entriesChanged = true;
  }

  void replace(NutritionEntry entry) {
    final index = entries.indexWhere((item) => item.entryId == entry.entryId);
    if (index < 0) return;
    entries[index] = entry;
    _entriesChanged = true;
  }

  void remove(String entryId) {
    entries.removeWhere((item) => item.entryId == entryId);
    _entriesChanged = true;
  }

  /// Verschiebt den Eintrag ans Ende der Mahlzeit [meal].
  void moveTo(String entryId, NutritionMeal meal) {
    final index = entries.indexWhere((item) => item.entryId == entryId);
    if (index < 0 || entries[index].meal == meal) return;
    final moved = entries.removeAt(index);
    entries.add(moved.copyWith(meal: meal, position: entriesOf(meal).length));
    _entriesChanged = true;
  }

  void dispose() => name.dispose();
}

typedef _RecipeControllers = ({
  TextEditingController name,
  TextEditingController description,
  TextEditingController preparation,
  TextEditingController portion,
});

typedef _LabelControllers = ({
  TextEditingController name,
  TextEditingController amount,
  TextEditingController recipeName,
  _LabelTargetDraft target,
});

typedef _LabelResult = ({
  String target,
  String name,
  double amountGrams,
  String recipeName,
});

class _LabelTargetDraft {
  String value = 'diary';
}

/// Hält Controller im State einer Route oder eines Sheets und gibt sie in
/// dessen `dispose` frei. Ein `finally` nach `push`/`showGainerSheet` liefe
/// vor dem Ende der Ausblend-Animation, in der die Felder noch im Baum liegen.
class _Owned<T> extends StatefulWidget {
  const _Owned({
    required this.create,
    required this.release,
    required this.builder,
  });

  final T Function() create;
  final void Function(T value) release;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<_Owned<T>> createState() => _OwnedState<T>();
}

class _OwnedState<T> extends State<_Owned<T>> {
  late final T _value = widget.create();

  @override
  void dispose() {
    widget.release(_value);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

/// Aktuelle Ziele im Bereich „Ziele“; Antippen öffnet den Editor, bei einem
/// berechneten Ziel die Zeile „Berechnet“ die Herleitung.
class _TargetsSummary extends StatelessWidget {
  const _TargetsSummary({
    required this.target,
    required this.onEdit,
    required this.onDerivation,
  });

  final NutritionTargetVersion? target;
  final VoidCallback onEdit;
  final ValueChanged<EnergyDerivationRecord> onDerivation;

  /// „Berechnet · Körperziel Aufbau“ samt Begründung; ohne lesbare Herleitung
  /// nur „Berechnet“, und Antippen öffnet den Editor.
  Widget _calculatedRow(NutritionTargetVersion current) {
    final record = EnergyDerivationRecord.tryParse(current.derivation);
    return GainerListRow(
      key: const ValueKey('nutrition-targets-calculated'),
      title: switch (record) {
        final value? =>
          'Berechnet · Körperziel ${EnergyLabels.bodyGoal(value.bodyGoal.kind)}',
        null => 'Berechnet',
      },
      subtitle: current.reason,
      leadingIcon: CupertinoIcons.function,
      showChevron: record != null,
      onTap: record == null ? onEdit : () => onDerivation(record),
    );
  }

  String _line(NutritionDayTarget value) =>
      '${_fmtKcal(value.kilocalories)} kcal · Protein ${_fmtKcal(value.proteinGrams)} g · Kohlenhydrate ${_fmtKcal(value.carbohydrateGrams)} g · Fett ${_fmtKcal(value.fatGrams)} g';

  @override
  Widget build(BuildContext context) {
    final current = target;
    return GainerGroupedSection(
      footer: current == null
          ? null
          : 'Änderungen gelten ab heute. Vergangene Tage behalten ihr Ziel.',
      children: current == null
          ? [
              GainerListRow(
                key: const ValueKey('nutrition-targets-set'),
                title: 'Ziele festlegen',
                leadingIcon: CupertinoIcons.add,
                isAction: true,
                onTap: onEdit,
              ),
            ]
          : _targetRows(current),
    );
  }

  List<Widget> _targetRows(NutritionTargetVersion current) => [
    if (current.isCalculated) _calculatedRow(current),
    GainerListRow(
      key: const ValueKey('nutrition-targets-training'),
      title: current.restDay == null ? 'Pro Tag' : 'Trainingstag',
      subtitle: _line(current.trainingDay),
      showChevron: true,
      onTap: onEdit,
    ),
    if (current.restDay case final rest?)
      GainerListRow(
        key: const ValueKey('nutrition-targets-rest'),
        title: 'Ruhetag',
        subtitle: _line(rest),
        showChevron: true,
        onTap: onEdit,
      ),
    GainerListRow(
      title: 'Ballaststoffe',
      value: '≥ ${_fmtGrams(current.effectiveFiberGrams)} g',
      onTap: onEdit,
    ),
    GainerListRow(
      title: 'Salz',
      value: '≤ ${_fmtGrams(current.effectiveSaltGrams)} g',
      onTap: onEdit,
    ),
  ];
}

/// Hinweis unter dem Panel Tagesziel in Graphit: ein eigenes Panel mit
/// Kennung, die Frage in `headline` und der Grund in `meta`, darunter die
/// Aktionen als tonale Taste bzw. Zeilenaktion. Kein Signal: Die Signale
/// des Tages bleiben „+“ und die Kalorienskala.
///
/// Mit [onOpen] ist der Textblock ein Verweis mit Chevron.
class _HintPanel extends StatelessWidget {
  const _HintPanel({
    required this.kennung,
    required this.question,
    required this.reason,
    required this.actions,
    this.panelKey,
    this.openKey,
    this.onOpen,
  });

  final String kennung;
  final String question;
  final String reason;
  final List<Widget> actions;
  final Key? panelKey;
  final Key? openKey;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
        ),
        const SizedBox(height: 2),
        Text(
          reason,
          style: GainerTypography.meta.copyWith(color: colors.secondaryText),
        ),
      ],
    );
    final open = onOpen;
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.panelGap),
      child: GainerCard(
        key: panelKey,
        header: GainerPanelHeader(kennung: kennung),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (open == null)
              texts
            else
              _HintLink(key: openKey, onTap: open, child: texts),
            const SizedBox(height: GainerSpacing.s),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// Textblock eines Hinweises als Verweis: Chevron in Steuerfarbe rechts,
/// gedrückt hervorgehoben.
class _HintLink extends StatelessWidget {
  const _HintLink({required this.onTap, required this.child, super.key});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GainerPressable(
    onTap: onTap,
    borderRadius: BorderRadius.circular(GainerRadii.field),
    child: Row(
      children: [
        Expanded(child: child),
        const SizedBox(width: GainerSpacing.xs),
        Icon(
          CupertinoIcons.chevron_forward,
          size: GainerDesign.glyph(context, 15),
          color: GainerDesign.colorsOf(context).control,
        ),
      ],
    ),
  );
}

/// „Für 14 Tage ausblenden“ als Zeilenaktion mit Aktionssymbol.
Widget _dismissHintAction(VoidCallback onDismiss) => GainerTextAction(
  key: const ValueKey('nutrition-recalculation-dismiss'),
  label: 'Für ${RecalculationHints.snoozeDays} Tage ausblenden',
  glyph: CupertinoIcons.eye_slash,
  onPressed: onDismiss,
);

/// Hinweis zur Neuberechnung unter dem Panel Tagesziel: Antippen des Texts
/// öffnet den Rechner, „Ausblenden“ schiebt ihn auf.
class _RecalculationHintSection extends StatelessWidget {
  const _RecalculationHintSection({
    required this.hint,
    required this.onOpen,
    required this.onDismiss,
  });

  final RecalculationHint hint;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => _HintPanel(
    kennung: 'Kalorienrechner',
    openKey: const ValueKey('nutrition-recalculation-hint'),
    question: EnergyLabels.recalculationQuestion,
    reason: EnergyLabels.recalculationReason(hint),
    onOpen: onOpen,
    actions: [_dismissHintAction(onDismiss)],
  );
}

/// Hinweis „Rate verfehlt“ unter dem Panel Tagesziel: Frage und Grund,
/// darunter die Änderung je Tag als Anzeige mit der tonalen Taste
/// „Anpassen“ (neue Zielphase ab heute) und „Ausblenden“.
class _RateMissHintSection extends StatelessWidget {
  const _RateMissHintSection({
    required this.hint,
    required this.onApply,
    required this.onDismiss,
  });

  final RateMissHint hint;
  final VoidCallback onApply;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => _HintPanel(
    kennung: 'Gewichtsverlauf',
    panelKey: const ValueKey('nutrition-rate-miss-hint'),
    question: RateMissHints.question(hint),
    reason: RateMissHints.reason(hint),
    actions: [
      _RateMissProposal(deltaKcal: hint.deltaKcal, onApply: onApply),
      const SizedBox(height: GainerSpacing.xs),
      _dismissHintAction(onDismiss),
    ],
  );
}

/// Vorschlag „+160 kcal je Tag ab heute“ als Anzeige, rechts daneben
/// „Anpassen“; reicht die Breite nicht, rückt die Taste darunter.
class _RateMissProposal extends StatelessWidget {
  const _RateMissProposal({required this.deltaKcal, required this.onApply});

  final int deltaKcal;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final signed = EnergyDerivationRecord.signedKcal(deltaKcal);
    final spoken = signed.replaceFirst('−', 'minus ');
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: GainerSpacing.m,
      runSpacing: GainerSpacing.s,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GainerReadout(
              key: const ValueKey('nutrition-rate-miss-delta'),
              value: signed,
              unit: 'kcal',
              size: GainerReadoutSize.m,
              semanticsLabel: '$spoken Kilokalorien je Tag ab heute',
            ),
            ExcludeSemantics(
              child: Text(
                'je Tag ab heute',
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
          ],
        ),
        GainerPillButton(
          key: const ValueKey('nutrition-rate-miss-apply'),
          label: 'Anpassen',
          variant: GainerPillVariant.tonal,
          compact: true,
          onPressed: onApply,
        ),
      ],
    );
  }
}

enum _EntryAction { move, remove }

/// Mahlzeit (R5 E #1, E #6): Kopf mit dem Namen als Sans-Titel, rechts die
/// Kalorien und die tonale Werkzeugtaste „+“ ([_MealAddKey]); darunter eine
/// gruppierte Karte mit einer Zeile je Eintrag. Wischen nach links löscht
/// nach Bestätigung, langes Drücken öffnet das Kontext-Sheet. Eine leere
/// Mahlzeit zeigt nur den Kopf, mit Vorschlag zusätzlich „Wie gestern“.
class _MealSection extends StatelessWidget {
  const _MealSection({
    super.key,
    required this.meal,
    required this.entries,
    required this.onAdd,
    required this.onAddMultiple,
    required this.onEdit,
    required this.onRemove,
    required this.onConfirmRemove,
    required this.onMoveTo,
    this.previous,
    this.today,
    this.onCopyPrevious,
  });
  final NutritionMeal meal;
  final List<NutritionEntry> entries;
  final VoidCallback onAdd;

  /// Dieselbe Mahlzeit an einem der Vortage; nur für heute gesetzt.
  final PreviousMeal? previous;

  /// Angezeigter Tag, für „Wie gestern“ oder „Wie am Montag“.
  final String? today;

  /// Übernimmt [previous] mit dem Titel der Zeile; null, solange gerade
  /// nichts gespeichert werden kann.
  final ValueChanged<String>? onCopyPrevious;

  /// Langes Drücken auf „+“ im Kopf.
  final VoidCallback onAddMultiple;
  final ValueChanged<NutritionEntry> onEdit;
  final Future<bool> Function(NutritionEntry entry) onRemove;
  final Future<bool> Function(NutritionEntry entry) onConfirmRemove;
  final Future<void> Function(
    List<NutritionEntry> ordered,
    List<String> orderedIds,
  )
  onMoveTo;

  @override
  Widget build(BuildContext context) {
    final ordered = [...entries]
      ..sort((a, b) => a.position.compareTo(b.position));
    final calories = entries.fold<double>(
      0,
      (sum, entry) => sum + entry.totals.kilocalories,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MealHeader(
          title: _mealName(meal),
          value: '${_fmtKcal(calories)} kcal',
          action: _MealAddKey(
            key: ValueKey('meal-add-${meal.name}'),
            semanticLabel: _addToMealLabel(meal),
            onPressed: onAdd,
            onLongPress: onAddMultiple,
          ),
        ),
        // Vorschlag einer leeren Mahlzeit als eigene, gestrichelte Karte: Er
        // ist noch kein Eintrag.
        if (entries.isEmpty && previous != null && today != null) ...[
          const SizedBox(height: GainerSpacing.xs),
          _CopyMealRow(
            key: ValueKey('meal-copy-${meal.name}'),
            title: _previousTitle(previous!.localDate, today!),
            entries: previous!.entries,
            onCopy: onCopyPrevious,
          ),
        ],
        if (ordered.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.xs),
          GainerGroupedSection(
            children: [
              for (final entry in ordered) _entryRow(context, ordered, entry),
            ],
          ),
        ],
      ],
    );
  }

  Widget _entryRow(
    BuildContext context,
    List<NutritionEntry> ordered,
    NutritionEntry entry,
  ) => GainerSwipeToDelete(
    dismissKey: ValueKey('nutrition-swipe-${entry.entryId}'),
    // Die Zeile verschwindet nur, wenn das Entfernen gelang.
    confirm: () async => await onConfirmRemove(entry) && await onRemove(entry),
    onDeleted: () {},
    child: _ContextRow(
      onTap: () => onEdit(entry),
      onLongPress: () => _showEntryActions(context, ordered, entry),
      child: _entryListRow(
        context,
        key: ValueKey('nutrition-entry-${entry.entryId}'),
        title: entry.productName,
        subtitle: _entryRowSubtitle(
          entry.amountGrams,
          entry.pieceCount,
          entry.brand,
          localTime: entry.localTime,
        ),
        kilocalories: entry.totals.kilocalories,
      ),
    ),
  );

  /// Kontext-Sheet eines Eintrags: Verschieben (ab zwei Einträgen) und Entfernen.
  Future<void> _showEntryActions(
    BuildContext context,
    List<NutritionEntry> ordered,
    NutritionEntry entry,
  ) async {
    final action = await showGainerActionSheet<_EntryAction>(
      context: context,
      title: entry.productName,
      groups: [
        if (ordered.length > 1)
          const [
            GainerSheetAction(
              label: 'Verschieben',
              icon: CupertinoIcons.arrow_up_arrow_down,
              value: _EntryAction.move,
            ),
          ],
        const [
          GainerSheetAction(
            label: 'Entfernen',
            icon: CupertinoIcons.trash,
            value: _EntryAction.remove,
            destructive: true,
          ),
        ],
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case _EntryAction.move:
        final ids = await showGainerSheet<List<String>>(
          context: context,
          builder: (_) => _ReorderSheet(
            title: 'Einträge anordnen',
            items: [
              for (final item in ordered)
                (id: item.entryId, title: item.productName),
            ],
          ),
        );
        if (ids != null) await onMoveTo(ordered, ids);
      case _EntryAction.remove:
        if (await onConfirmRemove(entry)) await onRemove(entry);
      case null:
    }
  }
}

/// Sheet zum Umordnen einer Liste mit Ziehgriffen. Liefert die IDs in neuer
/// Reihenfolge, bei Schließen `null`.
class _ReorderSheet extends StatefulWidget {
  const _ReorderSheet({required this.title, required this.items});

  final String title;
  final List<({String id, String title})> items;

  @override
  State<_ReorderSheet> createState() => _ReorderSheetState();
}

class _ReorderSheetState extends State<_ReorderSheet> {
  late final List<({String id, String title})> _items = [...widget.items];

  void _move(int oldIndex, int newIndex) {
    setState(() => _items.insert(newIndex, _items.removeAt(oldIndex)));
  }

  @override
  Widget build(BuildContext context) {
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.6;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(
          title: widget.title,
          trailing: GainerPillButton(
            label: 'Fertig',
            onPressed: () =>
                Navigator.of(context).pop([for (final item in _items) item.id]),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxListHeight),
          child: CustomScrollView(
            shrinkWrap: true,
            slivers: [
              SliverReorderableList(
                itemCount: _items.length,
                onReorderItem: _move,
                itemBuilder: (context, index) =>
                    _row(context, _items[index], index),
              ),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.m),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    ({String id, String title}) item,
    int index,
  ) {
    final colors = GainerDesign.colorsOf(context);
    final last = _items.length - 1;
    // Ziehen erreicht VoiceOver nicht; die Zeile bietet deshalb „Nach oben“
    // und „Nach unten“ als Aktionen.
    return Padding(
      key: ValueKey(item.id),
      padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
      child: Semantics(
        container: true,
        label: '${item.title}, Position ${index + 1} von ${_items.length}',
        excludeSemantics: true,
        customSemanticsActions: {
          if (index > 0)
            const CustomSemanticsAction(label: 'Nach oben'): () {
              GainerHaptics.selection();
              _move(index, index - 1);
            },
          if (index < last)
            const CustomSemanticsAction(label: 'Nach unten'): () {
              GainerHaptics.selection();
              _move(index, index + 1);
            },
        },
        child: GainerCard(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.xxs,
            GainerSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GainerTypography.cardTitle.copyWith(
                    color: colors.primaryText,
                  ),
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                // Griff mit 44 × 44 pt Trefferfläche.
                child: SizedBox.square(
                  key: ValueKey('reorder-handle-${item.id}'),
                  dimension: GainerPressFeedback.minTouchTarget,
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    size: 22,
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ReusableMealAction { add, edit, archive }

/// Kontext-Sheet eines gespeicherten Gerichts: Übernehmen (mit Portion),
/// Bearbeiten und Archivieren; im Hinzufügen-Sheet wie in der Bibliothek.
Future<_ReusableMealAction?> _chooseReusableMealAction(
  BuildContext context,
  ReusableMeal meal,
) => showGainerActionSheet<_ReusableMealAction>(
  context: context,
  title: meal.name,
  groups: const [
    [
      GainerSheetAction(
        label: _applyLabel,
        icon: CupertinoIcons.plus_square,
        value: _ReusableMealAction.add,
      ),
      GainerSheetAction(
        label: 'Bearbeiten',
        icon: CupertinoIcons.pencil,
        value: _ReusableMealAction.edit,
      ),
    ],
    [
      GainerSheetAction(
        label: 'Archivieren',
        icon: CupertinoIcons.archivebox,
        value: _ReusableMealAction.archive,
        destructive: true,
      ),
    ],
  ],
);

String _reusableMealSummary(ReusableMeal meal) =>
    '${meal.components.length} Bestandteile · Portion ${_fmtGrams(meal.standardPortion)}×';

/// „1 Portion“, „1,5 Portionen“: Menge eines gespeicherten Gerichts.
String _portionLabel(double portion) =>
    '${_fmtGrams(portion)} ${portion == 1 ? 'Portion' : 'Portionen'}';

/// Aktives gespeichertes Gericht in der „Bibliothek“. Antippen
/// öffnet die Bearbeitung, langes Drücken das Kontext-Sheet mit Übernehmen,
/// Bearbeiten und Archivieren.
/// Auswählbarer Text ohne Material-Widgets (Kopieren über das iOS-Menü).
class _SelectableNotes extends StatefulWidget {
  const _SelectableNotes(this.text, {required this.style, super.key});

  final String text;
  final TextStyle style;

  @override
  State<_SelectableNotes> createState() => _SelectableNotesState();
}

class _SelectableNotesState extends State<_SelectableNotes> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectableRegion(
    focusNode: _focus,
    selectionControls: cupertinoTextSelectionHandleControls,
    child: Text(widget.text, style: widget.style),
  );
}

class _ReusableMealRow extends StatelessWidget {
  const _ReusableMealRow({
    required this.meal,
    required this.onAdd,
    required this.onEdit,
    required this.onArchive,
  });

  final ReusableMeal meal;
  final VoidCallback onAdd;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) => _ContextRow(
    onTap: onEdit,
    onLongPress: () => _showActions(context),
    child: GainerListRow(
      key: ValueKey('reusable-meal-${meal.name}'),
      title: meal.name,
      subtitle: _reusableMealSummary(meal),
      prominent: true,
      trailing: meal.preparationNotes == null
          ? null
          : Semantics(
              label: 'Mit Zubereitung',
              child: ExcludeSemantics(
                child: Icon(
                  CupertinoIcons.doc_text,
                  size: 18,
                  color: GainerDesign.colorsOf(context).secondaryText,
                ),
              ),
            ),
      showChevron: true,
    ),
  );

  Future<void> _showActions(BuildContext context) async {
    final action = await _chooseReusableMealAction(context, meal);
    if (!context.mounted) return;
    switch (action) {
      case _ReusableMealAction.add:
        onAdd();
      case _ReusableMealAction.edit:
        onEdit();
      case _ReusableMealAction.archive:
        onArchive();
      case null:
    }
  }
}

class _IngredientControllers {
  _IngredientControllers()
    : componentId = null,
      source = null,
      name = TextEditingController(),
      brand = TextEditingController(),
      amount = TextEditingController(text: '100'),
      kcal = TextEditingController(),
      protein = TextEditingController(),
      carbs = TextEditingController(),
      fat = TextEditingController(),
      salt = TextEditingController(),
      fiber = TextEditingController(),
      caffeine = TextEditingController(),
      pieceGrams = TextEditingController(),
      pieceCount = TextEditingController();

  _IngredientControllers.fromComponent(ReusableMealComponent component)
    : componentId = component.componentId,
      source = component.source,
      name = TextEditingController(text: component.name),
      brand = TextEditingController(text: component.brand ?? ''),
      amount = TextEditingController(text: _grams(component.amountGrams)),
      kcal = TextEditingController(
        text: _grams(component.per100Grams.kilocalories),
      ),
      protein = TextEditingController(
        text: _optionalGrams(component.per100Grams.proteinGrams),
      ),
      carbs = TextEditingController(
        text: _optionalGrams(component.per100Grams.carbohydrateGrams),
      ),
      fat = TextEditingController(
        text: _optionalGrams(component.per100Grams.fatGrams),
      ),
      salt = TextEditingController(
        text: _optionalGrams(component.per100Grams.saltGrams),
      ),
      fiber = TextEditingController(
        text: _optionalGrams(component.per100Grams.fiberGrams),
      ),
      caffeine = TextEditingController(
        text: _optionalGrams(component.per100Grams.caffeineMilligrams),
      ),
      pieceGrams = TextEditingController(
        text: _optionalGrams(component.pieceGrams),
      ),
      pieceCount = TextEditingController(
        text: _optionalGrams(component.pieceCount),
      );

  final String? componentId;
  final NutritionSource? source;
  final TextEditingController name;
  final TextEditingController brand;
  final TextEditingController amount;
  final TextEditingController kcal;
  final TextEditingController protein;
  final TextEditingController carbs;
  final TextEditingController fat;
  final TextEditingController salt;
  final TextEditingController fiber;
  final TextEditingController caffeine;
  final TextEditingController pieceGrams;
  final TextEditingController pieceCount;

  _FoodFields get fields => (
    name: name,
    brand: brand,
    amount: amount,
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    salt: salt,
    fiber: fiber,
    caffeine: caffeine,
    pieceGrams: pieceGrams,
    pieceCount: pieceCount,
  );

  void dispose() {
    name.dispose();
    brand.dispose();
    amount.dispose();
    kcal.dispose();
    protein.dispose();
    carbs.dispose();
    fat.dispose();
    salt.dispose();
    fiber.dispose();
    caffeine.dispose();
    pieceGrams.dispose();
    pieceCount.dispose();
  }
}

String _mealName(NutritionMeal meal) => switch (meal) {
  NutritionMeal.breakfast => 'Frühstück',
  NutritionMeal.lunch => 'Mittagessen',
  NutritionMeal.dinner => 'Abendessen',
  NutritionMeal.snacks => 'Snacks',
};
double? _parse(String input) => parseNutritionInput(input);
double? _nullable(String input) => input.trim().isEmpty ? null : _parse(input);
String _grams(double value) => plainNumberInput(value);

/// Anzeige-Format: deutsches Komma, Tausenderpunkt, keine Nullen am Ende.
/// „4 Stück · 200 g“, wenn in Stück erfasst, sonst „200 g“.
String _amountLabel(double amountGrams, double? pieceCount) =>
    pieceCount == null
    ? '${_fmtGrams(amountGrams)} g'
    : '${_formatNumber(pieceCount, decimals: 2)} Stück · ${_fmtGrams(amountGrams)} g';

/// Untertitel einer Tagebuchzeile: Menge, danach die Marke.
String _entrySubtitle(double amountGrams, double? pieceCount, String? brand) =>
    [_amountLabel(amountGrams, pieceCount), ?brand].join(' · ');

String _formatNumber(double value, {int decimals = 0}) =>
    formatNutritionNumber(value, decimals: decimals);

/// Kilokalorien als ganze Zahl, z. B. `1.240`.
String _fmtKcal(double value) => _formatNumber(value);

/// Gramm mit höchstens einer Nachkommastelle, z. B. `12,5`.
String _fmtGrams(double value) => _formatNumber(value, decimals: 1);

const _labelBasisNames = {
  'Per100Grams': 'pro 100 g',
  'Per100Milliliters': 'pro 100 ml (1 ml ≈ 1 g)',
  'PerServing': 'pro Portion',
};

String _labelBasis(String basis) => _labelBasisNames[basis] ?? basis;

String _labelValue(
  NutritionLabelFieldDraft field,
  String Function(double) format,
  String unit,
) {
  final value = field.per100Grams;
  if (value != null) return '${format(value)} $unit';
  return field.status == 'Implausible' ? 'unplausibel' : _notRecognizedLabel;
}

/// „zum Frühstück“, „zu den Snacks“ usw.: Ziel eines Eintrags.
String _toMealPhrase(NutritionMeal meal) => switch (meal) {
  NutritionMeal.breakfast => 'zum Frühstück',
  NutritionMeal.lunch => 'zum Mittagessen',
  NutritionMeal.dinner => 'zum Abendessen',
  NutritionMeal.snacks => 'zu den Snacks',
};

/// „Zum Frühstück hinzufügen“ usw. für den Mengenschritt.
String _addToMealLabel(NutritionMeal meal) {
  final phrase = _toMealPhrase(meal);
  return '${phrase[0].toUpperCase()}${phrase.substring(1)} hinzufügen';
}

String _mealShortName(NutritionMeal meal) => switch (meal) {
  NutritionMeal.breakfast => 'Frühstück',
  NutritionMeal.lunch => 'Mittag',
  NutritionMeal.dinner => 'Abend',
  NutritionMeal.snacks => 'Snacks',
};
String _optionalGrams(double? value) => value == null ? '' : _grams(value);
String _dateString(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Beschreibung der Mahlzeit mit Foto- und Diktat-Button im selben Feld.
class _MealDescriptionInput extends StatelessWidget {
  const _MealDescriptionInput({
    required this.controller,
    required this.dictation,
    required this.dictationEnabled,
  });

  final TextEditingController controller;
  final MealDictationController? dictation;
  final bool dictationEnabled;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final dictation = this.dictation;
    final listening = dictation?.isListening ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.xs,
        GainerSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CupertinoTextField.borderless(
            key: const ValueKey('nutrition-estimate-text'),
            controller: controller,
            placeholder: 'Was hast du gegessen? z. B. Haferflocken mit Banane',
            minLines: 3,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            padding: const EdgeInsets.only(
              top: GainerSpacing.xs,
              right: GainerSpacing.xs,
            ),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
            placeholderStyle: GainerTypography.body.copyWith(
              color: colors.placeholderText,
            ),
          ),
          if (dictation != null)
            Align(
              alignment: Alignment.centerRight,
              child: _ToolKey(
                key: const ValueKey('nutrition-dictation'),
                icon: listening
                    ? CupertinoIcons.stop_fill
                    : CupertinoIcons.mic_fill,
                semanticLabel: listening ? 'Diktat beenden' : 'Diktieren',
                // Ein laufendes Diktat ist Laufendes, keine Hauptaktion.
                tone: listening ? _ToolKeyTone.running : _ToolKeyTone.tonal,
                onPressed: dictation.isStarting || !dictationEnabled
                    ? null
                    : dictation.toggle,
              ),
            )
          else
            const SizedBox(height: GainerSpacing.xs),
        ],
      ),
    );
  }
}

/// Fläche einer Werkzeugtaste im Essen (Spec 3.4, 9.4).
enum _ToolKeyTone {
  /// Feld mit Symbol in Textfarbe, etwa „+“ in „Zuletzt verwendet“.
  tonal,

  /// Signalfläche mit Tinten-Symbol: „+“ im Kopf, die eine Hauptaktion.
  signal,

  /// Signalfläche für das, was gerade läuft, etwa ein laufendes Diktat.
  running,
}

/// Werkzeugtaste 44 × 44 mit Radius 12 statt eines runden Knopfs.
///
/// - [_ToolKeyTone.tonal]: Feld (`elevatedSurface`), Symbol in `accent`, mit
///   „Kontrast erhöhen“ die Feldkontur.
/// - [_ToolKeyTone.signal] und [_ToolKeyTone.running]: Signal mit Symbol in
///   `onSignal` und 1-px-Kontur in `signalEdge` (hell und HC sichtbar). Die
///   Fläche zählt im Signal-Budget.
///
/// Gedrückt geht die Fläche 8 % zum Druckschatten und rückt 1 pt nach unten.
/// Deaktiviert bleibt nur das Feld mit blassem Symbol, nie Signal.
class _ToolKey extends StatelessWidget {
  const _ToolKey({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tone = _ToolKeyTone.tonal,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final _ToolKeyTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null;
    final signal = enabled && tone != _ToolKeyTone.tonal;
    final Color foreground;
    if (!enabled) {
      foreground = colors.disabledText;
    } else if (signal) {
      foreground = colors.onSignal;
    } else {
      foreground = colors.accent;
    }
    final radius = BorderRadius.circular(GainerRadii.toolKey);
    final key = Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onPressed,
      child: GainerKeyPress(
        enabled: enabled,
        builder: (context, pressed, _) => CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(GainerSizes.minHit),
          pressedOpacity: null,
          onPressed: onPressed,
          child: GainerKeyFace(
            pressed: pressed,
            fill: signal ? colors.signal : colors.elevatedSurface,
            border: Border.all(
              color: signal ? colors.signalEdge : colors.fieldBorder,
            ),
            borderRadius: radius,
            child: SizedBox.square(
              dimension: GainerSizes.toolKey,
              child: Icon(icon, size: 22, color: foreground),
            ),
          ),
        ),
      ),
    );
    if (!signal) return key;
    return GainerSignalSurface(
      kind: tone == _ToolKeyTone.running
          ? GainerSignalKind.running
          : GainerSignalKind.key,
      child: key,
    );
  }
}

/// „Anzahl“ mit Minus/Plus und Eingabefeld; ganze Schritte, Eingabe auch
/// halb („0,5“). Leer bedeutet: keine Stückangabe.
class _PieceCountRow extends StatelessWidget {
  const _PieceCountRow({required this.controller, this.onChanged, super.key});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  void _step(double delta) {
    final current = _parse(controller.text) ?? 0;
    final next = current + delta;
    final double value;
    if (next >= 1) {
      value = next;
    } else {
      value = delta > 0 ? 1.0 : 0.5;
    }
    if (delta < 0 && current <= 0.5) {
      controller.clear();
    } else {
      controller.text = _formatNumber(value, decimals: 2);
    }
    onChanged?.call(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.body.copyWith(color: colors.primaryText);
    // Bei großer Schrift steht die Beschriftung über den Knöpfen; das Feld
    // mit Zahl und Einheit braucht dann die Breite.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final stacked = scale > 1.2;
    final label = Text('Anzahl', style: style);
    // Die Einheit steht im Feld zwischen den Knöpfen, nicht daneben.
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ToolKey(
          key: const ValueKey('piece-minus'),
          icon: CupertinoIcons.minus,
          semanticLabel: 'Ein Stück weniger',
          onPressed: () => _step(-1),
        ),
        SizedBox(
          width: 56 + 36 * scale,
          // Das Feld zeigt nur „–“; VoiceOver liest die Beschriftung mit.
          child: MergeSemantics(
            child: Semantics(
              label: 'Anzahl in Stück',
              child: CupertinoTextField.borderless(
                key: const ValueKey('piece-count-field'),
                controller: controller,
                textAlign: TextAlign.end,
                placeholder: '–',
                keyboardType: _decimalKeyboard,
                onChanged: onChanged,
                style: style,
                placeholderStyle: style.copyWith(color: colors.placeholderText),
                padding: const EdgeInsets.symmetric(vertical: 6),
                suffix: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: GainerSpacing.xxs,
                      right: GainerSpacing.xs,
                    ),
                    child: Text(
                      'Stk',
                      style: style.copyWith(color: colors.secondaryText),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _ToolKey(
          key: const ValueKey('piece-plus'),
          icon: CupertinoIcons.plus,
          semanticLabel: 'Ein Stück mehr',
          onPressed: () => _step(1),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.xxs,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, controls],
            )
          : Row(
              children: [
                Expanded(child: label),
                controls,
              ],
            ),
    );
  }
}

/// Seite im Hinzufügen-Sheet und die Seite, von der aus ein Lebensmittel
/// gewählt wurde; „Zurück“ im Mengenschritt führt dorthin mit Suche und
/// Treffern.
class _EntryNavigation {
  _NutritionEntryMode mode = _NutritionEntryMode.choices;
  _NutritionEntryMode pickedFrom = _NutritionEntryMode.choices;
}

/// Rückrufe, die die Seiten des Hinzufügen-Sheets gemeinsam nutzen.
class _EntryActions {
  const _EntryActions({
    required this.onSelectMode,
    required this.onPick,
    required this.onQuickAdd,
    required this.onMultiple,
    required this.onUnitChanged,
    required this.onTimeChanged,
  });

  /// Wechselt zu einer anderen Seite des Sheets.
  final ValueChanged<_NutritionEntryMode> onSelectMode;

  /// Öffnet den Mengenschritt für ein gewähltes Lebensmittel.
  final ValueChanged<_FoodChoice> onPick;

  /// „+“ in „Zuletzt verwendet“; nur für Tagesmahlzeiten.
  final ValueChanged<_FoodChoice>? onQuickAdd;

  /// Schalter „Mehrere hinzufügen“; nur für Tagesmahlzeiten.
  final ValueChanged<bool>? onMultiple;

  /// Wechselt die Mengeneinheit zwischen Gramm und Stück.
  final ValueChanged<bool> onUnitChanged;

  /// Setzt die Uhrzeit des neuen Eintrags im Mengenschritt.
  final ValueChanged<NutritionTime> onTimeChanged;
}
