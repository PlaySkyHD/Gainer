import '../../../domain/models/health/daily_activity.dart';
import '../sync/fixed_day_repository.dart' show fixedDayId;
import '../sync/local_conflict_recovery.dart' show dailyActivityAggregateType;
import 'health_day_repository.dart';

export '../sync/local_conflict_recovery.dart' show dailyActivityAggregateType;

const _dailyActivityNamespace = '20274ab2-554b-42b1-ac0e-afc2d51f7481';

/// Schritte und aktive Energie je lokalem Tag aus Apple Health (Sync-Ressource
/// `DailyActivityDay`).
class DailyActivityRepository extends HealthDayRepository<DailyActivityDay> {
  DailyActivityRepository({
    required super.store,
    required super.ids,
    required super.clock,
  });

  @override
  String get aggregateType => dailyActivityAggregateType;

  @override
  String get idNamespace => _dailyActivityNamespace;

  @override
  DailyActivityDay fromJson(Map<String, dynamic> json) =>
      DailyActivityDay.fromJson(json);

  @override
  Map<String, Object?> toJson(DailyActivityDay day) => day.toJson();

  @override
  String localDateOf(DailyActivityDay day) => day.localDate;

  @override
  bool isEmpty(DailyActivityDay day) => day.isEmpty;

  @override
  DailyActivityDay merge(DailyActivityDay incoming, DailyActivityDay? stored) =>
      DailyActivityDay(
        localDate: incoming.localDate,
        steps: incoming.steps ?? stored?.steps,
        activeEnergyKcal: incoming.activeEnergyKcal ?? stored?.activeEnergyKcal,
      );
}

/// Feste ID der Tagesaktivität von [localDate] für [accountId].
String dailyActivityDayId(String accountId, String localDate) =>
    fixedDayId(_dailyActivityNamespace, accountId, localDate);
