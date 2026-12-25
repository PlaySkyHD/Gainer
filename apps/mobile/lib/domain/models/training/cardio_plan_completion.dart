import '../cardio/cardio_session.dart';
import 'cardio_block.dart';
import 'training_plan_model.dart';
import 'training_schedule.dart';

/// Pläne ohne Übungen, die [sessions] allein erledigt haben, für die Vorschau
/// des Rhythmus.
List<ScheduleCardioCompletion> cardioCompletionsOf(
  Iterable<CardioSession> sessions,
) => [
  for (final session in sessions)
    if (session.completedPlanId case final planId?)
      (
        sessionId: session.sessionId,
        planId: planId,
        startedAtUtc: session.startedAtUtc,
        endedAtUtc: session.endedAtUtc,
      ),
];

/// Plan ohne Übungen, den [finished] erledigt (#1186): [finished] wurde aus
/// einem seiner Blöcke gestartet, und mit ihr ist jeder Block durch eine am
/// selben lokalen Tag aus dem Plan gestartete Einheit erledigt. Sonst `null`.
/// Der Rhythmus zählt den Plan damit an diesem Tag als erledigt. Hat ihn an dem
/// Tag schon eine Einheit erledigt, bleibt es bei ihr: Eine weitere würde die
/// Reihenfolge zurücksetzen und das Löschen der ersten wirkungslos machen.
String? planCompletedByCardio(
  CardioSession finished, {
  required Iterable<TrainingPlanModel> plans,
  required Iterable<CardioSession> sessions,
}) {
  final blockId = finished.cardioBlockId;
  if (blockId == null) return null;
  final plan = plans
      .where(
        (plan) =>
            !plan.isArchived &&
            plan.entries.isEmpty &&
            plan.cardioBlocks.any((block) => block.cardioBlockId == blockId),
      )
      .firstOrNull;
  if (plan == null) return null;
  final day = localDayOf(finished.startedAtUtc);
  final sameDay = [
    for (final session in sessions)
      if (localDayOf(session.startedAtUtc) == day) session,
  ];
  if (sameDay.any((session) => session.completedPlanId == plan.planId)) {
    return null;
  }
  final done = {blockId, for (final session in sameDay) ?session.cardioBlockId};
  return plan.cardioBlocks.every((block) => done.contains(block.cardioBlockId))
      ? plan.planId
      : null;
}
