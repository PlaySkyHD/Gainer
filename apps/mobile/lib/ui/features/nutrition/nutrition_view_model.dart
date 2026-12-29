import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/nutrition/api_nutrition_online_provider.dart'
    show NutritionOnlineException;
import '../../../data/repositories/nutrition/nutrition_preferences.dart';
import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../../../data/repositories/sync/local_sync_store.dart'
    show LocalResourceChangedException;
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/nutrition_averages.dart'
    show shiftLocalDate;
import '../../../domain/models/nutrition/recalculation_hint.dart';
import 'energy_calculator_view_model.dart';
import 'nutrition_targets_editor.dart' show NutritionHealthAccess;

class NutritionViewModel extends ChangeNotifier {
  NutritionViewModel({
    required this.repository,
    required this.localDate,
    this.dictation,
    this.energyCalculator,
    this.aiConsent,
    this.personalData,
    this.healthAccess,
  }) : _today = localDateOf(repository.clock()) {
    if (!isValidLocalDate(localDate)) {
      throw ArgumentError.value(localDate, 'localDate');
    }
    repository.preferences.values.addListener(_notify);
    if (personalData case final data?) {
      data.state.addListener(_notify);
      unawaited(data.ready);
    }
  }

  /// Persönliche Daten mit den Koffein-Einstellungen; ohne gelten die
  /// Standardwerte.
  final PersonalData? personalData;

  /// Apple-Health-Freigabe für den Aktivitätsausgleich; ohne (kein Health
  /// auf dem Gerät) lässt er sich nicht einschalten.
  final NutritionHealthAccess? healthAccess;

  /// Umliegende Tage des angezeigten Tags für die Koffeinkurve: sieben
  /// Vortage (Rechenfenster) und der Folgetag (Schlafenszeit nach
  /// Mitternacht). Leer, solange sie nicht gelesen sind; [caffeineDaysFor]
  /// nennt den Tag, zu dem sie gehören.
  List<NutritionDay> caffeineDays = const [];

  /// Angezeigter Tag, zu dem [caffeineDays] gelesen wurden.
  String? caffeineDaysFor;

  /// Wirksame Koffein-Einstellungen aus dem Profil.
  CaffeineSettings get caffeineSettings =>
      personalData?.state.value.values.caffeine.effective ??
      const CaffeineSettings();

  /// Koffein des angezeigten Tags mit 7-Tage-Fenster und Tageslinie (bis
  /// heute ohne weiteres Koffein, künftig mit Geplantem); null ohne
  /// Tagesstand.
  CaffeineCurve? get caffeineCurve {
    final day = snapshot?.day;
    if (day == null) return null;
    final around = caffeineDaysFor == day.localDate
        ? caffeineDays.where((item) => item.localDate != day.localDate)
        : const <NutritionDay>[];
    return CaffeineTimeline.fromDays(
      days: [...around, day],
      settings: caffeineSettings,
      now: repository.clock(),
    ).day(day.localDate);
  }

  /// Der angezeigte Tag liegt vor dem heutigen Kalendertag; das Sheet
  /// spricht dann „rechnerisch“ statt „voraussichtlich“.
  bool get caffeineDayIsPast {
    final day = snapshot?.day;
    if (day == null) return false;
    return day.localDate.compareTo(localDateOf(repository.clock())) < 0;
  }

  final NutritionRepository repository;

  /// Bedarfsrechner für „Aus Körperziel neu berechnen“ und die Herleitung;
  /// ohne ihn entfallen beide.
  final EnergyCalculatorFeature? energyCalculator;

  /// Zustimmung zur KI-Auswertung; der Screen fragt vor Schätzung und
  /// Etikett danach. Ohne Wert fragt die App nicht.
  final AiConsentRepository? aiConsent;

  /// Gerätelokale Einstellungen (Wasser erfassen, Tagesziel).
  NutritionPreferenceValues get preferences =>
      repository.preferences.values.value;

  /// Getrunkenes Wasser des angezeigten Tages in ml.
  int get waterMl => snapshot?.waterMl ?? 0;

  /// Diktat für die Mahlzeiten-Schätzung; ohne Plattform kein Diktat-Button.
  final DictationPlatform? dictation;
  String localDate;
  NutritionMeal selectedMeal = NutritionMeal.breakfast;
  NutritionSnapshot? snapshot;
  NutritionLabelScanDraft? labelDraft;
  MealEstimateDraft? mealEstimateDraft;
  List<NutritionFood> searchResults = const [];

  /// Treffer aus dem lokalen Katalog (BLS), schon beim Tippen.
  List<NutritionFood> localResults = const [];
  bool localResultsPartial = false;

  /// Eingabe, zu der [searchResults] gehören; null ohne Online-Suche.
  String? onlineSearchQuery;

  /// Quelle, auf die die Trefferliste beschränkt ist.
  FoodSourceFilter searchSource = FoodSourceFilter.all;
  int _localSearchGeneration = 0;
  NutritionFood? barcodeFood;

  /// Der letzte Scan fand kein Produkt; die Barcode-Seite bietet dann
  /// „Erneut scannen“, „Als eigenes Lebensmittel anlegen“ und „Manuell
  /// erfassen“ an.
  bool barcodeMissed = false;

  /// [barcodeMissed] ohne Verbindung: Gesucht wurde nur unter den
  /// gespeicherten Lebensmitteln.
  bool barcodeMissedOffline = false;

  /// Gespeichertes Lebensmittel zum letzten Scan; es geht vor Open Food
  /// Facts und braucht kein Netz.
  StoredSavedFood? barcodeSavedFood;

  /// Zuletzt gescannter Barcode; füllt „Als eigenes Lebensmittel anlegen“
  /// vor.
  String? scannedBarcode;

  /// Abweisung des letzten Speicherns oder Wiederherstellens eines
  /// gespeicherten Lebensmittels (vergebener Barcode, Höchstzahl); die
  /// Meldung steht zusätzlich in [errorMessage].
  SavedFoodRejectedException? savedFoodRejection;

  /// Tag oder Suche/Schätzung laden gerade.
  bool get isLoading => _dayLoading || _reading;
  bool isSaving = false;
  bool isOnlineOperation = false;

  /// Wechselt der Tag gerade? Währenddessen würde ein Speichern auf dem alten
  /// Tag landen.
  bool _dayLoading = false;

  /// Läuft eine Suche, Schätzung oder Aufnahme? Sie blockiert kein Speichern.
  bool _reading = false;

  /// Zählt Suche, Schätzung und Aufnahme. Ein aufgegebener Vorgang gehört
  /// nicht mehr zum aktuellen Stand und ändert nichts mehr.
  int _readGeneration = 0;

  /// Wartet der laufende Vorgang noch auf Kamera, Mediathek oder Scanner?
  bool _capturing = false;

  bool _cameraOpen = false;

  /// Liegt die Kamera oder der Barcode-Scanner über der App? Was dort berührt
  /// wird, darf hier nichts auslösen (#1355). Die Mediathek zählt nicht: Sie
  /// ist schon zu, während iOS das Foto noch aus iCloud lädt.
  bool get cameraOpen => _cameraOpen;

  /// Läuft ein Speichern, das ein Tipp starten dürfte? Sonst sind Zeilen, die
  /// speichern würden, deaktiviert.
  bool get canSave => !_disposed && !isSaving && !_dayLoading;

  /// Zählt übernommene Tagesstände; ein Laden, das davor gelesen hat, liest
  /// neu, statt einen älteren Stand über einen gespeicherten zu legen.
  int _dayRevision = 0;
  String? errorMessage;
  NutritionErrorOperation? errorOperation;
  String? statusMessage;

