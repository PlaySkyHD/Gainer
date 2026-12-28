import '../../../domain/models/body/body_measurement.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/health/daily_activity.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/saved_food.dart';
import '../../../domain/models/nutrition/water_intake.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_validation.dart';

/// Drei-Wege-Merge der JSON-Stände eines Aggregats (Spec `offline-sync`,
/// „Fremde Änderungen zusammenführen“). Basis ist der zuletzt gezogene
/// Serverstand, „ours“ der lokale Arbeitsstand mit wartenden Änderungen,
/// „theirs“ der neue, fremde Serverstand (z. B. vom Assistenten).
///
/// Regeln:
/// - Felder: Was nur eine Seite gegenüber der Basis geändert hat, gilt; haben
///   beide denselben Wert gesetzt, gilt er; Maps werden rekursiv
///   zusammengeführt; sonst Konflikt.
/// - Listen mit ID (Ernährungseinträge, Gerichtskomponenten, Zielphasen,
///   Planeinträge `entryId`, Übungen eines Trainings `workoutExerciseId`):
///   je ID wie ein Feld; neue Elemente beider Seiten bleiben; gelöscht gegen
///   unverändert entfällt, gelöscht gegen geändert ist ein Konflikt. Die
///   Reihenfolge folgt dem eigenen Stand, neue fremde Elemente folgen ihrem
///   Vorgänger im fremden Stand oder stehen am Ende. `position` zählt nicht
///   als Änderung, sondern wird danach je Gruppe neu nummeriert (ab 0).
/// - Listen ohne ID-Regel gelten als ein Wert, auch innerhalb eines
///   Elements: Die Sätze einer Übung im Training sind ein Wert, ebenso die
///   Mobilitätseinträge eines Trainings (`mobilityEntries`), die Cardio-Blöcke
///   eines Plans oder Trainings (`cardioBlocks`), Slots,
///   Verschiebungen und Ausnahmen des Rhythmus und die Muskeln einer Übung.
///   Ersetzt nur eine Seite den Rhythmus und ändert die andere Verschiebungen
///   oder Ausnahmen, ist es ein Konflikt.
/// - Plan „als Nächstes“ der Reihenfolge (`nextPlanId` mit `nextSetAtUtc`)
///   gilt wie die Slots als ein Wert, ebenso das Wochenziel: Legen beide
///   Seiten verschieden fest, ist es ein Konflikt. Ersetzt nur eine Seite den
///   Rhythmus und legt die andere fest, ebenfalls.
/// - Die Herleitung eines berechneten Ziels (`derivation`) ist undurchsichtig
///   und gilt wie diese Listen als ein Wert: Ändern beide Seiten sie
///   verschieden, ist es ein Konflikt. Ihr Inhalt bleibt unverändert, auch
///   Schlüssel wie `totals`.
/// - Archivieren (Plan, eigene Übung, Gericht) sendet nur ID und Basis:
///   Archiviert die fremde Seite, während eigene Änderungen warten, ist es
///   ein Konflikt.
/// - Metadaten und abgeleitete Felder (`version`, `createdAtUtc`,
///   `updatedAtUtc`, `totals`) vergleicht der Merge nicht; Zeitstempel kommen
///   vom fremden Stand, Summen rechnet das Domänenmodell neu.
/// - Wassermenge als Zähler: eigener Wert plus fremder Zuwachs, begrenzt auf
///   0 bis [WaterIntakeLimits.maxDailyMl].
/// - Profil: je Feld wie oben; die Initialisierungsmarker beider Seiten
///   bleiben. Übernahmen (`fillMissingOnly`) führt `foreign_change_merge`
///   nie zusammen.
/// - Pausenvorgaben: je Feld wie oben. Die eigene Seite enthält nur die
///   Felder, die wartende Änderungen nennen (`foreign_change_merge`).
/// - Intervall-Vorlagen: Name je Feld, die Phasen als ein Wert.
/// - Lehnt das Domänenmodell den Stand ab, ist es ein Konflikt.
///
/// Gibt den zusammengeführten Arbeitsstand zurück oder `null` bei einem
/// Konflikt, einem unbekannten Aggregattyp oder einem unlesbaren Stand. Wirft
/// nie und verändert die Eingaben nicht.
Map<String, Object?>? threeWayMerge({
  required Object? base,
  required Object? ours,
  required Object? theirs,
  required String aggregateType,
}) {
  final spec = _specs[aggregateType];
  if (spec == null || base is! Map || ours is! Map || theirs is! Map) {
    return null;
  }
  try {
    final baseState = _clone(base) as Map<String, dynamic>;
    final ourState = _clone(ours) as Map<String, dynamic>;
    _keepCardioFields(baseState, ourState);
    _keepRepetitionTargets(baseState, ourState);
    return _merge(
      spec,
      baseState,
      ourState,
      _clone(theirs) as Map<String, dynamic>,
    );
  } on Object {
    // Konflikt, ungültiger zusammengeführter Stand oder unerwartete Form.
    // Der Aufrufer behält dann das bisherige Verhalten (sichtbarer Konflikt).
    return null;
  }
}

