import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'workout_view_model.dart';

/// Aktionen aus dem Trainingsmenü, die das Sheet schließen. Schalter wirken
/// direkt im Sheet und liefern nichts.
enum WorkoutMenuAction {
  startTime,
  notes,
  repeat,
  savePlan,
  reorder,
  rename,
  shareLink,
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
  bool canShareLink = false,
}) {
  return showGainerSheet<WorkoutMenuAction>(
    context: context,
    builder: (_) => _WorkoutMenuSheet(
      viewModel: viewModel,
      workout: workout,
      canShareLink: canShareLink,
    ),
  );
}

class _WorkoutMenuSheet extends StatelessWidget {
  const _WorkoutMenuSheet({
    required this.viewModel,
    required this.workout,
    required this.canShareLink,
  });

  final WorkoutViewModel viewModel;
  final Workout workout;

  /// „Als Link teilen“ gibt es nur für beendete Trainings mit Teilen-Links.
  final bool canShareLink;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => _content(context),
    );
  }

  /// Inhalt des Sheets; liest den Zustand des [viewModel] bei jedem Aufbau
  /// im `ListenableBuilder` neu.
  Widget _content(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    void choose(WorkoutMenuAction action) => Navigator.of(context).pop(action);
    // Bei großer Schrift steht ein Wert unter seinem Titel, sonst bricht
    // der Titel mitten im Wort um.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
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
          _actionsSection(colors, choose),
          const SizedBox(height: GainerSpacing.m),
          _displaySection(choose, stacked: stacked),
          const SizedBox(height: GainerSpacing.m),
          GainerGroupedSection(
            children: [
              GainerListRow(
                title: 'Training löschen',
                isDestructive: true,
                trailing: _icon(
                  colors,
                  CupertinoIcons.trash,
                  destructive: true,
                ),
                onTap: () => choose(WorkoutMenuAction.delete),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionsSection(
    GainerColors colors,
    ValueChanged<WorkoutMenuAction> choose,
  ) {
    return GainerGroupedSection(
      header: 'Aktionen',
      children: [
        // Im laufenden Training stehen Startzeit und Notiz hier statt als
        // Meta-Chips über den Übungen (R5 E #4).
        if (workout.isActive) ...[
          GainerListRow(
            key: const ValueKey('workout-menu-start-time'),
            title: 'Startzeit ändern',
            trailing: _icon(colors, CupertinoIcons.clock),
            onTap: () => choose(WorkoutMenuAction.startTime),
          ),
          GainerListRow(
            key: const ValueKey('workout-menu-notes'),
            title: 'Notiz',
            trailing: _icon(colors, CupertinoIcons.text_bubble),
            onTap: () => choose(WorkoutMenuAction.notes),
          ),
        ],
        if (!workout.isActive)
          GainerListRow(
            title: 'Training wiederholen',
            trailing: _icon(colors, CupertinoIcons.arrow_2_circlepath),
            onTap: () => choose(WorkoutMenuAction.repeat),
          ),
        GainerListRow(
          title: 'Als Trainingsplan speichern',
          trailing: _icon(colors, CupertinoIcons.square_list),
          onTap: () => choose(WorkoutMenuAction.savePlan),
        ),
        if (workout.exercises.length > 1)
          GainerListRow(
            title: 'Übungen neu anordnen',
            trailing: _icon(colors, CupertinoIcons.arrow_up_arrow_down),
            onTap: () => choose(WorkoutMenuAction.reorder),
          ),
        GainerListRow(
          title: 'Titel ändern',
          trailing: _icon(colors, CupertinoIcons.pencil),
          onTap: () => choose(WorkoutMenuAction.rename),
        ),
        if (canShareLink && !workout.isActive)
          GainerListRow(
            key: const ValueKey('workout-menu-share-link'),
            title: 'Als Link teilen',
            trailing: _icon(colors, CupertinoIcons.link),
            onTap: () => choose(WorkoutMenuAction.shareLink),
          ),
      ],
    );
  }

  /// Anzeige-Einstellungen; [stacked] setzt Werte bei großer Schrift unter
  /// ihren Titel.
  Widget _displaySection(
    ValueChanged<WorkoutMenuAction> choose, {
    required bool stacked,
  }) {
    final personalData = viewModel.personalData;
    final warmup = viewModel.warmupSettings.enabled ? 'An' : 'Aus';
    return GainerGroupedSection(
      header: 'Anzeige',
      footer:
          'Die Live-Aktivität auf dem Sperrbildschirm zeigt Training, Übung, '
          'Satz und Werte. Dort lässt sich der Satz auch ohne Entsperren '
          'abhaken.',
      children: [
        GainerListRow(
          key: const ValueKey('workout-menu-rir'),
          title: 'RIR anzeigen',
          trailing: GainerSwitch(
            value: viewModel.showRir,
            onChanged: viewModel.setShowRir,
          ),
        ),
        GainerListRow(
          key: const ValueKey('workout-menu-rest-kind-buttons'),
          title: 'Zwei Pausentasten',
          trailing: GainerSwitch(
            value: viewModel.restKindButtons,
            onChanged: viewModel.setRestKindButtons,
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
          key: const ValueKey('workout-menu-suggestions'),
          title: 'Vorschläge als Vorwerte',
          subtitle:
              'Aus: Werte vom letzten Mal; Vorschläge nur in der '
              'Trainingsanalyse',
          trailing: GainerSwitch(
            value: viewModel.suggestionsAsPreviousValues,
            onChanged: viewModel.setSuggestionsAsPreviousValues,
          ),
        ),
        if (viewModel.suggestionsAsPreviousValues)
          GainerListRow(
            key: const ValueKey('workout-menu-suggestion-hint'),
            title: 'Vorschlag-Hinweis anzeigen',
            trailing: GainerSwitch(
              value: viewModel.showSuggestionHint,
              onChanged: viewModel.setShowSuggestionHint,
            ),
          ),
        GainerListRow(
          key: const ValueKey('workout-menu-lock-screen'),
          title: 'Details in Live-Aktivität',
          trailing: GainerSwitch(
            value: viewModel.liveActivityDetails,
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
    );
  }

  static Widget _icon(
    GainerColors colors,
    IconData data, {
    bool destructive = false,
  }) => Icon(
    data,
    size: 20,
    color: destructive ? colors.destructive : colors.secondaryText,
  );
}
