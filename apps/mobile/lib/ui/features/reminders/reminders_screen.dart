import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/native/reminder_scheduler.dart';
import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/reminders/reminder_preferences.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'reminders_view_model.dart';

/// Ab dieser Textgröße stehen Schalter und Uhrzeit unter dem Text.
const _stackedTextScale = 1.5;

/// Seite „Mehr › Erinnerungen“: je Erinnerung ein Schalter, eingeschaltet
/// darunter die Uhrzeit. Änderungen gelten sofort.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({required this.scheduler, super.key});

  final ReminderScheduler scheduler;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late final RemindersViewModel _model = RemindersViewModel(widget.scheduler);
  late final AppLifecycleListener _lifecycle;

  /// Höchstens eine Uhrzeitauswahl ist aufgeklappt.
  ReminderKind? _openTime;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_model.load()));
    unawaited(_model.load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _setEnabled(ReminderKind kind, bool enabled) async {
    final result = await _model.setEnabled(kind, enabled: enabled);
    if (!mounted) return;
    if (!enabled && _openTime == kind) setState(() => _openTime = null);
    if (result == ReminderChangeResult.failed) await _showSaveError();
  }

  Future<void> _setMinute(ReminderKind kind, int minute) async {
    final saved = await _model.setMinuteOfDay(kind, minute);
    if (!saved && mounted) await _showSaveError();
  }

  Future<void> _showSaveError() => showGainerConfirmation(
    context,
    'Die Einstellung konnte nicht gespeichert werden.',
    kind: GainerConfirmationKind.error,
  );

  Future<void> _openSettings() async {
    try {
      await widget.scheduler.platform.openSettings();
    } on Object {
      if (!mounted) return;
      await showGainerConfirmation(
        context,
        'Die iOS-Einstellungen konnten nicht geöffnet werden.',
        kind: GainerConfirmationKind.error,
      );
    }
  }

  void _toggleTime(ReminderKind kind) {
    GainerHaptics.selection();
    setState(() => _openTime = _openTime == kind ? null : kind);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) =>
        GainerScaffold(title: 'Erinnerungen', children: _content()),
  );

  List<Widget> _content() {
    if (_model.loadFailed) {
      return [
        GainerLoadError(
          message: 'Die Erinnerungen konnten nicht geladen werden.',
          onRetry: () => unawaited(_model.load()),
        ),
      ];
    }
    if (!_model.isLoaded) return const [];
    return [
      if (_model.isDenied) ...[
        GainerGroupedSection(
          children: [
            const GainerListRow(
              title: 'Mitteilungen sind für Gainer ausgeschaltet.',
              leadingIcon: CupertinoIcons.bell_slash,
            ),
            GainerListRow(
              key: const ValueKey('reminders-open-settings'),
              title: 'iOS-Einstellungen öffnen',
              isAction: true,
              onTap: () => unawaited(_openSettings()),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
      ],
      _section(ReminderKind.training, 'Training', _trainingSubtitle()),
      const SizedBox(height: GainerSpacing.l),
      _section(ReminderKind.checkIn, 'Check-in', 'Nur ohne Eintrag von heute'),
      const SizedBox(height: GainerSpacing.l),
      _section(
        ReminderKind.weekReview,
        'Wochenrückschau',
        'Montags',
        footer: 'Gilt nur für dieses iPhone.',
      ),
    ];
  }

  String _trainingSubtitle() => switch (_model.training) {
    ReminderTrainingAvailability.sequence => 'Nur mit festen Tagen oder Zyklus',
    ReminderTrainingAvailability.noSchedule => 'Lege zuerst einen Rhythmus an',
    _ => 'Nur an geplanten Trainingstagen',
  };

  Widget _section(
    ReminderKind kind,
    String title,
    String subtitle, {
    String? footer,
  }) => GainerGroupedSection(
    footer: footer,
    children: [
      _SwitchRow(
        key: ValueKey('reminder-${kind.id}'),
        title: title,
        subtitle: subtitle,
        value: _model.isOn(kind),
        onChanged: _model.isLocked(kind)
            ? null
            : (enabled) => unawaited(_setEnabled(kind, enabled)),
      ),
      if (_model.isOn(kind))
        _TimeRow(
          key: ValueKey('reminder-time-${kind.id}'),
          reminderTitle: title,
          minuteOfDay: _model.minuteOfDay(kind),
          open: _openTime == kind,
          onToggle: () => _toggleTime(kind),
          onChanged: (minute) => unawaited(_setMinute(kind, minute)),
        ),
    ],
  );
}

/// Titel, Untertitel und Schalter als ein VoiceOver-Element.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool value;

  /// Null sperrt den Schalter; [subtitle] nennt dann den Grund.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final control = GainerSwitch(value: value, onChanged: onChanged);
    final stacked =
        MediaQuery.textScalerOf(context).scale(17) >= 17 * _stackedTextScale;
    if (!stacked) {
      return GainerListRow(
        title: title,
        subtitle: subtitle,
        enabled: onChanged != null,
        trailing: control,
      );
    }
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerListRow(
            title: title,
            subtitle: subtitle,
            enabled: onChanged != null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              0,
              GainerSpacing.m,
              GainerSpacing.s,
            ),
            child: control,
          ),
        ],
      ),
    );
  }
}

/// Zeile „Uhrzeit“; die Auswahl klappt darunter auf wie bei `GainerDateRow`.
/// VoiceOver nennt zusätzlich die Erinnerung, zu der sie gehört.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.reminderTitle,
    required this.minuteOfDay,
    required this.open,
    required this.onToggle,
    required this.onChanged,
    super.key,
  });

  static const _title = 'Uhrzeit';

  final String reminderTitle;
  final int minuteOfDay;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<int> onChanged;

  String get _time =>
      '${(minuteOfDay ~/ 60).toString().padLeft(2, '0')}:'
      '${(minuteOfDay % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: open,
          label: '$_title für $reminderTitle, $_time',
          onTap: onToggle,
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: open
                ? BorderRadius.zero
                : const BorderRadius.vertical(
                    bottom: Radius.circular(GainerRadii.panel),
                  ),
            child: GainerListRow(
              title: _title,
              value: _time,
              expanded: open,
              onTap: onToggle,
            ),
          ),
        ),
        AnimatedSize(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GainerSpacing.s,
                    0,
                    GainerSpacing.s,
                    GainerSpacing.m,
                  ),
                  child: GainerTimeOfDayPicker(
                    minuteOfDay: minuteOfDay,
                    onChanged: onChanged,
                    onCompleted: onToggle,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