/// True, wenn [merged] fachlich dem fremden Stand [theirs] entspricht:
/// gleiche Felder und Listen nach der Normalisierung, ohne Metadaten, Summen
/// und Positionen. Dann bleibt nach dem Merge nichts zu senden. Wirft nie.
bool matchesForeignState({
  required Object? merged,
  required Object? theirs,
  required String aggregateType,
}) {
  final spec = _specs[aggregateType];
  if (spec == null || merged is! Map || theirs is! Map) return false;
  try {
    return _same(
      _prepare(spec, _clone(merged) as Map<String, dynamic>),
      _prepare(spec, _clone(theirs) as Map<String, dynamic>),
    );
  } on Object {
    return false;
  }
}

/// True, wenn [threeWayMerge] Stände dieses Aggregattyps zusammenführen kann.
/// Nur Typen, deren JSON-Form geprüft ist; Körperziele (Body mit erwartetem
/// aktivem Ziel) und Cardio (keine geprüfte JSON-Form; fremde Änderungen
/// ergeben einen sichtbaren Konflikt) fehlen. Trainingstypen gehören ab
/// Sync-Protokoll 7 dazu.
bool supportsThreeWayMerge(String aggregateType) =>
    _specs.containsKey(aggregateType);

/// Lokaler, nie gesendeter Merker eines Wassertags (siehe `day_adoption.dart`).
const _waterAmountSetLocallyKey = 'amountSetLocally';

/// Zeitstempel, die der zusammengeführte Stand vom fremden Stand übernimmt.
const _timestampKeys = ['createdAtUtc', 'updatedAtUtc'];

/// Initialisierungsmarker des Profils; nur der Server setzt sie.
const _initializedFieldsKey = 'initializedFields';

/// Felder auf oberster Ebene, die der Merge nicht vergleicht.
const _metadataKeys = {
  'version',
  ..._timestampKeys,
  'totals',
  _waterAmountSetLocallyKey,
  _initializedFieldsKey,
};

/// Abgeleitete Summen, auf jeder Ebene (Tag und Eintrag).
const _derivedKey = 'totals';
const _positionKey = 'position';

/// Objekte, in die der Merge nicht hineinsieht.
const _opaqueKeys = {'derivation', _repetitionTarget};

final class _MergeConflict implements Exception {
  const _MergeConflict();
}

/// Fehlender Schlüssel; unterscheidet sich von einem Schlüssel mit `null`.
final class _Absent {
  const _Absent();
}

const _absent = _Absent();

final class _ListRule {
  const _ListRule({
    required this.idKey,
    this.positioned = false,
    this.groupKey,
  });

  final String idKey;

  /// Die Elemente tragen `position`; nach dem Merge neu nummeriert.
  final bool positioned;

  /// Positionen zählen je Wert dieses Felds (z. B. je Mahlzeit), sonst über
  /// die ganze Liste.
  final String? groupKey;
}

final class _MergeSpec {
  const _MergeSpec({
    required this.normalize,
    this.lists = const {},
    this.counters = const {},
    this.guard,
    this.carry,
  });

  /// Metadaten, die der zusammengeführte Stand aus beiden Seiten übernimmt
  /// (wie die Zeitstempel vom fremden Stand).
  final Map<String, Object?> Function(
    Map<String, dynamic> ours,
    Map<String, dynamic> theirs,
  )?
  carry;

  /// Liest den Stand über das Domänenmodell und schreibt ihn neu. Wirft bei
  /// ungültigen Ständen.
  final Map<String, Object?> Function(Map<String, dynamic>) normalize;