  /// Zählt gesetzte Statusmeldungen. Der Screen bestätigt jede neue einmal,
  /// auch dieselbe Meldung zweimal hintereinander, und ein neu erzeugter
  /// Screen merkt sich den Stand, statt eine alte Meldung erneut zu zeigen.
  int statusId = 0;

  /// Art von [statusMessage]: Erfolge und Löschungen bestätigt der Screen
  /// kurz, Hinweise stehen beim Werkzeug.
  NutritionStatusKind statusKind = NutritionStatusKind.info;

  /// „Rückgängig“ zur aktuellen Statusmeldung; null, wenn sie keins anbietet.
  /// Der Screen hält es fest, sobald er die Meldung zeigt: Die nächste
  /// Aktion setzt den Status zurück.
  NutritionUndo? statusUndo;
  bool _disposed = false;
  int _dayLoadGeneration = 0;
  String? _failedDate;

  /// Tag, der gerade geladen wird. Ein Neuladen währenddessen (etwa weil der
  /// Tab sichtbar wird) übernimmt ihn, statt auf [localDate] zurückzufallen.
  String? _pendingDate;

  /// Kalendertag, der zuletzt „heute“ war; daran erkennt [checkToday] einen
  /// neuen Tag.
  String _today;

  /// Vorschlag, das heutige Kalorienziel neu zu berechnen; null ohne.
  RecalculationHint? recalculationHint;
  int _hintGeneration = 0;

  /// Lädt den Tag und prüft dabei den Hinweis zur Neuberechnung.
  Future<void> load() {
    unawaited(refreshRecalculationHint());
    return _loadDay(_pendingDate ?? _failedDate ?? localDate);
  }

  /// Hat ein neuer Tag begonnen (über Nacht geöffnet oder Rückkehr in die
  /// App) und zeigt die Ansicht noch den alten Tag als „heute“, wechselt sie
  /// auf den neuen. Ein bewusst gewählter anderer Tag bleibt stehen. Liefert
  /// true, wenn sie wechselt; dann braucht es kein zusätzliches [load].
  bool checkToday() {
    final today = localDateOf(repository.clock());
    if (today == _today) return false;
    final showedToday = (_pendingDate ?? localDate) == _today;
    _today = today;
    if (!showedToday) return false;
    _loadDay(today);
    return true;
  }

  /// Nach längerer Pause zählt wieder heute, auch wenn bewusst ein anderer
  /// Tag gewählt war: Ein abends nachgetragener Vortag soll morgens nicht das
  /// Frühstück aufnehmen. Liefert true, wenn die Ansicht wechselt.
  bool returnToToday() {
    final today = localDateOf(repository.clock());
    _today = today;
    if ((_pendingDate ?? localDate) == today) return false;
    _loadDay(today);
    return true;
  }

  Future<void> selectDate(String value) {
    if (!isValidLocalDate(value)) {
      reportInputError('Bitte ein gültiges Datum im Format JJJJ-MM-TT wählen.');
      return Future.value();
    }
    return _loadDay(value);
  }

  Future<void> _loadDay(String date) async {
    final generation = ++_dayLoadGeneration;
    _pendingDate = date;
    _dayLoading = true;
    errorMessage = null;
    errorOperation = null;
    _status(null);
    _notify();
    final waterRevision = _waterRevision;
    try {
      var dayRevision = _dayRevision;
      var next = await repository.read(date);
      // Ein Speichern, das während des Lesens fertig wurde, ist neuer als
      // dieser Stand.
      while (dayRevision != _dayRevision && !_disposed) {
        dayRevision = _dayRevision;
        next = await repository.read(date);
      }
      await repository.preferences.read();
      final around = await _caffeineDaysOrEmpty(date);
      if (_disposed || generation != _dayLoadGeneration) return;
      // Kam während des Ladens eine Wasseränderung für diesen Tag an, ist ihr
      // Stand neuer als der gelesene.
      final current = snapshot;
      if (_waterRevision != waterRevision &&
          current != null &&
          current.day.localDate == date) {
        next = next.withWater(current.waterMl);
      }
      localDate = date;
      snapshot = next;
      caffeineDays = around;
      caffeineDaysFor = date;
      _failedDate = null;
    } catch (error) {
      if (!_disposed && generation == _dayLoadGeneration) {
        _failedDate = date;
        errorMessage = _messageFor(error);
        errorOperation = NutritionErrorOperation.day;
      }
    } finally {
      if (!_disposed && generation == _dayLoadGeneration) {
        _pendingDate = null;
        _dayLoading = false;
        _notify();
      }
    }
  }

  void dismissActionError() {
    if (errorOperation == null ||
        errorOperation == NutritionErrorOperation.day) {
      return;
    }
    errorMessage = null;
    errorOperation = null;
    _notify();
  }

  void reportInputError(
    String message, {
    NutritionErrorOperation operation = NutritionErrorOperation.entry,
  }) {
    if (_disposed) return;
    errorMessage = message;
    errorOperation = operation;
    _notify();
  }

  /// Wann und an welchem Kalendertag die Mahlzeit zuletzt bewusst gewählt
  /// wurde (Segment im Sheet, „Hinzufügen“ einer Mahlzeit); null ohne.
  DateTime? _mealChosenAt;
  String? _mealChosenOn;

  /// [explicit]: vom Nutzer gewählt. Eine bewusste Wahl bleibt
  /// [mealChoiceStickiness] lang stehen, bevor „+“ wieder nach Tageszeit
  /// vorwählt.
  void selectMeal(NutritionMeal meal, {bool explicit = true}) {
    selectedMeal = meal;
    if (explicit) {
      final now = repository.clock();
      _mealChosenAt = now;
      _mealChosenOn = localDateOf(now);
    }
    _notify();
  }

  /// Vorbelegte Uhrzeit eines neuen Eintrags in der gewählten Mahlzeit:
  /// heute die aktuelle Uhrzeit, sonst die Standardzeit der Mahlzeit.
  NutritionTime get newEntryTime =>
      repository.newEntryTime(localDate, selectedMeal);

  /// „+“ in der Werkzeugleiste: Für heute wählt sie die Mahlzeit nach
  /// Tageszeit vor, außer der Nutzer hat in den letzten
  /// [mealChoiceStickiness] heute selbst eine gewählt. Vergangene und
  /// künftige Tage behalten die letzte Wahl.
  void preselectMealForNow() {
    final now = repository.clock();
    final today = localDateOf(now);
    if (localDate != today) return;
    final chosenAt = _mealChosenAt;
    final recent =
        chosenAt != null &&
        _mealChosenOn == today &&
        now.difference(chosenAt) < mealChoiceStickiness;
    if (recent) return;
    final meal = mealForTime(now);
    if (meal == selectedMeal) return;
    selectMeal(meal, explicit: false);
  }

  /// Übernimmt die Einträge von [meal] vom Tag in
  /// [NutritionSnapshot.previousMeals] in dieselbe Mahlzeit heute.
  /// [successMessage] bestätigt das Ergebnis und bietet „Rückgängig“ für
  /// genau die übernommenen Einträge an. Ist die Mahlzeit dort inzwischen
  /// leer, lädt der Tag neu (der veraltete Vorschlag verschwindet),
  /// [emptyMessage] steht im Tagebuch und das Ergebnis ist false.
  Future<bool> copyPreviousMeal(
    NutritionMeal meal, {
    required String successMessage,
    required String emptyMessage,
  }) => _run(
    () async {
      final date = localDate;
      final previous = snapshot?.previousMeals[meal];
      final added = previous == null
          ? const <String>[]
          : await repository.copyMealFromDay(
              fromDate: previous.localDate,
              toDate: date,
              meal: meal,
            );
      // Auch ohne Kopie: Der veraltete Vorschlag verschwindet.
      await _refresh();
      if (added.isEmpty) {
        throw NutritionValidationException({'meal': emptyMessage});
      }
      _status(
        successMessage,
        NutritionStatusKind.success,
        NutritionUndo(localDate: date, entryIds: added),
      );
    },
    saving: true,
    operation: NutritionErrorOperation.diary,
  );

