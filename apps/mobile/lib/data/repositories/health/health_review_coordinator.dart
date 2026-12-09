import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../services/platform/platform_ports.dart';
import '../body/body_repository.dart';
import '../sync/local_sync_store.dart';
import 'health_activity_importer.dart' show HealthImportAuthorizationFlag;
import 'health_export_ledger.dart';

enum HealthImportReviewStatus { imported, duplicate, dayConflict, skipped }

class HealthSessionIdentity {
  const HealthSessionIdentity({
    required this.accountId,
    required this.generation,
  });
  final String accountId;
  final int generation;

  @override
  bool operator ==(Object other) =>
      other is HealthSessionIdentity &&
      other.accountId == accountId &&
      other.generation == generation;
  @override
  int get hashCode => Object.hash(accountId, generation);
}

class HealthImportReviewResult {
  const HealthImportReviewResult({required this.sample, required this.status});
  final BodyMassSample sample;
  final HealthImportReviewStatus status;
}

class HealthWeightReview {
  HealthWeightReview({
    required this.fromLocalDate,
    required this.toLocalDate,
    required List<BodyMassSample> samples,
    required this.sessionGeneration,
  }) : samples = List.unmodifiable(samples);
  final String fromLocalDate;
  final String toLocalDate;
  final List<BodyMassSample> samples;
  final int sessionGeneration;
}

class CompletedWorkoutCandidate {
  const CompletedWorkoutCandidate({
    required this.id,
    required this.value,
    required this.serverVersion,
  });
  final String id;
  final Workout value;
  final int serverVersion;
}

