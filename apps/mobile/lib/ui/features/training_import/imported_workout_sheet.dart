import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/training_import_draft.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'training_import_format.dart';

/// Zeit des letzten Trainings oder die Wahl, es nicht zu übernehmen.
typedef ImportedWorkoutChoice = ({ImportedWorkoutTime? time, bool included});

/// Längste Dauer eines übernommenen Trainings: ein Tag.
const _maxMinutes = 24 * 60;

/// Öffnet „Letztes Training“ mit Datum, Beginn und Dauer.
Future<ImportedWorkoutChoice?> showImportedWorkoutSheet(
  BuildContext context, {
  required ImportedPlan plan,
}) => showGainerSheet<ImportedWorkoutChoice>(
  context: context,
  builder: (_) => _ImportedWorkoutSheet(plan: plan),
);

class _ImportedWorkoutSheet extends StatefulWidget {
  const _ImportedWorkoutSheet({required this.plan});

  final ImportedPlan plan;

  @override
  State<_ImportedWorkoutSheet> createState() => _ImportedWorkoutSheetState();
}

class _ImportedWorkoutSheetState extends State<_ImportedWorkoutSheet> {
  late LocalDay? _day = widget.plan.time?.day;
  late int _startMinute = widget.plan.time?.startMinute ?? importedStartMinute;
  late int? _minutes =
      widget.plan.time?.durationMinutes ?? importedDurationMinutes;
  late final _duration = TextEditingController(text: '$_minutes');

  /// Einen selbst gewählten Beginn ändert ein anderes Datum nicht mehr.
  bool _startChosen = false;

  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  void _pickDay(DateTime value) => setState(() {
    final day = LocalDay.of(value);
    _day = day;
    if (_startChosen) return;
    _startMinute = ImportedWorkoutTime.suggest(
      day,
      clock.now(),
      durationMinutes: _minutes ?? importedDurationMinutes,
    ).startMinute;
  });

  void _setDuration(String text) => setState(() {
    try {
      _minutes = parseWholeInput(text, _maxMinutes);
    } on FormatException {
      _minutes = null;
    }
  });

  ImportedWorkoutTime? get _time {
    final day = _day;
    final minutes = _minutes;
    if (day == null || minutes == null) return null;
    return ImportedWorkoutTime(
      day: day,
      startMinute: _startMinute,
      durationMinutes: minutes,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final time = _time;
    final over = time == null || time.isOver(now);
    final included = widget.plan.includesWorkout;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Letztes Training'),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(GainerSpacing.m),
            children: [
              GainerGroupedSection(children: _rows(now)),
              if (!over)
                const GainerErrorText(
                  'Das Training muss vorbei sein.',
                  haptic: false,
                  padding: EdgeInsets.only(top: GainerSpacing.s),
                ),
              const SizedBox(height: GainerSpacing.l),
              GainerPillButton(
                key: const ValueKey('imported-workout-done'),
                label: included ? 'Fertig' : 'Letztes Training übernehmen',
                expand: true,
                onPressed: time != null && over
                    ? () =>
                          Navigator.of(context)
                              .pop((time: time, included: true))
                    : null,
              ),
              if (included) ...[
                const SizedBox(height: GainerSpacing.xs),
                GainerPillButton(
                  key: const ValueKey('imported-workout-skip'),
                  label: 'Letztes Training nicht übernehmen',
                  variant: GainerPillVariant.plain,
                  expand: true,
                  onPressed: () =>
                      Navigator.of(context).pop((time: null, included: false)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _rows(DateTime now) {
    final day = _day;
    final base = day ?? LocalDay.of(now);
    return [
      GainerDateRow(
        key: const ValueKey('imported-workout-day'),
        title: 'Datum',
        value: day == null ? null : DateTime(day.year, day.month, day.day),
        placeholder: 'Wählen',
        anchor: now,
        maximum: now,
        shortcuts: gainerDefaultShortcuts(maximum: now, today: now),
        format: (value) => importedDayLabel(LocalDay.of(value)),
        onChanged: _pickDay,
      ),
      GainerDateRow(
        key: const ValueKey('imported-workout-start'),
        title: 'Beginn',
        mode: GainerDateMode.time,
        value: DateTime(base.year, base.month, base.day, 0, _startMinute),
        format: formatGermanTime,
        onChanged: (value) => setState(() {
          _startChosen = true;
          _startMinute = value.hour * 60 + value.minute;
        }),
      ),
      GainerTextFieldRow(
        label: 'Dauer',
        fieldKey: const ValueKey('imported-workout-duration'),
        controller: _duration,
        unit: 'Min.',
        keyboardType: TextInputType.number,
        errorText: _minutes == null ? '1 bis $_maxMinutes Minuten.' : null,
        onChanged: _setDuration,
      ),
    ];
  }
}