  /// Listenfelder auf oberster Ebene mit ID.
  final Map<String, _ListRule> lists;

  /// Felder auf oberster Ebene, die als Zähler zusammengehen.
  final Set<String> counters;

  /// Zusätzliche Prüfung der vorbereiteten Stände; `false` ist ein Konflikt.
  final bool Function(
    Map<String, dynamic> base,
    Map<String, dynamic> ours,
    Map<String, dynamic> theirs,
  )?
  guard;
}

const _mealEntries = _ListRule(
  idKey: 'entryId',
  positioned: true,
  groupKey: 'meal',
);

final Map<String, _MergeSpec> _specs = {
  'nutrition-day': _MergeSpec(
    normalize: (json) => NutritionDay.fromJson(json).toJson(),
    lists: const {'entries': _mealEntries},
  ),
  'nutrition-day-template': _MergeSpec(
    normalize: (json) => NutritionDayTemplate.fromJson(json).toJson(),
    lists: const {'entries': _mealEntries},
  ),
  'reusable-meal': _MergeSpec(
    normalize: (json) => ReusableMeal.fromJson(json).toJson(),
    lists: const {
      'components': _ListRule(idKey: 'componentId', positioned: true),
    },
    // Archivieren sendet nur ID und Basis: Lokale Änderungen an einem auf dem
    // Server archivierten Gericht gingen sonst still verloren.
    guard: (base, ours, theirs) =>
        base['status'] == 'Archived' || theirs['status'] != 'Archived',
  ),
  // Felder je Feld, `per100Grams` rekursiv, Portionen und Barcodes je als
  // ein Wert. Wie bei Gerichten ist Archivieren gegen wartende Änderungen ein
  // Konflikt.
  'saved-food': _MergeSpec(
    normalize: (json) => SavedFood.fromJson(json).toJson(),
    guard: _keepsLocalChangesOnStatusArchive,
  ),
  'nutrition-target-schedule': _MergeSpec(
    normalize: (json) => NutritionTargetSchedule(
      versions: [
        for (final version in json['versions'] as List)
          NutritionTargetVersion.fromJson(version as Map<String, dynamic>),
      ],
    ).toJson(),
    lists: const {'versions': _ListRule(idKey: 'targetVersionId')},
  ),
  'daily-check-in': _MergeSpec(
    normalize: (json) => DailyCheckIn.fromJson(json).toJson(),
  ),
  'water-intake-day': const _MergeSpec(
    normalize: _normalizedWaterDay,
    counters: {'amountMl'},
  ),
  // Werte aus Apple Health: je Feld wie oben; null bleibt null (keine Daten).
  'daily-activity-day': _MergeSpec(
    normalize: (json) => DailyActivityDay.fromJson(json).toJson(),
  ),
  'daily-recovery-day': _MergeSpec(
    normalize: (json) => DailyRecoveryDay.fromJson(json).toJson(),
  ),
  // Umfänge je Maß; null heißt nicht gemessen oder bewusst geleert.
  'body-measurement-day': _MergeSpec(
    normalize: (json) => BodyMeasurementDay.fromJson(json).toJson(),
  ),
  'training-plan': const _MergeSpec(
    normalize: _normalizedPlan,
    lists: {'entries': _ListRule(idKey: 'entryId')},
    guard: _keepsLocalChangesOnArchive,
  ),
  'training-schedule': const _MergeSpec(
    normalize: _normalizedSchedule,
    guard: _keepsRhythmAndDayChangesApart,
  ),
  'workout': const _MergeSpec(
    normalize: _normalizedWorkout,
    lists: {'exercises': _ListRule(idKey: 'workoutExerciseId')},
  ),
  'custom-exercise': const _MergeSpec(
    normalize: _normalizedExercise,
    guard: _keepsLocalChangesOnArchive,
  ),
  'user-profile': const _MergeSpec(
    normalize: _normalizedProfile,
    carry: _profileMarkers,
  ),
  'training-rest-settings': const _MergeSpec(
    normalize: _normalizedRestSettings,
  ),
  // Name je Feld; die Phasen sind ohne ID-Regel ein Wert.
  'cardio-template': _MergeSpec(
    normalize: (json) => CardioTemplate.fromSyncJson(json).toSyncJson(),
  ),
};