  /// Liefert true, wenn der Eintrag gespeichert wurde. [feedback] kann die
  /// Standardbestätigung „„Name“ hinzugefügt.“ ersetzen und „Rückgängig“
  /// anbieten.
  Future<bool> addManualEntry({
    required String productName,
    String? brand,
    required double amountGrams,
    required NutritionTotals per100Grams,
    ({double? grams, double? count}) pieces = (grams: null, count: null),
    NutritionTime? localTime,
    NutritionAddFeedback feedback = const NutritionAddFeedback(),
  }) => _addEntry(
    (entryId, position) => NutritionEntry(
      entryId: entryId,
      meal: selectedMeal,
      position: position,
      productName: productName,
      brand: brand,
      amountGrams: amountGrams,
      per100Grams: per100Grams,
      source: null,
      pieceGrams: pieces.grams,
      pieceCount: pieces.count,
      localTime: localTime ?? newEntryTime,
    ),
    feedback,
  );

  /// Legt den Eintrag aus [build] am Ende der gewählten Mahlzeit an und
  /// bestätigt ihn nach [feedback].
  Future<bool> _addEntry(
    NutritionEntry Function(String entryId, int position) build,
    NutritionAddFeedback feedback,
  ) => _run(() async {
    final date = localDate;
    final current = snapshot ?? await repository.read(date);
    final position =
        current.day.entries
            .where((item) => item.meal == selectedMeal)
            .fold<int>(
              0,
              (max, item) => item.position > max ? item.position : max,
            ) +
        1;
    final entry = build(repository.ids(), position);
    await repository.saveEntry(date, entry);
    await _refresh();
    _status(
      feedback.message ?? '„${entry.productName}“ hinzugefügt.',
      NutritionStatusKind.success,
      feedback.undoable
          ? NutritionUndo(localDate: date, entryIds: [entry.entryId])
          : null,
    );
  }, saving: true);

  /// Macht ein Hinzufügen rückgängig: entfernt genau die Einträge aus [undo]
  /// an ihrem Tag über den gewohnten Lösch-Pfad, in einem Vorgang mit einer
  /// Meldung. Ein zweites Einlösen bleibt ohne Wirkung und ohne Meldung.
  /// Abgewiesen oder fehlgeschlagen liefert es false und lässt sich erneut
  /// einlösen; schon entfernte Einträge überspringt der Lösch-Pfad dann.
  Future<bool> undoAdded(NutritionUndo undo) async {
    if (undo._redeemed) return true;
    return _run(
      () async {
        undo._redeemed = true;
        try {
          for (final entryId in undo.entryIds) {
            await repository.removeEntry(undo.localDate, entryId);
          }
        } catch (_) {
          undo._redeemed = false;
          rethrow;
        }
        await _refresh();
        final count = undo.entryIds.length;
        _status(
          count == 1 ? 'Eintrag entfernt.' : '$count Einträge entfernt.',
          NutritionStatusKind.removal,
        );
      },
      saving: true,
      operation: NutritionErrorOperation.diary,
    );
  }

  Future<bool> removeEntry(String entryId) => _run(
    () async {
      await repository.removeEntry(localDate, entryId);
      await _refresh();
      _status('Eintrag entfernt.', NutritionStatusKind.removal);
    },
    saving: true,
    operation: NutritionErrorOperation.diary,
  );

  /// Speichert den bearbeiteten Eintrag. [updated] entsteht per `copyWith` aus
  /// dem Original, damit ID, Position, Quelle und Nährwertsnapshot bleiben.
  Future<bool> updateEntry(NutritionEntry updated) => _run(
    () async {
      await repository.saveEntry(localDate, updated);
      await _refresh();
      _status('Eintrag gesichert.', NutritionStatusKind.success);
    },
    saving: true,
    operation: NutritionErrorOperation.diary,
  );

  Future<bool> moveEntry(String entryId, NutritionMeal meal, int position) =>
      _run(
        () async {
          await repository.moveEntry(localDate, entryId, meal, position);
          await _refresh();
        },
        saving: true,
        operation: NutritionErrorOperation.diary,
      );

  /// Übernimmt das gespeicherte Gericht [id] in [meal]. [feedback] kann die
  /// Bestätigung „Gericht übernommen.“ ersetzen und „Rückgängig“ für genau
  /// seine Bestandteile anbieten.
  Future<bool> addReusableMeal(
    String id,
    NutritionMeal meal, {
    double? portionScale,
    NutritionAddFeedback feedback = const NutritionAddFeedback(),
  }) => _run(() async {
    final date = localDate;
    final added = await repository.copyReusableMealToDay(
      mealId: id,
      localDate: date,
      meal: meal,
      portionScale: portionScale,
    );
    await _refresh();
    _status(
      feedback.message ?? 'Gericht übernommen.',
      NutritionStatusKind.success,
      feedback.undoable
          ? NutritionUndo(localDate: date, entryIds: added)
          : null,
    );
  }, saving: true);

  Future<bool> saveReusableMeal({
    String? id,
    required ReusableMeal meal,
    NutritionErrorOperation operation = NutritionErrorOperation.planning,
  }) => _run(
    () async {
      await repository.saveReusableMeal(meal, id: id);
      await _refresh();
      _status('Gericht gesichert.', NutritionStatusKind.success);
    },
    saving: true,
    operation: operation,
  );

  Future<bool> archiveReusableMeal(String id) => _run(
    () async {
      await repository.archiveReusableMeal(id);
      await _refresh();
      _status('Gericht archiviert.', NutritionStatusKind.removal);
    },
    saving: true,
    operation: NutritionErrorOperation.planning,
  );

