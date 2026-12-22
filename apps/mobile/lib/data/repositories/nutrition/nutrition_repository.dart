import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../domain/models/nutrition/activity_suggestions.dart';
import '../../../domain/models/nutrition/day_target.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/nutrition_averages.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/nutrition/recent_foods.dart';
import '../../../domain/models/nutrition/saved_food.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../../services/platform/platform_ports.dart';
import '../cardio/cardio_repository.dart' show cardioSessionAggregateType;
import '../health/daily_activity_repository.dart';
import '../sync/day_adoption.dart' show dailyCheckInAggregateType;
import '../sync/day_row_selection.dart';
import '../sync/local_sync_store.dart';
import 'bls_food_catalog.dart';
import 'nutrition_preferences.dart';
import 'saved_food_repository.dart';
import 'water_intake_repository.dart';

export '../../../domain/models/nutrition/recent_foods.dart'
    show RecentFood, RecentPortion;
export '../../../domain/models/nutrition/saved_food.dart';
export 'saved_food_repository.dart'
    show SavedFoodEntryDraft, SavedFoodRejectedException, StoredSavedFood;

typedef NutritionIdFactory = String Function();

/// Speichern eines Tages ist gescheitert; [message] ist für den Nutzer.
class NutritionSaveException implements Exception {
  const NutritionSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _invalidCalendarDayMessage = 'Ungültiger Kalendertag.';
const _nutritionDayType = 'nutrition-day';
const _reusableMealType = 'reusable-meal';
const _nutritionTargetScheduleType = 'nutrition-target-schedule';
const _dayTemplateType = 'nutrition-day-template';
const _workoutType = 'workout';

/// Liest die Rhythmus-Vorschau aus den lokalen Trainingsdaten.
typedef ScheduleProjectionReader =
    Future<TrainingScheduleProjection> Function();

/// Wie eine Vorlage auf einen Tag mit Einträgen angewendet wird.
enum TemplateApplyMode { replace, append }

abstract interface class NutritionOnlineProvider {
  Future<List<NutritionFood>> searchFoods(String query);
  Future<NutritionFood?> lookupBarcode(String barcode);
  Future<MealEstimateDraft> estimateMeal(String description);
  Future<MealEstimateDraft> estimateMealImage({
    required Uint8List image,
    required String mimeType,
  });
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  });
}

class NutritionFood {
  const NutritionFood({
    required this.name,
    required this.brand,
    required this.per100Grams,
    required this.source,
    this.pieceGrams,
    this.catalogCode,
  });
  final String name;
  final String? brand;
  final NutritionTotals per100Grams;
  final NutritionSource source;

  /// Gewicht eines Stücks, z. B. aus der Portionsgröße oder einem früheren
  /// Eintrag; null, wenn nur Gramm sinnvoll sind.
  final double? pieceGrams;

  /// Code des lokalen Katalogs (BLS), z. B. „F110100“; nur zur Laufzeit für
  /// Lesezeichen und Dubletten, nicht im Eintrag gespeichert.
  final String? catalogCode;
}

/// Einträge einer Mahlzeit an einem früheren Tag, Quelle für „Wie gestern“.
typedef PreviousMeal = ({String localDate, List<NutritionEntry> entries});

/// Treffer der lokalen Suche; [partial], wenn keiner alle Wörter enthält.
class LocalFoodSearch {
  const LocalFoodSearch({required this.foods, this.partial = false});

  static const empty = LocalFoodSearch(foods: []);

  final List<NutritionFood> foods;
  final bool partial;
}

class MealEstimateDraft {
  const MealEstimateDraft({
    required this.components,
    required this.provider,
    required this.schemaVersion,
    required this.estimatedAtUtc,
  });
  final List<NutritionEstimateComponent> components;
  final String provider;
  final String schemaVersion;
  final DateTime estimatedAtUtc;
}

class NutritionEstimateComponent {
  const NutritionEstimateComponent({
    required this.name,
    required this.amountGrams,
    required this.totals,
    required this.confidence,
    required this.dataGaps,
    this.sourceUrl,
    this.pieceCount,
    this.pieceGrams,
  });
  final String name;
  final double amountGrams;
  final NutritionTotals totals;
  final String confidence;
  final List<String> dataGaps;
  final String? sourceUrl;

  /// Gezählte Stücke („4 Eier“) mit Gewicht je Stück; sonst null.
  final double? pieceCount;
  final double? pieceGrams;

  /// „fddb.info“ aus der Quelle, ohne „www.“; null ohne Quelle.
  String? get sourceHost {
    final host = Uri.tryParse(sourceUrl ?? '')?.host;
    if (host == null || host.isEmpty) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}

class NutritionLabelFieldDraft {
  const NutritionLabelFieldDraft({
    required this.originalValue,
    required this.per100Grams,
    required this.status,
    required this.evidence,
  });
  final double? originalValue;
  final double? per100Grams;
  final String status;
  final String? evidence;
}

class NutritionLabelScanDraft {
  const NutritionLabelScanDraft({
    required this.basis,
    required this.servingMassGrams,
    required this.kilocalories,
    required this.proteinGrams,
    required this.carbohydrateGrams,
    required this.fatGrams,
    this.saltGrams = const NutritionLabelFieldDraft(
      originalValue: null,
      per100Grams: null,
      status: 'Missing',
      evidence: null,
    ),
    this.fiberGrams = const NutritionLabelFieldDraft(
      originalValue: null,
      per100Grams: null,
      status: 'Missing',
      evidence: null,
    ),
    required this.canConfirm,
    required this.provider,
    required this.providerModelVersion,
    required this.parserVersion,
    required this.scannedAtUtc,
  });
  final String basis;
  final double? servingMassGrams;
  final NutritionLabelFieldDraft kilocalories;
  final NutritionLabelFieldDraft proteinGrams;
  final NutritionLabelFieldDraft carbohydrateGrams;
  final NutritionLabelFieldDraft fatGrams;
  final NutritionLabelFieldDraft saltGrams;
  final NutritionLabelFieldDraft fiberGrams;
  final bool canConfirm;
  final String provider;
  final String providerModelVersion;
  final String parserVersion;
  final DateTime scannedAtUtc;

  NutritionTotals? get confirmedPer100Grams {
    final kcal = kilocalories.per100Grams;
    // 0 kcal ist gültig (z. B. Mineralwasser); fehlende Energie ist null.
    if (!canConfirm || kcal == null || !kcal.isFinite || kcal < 0) return null;
    return NutritionTotals(
      kilocalories: kcal,
      proteinGrams: proteinGrams.per100Grams,
      carbohydrateGrams: carbohydrateGrams.per100Grams,
      fatGrams: fatGrams.per100Grams,
      saltGrams: saltGrams.per100Grams,
      fiberGrams: fiberGrams.per100Grams,
    );
  }
}

/// A capture stays in memory and is deliberately not serializable into local resources or outbox.
class NutritionImageReview {
  NutritionImageReview({
    required Uint8List bytes,
    required this.mimeType,
    required this.capturedAtUtc,
  }) : bytes = Uint8List.fromList(bytes) {
    if (bytes.isEmpty ||
        bytes.length > 8 * 1024 * 1024 ||
        !{'image/jpeg', 'image/png'}.contains(mimeType)) {
      throw const FormatException(
        'Das Bild muss ein unterstütztes JPEG/PNG mit höchstens 8 MiB sein.',
      );
    }
  }
  final Uint8List bytes;
  final String mimeType;
  final DateTime capturedAtUtc;
  void clear() => bytes.fillRange(0, bytes.length, 0);
}

class NutritionSnapshot {
  const NutritionSnapshot({
    required this.day,
    required this.meals,
    required this.targetSchedule,
    this.recentFoods = const [],
    this.dayTarget,
    this.automaticDayKind = NutritionDayKind.rest,
    this.templates = const [],
    this.suggestedTemplate,
    this.previousMeals = const {},
    this.waterMl = 0,
    this.savedFoods = const [],
    this.savedFoodAmounts = const {},
    this.activeEnergyKcal,
  });
  final NutritionDay day;

