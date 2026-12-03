import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'workout_text_sheet.dart';
import 'workout_view_model.dart';

/// Startzeit nach der Datumsregel: „Heute, 17:41“, „Gestern, 17:41“, sonst
/// „Do., 15. Okt., 17:41“.
String formatWorkoutStart(DateTime local, {required DateTime now}) =>
    formatGermanDateTime(local, today: now);

/// Endzeit knapp: am Tag des Starts nur die Uhrzeit, sonst wie die Startzeit
/// mit Tag („Heute, 00:40“, „Fr., 16. Okt., 00:40“).
String formatWorkoutEnd(
  DateTime endLocal, {
  required DateTime startLocal,
  required DateTime now,
}) {
  final sameDay =
      endLocal.year == startLocal.year &&
      endLocal.month == startLocal.month &&
      endLocal.day == startLocal.day;
  return sameDay
      ? formatGermanTime(endLocal)
      : formatGermanDateTime(endLocal, today: now);
}

/// Meta-Chips oberhalb der Übungen eines beendeten Trainings (Spec 9.3,
/// Punkt 3): „Start 18:53“ und „Ende 19:40“ mit Uhr und „Notiz“ mit
/// Sprechblase. Sie sind Tasten mit Symbol, nicht wählbar, und öffnen die
/// vorhandenen Editoren. Im laufenden Training stehen Startzeit und Notiz im
/// Menü „…“ des Kopfs (R5 E #4); hier bleibt nur die Notiz als Zeile.
/// Eine vorhandene Notiz steht gekürzt darunter; ein Tipp darauf bearbeitet
/// sie. Die Zeiten werden nur über den Zeitwähler geändert; ungültige Werte
/// lehnt das Sheet ab und lassen den bisherigen Stand stehen.
class WorkoutMetadataCard extends StatelessWidget {
  const WorkoutMetadataCard({
    required this.viewModel,
    required this.workout,
    super.key,
  });

  final WorkoutViewModel viewModel;
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final endedAt = workout.endedAtUtc;
    final notes = _preview(workout.notes);
    final preview = notes == null
        ? null
        : _NotesPreview(
            notes: notes,
            onTap: () => editWorkoutNotes(context, viewModel, workout),
          );
    if (endedAt == null) return preview ?? const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: GainerSpacing.xs,
          runSpacing: GainerSpacing.xs,
          children: [
            GainerChoiceChip(
              key: const ValueKey('workout-meta-start'),
              label:
                  'Start ${formatGermanTime(workout.startedAtUtc.toLocal())}',
              selected: null,
              expand: false,
              leadingIcon: CupertinoIcons.clock,
              onTap: () => editWorkoutStart(context, viewModel, workout),
            ),
            GainerChoiceChip(
              key: const ValueKey('workout-meta-end'),
              label: 'Ende ${formatGermanTime(endedAt.toLocal())}',
              selected: null,
              expand: false,
              leadingIcon: CupertinoIcons.clock,
              onTap: () => _editEnd(context),
            ),
            GainerChoiceChip(
              key: const ValueKey('workout-meta-notes'),
              label: 'Notiz',
              selected: null,
              expand: false,
              leadingIcon: CupertinoIcons.text_bubble,
              onTap: () => editWorkoutNotes(context, viewModel, workout),
            ),
          ],
        ),
        if (preview != null)
          Padding(
            padding: const EdgeInsets.only(top: GainerSpacing.xs),
            child: preview,
          ),
      ],
    );
  }

  Future<void> _editEnd(BuildContext context) async {
    final endedAt = workout.endedAtUtc;
    if (endedAt == null) return;
    final value = await showWorkoutTimeSheet(
      context: context,
      title: 'Endzeit',
      initial: endedAt,
      validate: viewModel.validateEndedAt,
    );
    if (value != null) await viewModel.setEndedAt(value);
  }
}

/// Öffnet den Zeitwähler für die Startzeit; aus den Meta-Chips und aus dem
/// Menü „…“ des laufenden Trainings („Startzeit ändern“).
Future<void> editWorkoutStart(
  BuildContext context,
  WorkoutViewModel viewModel,
  Workout workout,
) async {
  final value = await showWorkoutTimeSheet(
    context: context,
    title: 'Startzeit',
    initial: workout.startedAtUtc,
    validate: viewModel.validateStartedAt,
  );
  if (value != null) await viewModel.setStartedAt(value);
}

/// Öffnet den Editor der Trainingsnotiz; aus den Meta-Chips, der Notizzeile
/// und dem Menü „…“ des laufenden Trainings („Notiz“).
Future<void> editWorkoutNotes(
  BuildContext context,
  WorkoutViewModel viewModel,
  Workout workout,
) async {
  final text = await showWorkoutTextSheet(
    context: context,
    title: 'Notizen',
    initialText: workout.notes ?? '',
    placeholder: 'Notiz zum Training',
    multiline: true,
  );
  if (text != null) await viewModel.setNotes(text);
}

/// Erste Zeile der Trainingsnotiz in `meta`; ein Tipp bearbeitet sie.
class _NotesPreview extends StatelessWidget {
  const _NotesPreview({required this.notes, required this.onTap});