  /// Speichert die Ziele mit Wirkung ab heute.
  Future<bool> saveTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
    bool? activityAdjustment,
  }) => _run(
    () async {
      await repository.saveTargets(
        training: training,
        restDay: restDay,
        saltGrams: saltGrams,
        fiberGrams: fiberGrams,
        activityAdjustment: activityAdjustment,
      );
      await _refresh();
      _status('Ziele gesichert.', NutritionStatusKind.success);
      // Ein manuelles Ziel bekommt keinen Hinweis mehr.
      unawaited(refreshRecalculationHint());
    },
    saving: true,
    operation: NutritionErrorOperation.planning,
  );

  /// Prüft, ob das heutige Kalorienziel neu berechnet werden sollte. Läuft
  /// beim Öffnen des Tabs, nicht bei jedem Tageswechsel, weil die Vorschläge
  /// alle Trainings lesen.
  Future<void> refreshRecalculationHint() async {
    final calculator = energyCalculator;
    if (calculator == null) return;
    final generation = ++_hintGeneration;
    final hint = await calculator.readRecalculationHint();
    if (_disposed || generation != _hintGeneration) return;
    recalculationHint = hint;
    _notify();
  }

  /// „Anpassen“ beim Grund „Rate verfehlt“: neue berechnete Zielphase ab
  /// heute. Liefert die Änderung in kcal oder null, wenn nichts gespeichert
  /// wurde; der Fehler steht dann wie bei anderen Aktionen in der Anzeige.
  Future<int?> applyRateMissHint() async {
    final hint = recalculationHint;
    final calculator = energyCalculator;
    final miss = hint?.rateMiss;
    if (hint == null || calculator == null || miss == null) return null;
    ++_hintGeneration;
    recalculationHint = null;
    _notify();
    try {
      await calculator.applyRateMiss(hint);
      if (_disposed) return null;
      await load();
      return miss.deltaKcal;
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Anpassen: ${error.runtimeType}');
      if (_disposed) return null;
      if (error is StateError) {
        // Die Zielphase ist inzwischen eine andere: neu prüfen statt den
        // alten Hinweis zurückzuholen.
        unawaited(refreshRecalculationHint());
      } else {
        recalculationHint ??= hint;
      }
      reportInputError(
        error is StateError
            ? 'Das Ziel hat sich inzwischen geändert.'
            : 'Das Ziel ließ sich nicht anpassen.',
        operation: NutritionErrorOperation.planning,
      );
      return null;
    }
  }

  /// „Ausblenden“: 14 Tage für dieses Konto und diese Zielphase. Liefert
  /// false, wenn es nicht gespeichert werden konnte; dann bleibt der Hinweis.
  Future<bool> dismissRecalculationHint() async {
    final hint = recalculationHint;
    final calculator = energyCalculator;
    if (hint == null || calculator == null) return false;
    ++_hintGeneration;
    recalculationHint = null;
    _notify();
    try {
      await calculator.snoozeRecalculation(hint);
      return true;
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Ausblenden: ${error.runtimeType}');
      if (_disposed) return false;
      recalculationHint ??= hint;
      reportInputError(
        'Der Hinweis ließ sich nicht ausblenden.',
        operation: NutritionErrorOperation.diary,
      );
      return false;
    }
  }

  /// Legt die Tagesart des geöffneten Tages fest; null heißt automatisch.
  Future<bool> setDayKind(NutritionDayKind? kind) => _run(
    () async {
      await repository.setDayKind(localDate, kind);
      await _refresh();
    },
    saving: true,
    operation: NutritionErrorOperation.diary,
  );

  /// Speichert den geöffneten Tag als neue Vorlage oder überschreibt eine.
  Future<bool> saveDayAsTemplate({
    String? overwriteId,
    String? name,
    NutritionDayKind? dayKind,
  }) => _run(
    () async {
      await repository.saveDayAsTemplate(
        localDate,
        overwriteId: overwriteId,
        name: name,
        dayKind: dayKind,
      );
      await _refresh();
      _status(
        overwriteId == null
            ? 'Tag als Vorlage gesichert.'
            : 'Vorlage überschrieben.',
        NutritionStatusKind.success,
      );
    },
    saving: true,
    operation: NutritionErrorOperation.planning,
  );

  /// Übernimmt die Einträge der Vorlage in den geöffneten Tag.
  Future<bool> applyTemplate(
    String templateId, {
    TemplateApplyMode mode = TemplateApplyMode.append,
  }) => _run(
    () async {
      await repository.applyTemplate(templateId, localDate, mode: mode);
      await _refresh();
      _status('Vorlage übernommen.', NutritionStatusKind.success);
    },
    saving: true,
    operation: NutritionErrorOperation.diary,
  );

  Future<bool> updateTemplate(
    String templateId, {
    required String name,
    required NutritionDayKind? dayKind,
    required List<NutritionEntry> entries,
  }) => _run(
    () async {
      await repository.updateTemplate(
        templateId,
        name: name,
        dayKind: dayKind,
        entries: entries,
      );
      await _refresh();
      _status('Vorlage gesichert.', NutritionStatusKind.success);
    },
    saving: true,
    operation: NutritionErrorOperation.planning,
  );

  Future<bool> deleteTemplate(String templateId) => _run(
    () async {
      await repository.deleteTemplate(templateId);
      await _refresh();
      _status('Vorlage gelöscht.', NutritionStatusKind.removal);
    },
    saving: true,
    operation: NutritionErrorOperation.planning,
  );

  /// Gibt es die Online-Dienste (Produktsuche, Barcode, KI-Schätzung,
  /// Etikett)? Sie fehlen, wenn die App ohne Verbindung geöffnet wurde
  /// (`AccountScope.online`); einen laufend geprüften Netzstatus gibt es
  /// nicht.
  bool get canSearchOnline => repository.canSearchOnline;

  /// Sucht beim Tippen im lokalen Katalog. Ältere Online-Treffer passen nicht
  /// mehr zur Eingabe und entfallen; spätere Antworten überholen frühere nicht.
  Future<void> searchLocalFoods(String query) async {
    final generation = ++_localSearchGeneration;
    if (onlineSearchQuery != null && onlineSearchQuery != query.trim()) {
      searchResults = const [];
      onlineSearchQuery = null;
      _notify();
    }
    LocalFoodSearch result;
    try {
      result = await repository.searchLocalFoods(query);
    } catch (_) {
      result = LocalFoodSearch.empty;
    }
    if (_disposed || generation != _localSearchGeneration) return;
    localResults = result.foods;
    localResultsPartial = result.partial;
    _notify();
  }

  Future<void> searchFoods(String query) => _run(
    () async {
      isOnlineOperation = true;
      searchResults = await repository.searchFoods(query);
      onlineSearchQuery = query.trim();
      _status(
        searchResults.isEmpty
            ? 'Keine Produkte bei Open Food Facts gefunden.'
            : '${searchResults.length} Produkte von Open Food Facts gefunden.',
      );
    },
    saving: false,
    operation: NutritionErrorOperation.search,
  );

  /// Liefert true, wenn ein gescannter Barcode ohne Fehler nachgeschlagen
  /// wurde; [barcodeFood] ist dann der Treffer oder null. Abgebrochener Scan,
  /// Fehler und abgewiesener zweiter Tipp liefern false.
  ///
  /// Gesucht wird zuerst unter den gespeicherten Lebensmitteln
  /// ([barcodeSavedFood], auch offline), danach bei Open Food Facts
  /// ([barcodeFood]); ohne Verbindung endet die Suche mit
  /// [barcodeMissedOffline].
  Future<bool> lookupBarcode() async {
    var scanned = false;
    final succeeded = await _run(
      () async {
        isOnlineOperation = true;
        _forgetBarcode();
        final barcode = await _scanBarcode();
        if (barcode == null || barcode.isEmpty) return;
        scanned = true;
        scannedBarcode = barcode;
        await _findBarcode(barcode);
      },
      saving: false,
      operation: NutritionErrorOperation.barcode,
    );
    return succeeded && scanned;
  }

  /// Scannt einen Barcode ohne Nachschlagen, etwa für „Barcode scannen“ im
  /// Formular; geht auch offline. Null bei Abbruch, Fehler (dann in
  /// [errorMessage] mit [NutritionErrorOperation.barcode]) oder abgewiesenem
  /// zweiten Tipp.
  Future<String?> scanBarcodeOnly() async {
    String? scanned;
    await _run(
      () async => scanned = await _scanBarcode(),
      saving: false,
      operation: NutritionErrorOperation.barcode,
    );
    return scanned == null || scanned!.isEmpty ? null : scanned;
  }

  Future<String?> _scanBarcode() async =>
      (await _captured(repository.scanBarcode, camera: true))?.trim();

  /// Stand für [abandonCapture]: Spätere Aufnahmen beginnen danach.
  int get captureMark => _readGeneration;

  /// Gibt eine Aufnahme auf, die nach [since] begann, wenn ihr Formular
  /// schließt. iOS lädt ein Foto womöglich noch lange aus iCloud; bis dahin
  /// wäre jede weitere Aufnahme gesperrt. Was danach noch kommt, verfällt und
  /// wird nicht gesendet. Eine Anfrage an den Server läuft weiter.
  void abandonCapture({int since = 0}) {
    if (_disposed || !_capturing || _readGeneration <= since) return;
    _readGeneration++;
    _capturing = false;
    _cameraOpen = false;
    _reading = false;
    isOnlineOperation = false;
    _notify();
  }

  /// Führt [capture] aus und endet mit [_CaptureAbandoned], wenn das
  /// Formular inzwischen geschlossen ist; [discard] räumt dann auf.
  Future<T> _captured<T>(
    Future<T> Function() capture, {
    required bool camera,
    void Function(T result)? discard,
  }) async {
    final generation = _readGeneration;
    _capturing = true;
    _cameraOpen = camera;
    _notify();
    try {
      final result = await capture();
      if (generation == _readGeneration) return result;
      discard?.call(result);
      throw const _CaptureAbandoned();
    } finally {
      if (generation == _readGeneration) {
        _capturing = false;
        _cameraOpen = false;
        _notify();
      }
    }
  }

  Future<NutritionImageReview?> _captureImage({
    required bool photoConsentConfirmed,
    required bool useCamera,
  }) => _captured(
    () => repository.captureLabelImage(
      photoConsentConfirmed: photoConsentConfirmed,
      useCamera: useCamera,
    ),
    camera: useCamera,
    discard: (image) => image?.clear(),
  );

  Future<void> _findBarcode(String barcode) async {
    final saved = await repository.findSavedFoodByBarcode(barcode);
    if (saved != null) {
      barcodeSavedFood = saved;
      _status(
        'Gespeichert: ${saved.value.name}. Bitte Menge prüfen und eintragen.',
      );
      return;
    }
    if (!canSearchOnline) {
      _missOffline();
      return;
    }
    try {
      barcodeFood = await repository.lookupBarcode(barcode);
    } on NutritionOnlineException catch (error) {
      // Verbindung während der Sitzung verloren: wie offline gestartet.
      if (error.code != 'network_error') rethrow;
      _missOffline();
      return;
    }
    barcodeMissed = barcodeFood == null;
    _status(
      barcodeFood == null
          ? 'Kein Produkt zu diesem Barcode gefunden.'
          : 'Produkt gefunden: ${barcodeFood!.name}. Bitte Menge prüfen und eintragen.',
    );
  }

  void _missOffline() {
    barcodeMissed = true;
    barcodeMissedOffline = true;
    _status('Offline nicht gefunden.');
  }

  void _forgetBarcode() {
    barcodeFood = null;
    barcodeSavedFood = null;
    barcodeMissed = false;
    barcodeMissedOffline = false;
  }

  /// Aktive gespeicherte Lebensmittel in Anzeige-Reihenfolge (Kategorie,
  /// Name).
  List<StoredSavedFood> get savedFoods =>
      snapshot?.activeSavedFoods ?? const [];

  /// Archivierte gespeicherte Lebensmittel.
  List<StoredSavedFood> get archivedSavedFoods =>
      snapshot?.archivedSavedFoods ?? const [];

  /// Standardmenge eines aktiven gespeicherten Lebensmittels: gewohnte Menge
  /// aus den Einträgen, sonst erste Portion, sonst 100 g.
  SavedFoodAmount savedFoodAmount(String id) =>
      snapshot?.savedFoodAmounts[id] ?? const SavedFoodAmount(grams: 100);

  /// Legt ein gespeichertes Lebensmittel an oder ersetzt [id]; liefert die
  /// ID oder null, wenn nichts gespeichert wurde. Eine Abweisung steht in
  /// [savedFoodRejection]. Keine Erfolgsmeldung: Der Screen bestätigt mit
  /// eigener Aktion.
  Future<String?> saveSavedFood(SavedFood food, {String? id}) async {
    String? saved;
    await _changeSavedFood(() async {
      saved = await repository.saveSavedFood(food, id: id);
    });
    return saved;
  }

  /// Entfernt ein gespeichertes Lebensmittel aus „Gespeichert“
  /// (archiviert); Einträge und Gerichte bleiben unverändert.
  Future<bool> archiveSavedFood(String id) =>
      _changeSavedFood(() => repository.archiveSavedFood(id));

  /// Holt ein archiviertes zurück; ein inzwischen vergebener Barcode weist
  /// das ab ([savedFoodRejection]).
  Future<bool> restoreSavedFood(String id) =>
      _changeSavedFood(() => repository.restoreSavedFood(id));

  Future<bool> _changeSavedFood(Future<void> Function() change) {
    savedFoodRejection = null;
    return _run(
      () async {
        try {
          await change();
        } on SavedFoodRejectedException catch (error) {
          savedFoodRejection = error;
          rethrow;
        }
        await _refresh();
      },
      saving: true,
      operation: NutritionErrorOperation.savedFood,
    );
  }

  /// [renewConsent] fragt erneut nach der KI-Zustimmung, wenn der Server
  /// sie vermisst; danach läuft die Anfrage genau einmal erneut.
  Future<void> estimateMeal(
    String description, {
    Future<bool> Function()? renewConsent,
  }) => _run(
    () async {
      isOnlineOperation = true;
      mealEstimateDraft = await _withAiConsent(
        () => repository.estimateMeal(description),
        renewConsent,
      );
      _status(
        mealEstimateDraft!.components.isEmpty
            ? 'Keine Bestandteile erkannt.'
            : 'Schätzung prüfen. Es wurde noch nichts gespeichert.',
      );
    },
    saving: false,
    operation: NutritionErrorOperation.estimate,
  );

  Future<void> estimateMealFromImage({
    required bool photoConsentConfirmed,
    required bool uploadConsentConfirmed,
    required bool useCamera,
    Future<bool> Function()? renewConsent,
  }) => _run(() async {
    isOnlineOperation = true;
    final image = await _captureImage(
      photoConsentConfirmed: photoConsentConfirmed,
      useCamera: useCamera,
    );
    if (image == null) {
      _status('Aufnahme abgebrochen.');
      return;
    }
    // Der Upload leert das Bild; eine Wiederholung braucht eine Kopie.
    final copy = renewConsent == null ? null : _copyOf(image);
    try {
      mealEstimateDraft = await _withAiConsent(
        () => repository.estimateCapturedMeal(
          review: image,
          uploadConsentConfirmed: uploadConsentConfirmed,
        ),
        renewConsent,
        retry: () => repository.estimateCapturedMeal(
          review: copy!,
          uploadConsentConfirmed: uploadConsentConfirmed,
        ),
      );
    } finally {
      copy?.clear();
    }
    _status('Schätzung prüfen. Es wurde noch nichts gespeichert.');
  }, operation: NutritionErrorOperation.estimate);

  /// [pieceCount] gesetzt: Menge wurde in Stück eingegeben ([amountGrams] ist
  /// dann Stückzahl × Stückgewicht des Lebensmittels).
  /// Liefert true, wenn der Eintrag gespeichert wurde. [feedback] kann die
  /// Standardbestätigung „„Name“ hinzugefügt.“ ersetzen und „Rückgängig“
  /// anbieten.
  Future<bool> addFood(
    NutritionFood food, {
    required double amountGrams,
    double? pieceCount,
    NutritionTime? localTime,
    NutritionAddFeedback feedback = const NutritionAddFeedback(),
  }) => _addEntry(
    (entryId, position) => NutritionEntry(
      entryId: entryId,
      meal: selectedMeal,
      position: position,
      productName: food.name,
      brand: food.brand,
      amountGrams: amountGrams,
      per100Grams: food.per100Grams,
      source: food.source,
      pieceGrams: food.pieceGrams,
      pieceCount: pieceCount,
      localTime: localTime ?? newEntryTime,
    ),
    feedback,
  );

  /// Übernimmt [item] aus dem Schätzvorschlag. Das Objekt statt eines Index
  /// zu nehmen verhindert, dass ein später Tipp nach dem Entfernen einen
  /// anderen Bestandteil bucht; ist [item] nicht mehr im Vorschlag, passiert
  /// nichts. Liefert true, wenn der Bestandteil gespeichert wurde.
  Future<bool> confirmEstimatedComponent(
    NutritionEstimateComponent item,
  ) async {
    final draft = mealEstimateDraft;
    if (draft == null || !draft.components.contains(item)) return false;
    var saved = false;
    final ran = await _run(
      () async {
        final open = mealEstimateDraft;
        if (open == null || !open.components.contains(item)) return;
        // 0 kcal ist gültig, z. B. für den Bestandteil „Salz“. Die Prüfung
        // läuft in `_run`, damit die Meldung im Fehlerbereich erscheint.
        if (item.amountGrams <= 0 || item.totals.kilocalories < 0) {
          throw const NutritionValidationException({
            'estimate': 'Der Schätzwert ist nicht gültig und muss manuell ergänzt werden.',
          });
        }
        final per100 = calculatePer100Totals(
          amountGrams: item.amountGrams,
          totals: item.totals,
        );
        final position = await _nextPosition();
        await repository.saveEntry(
          localDate,
          _estimatedEntry(item, draft, per100, position),
        );
        saved = true;
        await _refresh();
        // Nur den übernommenen Bestandteil entfernen; die übrigen bleiben
        // zum Prüfen stehen. Eine inzwischen neue Schätzung bleibt unberührt.
        if (identical(mealEstimateDraft, open)) {
          mealEstimateDraft = _withoutComponent(open, item, draft);
        }
        _status('Bestandteil hinzugefügt.', NutritionStatusKind.success);
        _notify();
      },
      saving: true,
      operation: NutritionErrorOperation.estimate,
    );
    return ran && saved;
  }

  NutritionEntry _estimatedEntry(
    NutritionEstimateComponent item,
    MealEstimateDraft draft,
    NutritionTotals per100,
    int position,
  ) => NutritionEntry(
    entryId: repository.ids(),
    meal: selectedMeal,
    position: position,
    productName: item.name,
    brand: null,
    amountGrams: item.amountGrams,
    per100Grams: per100,
    source: NutritionSource(
      // Mit Websuche steht die Fundstelle dabei, z. B. „OpenAI · fddb.info“.
      provider: switch (item.sourceHost) {
        final host? => '${draft.provider} · $host',
        null => draft.provider,
      },
      retrievedAtUtc: draft.estimatedAtUtc,
      basisGrams: item.amountGrams,
    ),
    pieceGrams: item.pieceCount == null ? null : item.pieceGrams,
    pieceCount: item.pieceGrams == null ? null : item.pieceCount,
  );

  /// Nächste freie Position in der gewählten Mahlzeit.
  Future<int> _nextPosition() async {
    final current = snapshot ?? await repository.read(localDate);
    return current.day.entries
            .where((entry) => entry.meal == selectedMeal)
            .fold<int>(
              0,
              (max, entry) => entry.position > max ? entry.position : max,
            ) +
        1;
  }

  /// Der offene Vorschlag [open] ohne [item] (Kopfdaten aus [draft]); null, wenn
  /// nichts übrig bleibt.
  MealEstimateDraft? _withoutComponent(
    MealEstimateDraft open,
    NutritionEstimateComponent item,
    MealEstimateDraft draft,
  ) {
    final remaining = [
      for (final component in open.components)
        if (!identical(component, item)) component,
    ];
    if (remaining.isEmpty) return null;
    return MealEstimateDraft(
      components: List.unmodifiable(remaining),
      provider: draft.provider,
      schemaVersion: draft.schemaVersion,
      estimatedAtUtc: draft.estimatedAtUtc,
    );
  }

  /// Verwirft einen offenen Vorschlag ohne Statusmeldung, z. B. beim Schließen.
  void setSearchSource(FoodSourceFilter value) {
    if (searchSource == value) return;
    searchSource = value;
    _notify();
  }

  /// Leert Suche, Treffer und Barcode-Ergebnis für das nächste Öffnen.
  /// Vergisst Treffer und „nicht gefunden“ des letzten Scans, etwa bevor die
  /// Kachel „Barcode“ neu scannt.
  void clearBarcode() {
    if (barcodeFood == null && barcodeSavedFood == null && !barcodeMissed) {
      return;
    }
    _forgetBarcode();
    _notify();
  }

  void resetFoodSearch() {
    _localSearchGeneration++;
    localResults = const [];
    localResultsPartial = false;
    searchResults = const [];
    onlineSearchQuery = null;
    _forgetBarcode();
    searchSource = FoodSourceFilter.all;
    _notify();
  }

  void clearEstimateDraft() {
    if (mealEstimateDraft == null) return;
    mealEstimateDraft = null;
    _notify();
  }

  void discardEstimate() {
    mealEstimateDraft = null;
    _status('Schätzung verworfen.', NutritionStatusKind.removal);
    _notify();
  }

  /// True, wenn der Scan zu Ende lief; false auch, wenn er aufgegeben wurde.
  Future<bool> scanLabel({
    required bool photoConsentConfirmed,
    required bool uploadConsentConfirmed,
    required bool useCamera,
    Future<bool> Function()? renewConsent,
  }) => _run(() async {
    isOnlineOperation = true;
    final image = await _captureImage(
      photoConsentConfirmed: photoConsentConfirmed,
      useCamera: useCamera,
    );
    if (image == null) {
      _status('Aufnahme abgebrochen.');
      return;
    }
    final copy = renewConsent == null ? null : _copyOf(image);
    try {
      labelDraft = await _withAiConsent(
        () => repository.scanCapturedLabel(
          review: image,
          uploadConsentConfirmed: uploadConsentConfirmed,
        ),
        renewConsent,
        retry: () => repository.scanCapturedLabel(
          review: copy!,
          uploadConsentConfirmed: uploadConsentConfirmed,
        ),
      );
    } finally {
      copy?.clear();
    }
    _status('Nährwertvorschlag prüfen. Es wurde noch nichts gespeichert.');
  }, operation: NutritionErrorOperation.label);

  Future<void> confirmLabelDraft({
    required String productName,
    required double amountGrams,
    String? brand,
  }) async {
    final draft = labelDraft;
    final nutrients = draft?.confirmedPer100Grams;
    if (draft == null || nutrients == null) {
      throw StateError('Der Labelscan kann nicht bestätigt werden.');
    }
    await _run(() async {
      final current = snapshot ?? await repository.read(localDate);
      final position =
          current.day.entries
              .where((item) => item.meal == selectedMeal)
              .fold<int>(
                0,
                (max, item) => item.position > max ? item.position : max,
              ) +
          1;
      await repository.saveEntry(
        localDate,
        NutritionEntry(
          entryId: repository.ids(),
          meal: selectedMeal,
          position: position,
          productName: productName,
          brand: brand,
          amountGrams: amountGrams,
          per100Grams: nutrients,
          source: NutritionSource(
            provider: draft.provider,
            retrievedAtUtc: draft.scannedAtUtc,
            basisGrams: 100,
          ),
        ),
      );
      await _refresh();
      labelDraft = null;
      _status('Eintrag hinzugefügt.', NutritionStatusKind.success);
    }, saving: true);
  }

  Future<String?> confirmLabelAsReusableMeal({
    required String productName,
    required double amountGrams,
    required String mealName,
  }) async {
    final draft = labelDraft;
    final per100 = draft?.confirmedPer100Grams;
    if (draft == null || per100 == null) {
      throw StateError('Der Labelscan kann nicht bestätigt werden.');
    }
    String? id;
    await _run(() async {
      final source = NutritionSource(
        provider: draft.provider,
        retrievedAtUtc: draft.scannedAtUtc,
        basisGrams: 100,
      );
      id = await repository.saveReusableMeal(
        ReusableMeal(
          name: mealName,
          description: 'Aus geprüftem Nährwertetikett',
          standardPortion: 1,
          components: [
            ReusableMealComponent(
              componentId: repository.ids(),
              position: 0,
              name: productName,
              brand: null,
              amountGrams: amountGrams,
              per100Grams: per100,
              source: source,
            ),
          ],
        ),
      );
      await _refresh();
      labelDraft = null;
      _status('Gericht gesichert.', NutritionStatusKind.success);
    }, saving: true);
    return id;
  }

  void discardLabelDraft() {
    labelDraft = null;
    _status('Vorschlag verworfen.', NutritionStatusKind.removal);
    _notify();
  }

  /// Übernimmt den Etikettvorschlag still für das Formular „Eigenes
  /// Lebensmittel“: Der Vorschlag füllt dort nur die Felder, gespeichert
  /// wird erst mit „Sichern“.
  NutritionLabelScanDraft? takeLabelDraft() {
    final draft = labelDraft;
    labelDraft = null;
    _status(null);
    _notify();
    return draft;
  }

  void _status(
    String? message, [
    NutritionStatusKind kind = NutritionStatusKind.info,
    NutritionUndo? undo,
  ]) {
    statusMessage = message;
    statusKind = kind;
    statusUndo = undo;
    if (message != null) statusId++;
  }

  static const rejectedMessage =
      'Gerade läuft ein anderer Vorgang. Bitte versuche es gleich noch einmal.';

  /// Meldung zu einer fehlgeschlagenen Mutation: ihr Fehler oder, wenn sie
  /// abgewiesen wurde, [rejectedMessage]. Die Abweisung steht im Ergebnis der
  /// Mutation selbst ([_run] hinterlegt sie in [errorMessage]); abgewiesene
  /// Lesevorgänge (Suche, Schätzung) ändern nichts und verfälschen sie nicht.
  String failureMessage() => errorMessage ?? rejectedMessage;

  /// Zeigt eine abgewiesene Mutation im Bereich [operation]. Ein Fehler der
  /// Aktion steht schon in [errorMessage] und bleibt unverändert.
  void reportRejected(NutritionErrorOperation operation) {
    if (_disposed || errorMessage != rejectedMessage) return;
    errorOperation = operation;
    _notify();
  }

  /// Sendet über [send]. Fehlt dem Server die KI-Zustimmung, fragt
  /// [renewConsent] erneut; nach „Zustimmen“ wiederholt es die Anfrage genau
  /// einmal (ohne neues Foto), nach „Abbrechen“ endet die Aktion still.
  /// [retry] sendet die Wiederholung, wenn [send] dafür nicht taugt (ein
  /// Upload leert sein Bild).
  Future<T> _withAiConsent<T>(
    Future<T> Function() send,
    Future<bool> Function()? renewConsent, {
    Future<T> Function()? retry,
  }) async {
    try {
      return await send();
    } on NutritionOnlineException catch (error) {
      if (error.code != aiConsentRequiredCode || renewConsent == null) rethrow;
      if (!await renewConsent()) throw const _AiConsentDeclined();
      return (retry ?? send)();
    }
  }

  static NutritionImageReview _copyOf(NutritionImageReview image) =>
      NutritionImageReview(
        bytes: image.bytes,
        mimeType: image.mimeType,
        capturedAtUtc: image.capturedAtUtc,
      );

  /// Zeigt den Fehler einer Aktion. Eine abgelehnte KI-Zustimmung endet
  /// ohne Meldung.
  void _recordFailure(Object error, NutritionErrorOperation operation) {
    if (_disposed || error is _AiConsentDeclined) return;
    errorMessage = _messageFor(error);
    errorOperation = operation;
  }

  /// Führt [action] aus und liefert true, wenn sie lief und ohne Fehler
  /// endete. Eine abgewiesene Aktion (zweiter Tipp, Speichern während des
  /// Tageswechsels) liefert false; Aufrufer schließen oder leeren Eingaben nur
  /// bei true.
  ///
  /// Speichernde Aktionen schließen sich gegenseitig und den Tageswechsel
  /// aus. Suche, Schätzung und Aufnahme laufen unabhängig davon parallel zu
  /// einem Speichern.
  Future<bool> _run(
    Future<void> Function() action, {
    bool saving = false,
    NutritionErrorOperation operation = NutritionErrorOperation.entry,
  }) async {
    if (_disposed) return false;
    if (saving ? !canSave : _reading) {
      // Nur Mutationen merken die Abweisung (ohne Benachrichtigung; der
      // Aufrufer meldet sie über [reportRejected] oder [failureMessage]).
      if (saving) {
        errorMessage = rejectedMessage;
        errorOperation = operation;
      }
      return false;
    }
    if (saving) {
      isSaving = true;
    } else {
      _readGeneration++;
      _reading = true;
      isOnlineOperation = false;
    }
    final generation = _readGeneration;
    bool abandoned() => !saving && generation != _readGeneration;
    errorMessage = null;
    errorOperation = null;
    _status(null);
    _notify();
    var succeeded = false;
    try {
      await action();
      succeeded = true;
      // Eine währenddessen abgewiesene zweite Mutation hinterließ nur eine
      // Meldung; neben dem Erfolg wäre sie veraltet.
      if (errorMessage == rejectedMessage) {
        errorMessage = null;
        errorOperation = null;
      }
    } catch (error) {
      if (!abandoned()) _recordFailure(error, operation);
    } finally {
      _release(saving: saving, abandoned: abandoned());
    }
    return succeeded && !_disposed;
  }

  /// Gibt die Sperre von [_run] frei. Ein aufgegebener Vorgang hält keine
  /// mehr; sie gehört womöglich schon dem nächsten.
  void _release({required bool saving, required bool abandoned}) {
    if (saving) {
      isSaving = false;
    } else if (!abandoned) {
      _reading = false;
      isOnlineOperation = false;
    }
    _notify();
  }

  /// Die umliegenden Tage dienen nur der Koffeinkurve. Lassen sie sich
  /// nicht lesen, zeigt der gewählte Tag trotzdem seinen Stand, die Kurve
  /// dann nur mit seinen eigenen Einträgen.
  Future<List<NutritionDay>> _caffeineDaysOrEmpty(String date) async {
    try {
      return await repository.readDaysBetween(
        shiftLocalDate(date, -7),
        shiftLocalDate(date, 1),
      );
    } on Object {
      return const [];
    }
  }

  /// Liest den angezeigten Tag neu und übernimmt ihn, solange er noch
  /// angezeigt wird; sonst stünde der Stand von Tag A unter Tag B. Ein
  /// Neuladen desselben Tages währenddessen verwirft ihn nicht: Das Laden
  /// liest bei einem übernommenen Stand selbst neu ([_dayRevision]). Eine
  /// inzwischen gespeicherte Wasseränderung bleibt erhalten.
  Future<void> _refresh() async {
    final date = localDate;
    final waterRevision = _waterRevision;
    var next = await repository.read(date);
    final around = await _caffeineDaysOrEmpty(date);
    if (_disposed || date != localDate) return;
    final current = snapshot;
    if (_waterRevision != waterRevision &&
        current != null &&
        current.day.localDate == date) {
      next = next.withWater(current.waterMl);
    }
    snapshot = next;
    caffeineDays = around;
    caffeineDaysFor = date;
    _dayRevision++;
  }

  /// Addiert [addedMl] Wasser zum angezeigten Tag (Schnellknöpfe).
  Future<bool> addWater(int addedMl) =>
      _changeWater((date) => repository.water.add(date, addedMl));

  /// Setzt die Wassermenge des angezeigten Tages (Korrektur, Rückgängig).
  /// Liefert false, wenn nichts gespeichert wurde.
  Future<bool> setWater(int amountMl) =>
      _changeWater((date) => repository.water.setAmount(date, amountMl));

  /// Zählt gespeicherte Wasseränderungen; ein laufendes Laden erkennt daran,
  /// dass sein gelesener Wasserstand veraltet ist.
  int _waterRevision = 0;

  /// Ohne Ladeanzeige, damit schnelle Tipps nicht flackern; die Warteschlange
  /// im Repository hält die Reihenfolge. Löscht nur eigene Wasserfehler.
  Future<bool> _changeWater(Future<int> Function(String date) change) async {
    if (_disposed) return false;
    final date = localDate;
    if (errorOperation == NutritionErrorOperation.water) {
      errorMessage = null;
      errorOperation = null;
    }
    try {
      final total = await change(date);
      _waterRevision++;
      final current = snapshot;
      if (current != null && current.day.localDate == date) {
        snapshot = current.withWater(total);
      }
      return true;
    } catch (error) {
      if (!_disposed) {
        errorMessage = _messageFor(error);
        errorOperation = NutritionErrorOperation.water;
      }
      return false;
    } finally {
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    repository.preferences.values.removeListener(_notify);
    personalData?.state.removeListener(_notify);
    super.dispose();
  }

  String _messageFor(Object error) => switch (error) {
    StateError(:final message) when message.contains('Onlineverbindung') =>
      '$message Bitte später erneut versuchen.',
    PlatformException() => _captureMessage(error),
    LocalResourceChangedException() =>
      'Der Tag hat sich gerade beim Synchronisieren geändert. '
          'Bitte versuche es noch einmal.',
    NutritionValidationException(:final fields) when fields.isNotEmpty =>
      fields.values.first,
    SavedFoodRejectedException(:final otherName?) =>
      'Dieser Barcode gehört schon zu „$otherName“',
    SavedFoodRejectedException() => savedFoodLimitMessage,
    _ => error.toString(),
  };

  /// Meldung zur Grenze aktiver gespeicherter Lebensmittel aus #828.
  static final savedFoodLimitMessage =
      'Du hast die Höchstzahl von '
      '${formatGermanNumber(SavedFoodLimits.maxActiveFoods, maxDecimals: 0)} '
      'gespeicherten Lebensmitteln erreicht. Entferne eines, um ein neues '
      'anzulegen.';

  /// Fehler von Kamera, Barcode-Scanner und Fotoauswahl verständlich.
  static String _captureMessage(PlatformException error) =>
      switch (error.code) {
        'capture_in_progress' =>
          'Die Kamera ist noch geöffnet. Schließe sie und versuche es erneut.',
        'camera_permission_denied' || 'camera_permission_unavailable' => 'Gainer darf die Kamera nicht nutzen. Erlaube den Zugriff in den iOS-Einstellungen oder gib die Werte manuell ein.',
        'camera_unavailable' || 'capture_unavailable' =>
          'Die Kamera ist gerade nicht verfügbar. Gib die Werte manuell ein.',
        'unsupported_image' || 'capture_failed' => 'Das Bild konnte nicht gelesen werden. Versuche es mit einem anderen Foto.',
        'image_too_large' => 'Das Bild ist zu groß. Wähle ein kleineres Foto.',
        _ => 'Die Aufnahme ist fehlgeschlagen. Versuche es erneut.',
      };
}

