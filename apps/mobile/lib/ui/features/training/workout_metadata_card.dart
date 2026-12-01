import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'training_format.dart';
import 'workout_text_sheet.dart';
import 'workout_view_model.dart';

/// Datum mit Uhrzeit wie „Do. 15.10., 17:41“ (Wochentag mit kurzem Datum).
String formatWorkoutDateTime(DateTime local) =>
    '${formatGermanShortDate(local)}, ${formatClockTime(local)}';

/// Startzeit knapp: „Heute, 17:41“, „Gestern, 17:41“, sonst
/// „Do. 15.10., 17:41“.
String formatWorkoutStart(DateTime local, {required DateTime now}) {
  final relative = formatGermanRelativeDate(local, today: now);
  if (relative == 'Heute' || relative == 'Gestern') {
    return '$relative, ${formatClockTime(local)}';
  }
  return formatWorkoutDateTime(local);
}

/// Endzeit knapp: am Tag des Starts nur die Uhrzeit, sonst mit Datum.
String formatWorkoutEnd(DateTime endLocal, {required DateTime startLocal}) {
  final sameDay =
      endLocal.year == startLocal.year &&
      endLocal.month == startLocal.month &&
      endLocal.day == startLocal.day;
  return sameDay ? formatClockTime(endLocal) : formatWorkoutDateTime(endLocal);
}

/// Karte oberhalb der Übungen: Start- und Endzeit (nach dem Beenden) sowie
/// Notizen. Titel und Laufzeit stehen im Kopf des Screens. Die Zeiten werden nur über den Zeitwähler
/// geändert; ungültige Werte lehnt das Sheet ab und lassen den bisherigen
/// Stand stehen.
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
    final startLocal = workout.startedAtUtc.toLocal();
    final now = viewModel.repository.nowUtc().toLocal();
    final notes = _preview(workout.notes);
    // Bei großer Schrift steht die Zeit unter der Beschriftung, sonst brechen
    // beide mitten im Wort um.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    GainerListRow timeRow(String title, String value, VoidCallback onTap) =>
        GainerListRow(
          title: title,
          value: stacked ? null : value,
          subtitle: stacked ? value : null,
          onTap: onTap,
        );
    return GainerGroupedSection(
      children: [
        timeRow(
          'Startzeit',
          formatWorkoutStart(startLocal, now: now),
          () => _editStart(context),
        ),
        // Solange das Training läuft, zeigt der Kopf die Laufzeit; eine
        // Endzeit gibt es erst nach dem Beenden.
        if (endedAt != null)
          timeRow(
            'Endzeit',
            formatWorkoutEnd(endedAt.toLocal(), startLocal: startLocal),
            () => _editEnd(context),
          ),
        GainerListRow(
          title: 'Notizen',
          subtitle: notes,
          showChevron: true,
          onTap: () => _editNotes(context),
        ),
      ],
    );
  }

  Future<void> _editStart(BuildContext context) async {
    final value = await showWorkoutTimeSheet(
      context: context,
      title: 'Startzeit',
      initial: workout.startedAtUtc,
      validate: viewModel.validateStartedAt,
    );
    if (value != null) await viewModel.setStartedAt(value);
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

  Future<void> _editNotes(BuildContext context) async {
    final text = await showWorkoutTextSheet(
      context: context,
      title: 'Notizen',
      initialText: workout.notes ?? '',
      placeholder: 'Notiz zum Training',
      multiline: true,
    );
    if (text != null) await viewModel.setNotes(text);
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
                      format: (value) =>
                          '${value.hour.toString().padLeft(2, '0')}:'
                          '${value.minute.toString().padLeft(2, '0')}',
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