  /// Aktive Energie des Tages aus Apple Health, bisher; null ohne Daten. Am
  /// heutigen Tag zeigt sie die Vorschau des Aktivitätsausgleichs von morgen.
  final int? activeEnergyKcal;

  /// Getrunkenes Wasser des Tages in ml; 0 ohne Eintrag.
  final int waterMl;

  /// Derselbe Stand mit neuer Wassermenge, ohne den Tag neu zu lesen.
  NutritionSnapshot withWater(int amountMl) => NutritionSnapshot(
    day: day,
    meals: meals,
    targetSchedule: targetSchedule,
    recentFoods: recentFoods,
    dayTarget: dayTarget,
    automaticDayKind: automaticDayKind,
    templates: templates,
    suggestedTemplate: suggestedTemplate,
    previousMeals: previousMeals,
    waterMl: amountMl,
    savedFoods: savedFoods,
    savedFoodAmounts: savedFoodAmounts,
    activeEnergyKcal: activeEnergyKcal,
  );
  final List<({String id, ReusableMeal value})> meals;
  final NutritionTargetSchedule? targetSchedule;

  /// Zuletzt verwendete Lebensmittel mit gewohnter Menge, neueste zuerst,
  /// auch manuell erfasste.
  final List<RecentFood> recentFoods;

  /// Ziel des Tages nach Tagesart; null ohne Ziele.
  final NutritionDayTargetResult? dayTarget;

  /// Tagesart ohne Festlegung, für „Automatisch (…)“.
  final NutritionDayKind automaticDayKind;

  /// Tagesvorlagen, zuletzt geänderte zuerst.
  final List<NutritionDayTemplate> templates;

  /// Vorlage, die zur Tagesart des leeren Tages passt (nur heute und künftig).
  final NutritionDayTemplate? suggestedTemplate;

  /// Nur heute: je Mahlzeit der jüngste der sechs Vortage, an dem sie
  /// Einträge hatte, für „Wie gestern“.
  final Map<NutritionMeal, PreviousMeal> previousMeals;

  /// Gespeicherte Lebensmittel in Anzeige-Reihenfolge, auch archivierte.
  final List<StoredSavedFood> savedFoods;

  /// Standardmenge je aktivem gespeicherten Lebensmittel (ID → Menge).
  final Map<String, SavedFoodAmount> savedFoodAmounts;

  /// Aktive gespeicherte Lebensmittel in Anzeige-Reihenfolge.
  List<StoredSavedFood> get activeSavedFoods => [
    for (final food in savedFoods)
      if (!food.value.isArchived) food,
  ];

  /// Archivierte gespeicherte Lebensmittel in Anzeige-Reihenfolge.
  List<StoredSavedFood> get archivedSavedFoods => [
    for (final food in savedFoods)
      if (food.value.isArchived) food,
  ];
}

/// Local-first diary, reusable meals and target phases over the account-bound SQLite outbox.
class NutritionRepository {
  NutritionRepository({
    required this.store,
    this.online,
    this.capture,
    NutritionIdFactory? ids,
    DateTime Function()? clock,
    this.scheduleProjection,
    this.localFoods,
  }) : ids = ids ?? _newUuidV4,
       clock = clock ?? DateTime.now;

  final LocalSyncStore store;

  /// Rhythmus und Trainings für die Tagesart; ohne zählt jeder Tag ohne
  /// Festlegung als Ruhetag.
  final ScheduleProjectionReader? scheduleProjection;
  final NutritionOnlineProvider? online;

  /// Allgemeine Lebensmittel ohne Netz (BLS); ohne Katalog keine lokale Suche.
  final LocalFoodCatalog? localFoods;
  final CapturePlatform? capture;
  final NutritionIdFactory ids;
  final DateTime Function() clock;

  /// Tagesaktivität aus Apple Health; hier nur gelesen, für den
  /// Aktivitätsausgleich.
  late final DailyActivityRepository _dailyActivity = DailyActivityRepository(
    store: store,
    ids: ids,
    clock: clock,
  );

  /// Wassermenge je Tag (eigene Sync-Ressource).
  late final WaterIntakeRepository water = WaterIntakeRepository(
    store: store,
    ids: ids,
    clock: clock,
  );

  /// Gespeicherte Lebensmittel (eigene und gemerkte, eigene Sync-Ressource).
  late final SavedFoodRepository savedFoods = SavedFoodRepository(
    store: store,
    ids: ids,
    clock: clock,
    days: _allDays,
  );

  /// Beobachtet die gespeicherten Lebensmittel in Anzeige-Reihenfolge
  /// (Kategorie, Name); archivierte nur mit [includeArchived].
  Stream<List<StoredSavedFood>> watchSavedFoods({
    bool includeArchived = false,
  }) => savedFoods.watch(includeArchived: includeArchived);

  /// Gespeicherte Lebensmittel, gefiltert nach Text in Name oder Marke und
  /// Kategorie; archivierte nur mit [includeArchived].
  Future<List<StoredSavedFood>> listSavedFoods({
    bool includeArchived = false,
    String? query,
    SavedFoodCategory? category,
  }) => savedFoods.list(
    includeArchived: includeArchived,
    query: query,
    category: category,
  );

  /// Das aktive gespeicherte Lebensmittel mit [barcode], ohne Netz.
  Future<StoredSavedFood?> findSavedFoodByBarcode(String barcode) =>
      savedFoods.findByBarcode(barcode);

  /// Legt ein gespeichertes Lebensmittel an oder ersetzt [id]; siehe
  /// [SavedFoodRepository.save].
  Future<String> saveSavedFood(SavedFood input, {String? id}) =>
      savedFoods.save(input, id: id);

  Future<void> archiveSavedFood(String id) => savedFoods.archive(id);

  Future<void> restoreSavedFood(String id) => savedFoods.restore(id);

  /// Gewohnte Menge eines gespeicherten Lebensmittels aus den eigenen
  /// Einträgen, sonst erste Portion, sonst 100 g.
  Future<SavedFoodAmount> defaultAmountFor(String savedFoodId) =>
      savedFoods.defaultAmountFor(savedFoodId);

  /// Snapshot und Standardmenge für einen Eintrag aus einem gespeicherten
  /// Lebensmittel; der Eintrag verweist danach nicht auf das Lebensmittel.
  Future<SavedFoodEntryDraft> entryDraftFromSavedFood(
    String savedFoodId, {
    String? scannedBarcode,
  }) => savedFoods.entryDraftFor(savedFoodId, scannedBarcode: scannedBarcode);

  /// Gerätelokale Einstellungen der Ernährung (z. B. Wasser erfassen).
  late final NutritionPreferences preferences = NutritionPreferences(
    store: store,
  );

  /// Aktivitätsvorschläge für den Bedarfsrechner aus den lokalen Check-ins,
  /// der Tagesaktivität aus Apple Health, Trainings und Cardio-Einheiten, also
  /// auch ohne Netz. [onDate] ist ohne Angabe heute.
  ///
  /// Check-in und Tagesaktivität liefern je eine Schrittzeile pro Tag; die
  /// Vorschlagsregel nimmt je Tag die höhere. Die aktive Energie der
  /// Tagesaktivität fließt nicht ein.
  Future<ActivitySuggestion> readActivitySuggestion({LocalDay? onDate}) async {
    final checkIns = onePerLocalDate(
      await store.readAggregates(dailyCheckInAggregateType),
    );
    final activityDays = onePerLocalDate(
      await store.readAggregates(dailyActivityAggregateType),
    );
    return ActivitySuggestions.suggest(
      stepDays: [
        for (final row in [...checkIns, ...activityDays])
          ?_stepDay(row.workingCopy),
      ],
      activities: [
        ...await _recordedActivities(
          _workoutType,
          (_) => EnergyActivityKinds.strength,
        ),
        // Die gespeicherte Sportart unverändert, auch eine, die diese
        // App-Version noch nicht kennt.
        ...await _recordedActivities(
          cardioSessionAggregateType,
          (json) => json['activityType'] as String?,
        ),
      ],
      onDate: onDate ?? LocalDay.of(clock().toLocal()),
    );
  }