/// Prüft die Grenzen beider Werte; ein ungültiger Stand ist ein Konflikt.
Map<String, Object?> _normalizedRestSettings(Map<String, dynamic> json) {
  final settings = TrainingRestSettings.fromJson(json)..requireValid();
  return settings.toJson();
}

/// Prüft die Grenzen; ein ungültiger zusammengeführter Stand ist ein Konflikt.
/// Das Geburtsdatum darf wie auf dem Server bis heute in UTC+14 reichen, damit
/// ein vom Server angenommener Stand hier nicht als Zukunft gilt.
Map<String, Object?> _normalizedProfile(Map<String, dynamic> json) {
  final profile = UserProfile.fromJson(json);
  profile.requireValid(DateTime.now());
  return profile.toJson();
}

/// Marker beider Seiten: Der Server führt sie, die eigene Seite sagt voraus,
/// was ihre wartenden Änderungen markieren.
Map<String, Object?> _profileMarkers(
  Map<String, dynamic> ours,
  Map<String, dynamic> theirs,
) {
  final marked = {
    ...UserProfile.fromJson(ours).initializedFields,
    ...UserProfile.fromJson(theirs).initializedFields,
  };
  return {
    _initializedFieldsKey: [
      for (final field in UserProfileField.values)
        if (marked.contains(field)) field.name,
    ],
  };
}

/// Felder eines Cardio-Blocks, die eine ältere App-Version nicht kennt und
/// deshalb beim Speichern weglässt (#1186).
const _optionalCardioFields = ['target', 'planCardioBlockId'];

Iterable<Map<String, dynamic>> _cardioBlocks(Map<String, dynamic> state) =>
    (state['cardioBlocks'] as List? ?? const []).cast<Map<String, dynamic>>();

/// Fehlt ein solches Feld im eigenen Stand, hat der Nutzer es nicht geändert:
/// Es gilt der Wert der Basis, wie der Server ihn behält.
void _keepCardioFields(Map<String, dynamic> base, Map<String, dynamic> ours) {
  final stored = {
    for (final block in _cardioBlocks(base)) block['cardioBlockId']: block,
  };
  for (final block in _cardioBlocks(ours)) {
    final previous = stored[block['cardioBlockId']];
    if (previous == null) continue;
    for (final field in _optionalCardioFields) {
      if (previous.containsKey(field)) {
        block.putIfAbsent(field, () => previous[field]);
      }
    }
  }
}

/// Schreibt „kein Ziel“ ausdrücklich, damit ein fehlendes Feld beim
/// Vergleichen keine Änderung ist.
void _nameMissingTargets(Map<String, dynamic> json) {
  for (final block in _cardioBlocks(json)) {
    block.putIfAbsent('target', () => null);
  }
}

const _repetitionTarget = 'repetitionTarget';

Iterable<Map<String, dynamic>> _planEntries(Map<String, dynamic> state) =>
    (state['entries'] as List? ?? const []).whereType<Map<String, dynamic>>();

/// Wie [_keepCardioFields] für das Wiederholungsziel eines Planeintrags.
void _keepRepetitionTargets(
  Map<String, dynamic> base,
  Map<String, dynamic> ours,
) {
  final stored = {
    for (final entry in _planEntries(base))
      if (entry.containsKey(_repetitionTarget))
        entry['entryId']: entry[_repetitionTarget],
  };
  for (final entry in _planEntries(ours)) {
    if (stored.containsKey(entry['entryId'])) {
      entry.putIfAbsent(_repetitionTarget, () => stored[entry['entryId']]);
    }
  }
}

Map<String, Object?> _normalizedPlan(Map<String, dynamic> json) {
  _nameMissingTargets(json);
  for (final entry in _planEntries(json)) {
    entry.putIfAbsent(_repetitionTarget, () => null);
  }
  final plan = TrainingPlanModel.fromJson(json);
  validateTrainingPlan(plan);
  return plan.toJson();
}

Map<String, Object?> _normalizedSchedule(Map<String, dynamic> json) {
  final schedule = TrainingSchedule.fromJson(json);
  // Ein zusammengeführter Stand mit Zeiger ohne Zeitpunkt (oder umgekehrt)
  // oder mit Zeiger in einem anderen Modus passt zu keiner Seite.
  if ((schedule.nextPlanId == null) != (schedule.nextSetAtUtc == null) ||
      (!schedule.isSequence &&
          (json['nextPlanId'] != null || json['weeklyGoal'] != null))) {
    throw const FormatException('Inconsistent next plan of the schedule.');
  }
  return schedule.toJson();
}

