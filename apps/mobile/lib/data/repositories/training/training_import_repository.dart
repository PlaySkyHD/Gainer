import '../../../domain/models/training/training_import_draft.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../services/api/api_client.dart';
import '../../services/platform/platform_ports.dart';
import '../privacy/ai_consent_repository.dart';
import 'training_log_repository.dart';

/// Höchstzahl der Screenshots je Import, wie der Server.
const maxImportScreenshots = 10;

/// Gelesener Entwurf und die Importe, die heute noch möglich sind.
typedef TrainingImportReading = ({
  TrainingImportDraft draft,
  int remainingToday,
});

/// Liest Screenshots auf dem Server aus.
abstract interface class TrainingImportService {
  Future<TrainingImportReading> read(List<CapturedImage> images);
}

class ApiTrainingImportService implements TrainingImportService {
  const ApiTrainingImportService(this.api);

  final ApiClient api;

  @override
  Future<TrainingImportReading> read(List<CapturedImage> images) async {
    final json = await api.importTrainingScreenshots([
      for (final image in images)
        (bytes: image.bytes, contentType: image.mimeType),
    ]);
    return trainingImportReadingFromJson(json);
  }
}

TrainingImportReading trainingImportReadingFromJson(
  Map<String, Object?> json,
) => (
  draft: TrainingImportDraft(
    plans: [
      for (final (index, plan) in _objects(json['plans']).indexed)
        ImportedPlan(
          id: index,
          name: plan['name'] as String,
          time: switch (plan['lastWorkoutDate']) {
            final String day => ImportedWorkoutTime(day: LocalDay.parse(day)),
            _ => null,
          },
          exercises: [
            for (final exercise in _objects(plan['exercises']))
              _exercise(exercise),
          ],
        ),
    ],
    unassignedImages: [
      for (final number in json['unassignedImages']! as List<Object?>)
        (number! as num).toInt(),
    ],
  ),
  remainingToday: (json['remainingToday']! as num).toInt(),
);

ImportedExercise _exercise(Map<String, Object?> json) => ImportedExercise(
  nameInImage: json['nameInImage']! as String,
  catalogId: json['exerciseId'] as String?,
  supersetGroup: (json['supersetGroup'] as num?)?.toInt(),
  plannedSets: (json['plannedSets'] as num?)?.toInt(),
  sets: [
    for (final set in _objects(json['sets']))
      ImportedSet.read(
        type: SetType.fromWireValue(set['type'] as String?),
        weight: (set['weight'] as num?)?.toDouble(),
        unit: switch (set['weightUnit']) {
          'kg' => WeightUnit.kg,
          'lb' => WeightUnit.lbs,
          _ => null,
        },
        repetitions: (set['repetitions'] as num?)?.toInt(),
        durationSeconds: (set['durationSeconds'] as num?)?.toInt(),
      ),
  ],
);

Iterable<Map<String, Object?>> _objects(Object? list) =>
    (list! as List<Object?>).cast<Map<String, Object?>>();

/// Bildwahl, Auslesen und Übernahme des Screenshot-Imports eines Kontos.
/// Bilder und Entwurf liegen nur im Speicher.
class TrainingImportRepository {
  TrainingImportRepository({
    required this.picker,
    required this.service,
    required this.training,
    required this.consent,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ScreenshotPicker picker;
  final TrainingImportService service;
  final TrainingLogRepository training;
  final AiConsentRepository consent;
  final DateTime Function() _clock;

  ({LocalDay day, int count})? _remaining;

  bool get online => consent.online;

  /// Noch mögliche Importe; `null`, solange die App den Stand von heute nicht
  /// kennt.
  int? get remainingToday =>
      _remaining?.day == LocalDay.of(_clock()) ? _remaining?.count : null;

  Future<PickedImages> chooseImages(int limit) =>
      picker.chooseImages(limit: limit);

  /// Liest die Bilder und ordnet die Übungen mit dem Katalog des Geräts zu.
  Future<TrainingImportDraft> read(List<CapturedImage> images) async {
    final TrainingImportReading reading;
    try {
      reading = await service.read(images);
    } on ApiException catch (error) {
      // Ein gescheiterter Anbieteraufruf zählt auf dem Server mit; der Rest
      // ist danach unbekannt.
      _setRemaining(isImportLimitReached(error) ? 0 : null);
      rethrow;
    }
    _setRemaining(reading.remainingToday);
    return reading.draft.resolve(await training.readExercises(), _clock());
  }

  void _setRemaining(int? count) => _remaining = count == null
      ? null
      : (day: LocalDay.of(_clock()), count: count);

  /// Speichert den geprüften Entwurf: alles oder nichts.
  Future<void> adopt(TrainingImportDraft draft) async {
    final known = {
      for (final exercise in await training.readExercises(
        includeArchived: true,
      ))
        exercise.id,
    };
    await training.importTraining(draft.build(training.newId, known: known));
  }
}

/// Das Tageskontingent dieses Kontos ist verbraucht.
bool isImportLimitReached(Object error) =>
    error is ApiException && error.code == 'daily_budget_exhausted';

/// Die Bilder zeigen keinen Trainingsplan.
bool isNoTrainingFound(Object error) =>
    error is ApiException && error.code == 'no_training_found';