  /// Ein Tag mit Schrittwert; Zeilen ohne lesbares Datum zählen nicht, damit
  /// eine einzelne kaputte Zeile nicht den ganzen Vorschlag verhindert.
  static ActivityStepDay? _stepDay(Object? workingCopy) {
    if (workingCopy is! Map<String, dynamic>) return null;
    final localDate = workingCopy['localDate'];
    if (localDate is! String) return null;
    final steps = workingCopy['steps'];
    return ActivityStepDay(
      localDate: LocalDay.parse(localDate),
      steps: steps is num ? steps.toInt() : null,
    );
  }

  /// Summe der Pausen einer Cardio-Einheit; ohne lesbare Pausen keine.
  static Duration _pausedOf(Map<String, dynamic> json) {
    final pauses = json['pauses'];
    if (pauses is! List) return Duration.zero;
    var seconds = 0;
    for (final pause in pauses) {
      if (pause is! Map<String, dynamic>) continue;
      final start = pause['startOffsetSeconds'];
      final end = pause['endOffsetSeconds'];
      if (start is num && end is num && end > start) {
        seconds += (end - start).toInt();
      }
    }
    return Duration(seconds: seconds);
  }

  /// Nicht gelöschte Einheiten eines Typs; sie gehören zum lokalen Tag, an dem
  /// sie begonnen haben. Zeilen ohne lesbaren Beginn oder Art zählen nicht.
  Future<List<RecordedActivity>> _recordedActivities(
    String aggregateType,
    String? Function(Map<String, dynamic> json) kindOf,
  ) async {
    final result = <RecordedActivity>[];
    for (final row in await store.readAggregates(aggregateType)) {
      final json = row.workingCopy;
      if (json is! Map<String, dynamic> || json['deletedAtUtc'] != null) {
        continue;
      }
      final started = DateTime.tryParse(json['startedAtUtc'] as String? ?? '');
      final kind = kindOf(json);
      if (started == null || kind == null) continue;
      final ended = DateTime.tryParse(json['endedAtUtc'] as String? ?? '');
      result.add(
        RecordedActivity(
          kind: kind,
          startedAtUtc: started.toUtc(),
          endedAtUtc: ended?.toUtc(),
          localDate: localDayOfUtc(started.toUtc()),
          paused: _pausedOf(json),
        ),
      );
    }
    return result;
  }

  Future<NutritionSnapshot> read(String localDate) async {
    if (!isValidLocalDate(localDate)) {
      throw const NutritionValidationException({
        'localDate': _invalidCalendarDayMessage,
      });
    }
    final dayRow = await _dayRow(localDate);
    final day = dayRow == null
        ? NutritionDay(localDate: localDate, entries: const [])
        : NutritionDay.fromJson(_map(dayRow.workingCopy));
    final mealRows = await store.readAggregates(_reusableMealType);
    final meals =
        [
          for (final row in mealRows)
            (
              id: row.aggregateId,
              value: ReusableMeal.fromJson(_map(row.workingCopy)),
            ),
        ]..sort(
          (a, b) =>
              a.value.name.toLowerCase().compareTo(b.value.name.toLowerCase()),
        );
    final schedule = await _readTargetSchedule();
    final projection = await readProjection();
    final templates = await readTemplates();
    final automatic = automaticDayKind(LocalDay.parse(localDate), projection);
    final kind = day.dayKind ?? automatic;
    // Ein Durchlauf über alle Tage für „Zuletzt verwendet“, „Wie gestern“
    // und die Standardmengen gespeicherter Lebensmittel.
    final history = await _allDays();
    final savedFoodList = await savedFoods.list(includeArchived: true);
    final activity = await readActivityHistory(history);
    return NutritionSnapshot(
      day: day,
      meals: List.unmodifiable(meals),
      targetSchedule: schedule,
      recentFoods: recentFoodsFrom(history, limit: 20),
      previousMeals: localDate == _dateString(clock())
          ? _previousMeals(history, localDate)
          : const {},
      dayTarget: dayTarget(
        localDate: localDate,
        targets: schedule,
        manualKind: day.dayKind,
        projection: projection,
        activity: activity,
      ),
      activeEnergyKcal: activity.activeEnergyKcal[localDate],
      automaticDayKind: automatic,
      templates: templates,
      suggestedTemplate:
          day.entries.isNotEmpty ||
              localDate.compareTo(_dateString(clock())) < 0
          ? null
          : templates.where((item) => item.dayKind == kind).firstOrNull,
      waterMl: await water.read(localDate),
      savedFoods: List.unmodifiable(savedFoodList),
      savedFoodAmounts: Map.unmodifiable(
        savedFoodDefaultAmounts([
          for (final food in savedFoodList)
            if (!food.value.isArchived) food,
        ], history),
      ),
    );
  }

  /// Lokale Tage von [from] bis [to] einschließlich ohne Zielphasen, etwa
  /// für das Restkoffein der Vortage (#752). Tage ohne Eintrag fehlen.
  Future<List<NutritionDay>> readDaysBetween(String from, String to) async {
    if (!isValidLocalDate(from) || !isValidLocalDate(to)) {
      throw const NutritionValidationException({
        'localDate': _invalidCalendarDayMessage,
      });
    }
    return _readDaysBetween(from, to);
  }

  /// Frühester und spätester lokaler Tag mit mindestens einem
  /// Koffein-Eintrag, für die Grenzen des Koffeinverlaufs; beide null ohne
  /// Koffein.
  Future<({String? first, String? last})> readCaffeineBounds() async {
    String? first;
    String? last;
    for (final day in await _allDays()) {
      if (!day.entries.any((e) => e.totals.caffeineMilligrams != null)) {
        continue;
      }
      final date = day.localDate;
      if (first == null || date.compareTo(first) < 0) first = date;
      if (last == null || date.compareTo(last) > 0) last = date;
    }
    return (first: first, last: last);
  }

  /// Rhythmus-Vorschau für die Tagesart. Fehlen Trainingsdaten, zählt jeder
  /// Tag ohne Festlegung als Ruhetag, statt das Essen-Tab zu blockieren.
  Future<TrainingScheduleProjection> readProjection() async {
    final reader = scheduleProjection;
    if (reader != null) {
      try {
        return await reader();
      } on Object {
        // Fällt unten auf eine leere Vorschau zurück.
      }
    }
    return TrainingScheduleProjection(
      schedule: null,
      plans: const [],
      workouts: const [],
      today: LocalDay.of(clock()),
    );
  }

  /// Alle lokalen Tage von [from] bis [to] (einschließlich) in einem
  /// Durchlauf, dazu die Zielphasen. Für den Kalender; braucht keine
  /// Verbindung. Tage ohne Eintrag fehlen.
  Future<({List<NutritionDay> days, NutritionTargetSchedule? targets})>
  readDays(String from, String to) async {
    if (!isValidLocalDate(from) || !isValidLocalDate(to)) {
      throw const NutritionValidationException({
        'localDate': _invalidCalendarDayMessage,
      });
    }
    return (
      days: await _readDaysBetween(from, to),
      targets: await _readTargetSchedule(),
    );
  }

  /// Durchschnitte der letzten 7 und 30 Tage aus den lokalen Tagen (offline).
  Future<NutritionAveragesOverview> readAverages(String today) async {
    if (!isValidLocalDate(today)) {
      throw const NutritionValidationException({
        'localDate': _invalidCalendarDayMessage,
      });
    }
    // 29 Tage mehr: der Verlauf des Aktivitätsausgleichs des ältesten Tages.
    final days = await _readDaysBetween(shiftLocalDate(today, -59), today);
    return NutritionAveragesOverview(
      days: days,
      schedule: await _readTargetSchedule(),
      today: today,
      projection: await readProjection(),
      activity: await readActivityHistory(days),
    );
  }