class HealthReviewCoordinator {
  HealthReviewCoordinator({
    required this.store,
    required this.bodyRepository,
    required this.platform,
    required this.accountId,
    required this.currentSessionIdentity,
    this.weightReadRequested,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Merkt die Anfrage des Gewicht-Lesezugriffs; danach darf
  /// `HealthWeightSync` automatisch übernehmen.
  final HealthImportAuthorizationFlag? weightReadRequested;

  final LocalSyncStore store;
  final BodyRepository bodyRepository;
  final HealthPlatform platform;
  final String accountId;
  final DateTime Function() _clock;

  /// Returns the live account and generation, or null after logout.
  final HealthSessionIdentity? Function() currentSessionIdentity;

  Future<bool> isAvailable() async {
    final session = _requireActiveSession();
    final result = await platform.isAvailable();
    _requireActiveSession(session);
    return result;
  }

  /// Requests permission only as a result of the caller's explicit import action.
  /// The result means that the system request sheet finished, not that access was granted.
  Future<HealthWeightReview?> prepareWeightReview({
    required String fromLocalDate,
    required String toLocalDate,
  }) async {
    _validateRange(fromLocalDate, toLocalDate);
    final session = _requireActiveSession();
    final available = await platform.isAvailable();
    _requireActiveSession(session);
    if (!available) {
      throw StateError('Apple Health ist auf diesem Gerät nicht verfügbar.');
    }
    await platform.requestBodyMassReadAuthorization();
    try {
      await weightReadRequested?.markRequested();
    } on Object {
      // Ohne Merker bleibt nur die automatische Übernahme aus.
    }
    _requireActiveSession(session);
    final from = _localMidnight(fromLocalDate).toUtc();
    final dayEnd = _localMidnight(_addDays(toLocalDate, 1)).toUtc();
    final now = _clock().toUtc();
    // HealthKit lehnt ein Ende in der Zukunft ab; heute endet die Abfrage jetzt.
    final throughExclusive = dayEnd.isAfter(now) ? now : dayEnd;
    final samples = await platform.readBodyMassSamples(
      fromUtc: from,
      toUtc: throughExclusive,
    );
    _requireActiveSession(session);
    final filtered = samples.where((sample) {
      final instant = sample.measuredAtUtc.toUtc();
      return !instant.isBefore(from) &&
          instant.isBefore(throughExclusive) &&
          sample.weightKilograms.isFinite &&
          sample.weightKilograms > 0;
    }).toList()..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
    return HealthWeightReview(
      fromLocalDate: fromLocalDate,
      toLocalDate: toLocalDate,
      samples: filtered,
      sessionGeneration: session.generation,
    );
  }

  Future<List<HealthImportReviewResult>> confirmWeightReview({
    required HealthWeightReview review,
    required Set<String> selectedProbeIds,
    required bool acceptedServerSyncNotice,
    Set<String> replaceCheckInProbeIds = const {},
    Set<String> skipCheckInProbeIds = const {},
  }) async {
    if (!acceptedServerSyncNotice) {
      throw StateError(
        'Der Hinweis zum Gainer-Server-Sync muss bestätigt werden.',
      );
    }
    if (selectedProbeIds.isEmpty) return const [];
    final session = _requireActiveSession(
      HealthSessionIdentity(
        accountId: accountId,
        generation: review.sessionGeneration,
      ),
    );
    final byId = {for (final sample in review.samples) sample.uuid: sample};
    if (selectedProbeIds.any((id) => !byId.containsKey(id))) {
      throw ArgumentError('Eine ausgewählte Health-Probe fehlt im Review.');
    }
    if (replaceCheckInProbeIds.intersection(skipCheckInProbeIds).isNotEmpty) {
      throw ArgumentError(
        'Ein Tageskonflikt kann nicht gleichzeitig ersetzt und übersprungen werden.',
      );
    }
    final outcomes = <HealthImportReviewResult>[];
    for (final id in selectedProbeIds) {
      final sample = byId[id]!;
      if (skipCheckInProbeIds.contains(id)) {
        outcomes.add(
          HealthImportReviewResult(
            sample: sample,
            status: HealthImportReviewStatus.skipped,
          ),
        );
        continue;
      }
      final localDate = localDateForSample(sample);
      _requireActiveSession(session);
      final result = await bodyRepository.importHealthWeight(
        probeId: sample.uuid,
        localDate: localDate,
        weightKg: sample.weightKilograms,
        replaceExistingCheckIn: replaceCheckInProbeIds.contains(id),
        sessionGuard: () => _isActiveSession(session),
      );
      _requireActiveSession(session);
      outcomes.add(
        HealthImportReviewResult(
          sample: sample,
          status: switch (result.status) {
            HealthCheckInCommitStatus.imported =>
              HealthImportReviewStatus.imported,
            HealthCheckInCommitStatus.duplicate =>
              HealthImportReviewStatus.duplicate,
            HealthCheckInCommitStatus.dayConflict =>
              HealthImportReviewStatus.dayConflict,
          },
        ),
      );
    }
    return List.unmodifiable(outcomes);
  }

  Future<List<CompletedWorkoutCandidate>> completedWorkoutsForExport() async {
    final session = _requireActiveSession();
    await store.ensureAccountBound();
    _requireActiveSession(session);
    if (store.accountId != accountId) {
      throw StateError(
        'Health-Exportkonto stimmt nicht mit dem lokalen Konto überein.',
      );
    }
    final rows = await store.readAggregates('workout');
    _requireActiveSession(session);
    final values = <CompletedWorkoutCandidate>[];
    for (final row in rows) {
      final version = row.serverVersion;
      if (version == null || version <= 0) continue;
      final serverSnapshot = row.serverSnapshot;
      if (serverSnapshot is! Map<String, dynamic>) continue;
      final workout = Workout.fromJson(serverSnapshot);
      if (workout.endedAtUtc != null && workout.deletedAtUtc == null) {
        values.add(
          CompletedWorkoutCandidate(
            id: row.aggregateId,
            value: workout,
            serverVersion: version,
          ),
        );
      }
    }
    values.sort((a, b) => b.value.endedAtUtc!.compareTo(a.value.endedAtUtc!));
    return List.unmodifiable(values);
  }

  /// Ledger-Eintrag des Exports eines Workouts.
  static String ledgerKey(String workoutId) => '$ledgerPrefix$workoutId';

  static const ledgerPrefix = 'health-ledger:workout-export:';

  /// Exports only a server-confirmed completed workout after an explicit user confirmation.
  /// HealthKit handles the stable identifier/version mapping; this local ledger records its receipt.
  Future<WorkoutExportReceipt> exportWorkout({
    required String workoutId,
    required bool userConfirmed,
  }) async {
    if (!userConfirmed) {
      throw StateError(
        'Der Health-Export erfordert eine ausdrückliche Bestätigung.',
      );
    }
    return _export(workoutId, requestAuthorization: true);
  }

  /// Automatischer Export bei eingeschaltetem „Trainings automatisch sichern“.
  /// Fragt nie nach Berechtigungen: Der Aufrufer prüft vorher, dass Gainer
  /// Workouts schreiben darf.
  Future<WorkoutExportReceipt> exportWorkoutAutomatically(String workoutId) =>
      _export(workoutId, requestAuthorization: false);

  Future<WorkoutExportReceipt> _export(
    String workoutId, {
    required bool requestAuthorization,
  }) async {
    final session = _requireActiveSession();
    await store.ensureAccountBound();
    _requireActiveSession(session);
    if (store.accountId != accountId) {
      throw StateError(
        'Health-Exportkonto stimmt nicht mit dem lokalen Konto überein.',
      );
    }
    final row = await store.readAggregate('workout', workoutId);
    _requireActiveSession(session);
    if (row == null || row.serverVersion == null || row.serverVersion! <= 0) {
      throw StateError(
        'Nur serverbestätigte abgeschlossene Workouts dürfen exportiert werden.',
      );
    }
    final rawServerSnapshot = row.serverSnapshot;
    if (rawServerSnapshot is! Map<String, dynamic>) {
      throw StateError('Das Workout wurde noch nicht vom Server bestätigt.');
    }
    final data = Workout.fromJson(rawServerSnapshot);
    final endedAt = data.endedAtUtc;
    if (endedAt == null || data.deletedAtUtc != null) {
      throw StateError('Nur abgeschlossene Workouts dürfen exportiert werden.');
    }
    final start = data.startedAtUtc;
    if (!start.isBefore(endedAt)) {
      throw StateError('Workout-Zeiten sind ungültig.');
    }
    final available = await platform.isAvailable();
    _requireActiveSession(session);
    if (!available) {
      throw StateError('Apple Health ist auf diesem Gerät nicht verfügbar.');
    }
    if (requestAuthorization) {
      await platform.requestWorkoutWriteAuthorization();
      _requireActiveSession(session);
    }
    final request = CompletedWorkoutHealthExport(
      accountId: accountId,
      workoutId: workoutId,
      status: 'completed',
      serverVersion: row.serverVersion!,
      startedAtUtc: start,
      completedAtUtc: endedAt,
    );
    try {
      final receipt = await platform.exportCompletedWorkout(request);
      _requireActiveSession(session);
      await store.writeSyncMetadata(ledgerKey(workoutId), {
        'accountId': accountId,
        'workoutId': workoutId,
        'serverVersion': row.serverVersion,
        'syncIdentifier': receipt.syncIdentifier,
        'syncVersion': receipt.syncVersion,
        'status': receipt.status.name,
        'recordedAtUtc': DateTime.now().toUtc().toIso8601String(),
      });
      _requireActiveSession(session);
      return receipt;
    } catch (error) {
      // Ein früherer erfolgreicher Export bleibt stehen: Er zeigt, dass ein
      // Eintrag in Apple Health liegt, den eine Löschung entfernen muss.
      if (_isActiveSession(session) && !await _wasExported(workoutId)) {
        await store.writeSyncMetadata(ledgerKey(workoutId), {
          'accountId': accountId,
          'workoutId': workoutId,
          'serverVersion': row.serverVersion,
          'status': 'failed',
          'retryable': true,
          'recordedAtUtc': DateTime.now().toUtc().toIso8601String(),
        });
      }
      rethrow;
    }
  }

  Future<bool> _wasExported(String workoutId) async {
    final raw = await store.readSyncMetadata(ledgerKey(workoutId));
    return raw is Map && isInHealthLedgerStatus(raw['status']);
  }

  static String localDateForSample(BodyMassSample sample) =>
      LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();

  /// Zählt Kalendertage, nicht 24-Stunden-Dauern: Über eine Zeitumstellung
  /// hinweg fehlt sonst eine Stunde und der Zeitraum wird einen Tag zu kurz
  /// gezählt.
  static void _validateRange(String from, String to) {
    final start = _tryParseDay(from), end = _tryParseDay(to);
    if (start == null || end == null || start.isAfter(end)) {
      throw ArgumentError('Der Health-Zeitraum ist ungültig.');
    }
    if (start.daysUntil(end) > 90) {
      throw ArgumentError(
        'Der Health-Importzeitraum darf höchstens 90 Tage umfassen.',
      );
    }
  }

  static DateTime _localMidnight(String date) =>
      LocalDay.parse(date).toDateTime();

  /// Kalendertage statt 24 Stunden: Der Tag der Zeitumstellung hat 23 oder 25.
  static String _addDays(String date, int amount) =>
      LocalDay.parse(date).addDays(amount).toIso();

  static LocalDay? _tryParseDay(String value) {
    try {
      return LocalDay.parse(value);
    } on FormatException {
      return null;
    }
  }

  HealthSessionIdentity _requireActiveSession([
    HealthSessionIdentity? expected,
  ]) {
    final current = currentSessionIdentity();
    if (store.accountId != accountId ||
        current == null ||
        current.accountId != accountId ||
        (expected != null && current != expected)) {
      throw StateError(
        'Das aktive Health-Konto hat sich geändert. Bitte den Vorgang neu starten.',
      );
    }
    return current;
  }

  bool _isActiveSession(HealthSessionIdentity expected) =>
      currentSessionIdentity() == expected && store.accountId == accountId;
}