/// Quellen der Lebensmittelsuche.
enum FoodSourceFilter { all, bls, openFoodFacts }

/// Wie ein Hinzufügen bestätigt wird.
@immutable
class NutritionAddFeedback {
  const NutritionAddFeedback({this.message, this.undoable = false});

  /// Ersetzt die Standardbestätigung „„Name“ hinzugefügt.“.
  final String? message;

  /// Die Bestätigung bietet „Rückgängig“ an: beim Hinzufügen ohne
  /// Zwischenschritt und im Modus „Mehrere hinzufügen“.
  final bool undoable;
}

/// „Rückgängig“ für ein Hinzufügen: genau die dabei angelegten Einträge an
/// [localDate]. Lässt sich einmal einlösen
/// ([NutritionViewModel.undoAdded]).
class NutritionUndo {
  NutritionUndo({required this.localDate, required List<String> entryIds})
    : entryIds = List.unmodifiable(entryIds);

  /// Tag, an dem die Einträge angelegt wurden; gilt auch, wenn inzwischen
  /// ein anderer Tag angezeigt wird.
  final String localDate;
  final List<String> entryIds;
  bool _redeemed = false;
}

/// Art einer Statusmeldung.
enum NutritionStatusKind {
  /// Eine Aktion hat gegriffen; der Screen bestätigt sie kurz.
  success,