Map<String, Object?> _normalizedWorkout(Map<String, dynamic> json) {
  _nameMissingTargets(json);
  final workout = Workout.fromJson(json);
  validateWorkout(workout);
  return workout.toJson();
}

Map<String, Object?> _normalizedExercise(Map<String, dynamic> json) {
  final exercise = CatalogExercise.fromJson(json);
  validateCatalogExercise(exercise);
  return exercise.toJson();
}

/// Ein neuer Rhythmus verwirft Verschiebungen und Ausnahmen: Modus oder Slots
/// ändern sich, oder Anker oder Gültig-ab ändern sich und Verschiebungen und
/// Ausnahmen sind danach leer (gleiche Slots mit anderem Startslot). Hat nur
/// eine Seite den Rhythmus ersetzt und die andere verschoben oder ein
/// Training verlegt, passte das Zusammengeführte zu keinem der beiden
/// Stände: ein Konflikt. Das Verdichten alter Stände verschiebt Anker und
/// Gültig-ab auch, behält aber die jüngeren Verschiebungen und Ausnahmen.
bool _keepsRhythmAndDayChangesApart(
  Map<String, dynamic> base,
  Map<String, dynamic> ours,
  Map<String, dynamic> theirs,
) {
  bool changed(Map<String, dynamic> side, String key) =>
      !_same(side[key], base[key]);
  bool pointer(Map<String, dynamic> side) =>
      changed(side, 'nextPlanId') || changed(side, 'nextSetAtUtc');
  // Plan „als Nächstes“ samt Zeitpunkt ist ein Wert.
  if (pointer(ours) &&
      pointer(theirs) &&
      !(_same(ours['nextPlanId'], theirs['nextPlanId']) &&
          _same(ours['nextSetAtUtc'], theirs['nextSetAtUtc']))) {
    return false;
  }
  bool days(Map<String, dynamic> side) =>
      changed(side, 'shifts') || changed(side, 'exceptions') || pointer(side);
  bool cleared(Map<String, dynamic> side) =>
      _isEmptyList(side['shifts']) && _isEmptyList(side['exceptions']);
  bool rhythm(Map<String, dynamic> side) =>
      changed(side, 'mode') ||
      changed(side, 'slots') ||
      ((changed(side, 'anchorDate') || changed(side, 'validFrom')) &&
          cleared(side));
  final oursRhythm = rhythm(ours);
  // Beide oder keine Seite mit neuem Rhythmus: Die Felder entscheiden.
  if (oursRhythm == rhythm(theirs)) return true;
  return oursRhythm ? !days(theirs) : !days(ours);
}

bool _isEmptyList(Object? value) => value is List && value.isEmpty;

/// Archivieren sendet nur ID und Basis: Lokale Änderungen an einem auf dem
/// Server archivierten Plan oder einer archivierten Übung gingen sonst still
/// verloren. Hat die eigene Seite ebenfalls archiviert, ist nichts verloren.
bool _keepsLocalChangesOnArchive(
  Map<String, dynamic> base,
  Map<String, dynamic> ours,
  Map<String, dynamic> theirs,
) =>
    base['isArchived'] == true ||
    theirs['isArchived'] != true ||
    ours['isArchived'] == true;

/// Wie [_keepsLocalChangesOnArchive] für Typen mit `status`.
bool _keepsLocalChangesOnStatusArchive(
  Map<String, dynamic> base,
  Map<String, dynamic> ours,
  Map<String, dynamic> theirs,
) =>
    base['status'] == 'Archived' ||
    theirs['status'] != 'Archived' ||
    ours['status'] == 'Archived';

Map<String, Object?> _normalizedWaterDay(Map<String, dynamic> json) {
  final localDate = json['localDate'];
  final amount = json['amountMl'];
  if (localDate is! String ||
      !isValidLocalDate(localDate) ||
      amount is! num ||
      amount != amount.roundToDouble() ||
      !WaterIntakeLimits.isValidDaily(amount.toInt())) {
    throw const FormatException('Invalid water intake day.');
  }
  return {'localDate': localDate, 'amountMl': amount.toInt()};
}