  final String notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerPressable(
      onTap: onTap,
      semanticLabel: 'Notiz: $notes',
      semanticHint: 'Bearbeiten',
      effect: GainerPressEffect.dim,
      minSize: 32,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              CupertinoIcons.text_bubble,
              size: GainerDesign.glyph(context, 15),
              color: colors.secondaryText,
            ),
          ),
          const SizedBox(width: GainerSpacing.xxs),
          Flexible(
            child: Text(
              notes,
              key: const ValueKey('workout-meta-notes-preview'),
              style: GainerTypography.meta.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Erste Zeile der Notiz, gekürzt; ohne Notiz kein Untertitel.
String? _preview(String? notes) {
  final text = notes?.trim() ?? '';
  if (text.isEmpty) return null;
  final firstLine = text.split('\n').first;
  return firstLine.length > 60 ? '${firstLine.substring(0, 60)}…' : firstLine;
}

/// Zeitwähler im Sheet. Liefert die gewählte Zeit in UTC (minutengenau) oder `null` bei
/// Abbruch und bei unveränderter Zeit; `initial` behält so seine Sekunden. Ungültige Zeiten zeigen einen Feldfehler und lassen
/// „Fertig“ wirkungslos.
Future<DateTime?> showWorkoutTimeSheet({
  required BuildContext context,
  required String title,
  required DateTime initial,
  required String? Function(DateTime value) validate,
}) {
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (_) => GainerSwipeToDismiss(
      respectPopScope: true,
      child: _WorkoutTimeSheet(
        title: title,
        initial: initial,
        validate: validate,
      ),
    ),
  );
}

class _WorkoutTimeSheet extends StatefulWidget {
  const _WorkoutTimeSheet({
    required this.title,
    required this.initial,
    required this.validate,
  });

  final String title;
  final DateTime initial;
  final String? Function(DateTime value) validate;

  @override
  State<_WorkoutTimeSheet> createState() => _WorkoutTimeSheetState();
}

class _WorkoutTimeSheetState extends State<_WorkoutTimeSheet> {
  late final DateTime _initial = widget.initial.toLocal();

  /// Aktuelle Wählerzeit (lokal).
  late DateTime _value = _initial;
  late String? _error = widget.validate(_result());

  static DateTime _toMinute(DateTime local) =>
      DateTime(local.year, local.month, local.day, local.hour, local.minute);

  /// Zeigt der Wähler dieselbe Minute wie `initial`, bleibt `initial` samt
  /// Sekunden und Millisekunden erhalten. Sonst gelten Datum, Stunde und
  /// Minute des Wählers, Sekunden und Millisekunden sind dann 0.
  DateTime _result() {
    final picked = _toMinute(_value);
    if (picked == _toMinute(_initial)) return widget.initial.toUtc();
    return picked.toUtc();
  }

  void _changed(DateTime value) {
    setState(() {
      _value = value;
      _error = widget.validate(_result());
    });
  }

  /// Unveränderte Zeit schließt wie „Abbrechen“ mit `null`, damit kein
  /// überflüssiger Speicher- und Sync-Eintrag entsteht.
  void _save() {
    if (_error != null) return;
    final result = _result();
    Navigator.of(context).pop(result == widget.initial.toUtc() ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    // Eine andere Zeit gewählt: Schließen ohne „Fertig“ fragt nach.
    return GainerSheetDiscardGuard(
      isDirty: () => _toMinute(_value) != _toMinute(_initial),
      child: _sheet(context),
    );
  }

  Widget _sheet(BuildContext context) {
    return GainerSheetFrame(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerSheetHeader(
              title: widget.title,
              leading: GainerToolbarButton(
                icon: CupertinoIcons.xmark,
                semanticLabel: 'Abbrechen',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              trailing: GainerPillButton(
                label: 'Fertig',
                onPressed: _error == null ? _save : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                GainerSpacing.xs,
                GainerSpacing.m,
                GainerSpacing.l,
              ),
              // Die Ziffernfelder des Zeitwählers passen bis etwa 1,5-fache
              // Schrift in die Breite; darüber würden sie abgeschnitten.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: GainerGroupedSection(
                  children: [
                    GainerDateRow(
                      key: const ValueKey('workout-time-date'),
                      title: 'Datum',
                      value: _value,
                      format: (value) => formatGermanRelativeDate(value),
                      onChanged: (picked) => _changed(
                        DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          _value.hour,
                          _value.minute,
                        ),
                      ),
                    ),
                    GainerDateRow(
                      key: const ValueKey('workout-time-clock'),
                      title: 'Uhrzeit',
                      value: _value,
                      mode: GainerDateMode.time,
                      minuteStep: 1,
                      format: formatGermanTime,
                      onChanged: _changed,
                    ),
                  ],
                ),
              ),
            ),
            if (_error case final error?)
              GainerErrorText(
                error,
                haptic: false,
                padding: const EdgeInsets.fromLTRB(
                  GainerSpacing.l,
                  0,
                  GainerSpacing.l,
                  GainerSpacing.m,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
