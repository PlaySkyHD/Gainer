import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_haptics.dart';
import 'gainer_pressable.dart';
import 'gainer_selection.dart';
import 'gainer_toolbar_button.dart';

/// Deutsche Monatsnamen, Januar zuerst.
const gainerMonthNames = [
  'Januar',
  'Februar',
  'März',
  'April',
  'Mai',
  'Juni',
  'Juli',
  'August',
  'September',
  'Oktober',
  'November',
  'Dezember',
];

const _weekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _weekdayLong = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

/// Monatskalender zum Wählen eines Tages, im Stil der App statt Rädern.
/// Ein Tipp auf den Monatstitel springt zu Jahr und Monat, etwa für ein
/// Geburtsdatum. Tage außerhalb von [minimum] bis [maximum] sind gesperrt.
class GainerCalendar extends StatefulWidget {
  const GainerCalendar({
    required this.value,
    required this.onChanged,
    this.minimum,
    this.maximum,
    this.today,
    this.initialMonth,
    super.key,
  });

  /// Gewählter Tag; `null` zeigt keinen als gewählt.
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? minimum;
  final DateTime? maximum;

  /// Heutiger Tag für die Markierung; Standard ist die Geräteuhr.
  final DateTime? today;

  /// Angezeigter Monat ohne [value], etwa der Monat eines Vorschlags.
  final DateTime? initialMonth;

  @override
  State<GainerCalendar> createState() => _GainerCalendarState();
}

enum _CalendarView { days, years, months }

class _GainerCalendarState extends State<GainerCalendar> {
  static const _rowHeight = 46.0;

  late DateTime _month = _startMonth();
  _CalendarView _view = _CalendarView.days;
  ScrollController? _yearScroll;

  @override
  void dispose() {
    _yearScroll?.dispose();
    super.dispose();
  }

  DateTime get _today => _dayOf(widget.today ?? DateTime.now());
  DateTime? get _min => widget.minimum == null ? null : _dayOf(widget.minimum!);
  DateTime? get _max => widget.maximum == null ? null : _dayOf(widget.maximum!);

  DateTime _startMonth() {
    final anchor =
        widget.value ?? widget.initialMonth ?? widget.today ?? DateTime.now();
    var month = DateTime(anchor.year, anchor.month);
    if (_min case final min?
        when month.isBefore(DateTime(min.year, min.month))) {
      month = DateTime(min.year, min.month);
    }
    if (_max case final max?
        when month.isAfter(DateTime(max.year, max.month))) {
      month = DateTime(max.year, max.month);
    }
    return month;
  }

  bool _allowed(DateTime day) =>
      (_min == null || !day.isBefore(_min!)) &&
      (_max == null || !day.isAfter(_max!));

  bool _monthAllowed(int year, int month) {
    final first = DateTime(year, month);
    final last = DateTime(year, month + 1, 0);
    return (_min == null || !last.isBefore(_min!)) &&
        (_max == null || !first.isAfter(_max!));
  }

  bool get _canGoBack => _monthAllowed(_month.year, _month.month - 1);
  bool get _canGoForward => _monthAllowed(_month.year, _month.month + 1);

  /// Titel des Kalenders: öffnet die Jahr-/Monatsauswahl oder kehrt zum
  /// Monat zurück.
  void _toggleView({required bool expanded}) {
    GainerHaptics.selection();
    setState(() {
      if (expanded) {
        _view = _CalendarView.days;
        return;
      }
      _view = _CalendarView.years;
      _yearScroll?.dispose();
      _yearScroll = null;
    });
  }