Map<String, Object?> _merge(
  _MergeSpec spec,
  Map<String, dynamic> base,
  Map<String, dynamic> ours,
  Map<String, dynamic> theirs,
) {
  final preparedBase = _prepare(spec, base);
  final preparedOurs = _prepare(spec, ours);
  final preparedTheirs = _prepare(spec, theirs);
  if (spec.guard case final guard?
      when !guard(preparedBase, preparedOurs, preparedTheirs)) {
    throw const _MergeConflict();
  }
  final merged = <String, dynamic>{};
  for (final key in _keys(preparedBase, preparedOurs, preparedTheirs)) {
    final b = _valueOf(preparedBase, key);
    final o = _valueOf(preparedOurs, key);
    final t = _valueOf(preparedTheirs, key);
    final Object? value;
    if (spec.counters.contains(key)) {
      value = _counter(b, o, t);
    } else if (spec.lists[key] case final rule?) {
      value = _mergeListField(rule, b, o, t);
    } else {
      value = _mergeValue(b, o, t);
    }
    if (!identical(value, _absent)) merged[key] = value;
  }
  final timestamps = <String, Object?>{
    for (final key in _timestampKeys) key: ?(theirs[key] ?? ours[key]),
    ...?spec.carry?.call(ours, theirs),
  };
  // Erst mit Zeitstempeln normalisieren (der Check-in verlangt sie), danach
  // erneut setzen (der Ernährungstag schreibt sie nicht).
  return {
    ...spec.normalize(
      _clone({...merged, ...timestamps}) as Map<String, dynamic>,
    ),
    ...timestamps,
  };
}

/// Normalisierter Stand ohne Metadaten, Summen und Positionen.
Map<String, dynamic> _prepare(_MergeSpec spec, Map<String, dynamic> raw) {
  final normalized = _clone(spec.normalize(raw)) as Map<String, dynamic>;
  for (final key in _metadataKeys) {
    normalized.remove(key);
  }
  _removeDerived(normalized);
  for (final MapEntry(key: field, value: rule) in spec.lists.entries) {
    if (!rule.positioned) continue;
    final list = normalized[field];
    if (list is! List) continue;
    for (final element in list) {
      if (element is Map) element.remove(_positionKey);
    }
  }
  return normalized;
}

void _removeDerived(Object? value) {
  if (value is Map) {
    value.remove(_derivedKey);
    for (final entry in value.entries) {
      if (!_opaqueKeys.contains(entry.key)) _removeDerived(entry.value);
    }
  } else if (value is List) {
    value.forEach(_removeDerived);
  }
}

/// Drei Stände eines Werts. Mit [whole] gilt auch eine Map als ein Wert.
Object? _mergeValue(
  Object? base,
  Object? ours,
  Object? theirs, {
  bool whole = false,
}) {
  if (_same(ours, base)) return theirs;
  if (_same(theirs, base)) return ours;
  if (_same(ours, theirs)) return ours;
  if (!whole && base is Map && ours is Map && theirs is Map) {
    return _mergeMaps(base, ours, theirs);
  }
  throw const _MergeConflict();
}

Map<String, dynamic> _mergeMaps(
  Map<Object?, Object?> base,
  Map<Object?, Object?> ours,
  Map<Object?, Object?> theirs,
) {
  final result = <String, dynamic>{};
  for (final key in _keys(base, ours, theirs)) {
    final value = _mergeValue(
      _valueOf(base, key),
      _valueOf(ours, key),
      _valueOf(theirs, key),
      whole: _opaqueKeys.contains(key),
    );
    if (!identical(value, _absent)) result[key] = value;
  }
  return result;
}

Object? _mergeListField(
  _ListRule rule,
  Object? base,
  Object? ours,
  Object? theirs,
) {
  if (base is! List || ours is! List || theirs is! List) {
    return _mergeValue(base, ours, theirs);
  }
  final List<Object?> merged;
  if (_same(ours, base)) {
    merged = theirs;
  } else if (_same(theirs, base) || _same(ours, theirs)) {
    merged = ours;
  } else {
    merged = _mergeKeyed(rule, base, ours, theirs);
  }
  _renumber(rule, merged);
  return merged;
}

