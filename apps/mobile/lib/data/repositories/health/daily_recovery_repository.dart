import '../../../domain/models/health/daily_recovery.dart';
import '../sync/fixed_day_repository.dart' show fixedDayId;
import '../sync/local_conflict_recovery.dart' show dailyRecoveryAggregateType;
import 'health_day_repository.dart';

export '../sync/local_conflict_recovery.dart' show dailyRecoveryAggregateType;

const _dailyRecoveryNamespace = '69bdd59f-42eb-464a-95ad-0e5dde70038a';

/// Schlaf, Ruhepuls und HRV (SDNN) je lokalem Tag aus Apple Health
/// (Sync-Ressource `DailyRecoveryDay`). Check-ins bleiben unberührt.
class DailyRecoveryRepository extends HealthDayRepository<DailyRecoveryDay> {
  DailyRecoveryRepository({
    required super.store,
    required super.ids,
    required super.clock,
  });

  @override
  String get aggregateType => dailyRecoveryAggregateType;

  @override
  String get idNamespace => _dailyRecoveryNamespace;

  @override
  DailyRecoveryDay fromJson(Map<String, dynamic> json) =>
      DailyRecoveryDay.fromJson(json);

  @override
  Map<String, Object?> toJson(DailyRecoveryDay day) => day.toJson();

  @override
  String localDateOf(DailyRecoveryDay day) => day.localDate;

  @override
  bool isEmpty(DailyRecoveryDay day) => day.isEmpty;

  @override
  DailyRecoveryDay merge(DailyRecoveryDay incoming, DailyRecoveryDay? stored) =>
      DailyRecoveryDay(
        localDate: incoming.localDate,
        sleepMinutes: incoming.sleepMinutes ?? stored?.sleepMinutes,
        restingHeartRateBpm:
            incoming.restingHeartRateBpm ?? stored?.restingHeartRateBpm,
        hrvSdnnMs: incoming.hrvSdnnMs ?? stored?.hrvSdnnMs,
      );
}

/// Feste ID der Erholungswerte von [localDate] für [accountId].
String dailyRecoveryDayId(String accountId, String localDate) =>
    fixedDayId(_dailyRecoveryNamespace, accountId, localDate);