  void _shiftMonth(int delta) {
    GainerHaptics.selection();
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  void _select(DateTime day) {
    GainerHaptics.selection();
    widget.onChanged(day);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Wie Apples Kalenderauswahl wächst das Raster nur begrenzt mit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.35,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(colors),
          const SizedBox(height: GainerSpacing.xs),
          SizedBox(
            height: _rowHeight * 6 + 28,
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeOut,
              child: switch (_view) {
                _CalendarView.days => KeyedSubtree(
                  key: const ValueKey('calendar-days'),
                  child: _days(colors),
                ),
                _CalendarView.years => KeyedSubtree(
                  key: const ValueKey('calendar-years'),
                  child: _years(colors),
                ),
                _CalendarView.months => KeyedSubtree(
                  key: const ValueKey('calendar-months'),
                  child: _months(colors),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(GainerColors colors) {
    final title = switch (_view) {
      _CalendarView.years => 'Jahr wählen',
      _CalendarView.months => '${_month.year}',
      _CalendarView.days =>
        '${gainerMonthNames[_month.month - 1]} ${_month.year}',
    };
    final expanded = _view != _CalendarView.days;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              button: true,
              label: expanded
                  ? 'Zurück zum Monat'
                  : 'Monat und Jahr wählen, $title',
              onTap: () => _toggleView(expanded: expanded),
              excludeSemantics: true,
              child: CupertinoButton(
                key: const ValueKey('gainer-calendar-title'),
                padding: const EdgeInsets.symmetric(
                  horizontal: GainerSpacing.xs,
                ),
                minimumSize: const Size(44, 44),
                onPressed: () => _toggleView(expanded: expanded),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GainerTypography.title.copyWith(
                          color: colors.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: GainerSpacing.xxs),
                    AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration:
                          (MediaQuery.maybeDisableAnimationsOf(context) ??
                              false)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: colors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_view == _CalendarView.days) ...[
          _arrow(
            icon: CupertinoIcons.chevron_left,
            label: 'Vorheriger Monat',
            onPressed: _canGoBack ? () => _shiftMonth(-1) : null,
          ),
          const SizedBox(width: GainerSpacing.xs),
          _arrow(
            icon: CupertinoIcons.chevron_right,
            label: 'Nächster Monat',
            onPressed: _canGoForward ? () => _shiftMonth(1) : null,
          ),
        ],
      ],
    );
  }

  /// Pfeile als Werkzeugtasten; gesperrt bleibt das Feld stehen.
  Widget _arrow({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) => GainerToolbarButton(
    icon: icon,
    semanticLabel: label,
    onPressed: onPressed,
  );

  Widget _days(GainerColors colors) {
    final first = _month;
    final leading = first.weekday - 1;
    final count = DateTime(first.year, first.month + 1, 0).day;
    final selected = widget.value == null ? null : _dayOf(widget.value!);
    return Column(
      children: [
        SizedBox(
          height: 28,
          child: Row(
            children: [
              for (final name in _weekdayShort)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: GainerTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var row = 0; row < 6; row++)
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final number = row * 7 + column - leading + 1;
                        if (number < 1 || number > count) {
                          return const SizedBox.shrink();
                        }
                        final day = DateTime(first.year, first.month, number);
                        return _DayCell(
                          key: ValueKey(
                            'gainer-calendar-day-${day.year}-${day.month}-${day.day}',
                          ),
                          day: day,
                          selected: day == selected,
                          today: day == _today,
                          enabled: _allowed(day),
                          onTap: () => _select(day),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _years(GainerColors colors) {
    final selectedYear = _month.year;
    final from = _min?.year ?? math.min(selectedYear, _today.year) - 100;
    final to = _max?.year ?? math.max(selectedYear, _today.year) + 20;
    final years = [for (var year = from; year <= to; year++) year];
    final index = years.indexOf(selectedYear);
    final controller = _yearScroll ??= ScrollController(
      initialScrollOffset: math.max(0, (index ~/ 4 - 2) * 52.0),
    );
    return GridView.builder(
      controller: controller,
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 52,
      ),
      itemCount: years.length,
      itemBuilder: (context, i) {
        final year = years[i];
        return _ChoiceCell(
          key: ValueKey('gainer-calendar-year-$year'),
          label: '$year',
          selected: year == selectedYear,
          enabled: true,
          onTap: () {
            GainerHaptics.selection();
            setState(() {
              _month = DateTime(year, _month.month);
              _view = _CalendarView.months;
            });
          },
        );
      },
    );
  }

  Widget _months(GainerColors colors) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: GainerSpacing.xs),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 64,
      ),
      itemCount: 12,
      itemBuilder: (context, i) {
        final month = i + 1;
        return _ChoiceCell(
          key: ValueKey('gainer-calendar-month-$month'),
          label: gainerMonthNames[i],
          selected: month == _month.month,
          enabled: _monthAllowed(_month.year, month),
          onTap: () {
            GainerHaptics.selection();
            setState(() {
              _month = DateTime(_month.year, month);
              _view = _CalendarView.days;
            });
          },
        );
      },
    );
  }
}

/// Ein Tag im Raster (R5 D.7): quadratisch 40 × 40 mit Radius 8. Ein
/// gewählter Tag ist eine Auswahlform (Fläche `selectionFill`, 1,5-pt-Rahmen
/// `selectionFrame`). Heute steht in Textfarbe 600 mit einem Strich 12 × 2
/// darunter, auch wenn er gewählt ist; keine Umkehrung mehr.
class _DayCell extends StatefulWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.today,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final DateTime day;
  final bool selected;
  final bool today;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_DayCell> createState() => _DayCellState();
}

/// Strich unter der Zahl von heute.
const Size _todayMark = Size(12, 2);

/// Abstand des Strichs vom unteren Rand der Zelle.
const double _todayMarkBottom = 5;

const BorderRadius _cellRadius = BorderRadius.all(
  Radius.circular(GainerRadii.chip),
);

/// Schrift einer Zelle: gesperrt blass, sonst in Textfarbe.
Color _cellForeground(GainerColors colors, {required bool enabled}) =>
    enabled ? colors.primaryText : colors.disabledText;

class _DayCellState extends State<_DayCell> {
  var _pressed = false;

  /// Gewählt die Auswahlfläche, gedrückt die gedrückte Zeile, sonst keine.
  Color _fill(GainerColors colors) {
    if (widget.selected) return colors.selectionFill;
    return _pressed
        ? colors.highlight
        : colors.selectionFill.withValues(alpha: 0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final day = widget.day;
    final today = widget.today;
    final selected = widget.selected;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final label =
        '${_weekdayLong[day.weekday - 1]}, ${day.day}. '
        '${gainerMonthNames[day.month - 1]} ${day.year}'
        '${today ? ', heute' : ''}';
    final number = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${day.day}',
        style: GainerTypography.body.copyWith(
          fontSize: 19,
          fontWeight: selected || today ? FontWeight.w600 : FontWeight.w400,
          color: _cellForeground(colors, enabled: widget.enabled),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: widget.enabled,
      label: label,
      excludeSemantics: true,
      onTap: widget.enabled ? widget.onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: widget.enabled
            ? (_) => setState(() => _pressed = false)
            : null,
        onTap: widget.enabled ? widget.onTap : null,
        child: Center(
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _fill(colors),
              borderRadius: _cellRadius,
            ),
            foregroundDecoration: GainerSelection.frame(
              colors,
              selected: selected,
              radius: _cellRadius,
            ),
            child: today ? _withTodayMark(colors, number) : number,
          ),
        ),
      ),
    );
  }

  /// Der Stapel füllt die ganze Zelle, damit [_todayMarkBottom] vom
  /// Zellenrand misst und der Strich unter der Zahl steht.
  Widget _withTodayMark(GainerColors colors, Widget number) => Stack(
    alignment: Alignment.center,
    fit: StackFit.expand,
    children: [
      Center(child: number),
      Positioned(
        bottom: _todayMarkBottom,
        child: Container(
          key: const ValueKey('gainer-calendar-today-mark'),
          width: _todayMark.width,
          height: _todayMark.height,
          color: colors.primaryText,
        ),
      ),
    ],
  );
}

const BorderRadius _choiceRadius = BorderRadius.all(
  Radius.circular(GainerRadii.field),
);

/// Auswahlfeld für Jahr oder Monat.
class _ChoiceCell extends StatelessWidget {
  const _ChoiceCell({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  /// Fläche beim Druckanteil [pressed]: Die gewählte Auswahlfläche geht
  /// zum Druckschatten, eine freie bekommt ihn als Fläche. Ohne Druck hat
  /// eine freie keine Fläche, auch nicht deaktiviert.
  Color? _fill(GainerColors colors, double pressed) {
    if (selected) {
      return GainerPressFeedback.pressedFill(
        colors.selectionFill,
        colors.pressShade,
        pressed,
      );
    }
    return pressed > 0
        ? GainerPressFeedback.pressedOverlay(colors.pressShade, pressed)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.all(GainerSpacing.xxs),
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        onTap: enabled ? onTap : null,
        excludeSemantics: true,
        // Druck wie bei Tasten (Spec 6.1): Die gewählte Fläche geht zum
        // Druckschatten, eine freie bekommt ihn als Fläche.
        child: GainerKeyPress(
          enabled: enabled,
          builder: (context, pressed, child) => Transform.translate(
            offset: GainerPressFeedback.pressedOffset(context, pressed),
            // Gewählt als Auswahlform: der Rahmen liegt innen über der
            // Fläche, die Taste behält ihre Größe.
            child: Container(
              decoration: BoxDecoration(
                color: _fill(colors, pressed),
                borderRadius: _choiceRadius,
              ),
              foregroundDecoration: GainerSelection.frame(
                colors,
                selected: selected,
                radius: _choiceRadius,
              ),
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                pressedOpacity: null,
                borderRadius: _choiceRadius,
                onPressed: enabled ? onTap : null,
                child: child!,
              ),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: GainerTypography.body.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: _cellForeground(colors, enabled: enabled),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