  /// Eingaben des Aktivitätsausgleichs: aktive Energie aller Tage und die
  /// gewählten Tagesarten aus [days].
  Future<ActivityHistory> readActivityHistory(List<NutritionDay> days) async =>
      ActivityHistory.from(
        activity: await _dailyActivity.readAll(),
        days: days,
      );

  /// Lokale Tage von [from] bis [to] einschließlich; jede Zeile wird nur
  /// einmal dekodiert.
  Future<List<NutritionDay>> _readDaysBetween(String from, String to) async {
    final days = <NutritionDay>[];
    final rows = onePerLocalDate(await store.readAggregates(_nutritionDayType));
    for (final row in rows) {
      final body = _map(row.workingCopy);
      final date = body['localDate'];
      if (date is String &&
          date.compareTo(from) >= 0 &&
          date.compareTo(to) <= 0) {
        days.add(NutritionDay.fromJson(body));
      }
    }
    return days;
  }

  /// Zuletzt verwendete Lebensmittel mit gewohnter Menge, auch manuell
  /// erfasste. Neueste zuerst nach dem Kalendertag des Eintrags (nicht nach
  /// der letzten Änderung des Tages), innerhalb eines Tages die spätere
  /// Mahlzeit und Position zuerst. Gleich sind Name, Marke und Barcode.
  Future<List<RecentFood>> recentFoodUses({int limit = 20}) async {
    if (limit < 1 || limit > 50) throw RangeError.range(limit, 1, 50, 'limit');
    return recentFoodsFrom(await _allDays(), limit: limit);
  }

  /// Alle lokalen Tage, jede Zeile einmal dekodiert.
  Future<List<NutritionDay>> _allDays() async => [
    for (final row in onePerLocalDate(
      await store.readAggregates(_nutritionDayType),
    ))
      NutritionDay.fromJson(_map(row.workingCopy)),
  ];

  /// Je Mahlzeit der jüngste Tag von [localDate] − 6 bis − 1 mit Einträgen
  /// in ihr; sechs Tage, damit der Wochentag eindeutig bleibt.
  static Map<NutritionMeal, PreviousMeal> _previousMeals(
    List<NutritionDay> days,
    String localDate,
  ) {
    final recent = _daysBetween(
      days,
      from: shiftLocalDate(localDate, -6),
      to: shiftLocalDate(localDate, -1),
    );
    final result = <NutritionMeal, PreviousMeal>{};
    for (final day in recent) {
      for (final meal in NutritionMeal.values) {
        if (result.containsKey(meal)) continue;
        final entries = _mealEntries(day, meal);
        if (entries.isNotEmpty) {
          result[meal] = (
            localDate: day.localDate,
            entries: List.unmodifiable(entries),
          );
        }
      }
    }
    return Map.unmodifiable(result);
  }

  /// Tage von [from] bis einschließlich [to], der jüngste zuerst.
  static List<NutritionDay> _daysBetween(
    List<NutritionDay> days, {
    required String from,
    required String to,
  }) => [
    for (final day in days)
      if (day.localDate.compareTo(from) >= 0 &&
          day.localDate.compareTo(to) <= 0)
        day,
  ]..sort((a, b) => b.localDate.compareTo(a.localDate));

  /// Einträge von [meal] an [day] in ihrer Reihenfolge.
  static List<NutritionEntry> _mealEntries(
    NutritionDay day,
    NutritionMeal meal,
  ) => [
    for (final entry in day.entries)
      if (entry.meal == meal) entry,
  ]..sort((a, b) => a.position.compareTo(b.position));

  /// Kopiert die Einträge von [meal] am Tag [fromDate] mit neuen IDs ans
  /// Ende derselben Mahlzeit am Tag [toDate]. Menge, Stück, Nährwerte, Marke
  /// und Quelle bleiben; ein manueller Eintrag bleibt manuell. Liest den
  /// Quelltag erst jetzt, damit die Kopie dem aktuellen Stand entspricht.
  /// Liefert die IDs der angelegten Kopien in ihrer Reihenfolge; Einträge,
  /// die währenddessen ein Sync brachte, gehören nicht dazu.
  Future<List<String>> copyMealFromDay({
    required String fromDate,
    required String toDate,
    required NutritionMeal meal,
  }) => _serializedDay(() async {
    final (row: _, day: source) = await _readDay(fromDate);
    final copied = _mealEntries(source, meal);
    if (copied.isEmpty) return const <String>[];
    final (row: dayRow, :day) = await _readDay(toDate);
    if (day.entries.length + copied.length > maxEntriesPerDay) {
      throw const NutritionValidationException({
        'entries': 'Ein Tag kann höchstens 200 Einträge haben.',
      });
    }
    // Je Versuch neu: Eine Wiederholung nach einem Sync legt neue IDs an.
    final created = _copiesAtEnd(day, meal, copied, newEntryTime(toDate, meal));
    await _saveDay(day.withEntries([...day.entries, ...created]), dayRow);
    return [for (final entry in created) entry.entryId];
  });

  /// Kopien von [entries] mit neuen IDs, hinter den bisherigen Einträgen von
  /// [meal] an [day].
  List<NutritionEntry> _copiesAtEnd(
    NutritionDay day,
    NutritionMeal meal,
    List<NutritionEntry> entries,
    NutritionTime localTime,
  ) {
    var position = day.entries
        .where((item) => item.meal == meal)
        .fold<int>(
          0,
          (max, item) => item.position >= max ? item.position + 1 : max,
        );
    return [
      for (final entry in entries)
        NutritionEntry(
          entryId: ids(),
          meal: meal,
          position: position++,
          productName: entry.productName,
          brand: entry.brand,
          amountGrams: entry.amountGrams,
          per100Grams: entry.per100Grams,
          source: entry.source,
          pieceGrams: entry.pieceGrams,
          pieceCount: entry.pieceCount,
          localTime: localTime,
        ),
    ];
  }

  /// Hintereinander laufende Lesen-Ändern-Schreiben-Abläufe auf Ernährungstage.
  /// Zwei schnelle Aktionen auf denselben Tag lesen sonst denselben Stand, und
  /// die zweite überschreibt die erste.
  Future<void>? _dayLock;

  /// Läuft nach dem Lesen und vor dem Commit eines Tages; nur für Tests, die
  /// ein Wettrennen mit dem Sync nachstellen.
  @visibleForTesting
  Future<void> Function()? beforeDayCommitForTesting;

  /// Wie oft ein Tag neu gelesen und erneut geschrieben wird, wenn ein Pull
  /// oder eine Bestätigung ihn zwischen Lesen und Schreiben ändert.
  static const _maxDayAttempts = 3;

  /// Wartet auf den vorigen Ablauf, ohne dessen Fehler zu übernehmen.
  ///
  /// Bewusst kein `_queue.then(...)` wie in [WaterIntakeRepository]: Dort
  /// läuft jede Aktion über einen Mikrotask-Umweg, auch ohne wartenden
  /// Vorgänger. In den Widget-Tests der Vorlagen
  /// (`nutrition_targets_templates_test`) bleibt dieser Umweg in der
  /// Fake-Async-Zone hängen. Hier startet die Aktion ohne Vorgänger sofort.
  Future<T> _serializedDay<T>(Future<T> Function() action) async {
    final previous = _dayLock;
    final mine = Completer<void>();
    _dayLock = mine.future;
    if (previous != null) await previous;
    try {
      return await _retryingDay(action);
    } finally {
      if (identical(_dayLock, mine.future)) _dayLock = null;
      mine.complete();
    }
  }

