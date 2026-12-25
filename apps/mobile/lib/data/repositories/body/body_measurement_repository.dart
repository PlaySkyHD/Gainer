import '../../../domain/models/body/body_measurement.dart';
import '../sync/fixed_day_repository.dart';
import '../sync/local_conflict_recovery.dart' show bodyMeasurementAggregateType;

const _bodyMeasurementNamespace = '4b0c7e1a-6d2f-4f0e-9a35-1c8e5d7b2f64';

/// Körpermaße je lokalem Tag (Sync-Ressource `BodyMeasurementDay`, #1191),
/// unabhängig vom Check-in.
class BodyMeasurementRepository extends FixedDayRepository<BodyMeasurementDay> {
  BodyMeasurementRepository({
    required super.store,
    required super.ids,
    required super.clock,
  });

  @override
  String get aggregateType => bodyMeasurementAggregateType;

  @override
  String get idNamespace => _bodyMeasurementNamespace;

  @override
  BodyMeasurementDay fromJson(Map<String, dynamic> json) =>
      BodyMeasurementDay.fromJson(json);

  @override
  Map<String, Object?> toJson(BodyMeasurementDay day) => day.toJson();

  @override
  String localDateOf(BodyMeasurementDay day) => day.localDate;

  @override
  bool isEmpty(BodyMeasurementDay day) => day.isEmpty;

  /// Setzt nur die genannten Maße auf den aktuellen Stand des Tages; null
  /// leert ein Maß. Alle geleert heißt: Messung gelöscht.
  Future<bool> change(String localDate, Map<BodyMeasure, double?> changes) =>
      update(
        localDate,
        (stored) => (stored ?? BodyMeasurementDay(localDate: localDate))
            .changed(changes),
      );
}

/// Feste ID der Messung von [localDate] für [accountId].
String bodyMeasurementDayId(String accountId, String localDate) =>
    fixedDayId(_bodyMeasurementNamespace, accountId, localDate);