List<Object?> _mergeKeyed(
  _ListRule rule,
  List<Object?> base,
  List<Object?> ours,
  List<Object?> theirs,
) {
  final baseById = _byId(base, rule.idKey);
  final oursById = _byId(ours, rule.idKey);
  final theirsById = _byId(theirs, rule.idKey);
  final kept = <String, Object?>{};
  for (final id in {...oursById.keys, ...theirsById.keys, ...baseById.keys}) {
    final value = _mergeValue(
      baseById[id] ?? _absent,
      oursById[id] ?? _absent,
      theirsById[id] ?? _absent,
    );
    if (!identical(value, _absent)) kept[id] = value;
  }
  final order = _mergedOrder(oursById.keys, theirsById.keys.toList(), kept);
  return [for (final id in order) kept[id]];
}

/// Reihenfolge des eigenen Stands; neue fremde Elemente stehen hinter ihrem
/// Vorgänger im fremden Stand, sonst am Ende.
List<String> _mergedOrder(
  Iterable<String> oursIds,
  List<String> theirsIds,
  Map<String, Object?> kept,
) {
  final order = <String>[
    for (final id in oursIds)
      if (kept.containsKey(id)) id,
  ];
  for (var index = 0; index < theirsIds.length; index++) {
    final id = theirsIds[index];
    if (!kept.containsKey(id) || order.contains(id)) continue;
    final predecessor = index == 0 ? -1 : order.indexOf(theirsIds[index - 1]);
    order.insert(predecessor == -1 ? order.length : predecessor + 1, id);
  }
  return order;
}

/// Elemente nach ID in Listenreihenfolge. Fehlt eine ID oder ist sie doppelt,
/// lässt sich die Liste nicht sicher zusammenführen.
Map<String, Map<Object?, Object?>> _byId(List<Object?> list, String idKey) {
  final result = <String, Map<Object?, Object?>>{};
  for (final element in list) {
    final id = element is Map ? element[idKey] : null;
    if (id is! String || id.isEmpty || result.containsKey(id)) {
      throw const _MergeConflict();
    }
    result[id] = element! as Map;
  }
  return result;
}

void _renumber(_ListRule rule, List<Object?> list) {
  if (!rule.positioned) return;
  final counters = <Object?, int>{};
  for (var index = 0; index < list.length; index++) {
    final element = list[index];
    if (element is! Map) throw const _MergeConflict();
    final group = rule.groupKey == null ? null : element[rule.groupKey];
    final position = counters[group] ?? 0;
    counters[group] = position + 1;
    list[index] = <String, dynamic>{
      ...element.cast<String, dynamic>(),
      _positionKey: position,
    };
  }
}

int _counter(Object? base, Object? ours, Object? theirs) {
  if (base is! num || ours is! num || theirs is! num) {
    throw const _MergeConflict();
  }
  return (ours + theirs - base)
      .clamp(WaterIntakeLimits.minDailyMl, WaterIntakeLimits.maxDailyMl)
      .toInt();
}

/// Schlüssel aller drei Stände: eigene zuerst, dann fremde, dann die der
/// Basis.
Iterable<String> _keys(
  Map<Object?, Object?> base,
  Map<Object?, Object?> ours,
  Map<Object?, Object?> theirs,
) => {
  for (final key in [...ours.keys, ...theirs.keys, ...base.keys]) key as String,
};

Object? _valueOf(Map<Object?, Object?> map, Object? key) =>
    map.containsKey(key) ? map[key] : _absent;

/// Strukturgleichheit von JSON-Werten, unabhängig von der
/// Schlüsselreihenfolge; ein fehlender Schlüssel ist nicht `null`.
bool _same(Object? left, Object? right) {
  if (identical(left, right)) return true;
  if (left is Map && right is Map) {
    return left.length == right.length &&
        left.keys.every(
          (key) => right.containsKey(key) && _same(left[key], right[key]),
        );
  }
  if (left is List && right is List) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (!_same(left[index], right[index])) return false;
    }
    return true;
  }
  return left == right;
}

/// Tiefe Kopie mit veränderbaren Maps und Listen.
Object? _clone(Object? value) => switch (value) {
  Map() => <String, dynamic>{
    for (final entry in value.entries) entry.key as String: _clone(entry.value),
  },
  List() => <dynamic>[for (final element in value) _clone(element)],
  _ => value,
};
