import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

/// Tag des Check-ins als Chips (Spec 9.2): „Heute“ · „Gestern“ · „Anderer
/// Tag“. Der gewählte Chip ist eine Umkehrung mit Häkchen. „Anderer Tag“
/// klappt den Kalender darunter auf (220 ms); ein Tag übernimmt und klappt
/// zu, der Chip zeigt dann das Datum („Mo., 30. Nov.“). Zukünftige Tage
/// sind gesperrt.
class CheckInDateChips extends StatefulWidget {
  const CheckInDateChips({
    required this.value,
    required this.today,
    required this.onChanged,
    super.key,
  });

  /// Gewählter Tag.
  final DateTime value;

  /// Heutiger Tag (lokal).
  final DateTime today;

  /// `null` sperrt die Auswahl, etwa während des Sicherns.
  final ValueChanged<DateTime>? onChanged;

  /// Dauer des Aufklappens.
  static const expand = Duration(milliseconds: 220);

  @override
  State<CheckInDateChips> createState() => _CheckInDateChipsState();
}

class _CheckInDateChipsState extends State<CheckInDateChips> {
  bool _open = false;

  DateTime get _today => _dayOf(widget.today);

  void _pick(DateTime day) {
    final picked = _dayOf(day);
    setState(() => _open = false);
    if (picked != _dayOf(widget.value)) widget.onChanged?.call(picked);
  }

  void _toggle() {
    GainerHaptics.selection();
    setState(() => _open = !_open);
  }

  void _choose(DateTime day) {
    GainerHaptics.selection();
    _pick(day);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onChanged != null;
    final today = _today;
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final value = _dayOf(widget.value);
    final other = value != today && value != yesterday;
    final open = _open && enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: GainerSpacing.xs,
          children: [
            GainerChoiceChip(
              key: const ValueKey('body-checkin-date-today'),
              label: 'Heute',
              selected: value == today,
              expand: false,
              onTap: enabled ? () => _choose(today) : null,
            ),
            GainerChoiceChip(
              key: const ValueKey('body-checkin-date-yesterday'),
              label: 'Gestern',
              selected: value == yesterday,
              expand: false,
              onTap: enabled ? () => _choose(yesterday) : null,
            ),
            Semantics(
              expanded: enabled ? open : null,
              child: GainerChoiceChip(
                key: const ValueKey('body-checkin-date'),
                label: other
                    ? formatGermanWeekdayDate(value, today: today)
                    : 'Anderer Tag',
                leadingIcon: CupertinoIcons.calendar,
                selected: other,
                expand: false,
                onTap: enabled ? _toggle : null,
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: reduceMotion ? Duration.zero : CheckInDateChips.expand,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              // Im Panel, damit der Kalender als Teil der Datumswahl liest
              // und nicht als eigener Abschnitt des Sheets.
              ? Padding(
                  padding: const EdgeInsets.only(top: GainerSpacing.xs),
                  child: GainerCard(
                    padding: const EdgeInsets.fromLTRB(
                      GainerSpacing.xs,
                      GainerSpacing.xs,
                      GainerSpacing.xs,
                      GainerSpacing.s,
                    ),
                    child: GainerCalendar(
                      key: const ValueKey('body-checkin-calendar'),
                      value: value,
                      today: today,
                      maximum: today,
                      onChanged: _pick,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);
