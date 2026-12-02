import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'workout_view_model.dart';

/// Aktionen aus dem Trainingsmenü, die das Sheet schließen. Schalter wirken
/// direkt im Sheet und liefern nichts.
enum WorkoutMenuAction {
  repeat,
  savePlan,
  reorder,
  rename,
  weightUnit,
  warmupHint,
  delete,
}

/// Menü „…“ eines Trainings („Optionen“): Aktionen oben, darunter Anzeige-Einstellungen
/// mit sichtbarem Zustand (Schalter bzw. Wert) und „Training löschen“ als
/// rote Zeile am Ende. Schalter ändern sofort und lassen das Menü offen.
Future<WorkoutMenuAction?> showWorkoutMenuSheet(
  BuildContext context, {
  required WorkoutViewModel viewModel,
  required Workout workout,
}) {
  return showGainerSheet<WorkoutMenuAction>(
    context: context,
    builder: (_) => _WorkoutMenuSheet(viewModel: viewModel, workout: workout),
  );
}

class _WorkoutMenuSheet extends StatelessWidget {
  const _WorkoutMenuSheet({required this.viewModel, required this.workout});

  final WorkoutViewModel viewModel;
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final colors = GainerDesign.colorsOf(context);
        void choose(WorkoutMenuAction action) =>
            Navigator.of(context).pop(action);
        Widget icon(IconData data, {bool destructive = false}) => Icon(
          data,
          size: 20,
          color: destructive ? colors.destructive : colors.secondaryText,
        );
        final personalData = viewModel.personalData;
        // Bei großer Schrift steht ein Wert unter seinem Titel, sonst bricht
        // der Titel mitten im Wort um.
        final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
        final warmup = viewModel.warmupSettings.enabled ? 'An' : 'Aus';
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            0,
            GainerSpacing.m,
            GainerSpacing.m,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const GainerSheetHeader(title: 'Optionen'),
              const SizedBox(height: GainerSpacing.xs),
              GainerGroupedSection(
                header: 'Aktionen',
                children: [
                  if (!workout.isActive)
                    GainerListRow(
                      title: 'Training wiederholen',
                      trailing: icon(CupertinoIcons.arrow_2_circlepath),
                      onTap: () => choose(WorkoutMenuAction.repeat),
                    ),
                  GainerListRow(
                    title: 'Als Trainingsplan speichern',
                    trailing: icon(CupertinoIcons.square_list),
                    onTap: () => choose(WorkoutMenuAction.savePlan),
                  ),
                  if (workout.exercises.length > 1)
                    GainerListRow(
                      title: 'Übungen neu anordnen',
                      trailing: icon(CupertinoIcons.arrow_up_arrow_down),
                      onTap: () => choose(WorkoutMenuAction.reorder),
                    ),
                  GainerListRow(
                    title: 'Titel ändern',
                    trailing: icon(CupertinoIcons.pencil),
                    onTap: () => choose(WorkoutMenuAction.rename),
                  ),
                ],
              ),
              const SizedBox(height: GainerSpacing.m),
              GainerGroupedSection(
                header: 'Anzeige',
                footer:
                    'Die Live-Aktivität auf dem Sperrbildschirm zeigt '
                    'Training, Übung und Satz, nie Gewichte.',
                children: [
                  GainerListRow(
                    key: const ValueKey('workout-menu-rir'),
                    title: 'RIR anzeigen',
                    trailing: CupertinoSwitch(
                      value: viewModel.showRir,
                      activeTrackColor: colors.accent,
                      onChanged: viewModel.setShowRir,
                    ),
                  ),
                  GainerListRow(
                    title: 'Aufwärmhinweis',
                    value: stacked ? null : warmup,
                    subtitle: stacked ? warmup : null,
                    showChevron: true,
                    onTap: () => choose(WorkoutMenuAction.warmupHint),
                  ),
                  GainerListRow(
                    key: const ValueKey('workout-menu-lock-screen'),
                    title: 'Details in Live-Aktivität',
                    trailing: CupertinoSwitch(
                      value: viewModel.liveActivityDetails,
                      activeTrackColor: colors.accent,
                      onChanged: viewModel.setLiveActivityDetails,
                    ),
                  ),
                  if (personalData != null)
                    GainerListRow(
                      title: 'Gewichtseinheit',
                      subtitle: stacked
                          ? '${viewModel.weightUnit.label} · Unter „Persönliche Daten“ ändern'
                          : 'Unter „Persönliche Daten“ ändern',
                      value: stacked ? null : viewModel.weightUnit.label,
                      showChevron: true,
                      onTap: () => choose(WorkoutMenuAction.weightUnit),
                    ),
                ],
              ),
              const SizedBox(height: GainerSpacing.m),
              GainerGroupedSection(
                children: [
                  GainerListRow(
                    title: 'Training löschen',
                    isDestructive: true,
                    trailing: icon(CupertinoIcons.trash, destructive: true),
                    onTap: () => choose(WorkoutMenuAction.delete),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