  /// Wiederholt [action] mit frisch gelesenem Stand, wenn der Tag beim Commit
  /// nicht mehr dem gelesenen entspricht.
  Future<T> _retryingDay<T>(Future<T> Function() action) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await action();
      } on LocalResourceChangedException {
        if (attempt >= _maxDayAttempts) {
          throw const NutritionSaveException(
            'Der Tag hat sich gerade beim Synchronisieren geändert. '
            'Bitte versuche es noch einmal.',
          );
        }
      }
    }
  }

  /// Zeile und Tag von [localDate]. Die Version der Zeile hält fest, auf
  /// welchem Stand der Aufrufer ändert; [_saveDay] prüft sie beim Commit.
  Future<({LocalAggregateEnvelope<Object?>? row, NutritionDay day})> _readDay(
    String localDate,
  ) async {
    if (!isValidLocalDate(localDate)) {
      throw const NutritionValidationException({
        'localDate': _invalidCalendarDayMessage,
      });
    }
    final row = await _dayRow(localDate);
    return (
      row: row,
      day: row == null
          ? NutritionDay(localDate: localDate, entries: const [])
          : NutritionDay.fromJson(_map(row.workingCopy)),
    );
  }

  /// Zeile von [localDate]. Eine vom Server bestätigte Zeile geht vor: Übernahm
  /// der Pull einen lokalen Tag nicht, gehen Änderungen an die Serverzeile
  /// statt an die abgelehnte Anlage (wie WaterIntakeRepository._readDay).
  Future<LocalAggregateEnvelope<Object?>?> _dayRow(String localDate) async {
    return pickDayRow(await store.readAggregates(_nutritionDayType), localDate);
  }

  /// Uhrzeit eines neuen Eintrags an [localDate] ohne Angabe des Nutzers:
  /// heute die aktuelle lokale Uhrzeit, sonst die Standardzeit von [meal].
  NutritionTime newEntryTime(String localDate, NutritionMeal meal) {
    final now = clock();
    return localDate == _dateString(now)
        ? NutritionTime.fromDateTime(now)
        : NutritionTime.defaultFor(meal);
  }

  /// Ein neuer Eintrag ohne Uhrzeit erhält [newEntryTime]; ein bestehender
  /// behält, was er trägt.
  Future<void> saveEntry(String localDate, NutritionEntry entry) =>
      _serializedDay(() async {
        final (:row, :day) = await _readDay(localDate);
        final isNew = !day.entries.any((item) => item.entryId == entry.entryId);
        final timed = isNew && entry.localTime == null
            ? entry.copyWith(localTime: newEntryTime(localDate, entry.meal))
            : entry;
        await _saveDay(day.replace(timed), row);
      });

  Future<void> removeEntry(String localDate, String entryId) =>
      _serializedDay(() async {
        final (:row, :day) = await _readDay(localDate);
        if (!day.entries.any((entry) => entry.entryId == entryId)) return;
        await _saveDay(day.remove(entryId), row);
      });

  Future<void> moveEntry(
    String localDate,
    String entryId,
    NutritionMeal meal,
    int position,
  ) => _serializedDay(() async {
    final (:row, :day) = await _readDay(localDate);
    await _saveDay(day.move(entryId, meal, position), row);
  });

  /// [existing] ist die Zeile, auf der der Aufrufer geändert hat (null für
  /// einen neuen Tag). Hat sie sich beim Commit geändert, wirft der Store
  /// [LocalResourceChangedException]; ein neuer Tag erwartet, dass noch keine
  /// Zeile mit der neuen ID und keine andere Zeile für sein Datum existiert.
  Future<void> _saveDay(
    NutritionDay day,
    LocalAggregateEnvelope<Object?>? existing,
  ) async {
    final aggregateId = existing?.aggregateId ?? ids();
    final now = clock().toUtc();
    final body = {
      ...day.toJson(),
      'updatedAtUtc': now.toIso8601String(),
      if (existing == null) 'createdAtUtc': now.toIso8601String(),
    };
    await beforeDayCommitForTesting?.call();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: _nutritionDayType,
        aggregateId: aggregateId,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: body,
        envelope: existing == null
            ? localEnvelope(aggregateId: aggregateId, workingCopy: body)
            : _pending(existing, body),
        // Hat sich der Tag seit dem Lesen geändert (z. B. durch den Sync),
        // schlägt das Speichern fehl, statt den neueren Stand zu überschreiben.
        // Ein neuer Tag erwartet zusätzlich, dass kein Pull den Servertag
        // desselben Datums unter anderer ID geschrieben hat; [_retryingDay]
        // liest dann neu und ändert die Serverzeile.
        resourceExpectations: [
          LocalResourceExpectation(
            aggregateType: _nutritionDayType,
            aggregateId: aggregateId,
            optimisticVersion: existing?.optimisticVersion,
            serverVersion: existing?.serverVersion,
          ),
          if (existing == null)
            LocalUniqueFieldExpectation(
              aggregateType: _nutritionDayType,
              aggregateId: aggregateId,
              field: 'localDate',
              value: day.localDate,
            ),
        ],
        createdAtUtc: now,
      ),
    );
  }

  Future<String> saveReusableMeal(ReusableMeal input, {String? id}) async {
    final existing = id == null
        ? null
        : await store.readAggregate(_reusableMealType, id);
    if (existing != null &&
        _map(existing.workingCopy)['status'] == 'Archived') {
      throw StateError('Archivierte Gerichte sind schreibgeschützt.');
    }
    final mealId = id ?? ids();
    final now = clock().toUtc().toIso8601String();
    final value = ReusableMeal(
      name: input.name,
      description: input.description,
      preparationNotes: input.preparationNotes,
      standardPortion: input.standardPortion,
      components: input.components,
      status: 'Active',
      createdAtUtc: existing == null
          ? now
          : _map(existing.workingCopy)['createdAtUtc'] as String?,
      updatedAtUtc: now,
    ).toJson();
    await _commitResource(
      type: _reusableMealType,
      id: mealId,
      value: value,
      existing: existing,
      operation: existing == null
          ? LocalMutationOperation.create
          : LocalMutationOperation.update,
    );
    return mealId;
  }

  Future<void> archiveReusableMeal(String id) async {
    final existing = await _required(_reusableMealType, id);
    final meal = ReusableMeal.fromJson(_map(existing.workingCopy));
    if (meal.status == 'Archived') return;
    final value = {
      ...meal.archived().toJson(),
      'updatedAtUtc': clock().toUtc().toIso8601String(),
    };
    await _commitResource(
      type: _reusableMealType,
      id: id,
      value: value,
      existing: existing,
      operation: LocalMutationOperation.update,
    );
  }

  Future<String> duplicateReusableMeal(
    String id, {
    required String name,
  }) async {
    final source = ReusableMeal.fromJson(
      _map((await _required(_reusableMealType, id)).workingCopy),
    );
    if (name.trim().isEmpty) {
      throw const NutritionValidationException({'name': 'Name erforderlich.'});
    }
    return saveReusableMeal(
      ReusableMeal(
        name: name,
        description: source.description,
        preparationNotes: source.preparationNotes,
        standardPortion: source.standardPortion,
        components: [
          for (var index = 0; index < source.components.length; index++)
            ReusableMealComponent(
              componentId: ids(),
              position: index,
              name: source.components[index].name,
              brand: source.components[index].brand,
              amountGrams: source.components[index].amountGrams,
              per100Grams: source.components[index].per100Grams,
              source: source.components[index].source,
              pieceGrams: source.components[index].pieceGrams,
              pieceCount: source.components[index].pieceCount,
            ),
        ],
      ),
    );
  }

  Future<String> createReusableMealFromDay({
    required String localDate,
    required NutritionMeal meal,
    required String name,
    String? description,
    double standardPortion = 1,
  }) async {
    final day = (await read(localDate)).day;
    final entries = day.entries.where((entry) => entry.meal == meal).toList();
    if (entries.isEmpty) {
      throw StateError('Die ausgewählte Mahlzeit enthält keine Einträge.');
    }
    return saveReusableMeal(
      ReusableMeal(
        name: name,
        description: description,
        standardPortion: standardPortion,
        components: [
          for (var index = 0; index < entries.length; index++)
            ReusableMealComponent(
              componentId: ids(),
              position: index,
              name: entries[index].productName,
              brand: entries[index].brand,
              amountGrams: entries[index].amountGrams,
              per100Grams: entries[index].per100Grams,
              source: entries[index].source,
              pieceGrams: entries[index].pieceGrams,
              pieceCount: entries[index].pieceCount,
            ),
        ],
      ),
    );
  }

  /// Legt die Bestandteile des Gerichts [mealId] als Einträge am Ende von
  /// [meal] an [localDate] an. Liefert die IDs der angelegten Einträge;
  /// Einträge, die währenddessen ein Sync brachte, gehören nicht dazu.
  Future<List<String>> copyReusableMealToDay({
    required String mealId,
    required String localDate,
    required NutritionMeal meal,
    double? portionScale,
  }) => _serializedDay(() async {
    final row = await _required(_reusableMealType, mealId);
    final reusable = ReusableMeal.fromJson(_map(row.workingCopy));
    if (reusable.status != 'Active') {
      throw StateError('Archivierte Gerichte können nicht übernommen werden.');
    }
    final scale = portionScale ?? reusable.standardPortion;
    if (!scale.isFinite || scale < .01 || scale > 100) {
      throw const NutritionValidationException({
        'portionScale': 'Portion muss zwischen 0,01 und 100 liegen.',
      });
    }
    final (row: dayRow, :day) = await _readDay(localDate);
    var position =
        day.entries
            .where((item) => item.meal == meal)
            .fold<int>(
              0,
              (max, item) => max > item.position ? max : item.position,
            ) +
        1;
    // Je Versuch neu: Eine Wiederholung nach einem Sync legt neue IDs an.
    final localTime = newEntryTime(localDate, meal);
    final created = [
      for (final component in reusable.components)
        _scaledEntry(component, meal, position++, scale, localTime),
    ];
    await _saveDay(day.withEntries([...day.entries, ...created]), dayRow);
    return [for (final entry in created) entry.entryId];
  });

  NutritionEntry _scaledEntry(
    ReusableMealComponent component,
    NutritionMeal meal,
    int position,
    double scale,
    NutritionTime localTime,
  ) {
    // Stückzahl mit der Portion skalieren; Gramm daraus ableiten, damit
    // beide zusammenpassen.
    final pieceGrams = component.pieceGrams;
    final pieceCount = component.pieceCount == null
        ? null
        : roundNutrition(component.pieceCount! * scale);
    return NutritionEntry(
      entryId: ids(),
      meal: meal,
      position: position,
      productName: component.name,
      brand: component.brand,
      amountGrams: pieceCount != null && pieceGrams != null
          ? gramsForPieces(pieceCount, pieceGrams)
          : roundNutrition(component.amountGrams * scale),
      per100Grams: component.per100Grams,
      source: component.source,
      pieceGrams: pieceGrams,
      pieceCount: pieceCount,
      localTime: localTime,
    );
  }

  /// Legt fest, ob der Tag als Trainings- oder Ruhetag zählt; null hebt die
  /// Festlegung auf. Ein Tag ohne Einträge bleibt mit leerer Liste erhalten.
  Future<void> setDayKind(String localDate, NutritionDayKind? kind) =>
      _serializedDay(() async {
        final (:row, :day) = await _readDay(localDate);
        if (day.dayKind == kind) return;
        await _saveDay(day.withDayKind(kind), row);
      });

  /// Tagesvorlagen ohne gelöschte, zuletzt geänderte zuerst.
  Future<List<NutritionDayTemplate>> readTemplates() async {
    final templates = <NutritionDayTemplate>[];
    for (final row in await store.readAggregates(_dayTemplateType)) {
      final working = row.workingCopy;
      if (working is! Map<String, dynamic> || working['deletedAtUtc'] != null) {
        continue;
      }
      templates.add(NutritionDayTemplate.fromJson(working));
    }
    templates.sort((a, b) {
      final stamp = (b.updatedAtUtc ?? DateTime(0)).compareTo(
        a.updatedAtUtc ?? DateTime(0),
      );
      return stamp != 0
          ? stamp
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return List.unmodifiable(templates);
  }

  /// Speichert die Einträge des Tages als neue Vorlage oder überschreibt die
  /// Vorlage [overwriteId]; beim Überschreiben bleiben Name und Tagesart.
  Future<String> saveDayAsTemplate(
    String localDate, {
    String? overwriteId,
    String? name,
    NutritionDayKind? dayKind,
  }) async {
    final day = (await read(localDate)).day;
    if (day.entries.isEmpty) {
      throw const NutritionValidationException({
        'entries': 'Ein leerer Tag kann keine Vorlage werden.',
      });
    }
    final entries = [for (final entry in day.entries) entry.forTemplate(ids())];
    final now = clock().toUtc();
    if (overwriteId != null) {
      final existing = await _required(_dayTemplateType, overwriteId);
      final prior = NutritionDayTemplate.fromJson(_map(existing.workingCopy));
      final value = NutritionDayTemplate(
        templateId: overwriteId,
        name: prior.name,
        dayKind: prior.dayKind,
        entries: entries,
        updatedAtUtc: now,
      );
      await _commitResource(
        type: _dayTemplateType,
        id: overwriteId,
        value: value.toJson(),
        existing: existing,
        operation: LocalMutationOperation.update,
      );
      return overwriteId;
    }
    if ((await readTemplates()).length >= NutritionDayTemplate.maxTemplates) {
      throw const NutritionValidationException({
        'templates': 'Es sind höchstens 50 Vorlagen möglich.',
      });
    }
    final id = ids();
    final value = NutritionDayTemplate(
      templateId: id,
      name: name ?? '',
      dayKind: dayKind,
      entries: entries,
      updatedAtUtc: now,
    );
    await _commitResource(
      type: _dayTemplateType,
      id: id,
      value: value.toJson(),
      existing: null,
      operation: LocalMutationOperation.create,
    );
    return id;
  }

  /// Speichert eine bearbeitete Vorlage: Name, Tagesart und Einträge. Die
  /// Positionen werden je Mahlzeit in der übergebenen Reihenfolge neu
  /// vergeben. Tage, auf die die Vorlage angewendet wurde, bleiben unverändert.
  Future<void> updateTemplate(
    String templateId, {
    required String name,
    required NutritionDayKind? dayKind,
    required List<NutritionEntry> entries,
  }) async {
    final existing = await _required(_dayTemplateType, templateId);
    final counters = <NutritionMeal, int>{};
    final value = NutritionDayTemplate(
      templateId: templateId,
      name: name,
      dayKind: dayKind,
      entries: [
        for (final entry in entries)
          entry.copyWith(
            position: counters.update(
              entry.meal,
              (value) => value + 1,
              ifAbsent: () => 0,
            ),
          ),
      ],
      updatedAtUtc: clock().toUtc(),
    );
    await _commitResource(
      type: _dayTemplateType,
      id: templateId,
      value: value.toJson(),
      existing: existing,
      operation: LocalMutationOperation.update,
    );
  }

  /// Löscht die Vorlage lokal sofort; der Server folgt über Sync. Tage, auf
  /// die sie angewendet wurde, behalten ihre Einträge.
  Future<void> deleteTemplate(String templateId) async {
    final existing = await store.readAggregate(_dayTemplateType, templateId);
    final working = existing?.workingCopy;
    if (existing == null ||
        working is! Map<String, dynamic> ||
        working['deletedAtUtc'] != null) {
      return;
    }
    await _commitResource(
      type: _dayTemplateType,
      id: templateId,
      value: {...working, 'deletedAtUtc': clock().toUtc().toIso8601String()},
      existing: existing,
      operation: LocalMutationOperation.delete,
    );
  }

  /// Übernimmt die Einträge der Vorlage als Kopien mit neuen IDs. [mode] ist
  /// nur relevant, wenn der Tag schon Einträge hat. Die Tagesart des Tages
  /// bleibt unverändert.
  Future<void> applyTemplate(
    String templateId,
    String localDate, {
    TemplateApplyMode mode = TemplateApplyMode.append,
  }) => _serializedDay(() async {
    final row = await _required(_dayTemplateType, templateId);
    final template = NutritionDayTemplate.fromJson(_map(row.workingCopy));
    final (row: dayRow, :day) = await _readDay(localDate);
    final kept = mode == TemplateApplyMode.replace
        ? const <NutritionEntry>[]
        : day.entries;
    if (kept.length + template.entries.length > maxEntriesPerDay) {
      throw const NutritionValidationException({
        'entries': 'Ein Tag kann höchstens 200 Einträge haben.',
      });
    }
    final next = <NutritionEntry>[...kept];
    for (final meal in NutritionMeal.values) {
      var position = kept
          .where((item) => item.meal == meal)
          .fold<int>(
            0,
            (max, item) => item.position >= max ? item.position + 1 : max,
          );
      for (final entry in template.entries.where((item) => item.meal == meal)) {
        next.add(
          NutritionEntry(
            entryId: ids(),
            meal: meal,
            position: position++,
            productName: entry.productName,
            brand: entry.brand,
            amountGrams: entry.amountGrams,
            per100Grams: entry.per100Grams,
            source: entry.source,
            pieceGrams: entry.pieceGrams,
            pieceCount: entry.pieceCount,
            localTime: NutritionTime.defaultFor(meal),
          ),
        );
      }
    }
    await _saveDay(day.withEntries(next), dayRow);
  });

  Future<void> saveTargetSchedule(NutritionTargetSchedule schedule) async {
    final rows = await store.readAggregates(_nutritionTargetScheduleType);
    final existing = rows.isEmpty ? null : rows.first;
    final id = existing?.aggregateId ?? ids();
    final now = clock().toUtc().toIso8601String();
    final body = {
      ...schedule.toJson(),
      'updatedAtUtc': now,
      if (existing == null) 'createdAtUtc': now,
    };
    await _commitResource(
      type: _nutritionTargetScheduleType,
      id: id,
      value: body,
      existing: existing,
      operation: existing == null
          ? LocalMutationOperation.create
          : LocalMutationOperation.update,
    );
  }

  /// Speichert die Ziele mit Wirkung ab heute (lokaler Tag). Vergangene Tage
  /// behalten ihr Ziel; eine zweite Änderung am selben Tag ersetzt die
  /// Version von heute. Alte, noch nicht begonnene Planungen entfallen.
  /// Bearbeitet der Nutzer ein berechnetes Ziel von heute, wird es manuell:
  /// Herkunft „Manual“, ohne Rechner-Version, Begründung, Körperziel und
  /// Herleitung. Sichert er ein berechnetes Ziel ohne geänderte Werte, bleibt
  /// es berechnet, und es wird nichts geschrieben; ändert er dabei nur den
  /// Aktivitätsausgleich, gilt das berechnete Ziel ab heute mit dem neuen
  /// Schalter weiter. [activityAdjustment] null behält den Schalter der heute
  /// gültigen Version.
  Future<void> saveTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
    bool? activityAdjustment,
  }) async {
    final current = await currentTargets();
    final adjustment =
        activityAdjustment ?? current?.activityAdjustment ?? false;
    if (current != null &&
        current.isCalculated &&
        current.hasSameTargets(
          training: training,
          restDay: restDay,
          saltGrams: saltGrams,
          fiberGrams: fiberGrams,
        )) {
      if (current.activityAdjustment != adjustment) {
        await _saveActivityAdjustment(current, adjustment);
      }
      return;
    }
    await _saveManualTargets(
      training: training,
      restDay: restDay,
      saltGrams: saltGrams,
      fiberGrams: fiberGrams,
      activityAdjustment: adjustment,
    );
  }

  /// Nur der Schalter ändert sich: [current] gilt ab heute mit [enabled]
  /// weiter, gestern behält sein Ziel.
  Future<void> _saveActivityAdjustment(
    NutritionTargetVersion current,
    bool enabled,
  ) => _saveTodayTargets(
    (id, today) => current.copyWith(
      targetVersionId: id,
      effectiveFrom: today,
      clearEffectiveUntil: true,
      activityAdjustment: enabled,
    ),
    (active) => active.copyWith(activityAdjustment: enabled),
  );

  Future<void> _saveManualTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
    required bool activityAdjustment,
  }) => _saveTodayTargets(
    (id, today) => NutritionTargetVersion(
      targetVersionId: id,
      name: 'Ziele',
      category: NutritionTargetCategory.custom,
      effectiveFrom: today,
      effectiveUntil: null,
      inputMode: training.inputMode,
      kilocalories: training.kilocalories,
      proteinGrams: training.proteinGrams,
      carbohydrateGrams: training.carbohydrateGrams,
      fatGrams: training.fatGrams,
      proteinPercent: training.proteinPercent,
      carbohydratePercent: training.carbohydratePercent,
      fatPercent: training.fatPercent,
      saltGrams: saltGrams,
      restDay: restDay,
      fiberGrams: fiberGrams,
      activityAdjustment: activityAdjustment,
    ),
    (active) => active.copyWith(
      name: active.isCalculated ? 'Ziele' : null,
      clearEffectiveUntil: true,
      trainingDay: training,
      saltGrams: saltGrams,
      clearSaltGrams: saltGrams == null,
      fiberGrams: fiberGrams,
      clearFiberGrams: fiberGrams == null,
      restDay: restDay,
      clearRestDay: restDay == null,
      activityAdjustment: activityAdjustment,
      asManual: true,
    ),
  );

  /// Speichert Ziele aus dem Bedarfsrechner wie [saveTargets] ab heute, aber
  /// als berechnete Zielphase „Berechnet“ mit Rechner-Version, Begründung,
  /// optionalem Körperziel und Herleitung. Nur nach einer ausdrücklichen
  /// Nutzeraktion aufrufen. Der Aktivitätsausgleich bleibt, wie er heute ist.
  Future<void> saveCalculatedTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
    required NutritionTargetCalculation calculation,
  }) async {
    final adjustment = (await currentTargets())?.activityAdjustment ?? false;
    await _saveTodayTargets(
      (id, today) => NutritionTargetVersion(
        targetVersionId: id,
        name: 'Berechnet',
        category: calculation.category,
        effectiveFrom: today,
        effectiveUntil: null,
        inputMode: training.inputMode,
        kilocalories: training.kilocalories,
        proteinGrams: training.proteinGrams,
        carbohydrateGrams: training.carbohydrateGrams,
        fatGrams: training.fatGrams,
        proteinPercent: training.proteinPercent,
        carbohydratePercent: training.carbohydratePercent,
        fatPercent: training.fatPercent,
        origin: NutritionTargetVersion.calculatedOrigin,
        algorithmVersion: calculation.algorithmVersion,
        reason: calculation.reason,
        saltGrams: saltGrams,
        restDay: restDay,
        fiberGrams: fiberGrams,
        bodyGoalId: calculation.bodyGoalId,
        derivation: calculation.derivation,
        activityAdjustment: adjustment,
      ),
      null,
    );
  }

  /// Gemeinsamer Ablauf: Versionen ab morgen entfallen, die laufende Version
  /// endet gestern, die neue gilt ab heute. Beginnt die laufende Version
  /// heute, behält die neue ihre ID (der Server lehnt das Entfernen einer
  /// begonnenen Version ab); [replaceToday] passt sie dann an, ohne
  /// [replaceToday] ersetzt [create] sie unter derselben ID.
  Future<void> _saveTodayTargets(
    NutritionTargetVersion Function(String id, String today) create,
    NutritionTargetVersion Function(NutritionTargetVersion active)?
    replaceToday,
  ) async {
    final today = _dateString(clock());
    final current = await _readTargetSchedule();
    final versions = [
      for (final version
          in current?.versions ?? const <NutritionTargetVersion>[])
        if (version.effectiveFrom.compareTo(today) <= 0) version,
    ];
    final active = versions
        .where(
          (item) =>
              item.effectiveUntil == null ||
              item.effectiveUntil!.compareTo(today) >= 0,
        )
        .lastOrNull;
    if (active != null && active.effectiveFrom == today) {
      versions[versions.indexOf(active)] =
          replaceToday?.call(active) ?? create(active.targetVersionId, today);
    } else {
      if (active != null) {
        versions[versions.indexOf(active)] = active.copyWith(
          effectiveUntil: shiftLocalDate(today, -1),
        );
      }
      versions.add(create(ids(), today));
    }
    await saveTargetSchedule(NutritionTargetSchedule(versions: versions));
  }

  /// Ziele, die heute gelten; null ohne Ziele.
  Future<NutritionTargetVersion?> currentTargets() async =>
      (await _readTargetSchedule())?.targetOn(_dateString(clock()));

  /// Ob es irgendein Ernährungsziel gibt, berechnet oder von Hand.
  Future<bool> hasTargets() async =>
      (await _readTargetSchedule())?.versions.isNotEmpty ?? false;

  /// Erste Version der berechneten Zielphase von heute
  /// ([RecalculationHints.phaseStart]); null ohne berechnetes Ziel.
  Future<NutritionTargetVersion?> calculatedPhaseStart() async {
    final schedule = await _readTargetSchedule();
    if (schedule == null) return null;
    return RecalculationHints.phaseStart(
      schedule,
      LocalDay.parse(_dateString(clock())),
    );
  }

  Future<NutritionTargetSchedule?> _readTargetSchedule() async {
    final rows = await store.readAggregates(_nutritionTargetScheduleType);
    if (rows.isEmpty) return null;
    return NutritionTargetSchedule(
      versions: _list(_map(rows.first.workingCopy)['versions'])
          .map(NutritionTargetVersion.fromJson)
          .toList(),
    );
  }

  /// Gibt es eine Produktsuche online (Open Food Facts)?
  bool get canSearchOnline => online != null;

  /// Sucht im lokalen Katalog; geht ohne Netz. Treffer tragen die Herkunft
  /// des Katalogs und Werte pro 100 g.
  Future<LocalFoodSearch> searchLocalFoods(String query) async {
    final catalog = localFoods;
    if (catalog == null || query.trim().length < 2) {
      return LocalFoodSearch.empty;
    }
    final result = await catalog.search(query.trim());
    return LocalFoodSearch(
      foods: List.unmodifiable([
        for (final food in result.foods)
          NutritionFood(
            name: food.name,
            brand: null,
            per100Grams: food.per100Grams,
            source: NutritionSource(
              provider: catalog.provider,
              basisGrams: 100,
            ),
            catalogCode: food.code,
          ),
      ]),
      partial: result.partial,
    );
  }

  Future<List<NutritionFood>> searchFoods(String query) async {
    final normalized = query.trim();
    if (normalized.length < 2 || normalized.length > 120) {
      throw const NutritionValidationException({
        'query': 'Mindestens 2 und höchstens 120 Zeichen eingeben.',
      });
    }
    final provider = online;
    if (provider == null) {
      throw StateError('Food-Suche erfordert eine aktive Onlineverbindung.');
    }
    return List.unmodifiable(await provider.searchFoods(normalized));
  }

  Future<NutritionFood?> lookupBarcode(String barcode) async {
    final normalized = barcode.trim();
    if (!RegExp(r'^\d{8,14}$').hasMatch(normalized)) {
      throw const NutritionValidationException({
        'barcode': 'Ungültiger Barcode.',
      });
    }
    final provider = online;
    if (provider == null) {
      throw StateError('Barcode-Suche erfordert eine aktive Onlineverbindung.');
    }
    return provider.lookupBarcode(normalized);
  }

  Future<MealEstimateDraft> estimateMeal(String description) async {
    final normalized = description.trim();
    if (normalized.isEmpty || normalized.length > 1000) {
      throw const NutritionValidationException({
        'description': 'Beschreibung ist erforderlich (maximal 1000 Zeichen).',
      });
    }
    final provider = online;
    if (provider == null) {
      throw StateError(
        'Die Mahlzeitenschätzung erfordert eine aktive Onlineverbindung.',
      );
    }
    return provider.estimateMeal(normalized);
  }

  Future<String?> scanBarcode() async =>
      capture?.scanBarcode() ??
      Future<String?>.error(
        StateError('Barcode-Scanner ist auf dieser Plattform nicht verfügbar.'),
      );

  Future<NutritionImageReview?> captureLabelImage({
    required bool photoConsentConfirmed,
    required bool useCamera,
  }) async {
    if (!photoConsentConfirmed) {
      throw StateError(
        'Vor der Fotoaufnahme ist eine ausdrückliche Zustimmung erforderlich.',
      );
    }
    final platform = capture;
    if (platform == null) {
      throw StateError(
        'Kamera und Fotomediathek sind auf dieser Plattform nicht verfügbar.',
      );
    }
    final image = useCamera
        ? await platform.capturePhoto()
        : await platform.chooseImage();
    if (image == null) return null;
    return NutritionImageReview(
      bytes: image.bytes,
      mimeType: image.mimeType,
      capturedAtUtc: clock().toUtc(),
    );
  }

  Future<NutritionLabelScanDraft> scanCapturedLabel({
    required NutritionImageReview review,
    required bool uploadConsentConfirmed,
  }) async {
    if (!uploadConsentConfirmed) {
      throw StateError(
        'Vor dem Upload ist die ausdrückliche Zustimmung erforderlich.',
      );
    }
    final provider = online;
    if (provider == null) {
      throw StateError('Der Labelscan erfordert eine aktive Onlineverbindung.');
    }
    final uploadBytes = Uint8List.fromList(review.bytes);
    try {
      return await provider.scanLabel(
        image: uploadBytes,
        mimeType: review.mimeType,
      );
    } finally {
      uploadBytes.fillRange(0, uploadBytes.length, 0);
      review.clear();
    }
  }

  Future<MealEstimateDraft> estimateCapturedMeal({
    required NutritionImageReview review,
    required bool uploadConsentConfirmed,
  }) async {
    if (!uploadConsentConfirmed) {
      throw StateError(
        'Vor dem Upload ist die ausdrückliche Zustimmung erforderlich.',
      );
    }
    final provider = online;
    if (provider == null) {
      review.clear();
      throw StateError(
        'Die Mahlzeitenschätzung erfordert eine aktive Onlineverbindung.',
      );
    }
    final uploadBytes = Uint8List.fromList(review.bytes);
    try {
      return await provider.estimateMealImage(
        image: uploadBytes,
        mimeType: review.mimeType,
      );
    } finally {
      uploadBytes.fillRange(0, uploadBytes.length, 0);
      review.clear();
    }
  }

  Future<void> _commitResource({
    required String type,
    required String id,
    required Map<String, Object?> value,
    required LocalAggregateEnvelope<Object?>? existing,
    required LocalMutationOperation operation,
  }) async {
    final now = clock().toUtc();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: type,
        aggregateId: id,
        operation: operation,
        baseVersion: existing?.serverVersion,
        body: value,
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: value)
            : _pending(existing, value),
        createdAtUtc: now,
      ),
    );
  }

  Future<LocalAggregateEnvelope<Object?>> _required(
    String type,
    String id,
  ) async =>
      await store.readAggregate(type, id) ??
      (throw StateError('Die lokale Ressource ist nicht verfügbar.'));
}

LocalAggregateEnvelope<Object?> _pending(
  LocalAggregateEnvelope<Object?> prior,
  Object? value,
) => LocalAggregateEnvelope(
  aggregateId: prior.aggregateId,
  serverSnapshot: prior.serverSnapshot,
  workingCopy: value,
  serverVersion: prior.serverVersion,
  optimisticVersion: prior.optimisticVersion + 1,
  syncState: LocalSyncState.pending,
);
Map<String, dynamic> _map(Object? value) => value is Map<String, dynamic>
    ? value
    : throw const FormatException('Expected nutrition object.');
List<Map<String, dynamic>> _list(Object? value) =>
    value is List && value.every((item) => item is Map<String, dynamic>)
    ? value.cast<Map<String, dynamic>>()
    : throw const FormatException('Expected nutrition list.');
String _dateString(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String _newUuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