  /// Etwas wurde entfernt, archiviert oder verworfen.
  removal,

  /// Hinweis zum laufenden Werkzeug, etwa „Keine Treffer“.
  info,
}

enum NutritionErrorOperation {
  day,
  diary,

  /// Wasser-Karte und Korrektur-Sheet.
  water,
  entry,
  planning,
  search,
  barcode,
  estimate,
  label,

  /// Gespeicherte Lebensmittel: Lesezeichen, Liste, Formular, Bibliothek.
  savedFood,
}

/// Wie lange eine bewusst gewählte Mahlzeit gilt, bevor „+“ wieder nach
/// Tageszeit vorwählt; ein spätes Frühstück um 10:40 bleibt so Frühstück.
const mealChoiceStickiness = Duration(minutes: 45);

/// Grenzen der Mahlzeiten nach Tageszeit (Minuten nach Mitternacht): bis
/// 10:30 Frühstück, bis 14:30 Mittag, bis 17:00 Snacks, bis 22:00 Abend,
/// danach Snacks.
const breakfastUntilMinute = 10 * 60 + 30;
const lunchUntilMinute = 14 * 60 + 30;
const afternoonSnacksUntilMinute = 17 * 60;
const dinnerUntilMinute = 22 * 60;

/// Mahlzeit, die zur Uhrzeit von [time] passt. Wie [localDateOf] gilt die
/// Uhrzeit des Werts selbst, ohne Umrechnung.
NutritionMeal mealForTime(DateTime time) {
  final minute = time.hour * 60 + time.minute;
  if (minute < breakfastUntilMinute) return NutritionMeal.breakfast;
  if (minute < lunchUntilMinute) return NutritionMeal.lunch;
  if (minute < afternoonSnacksUntilMinute) return NutritionMeal.snacks;
  if (minute < dinnerUntilMinute) return NutritionMeal.dinner;
  return NutritionMeal.snacks;
}

/// `JJJJ-MM-TT` des Kalendertags von [date].
String localDateOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Der Nutzer hat die erneut erfragte KI-Zustimmung abgelehnt.
final class _AiConsentDeclined implements Exception {
  const _AiConsentDeclined();
}

/// Das Formular wurde geschlossen, während die Aufnahme noch lief.
final class _CaptureAbandoned implements Exception {
  const _CaptureAbandoned();
}
