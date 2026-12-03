import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_calendar.dart';
import 'gainer_choice_chip.dart';
import 'gainer_haptics.dart';
import 'gainer_list_row.dart';
import 'gainer_pill_button.dart';
import 'gainer_sheet.dart';
import 'gainer_time_picker.dart';

/// Art der Auswahl: nur Tag, nur Uhrzeit oder beides.
enum GainerDateMode { date, time, dateAndTime }

/// Schnellwahl über dem Kalender, etwa „Heute“ oder „In 8 Wochen“.
typedef GainerDateShortcut = ({String label, DateTime value});

/// Standard-Schnellwahl: heute und gestern, soweit erlaubt.
List<GainerDateShortcut> gainerDefaultShortcuts({
  DateTime? minimum,
  DateTime? maximum,
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final day = DateTime(now.year, now.month, now.day);
  bool allowed(DateTime value) =>
      (minimum == null ||
          !value.isBefore(
            DateTime(minimum.year, minimum.month, minimum.day),
          )) &&
      (maximum == null ||
          !value.isAfter(DateTime(maximum.year, maximum.month, maximum.day)));
  final yesterday = day.subtract(const Duration(days: 1));
  return [
    if (allowed(day)) (label: 'Heute', value: day),
    if (allowed(yesterday)) (label: 'Gestern', value: yesterday),
  ];
}

DateTime _withTime(DateTime day, DateTime time) =>
    DateTime(day.year, day.month, day.day, time.hour, time.minute);

int _minuteOfDay(DateTime value) => value.hour * 60 + value.minute;

DateTime _atMinute(DateTime day, int minuteOfDay) =>
    DateTime(day.year, day.month, day.day, minuteOfDay ~/ 60, minuteOfDay % 60);

/// Öffnet eine Auswahl im Sheet, für Stellen ohne Formular (etwa ein Tag im
/// Ernährungstagebuch). In Formularen klappt [GainerDateRow] die Auswahl
/// direkt auf. Ein Tag übernimmt sofort; Uhrzeiten bestätigt „Fertig“.
/// Liefert den Wert oder `null` bei Abbruch.
Future<DateTime?> showGainerDatePicker({
  required BuildContext context,
  required String title,
  required DateTime initial,
  GainerDateMode mode = GainerDateMode.date,
  DateTime? minimum,
  DateTime? maximum,
  List<GainerDateShortcut>? shortcuts,
}) {
  return showGainerSheet<DateTime>(
    context: context,
    builder: (sheetContext) => _DatePickerSheet(
      title: title,
      initial: initial,
      mode: mode,
      minimum: minimum,
      maximum: maximum,
      shortcuts:
          shortcuts ??
          gainerDefaultShortcuts(minimum: minimum, maximum: maximum),
    ),
  );
}

class _DatePickerSheet extends StatefulWidget {
  const _DatePickerSheet({
    required this.title,
    required this.initial,
    required this.mode,
    required this.minimum,
    required this.maximum,
    required this.shortcuts,
  });

  final String title;
  final DateTime initial;
  final GainerDateMode mode;
  final DateTime? minimum;
  final DateTime? maximum;
  final List<GainerDateShortcut> shortcuts;

  @override
  State<_DatePickerSheet> createState() => _DatePickerSheetState();
}

class _DatePickerSheetState extends State<_DatePickerSheet> {
  late DateTime _value = widget.initial;

  void _pickDay(DateTime day) {
    if (widget.mode == GainerDateMode.date) {
      Navigator.of(context).pop(_withTime(day, widget.initial));
      return;
    }
    setState(() => _value = _withTime(day, _value));
  }

  @override
  Widget build(BuildContext context) {
    final needsConfirm = widget.mode != GainerDateMode.date;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: widget.title,
            trailing: needsConfirm
                ? GainerPillButton(
                    label: 'Fertig',
                    compact: true,
                    onPressed: () => Navigator.of(context).pop(_value),
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            child: switch (widget.mode) {
              GainerDateMode.time => GainerTimeOfDayPicker(
                minuteOfDay: _minuteOfDay(_value),
                onChanged: (minutes) =>
                    setState(() => _value = _atMinute(_value, minutes)),
              ),
              _ => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.shortcuts.isNotEmpty) ...[
                    GainerDateShortcuts(
                      shortcuts: widget.shortcuts,
                      selected: _value,
                      onSelected: _pickDay,
                    ),
                    const SizedBox(height: GainerSpacing.s),
                  ],
                  GainerCalendar(
                    value: _value,
                    minimum: widget.minimum,
                    maximum: widget.maximum,
                    onChanged: _pickDay,
                  ),
                  if (widget.mode == GainerDateMode.dateAndTime) ...[
                    const SizedBox(height: GainerSpacing.m),
                    GainerTimeOfDayPicker(
                      minuteOfDay: _minuteOfDay(_value),
                      onChanged: (minutes) =>
                          setState(() => _value = _atMinute(_value, minutes)),
                    ),
                  ],
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// Reihe von Schnellwahl-Chips über einem Kalender.
class GainerDateShortcuts extends StatelessWidget {
  const GainerDateShortcuts({
    required this.shortcuts,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<GainerDateShortcut> shortcuts;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    // Drei Vorschläge wie „In 8 / 12 / 16 Wochen“ stehen in gleich breiten
    // Spalten, statt 2 + 1 umzubrechen; bei großer Schrift verkleinert der
    // Chip seine Beschriftung.
    if (shortcuts.length == 3) return _equalColumns();
    return Wrap(
      spacing: GainerSpacing.xs,
      runSpacing: GainerSpacing.xs,
      children: [
        for (final shortcut in shortcuts) _chip(shortcut, expand: false),
      ],
    );
  }

  Widget _chip(GainerDateShortcut shortcut, {required bool expand}) {
    final current = selected;
    return GainerChoiceChip(
      key: ValueKey('gainer-date-shortcut-${shortcut.label}'),
      label: shortcut.label,
      expand: expand,
      selected:
          current != null &&
          current.year == shortcut.value.year &&
          current.month == shortcut.value.month &&
          current.day == shortcut.value.day,
      onTap: () {
        GainerHaptics.selection();
        onSelected(shortcut.value);
      },
    );
  }

  /// Drei gleich breite Spalten in derselben Schriftgröße.
  Widget _equalColumns() => LayoutBuilder(
    builder: (context, constraints) {
      final row = _row();
      if (!constraints.maxWidth.isFinite) return row;
      // Alle drei in derselben Größe: Passt die längste Beschriftung nicht
      // mit etwas Luft in ihre Spalte, verkleinern sich alle gleich.
      final scaler = MediaQuery.textScalerOf(context);
      // Spalte abzüglich Chip-Rand, Innenabstand und Häkchen.
      final column =
          (constraints.maxWidth - 2 * GainerSpacing.xs) / 3 -
          6 -
          2 * gainerChoiceChipPadding -
          gainerChoiceChipLeadingExtent(context);
      final widest = _widestLabel(context, scaler);
      if (widest <= column || column <= 0) return row;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scaler.scale(1) * column / widest),
        ),
        child: row,
      );
    },
  );

  Widget _row() => Row(
    children: [
      for (final (index, shortcut) in shortcuts.indexed) ...[
        if (index > 0) const SizedBox(width: GainerSpacing.xs),
        Expanded(child: _chip(shortcut, expand: true)),
      ],
    ],
  );

  /// Breite der längsten Beschriftung in [scaler].
  double _widestLabel(BuildContext context, TextScaler scaler) {
    var widest = 0.0;
    for (final shortcut in shortcuts) {
      final painter = TextPainter(
        text: TextSpan(
          text: shortcut.label,
          style: GainerTypography.buttonCompact,
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest;
  }
}

/// Zeile mit Datum oder Uhrzeit rechts. Antippen klappt Kalender bzw.
/// Uhrzeit direkt darunter auf, ohne zweites Sheet. Ein gewählter Tag klappt
/// wieder zu; Uhrzeiten gelten sofort, erneutes Antippen schließt.
class GainerDateRow extends StatefulWidget {
  const GainerDateRow({
    required this.title,
    required this.value,
    required this.format,
    required this.onChanged,
    this.mode = GainerDateMode.date,
    this.minimum,
    this.maximum,
    this.shortcuts,
    this.minuteStep = 5,
    this.placeholder = 'Optional',
    this.anchor,
    super.key,
  });

  final String title;

  /// Aktueller Wert; `null` zeigt [placeholder], die Auswahl öffnet dann
  /// bei [anchor] und übernimmt erst den angetippten Wert.
  final DateTime? value;
  final String Function(DateTime value) format;
  final ValueChanged<DateTime>? onChanged;
  final GainerDateMode mode;
  final DateTime? minimum;
  final DateTime? maximum;

  /// Schnellwahl über dem Kalender; Standard: heute und gestern.
  final List<GainerDateShortcut>? shortcuts;

  /// Schrittweite von Minus/Plus bei Uhrzeiten.
  final int minuteStep;

  /// Text ohne Wert, etwa „Optional“ oder „Eintragen“.
  final String placeholder;

  /// Startpunkt der Auswahl ohne Wert; Standard ist jetzt.
  final DateTime? anchor;

  @override
  State<GainerDateRow> createState() => _GainerDateRowState();
}

class _GainerDateRowState extends State<GainerDateRow> {
  DateTime get _base => widget.value ?? widget.anchor ?? DateTime.now();

  /// Immer nur eine aufgeklappte Auswahl: Öffnen schließt die vorige.
  static _GainerDateRowState? _current;

  final _pickerKey = GlobalKey();
  var _open = false;

  void _toggle() {
    GainerHaptics.selection();
    final opening = !_open;
    if (opening) {
      final previous = _current;
      if (previous != null && previous != this && previous.mounted) {
        previous._close();
      }
      _current = this;
    } else if (_current == this) {
      _current = null;
    }
    setState(() => _open = opening);
    if (opening) {
      // Die Auswahl kann unter dem Rand aufgehen; nach dem Aufklappen
      // vollständig ins Bild holen.
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      Future<void>.delayed(const Duration(milliseconds: 240), () {
        final target = _pickerKey.currentContext;
        if (!mounted || target == null || !target.mounted) return;
        Scrollable.ensureVisible(
          target,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    }
  }

  void _close() {
    if (_open) setState(() => _open = false);
  }

  @override
  void dispose() {
    if (_current == this) _current = null;
    super.dispose();
  }

  void _pickDay(DateTime day) {
    widget.onChanged?.call(_withTime(day, _base));
    if (widget.mode == GainerDateMode.date) {
      setState(() => _open = false);
      if (_current == this) _current = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onChanged != null;
    final open = _open && enabled;
    final suggestion =
        widget.value == null && open && widget.mode == GainerDateMode.time;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerListRow(
          title: widget.title,
          // Offen ohne Wert zeigt die Zeile den Vorschlag als solchen.
          value: suggestion
              ? 'Vorschlag ${widget.format(_base)}'
              : switch (widget.value) {
                  final value? => widget.format(value),
                  null => widget.placeholder,
                },
          // Offen steht der Wert in Textfarbe 600 und der Chevron dreht
          // sich; ein Vorschlag bleibt Platzhalter.
          valueColor: suggestion ? colors.placeholderText : null,
          expanded: enabled ? open : null,
          onTap: enabled ? _toggle : null,
        ),
        AnimatedSize(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  key: _pickerKey,
                  padding: const EdgeInsets.fromLTRB(
                    GainerSpacing.s,
                    0,
                    GainerSpacing.s,
                    GainerSpacing.m,
                  ),
                  child: _picker(),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _picker() {
    final shortcuts =
        widget.shortcuts ??
        gainerDefaultShortcuts(
          minimum: widget.minimum,
          maximum: widget.maximum,
        );
    final time = GainerTimeOfDayPicker(
      minuteOfDay: _minuteOfDay(_base),
      minuteStep: widget.minuteStep,
      suggestion: widget.value == null,
      onCompleted: () {
        if (mounted && _open) setState(() => _open = false);
        if (_current == this) _current = null;
      },
      onChanged: (minutes) => widget.onChanged?.call(_atMinute(_base, minutes)),
    );
    if (widget.mode == GainerDateMode.time) return time;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shortcuts.isNotEmpty) ...[
          GainerDateShortcuts(
            shortcuts: shortcuts,
            selected: widget.value,
            onSelected: _pickDay,
          ),
          const SizedBox(height: GainerSpacing.xs),
        ],
        GainerCalendar(
          value: widget.value,
          initialMonth: widget.anchor,
          minimum: widget.minimum,
          maximum: widget.maximum,
          onChanged: _pickDay,
        ),
        if (widget.mode == GainerDateMode.dateAndTime) ...[
          const SizedBox(height: GainerSpacing.m),
          time,
        ],
      ],
    );
  }
}
