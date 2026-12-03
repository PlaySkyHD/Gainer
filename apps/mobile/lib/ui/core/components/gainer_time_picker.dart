import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_choice_chip.dart';
import 'gainer_haptics.dart';
import 'gainer_pill_button.dart';
import 'gainer_pressable.dart';
import 'gainer_segmented_control.dart';
import 'gainer_selection.dart';

// Bisher lag der Chip hier; Dateien, die nur diese Datei importieren,
// finden ihn weiter.
export 'gainer_choice_chip.dart' show GainerChoiceChip;

String _two(int value) => value.toString().padLeft(2, '0');

/// Uhrzeit im 24-Stunden-Format ohne Räder: große Anzeige, darunter ein
/// Raster für Stunden und danach für Minuten. Minus und Plus verschieben um
/// [minuteStep] Minuten.
class GainerTimeOfDayPicker extends StatefulWidget {
  const GainerTimeOfDayPicker({
    required this.minuteOfDay,
    required this.onChanged,
    this.minuteStep = 1,
    this.suggestion = false,
    this.onCompleted,
    super.key,
  });

  /// Minuten seit Mitternacht, 0 bis 1439.
  final int minuteOfDay;
  final ValueChanged<int> onChanged;
  final int minuteStep;

  /// true: [minuteOfDay] ist nur ein Vorschlag; die Anzeige ist blass, und
  /// „23:00 übernehmen“ setzt ihn mit einem Tipp, bis eine Stunde oder
  /// Minute gewählt ist.
  final bool suggestion;

  /// Nach der Wahl einer Minute: Stunde und Minute stehen fest, etwa um die
  /// Auswahl zuzuklappen.
  final VoidCallback? onCompleted;

  @override
  State<GainerTimeOfDayPicker> createState() => _GainerTimeOfDayPickerState();
}

class _GainerTimeOfDayPickerState extends State<GainerTimeOfDayPicker> {
  var _editingHour = true;

  /// Teil der großen Anzeige, auf dem gerade ein Finger liegt.
  Key? _pressedSegment;

  void _press(Key? segment) => setState(() => _pressedSegment = segment);

  int get _hour => widget.minuteOfDay ~/ 60;
  int get _minute => widget.minuteOfDay % 60;

  void _set(int hour, int minute) {
    GainerHaptics.selection();
    widget.onChanged((hour % 24) * 60 + minute % 60);
  }

  void _shift(int minutes) {
    final next = (widget.minuteOfDay + minutes) % 1440;
    widget.onChanged(next < 0 ? next + 1440 : next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GainerStepperButton(
                  icon: CupertinoIcons.minus,
                  text: '−${widget.minuteStep}',
                  unit: 'min',
                  semanticLabel: '${widget.minuteStep} Minuten früher',
                  onStep: () => _shift(-widget.minuteStep),
                ),
                const SizedBox(width: GainerSpacing.s),
                _segment(
                  colors,
                  key: const ValueKey('gainer-time-hour'),
                  text: _two(_hour),
                  label: 'Stunde ${_two(_hour)}',
                  active: _editingHour,
                  onTap: () => setState(() => _editingHour = true),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: GainerSpacing.xxs,
                  ),
                  child: Text(
                    ':',
                    style: GainerTypography.readoutXL.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ),
                _segment(
                  colors,
                  key: const ValueKey('gainer-time-minute'),
                  text: _two(_minute),
                  label: 'Minute ${_two(_minute)}',
                  active: !_editingHour,
                  onTap: () => setState(() => _editingHour = false),
                ),
                const SizedBox(width: GainerSpacing.s),
                GainerStepperButton(
                  icon: CupertinoIcons.plus,
                  text: '+${widget.minuteStep}',
                  unit: 'min',
                  semanticLabel: '${widget.minuteStep} Minuten später',
                  onStep: () => _shift(widget.minuteStep),
                ),
              ],
            ),
          ),
          // Ein Vorschlag lässt sich unverändert übernehmen, statt ihn über
          // Stunde und Minute nachzutippen.
          if (widget.suggestion)
            Padding(
              padding: const EdgeInsets.only(top: GainerSpacing.xs),
              child: Center(
                child: GainerPillButton(
                  key: const ValueKey('gainer-time-accept'),
                  label: '${_two(_hour)}:${_two(_minute)} übernehmen',
                  variant: GainerPillVariant.tonal,
                  compact: true,
                  onPressed: () {
                    GainerHaptics.selection();
                    widget.onChanged(widget.minuteOfDay);
                    widget.onCompleted?.call();
                  },
                ),
              ),
            ),
          const SizedBox(height: GainerSpacing.s),
          // Sichtbar, was gerade gewählt wird; Antippen wechselt.
          GainerSegmentedControl<bool>(
            key: const ValueKey('gainer-time-part'),
            options: const {true: 'Stunde', false: 'Minute'},
            value: _editingHour,
            onChanged: (hour) => setState(() => _editingHour = hour),
          ),
          const SizedBox(height: GainerSpacing.xs),
          if (_editingHour)
            _grid(
              colors,
              count: 24,
              columns: 6,
              label: (i) => _two(i),
              selected: (i) => i == _hour,
              keyPrefix: 'gainer-time-hour',
              onTap: (i) {
                _set(i, _minute);
                setState(() => _editingHour = false);
              },
            )
          else
            _grid(
              colors,
              count: 12,
              columns: 6,
              label: (i) => _two(i * 5),
              selected: (i) => i * 5 == _minute,
              keyPrefix: 'gainer-time-minute',
              onTap: (i) {
                _set(_hour, i * 5);
                widget.onCompleted?.call();
              },
            ),
        ],
      ),
    );
  }

  /// Ziffern der großen Anzeige: ein Vorschlag blass, sonst in Textfarbe.
  Color _segmentText(GainerColors colors) =>
      widget.suggestion ? colors.placeholderText : colors.primaryText;

  /// Rahmen der großen Anzeige: gewählt `selectionFrame`, als blasser
  /// Vorschlag Textfarbe, sonst durchsichtig.
  Color _segmentFrame(GainerColors colors, {required bool active}) {
    if (!active) return colors.selectionFrame.withValues(alpha: 0);
    return widget.suggestion ? colors.primaryText : colors.selectionFrame;
  }

  /// Stunde oder Minute der großen Anzeige in Geist Mono (`readoutXL`). Der
  /// gewählte Teil ist eine Auswahlform (R5 D.7); ein blasser Vorschlag
  /// zeigt ihn auf dem Feld mit 1,5-pt-Rahmen in Textfarbe. Beim Aufsetzen
  /// liegt der Druckschatten auf der Fläche, gewechselt wird erst beim
  /// Loslassen.
  Widget _segment(
    GainerColors colors, {
    required Key key,
    required String text,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final chosen = active && !widget.suggestion;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final pressed = GainerPressFeedback.pressedOverlay(
      colors.pressShade,
      _pressedSegment == key ? 1 : 0,
    );
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(key),
        onTapCancel: () => _press(null),
        onTapUp: (_) => _press(null),
        onTap: () {
          GainerHaptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.s,
            vertical: GainerSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              pressed,
              chosen ? colors.selectionFill : colors.elevatedSurface,
            ),
            border: Border.all(
              color: _segmentFrame(colors, active: active),
              width: GainerSelection.frameWidth,
            ),
            borderRadius: BorderRadius.circular(GainerRadii.chip),
          ),
          child: Text(
            text,
            style: GainerTypography.readoutXL.copyWith(
              color: _segmentText(colors),
            ),
          ),
        ),
      ),
    );
  }

  Widget _grid(
    GainerColors colors, {
    required int count,
    required int columns,
    required String Function(int index) label,
    required bool Function(int index) selected,
    required String keyPrefix,
    required ValueChanged<int> onTap,
  }) {
    final rows = (count / columns).ceil();
    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Row(
            children: [
              for (var column = 0; column < columns; column++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final index = row * columns + column;
                      if (index >= count) return const SizedBox.shrink();
                      return _GridCell(
                        key: ValueKey('$keyPrefix-${label(index)}'),
                        label: label(index),
                        selected: selected(index),
                        onTap: () => onTap(index),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Stunde oder Minute im Raster: Feld mit Radius 8, gewählt als
/// Auswahlform (R5 D.7).
/// Ohne Häkchen, weil sechs Spalten auf 320 pt dafür keinen Platz lassen;
/// die Ziffern stehen unter 17 pt in Geist 600 mit fester Breite.
class _GridCell extends StatelessWidget {
  const _GridCell({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        // Druck wie bei Tasten (Spec 6.1); der Druckschatten liegt
        // zwischen Fläche und Ziffer, die Auswahl blendet weiter über.
        child: GainerKeyPress(
          enabled: true,
          builder: (context, pressed, _) => CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(GainerSizes.minHit),
            pressedOpacity: null,
            onPressed: onTap,
            child: Transform.translate(
              offset: GainerPressFeedback.pressedOffset(context, pressed),
              child: AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                width: double.infinity,
                height: GainerSizes.chip,
                decoration: BoxDecoration(
                  color: selected
                      ? colors.selectionFill
                      : colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(GainerRadii.chip),
                ),
                foregroundDecoration: GainerSelection.frame(
                  colors,
                  selected: selected,
                  radius: BorderRadius.circular(GainerRadii.chip),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GainerPressFeedback.pressedOverlay(
                      colors.pressShade,
                      pressed,
                    ),
                    borderRadius: BorderRadius.circular(GainerRadii.chip),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: GainerTypography.buttonCompact.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.primaryText,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dauer in Minuten und Sekunden mit Minus/Plus und Vorschlägen, etwa für
/// Pausen oder Intervall-Phasen. Der Wert folgt der Uhr-Regel „m:ss“ ohne
/// führende Null („3:00“); eine Einheit darunter steht nur mit [caption].
/// Vorschläge stehen in gleich breiten Spalten mit gleich großer Schrift.
class GainerDurationPicker extends StatelessWidget {
  const GainerDurationPicker({
    required this.value,
    required this.onChanged,
    this.step = const Duration(seconds: 15),
    this.minimum = Duration.zero,
    this.maximum = const Duration(minutes: 59, seconds: 59),
    this.presets = const [],
    this.presetColumns,
    this.caption,
    super.key,
  });

  final Duration value;
  final ValueChanged<Duration> onChanged;
  final Duration step;
  final Duration minimum;
  final Duration maximum;
  final List<Duration> presets;

  /// Spalten der Vorschläge. Ohne Wert: bis vier in einer Reihe, sonst drei
  /// je Reihe (sechs als 3 + 3, acht als 4 + 4), damit kein Chip allein in
  /// einer Reihe steht.
  final int? presetColumns;

  /// Klein unter dem Wert, etwa „Minuten“, wo „3:00“ sonst mehrdeutig wäre.
  /// Ohne Wert steht nur die Zahl da.
  final String? caption;

  static String format(Duration value) =>
      '${value.inMinutes}:${_two(value.inSeconds % 60)}';

  int get _columns {
    if (presetColumns case final columns? when columns > 0) return columns;
    final count = presets.length;
    if (count <= 4) return count;
    if (count % 3 == 0) return 3;
    if (count % 4 == 0) return 4;
    return 3;
  }

  void _shift(int direction) {
    var clamped = value + step * direction;
    if (clamped < minimum) {
      clamped = minimum;
    } else if (clamped > maximum) {
      clamped = maximum;
    }
    if (clamped != value) onChanged(clamped);
  }

  /// Schrittweite für VoiceOver, etwa „15 Sekunden“ oder „1 Minute“.
  String get _stepLabel {
    if (step.inSeconds % 60 != 0) return '${step.inSeconds} Sekunden';
    final minutes = step.inMinutes;
    return '$minutes Minute${minutes == 1 ? '' : 'n'}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stepLabel = _stepLabel;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GainerStepperButton(
                icon: CupertinoIcons.minus,
                semanticLabel: '$stepLabel weniger',
                onStep: value > minimum ? () => _shift(-1) : null,
              ),
              // Luft zu den Steppern: Bei großer Schrift schrumpft die Zahl,
              // statt an die Kreise zu stoßen.
              const SizedBox(width: GainerSpacing.xs),
              Expanded(
                child: Semantics(
                  label: 'Dauer ${_spoken(value)}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          format(value),
                          key: const ValueKey('gainer-duration-value'),
                          // Geist Mono springt beim Zählen nicht.
                          style: GainerTypography.readoutXL.copyWith(
                            fontSize: 52,
                            color: colors.primaryText,
                          ),
                        ),
                      ),
                      if (caption case final text?)
                        Text(
                          text,
                          style: GainerTypography.label.copyWith(
                            color: colors.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: GainerSpacing.xs),
              GainerStepperButton(
                icon: CupertinoIcons.plus,
                semanticLabel: '$stepLabel mehr',
                onStep: value < maximum ? () => _shift(1) : null,
              ),
            ],
          ),
          if (presets.isNotEmpty) ...[
            const SizedBox(height: GainerSpacing.m),
            _PresetGrid(
              presets: presets,
              columns: _columns,
              value: value,
              onChanged: onChanged,
            ),
          ],
        ],
      ),
    );
  }

  /// Für VoiceOver ausgeschrieben, etwa „3 Minuten 30 Sekunden“.
  static String _spoken(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    final parts = [
      if (minutes > 0) '$minutes ${minutes == 1 ? 'Minute' : 'Minuten'}',
      if (seconds > 0 || minutes == 0)
        '$seconds ${seconds == 1 ? 'Sekunde' : 'Sekunden'}',
    ];
    return parts.join(' ');
  }
}

/// Vorschläge einer Dauerwahl in gleich breiten Spalten. Passt die längste
/// Beschriftung nicht in ihre Spalte, verkleinern sich alle gleich; „10:00“
/// steht so nie kleiner als „1:00“. (Die Datums-Schnellwahl bricht dagegen
/// seit Council R4 in Zeilen um.)
class _PresetGrid extends StatelessWidget {
  const _PresetGrid({
    required this.presets,
    required this.columns,
    required this.value,
    required this.onChanged,
  });

  final List<Duration> presets;
  final int columns;
  final Duration value;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context) {
    final grid = _grid();
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.maxWidth.isFinite) return grid;
        final scaler = MediaQuery.textScalerOf(context);
        // Spaltenbreite abzüglich Chip-Rand (3 pt je Seite), Innenabstand
        // und Häkchen: Gewählt trägt jeder Chip eines, die Schrift bleibt
        // trotzdem in allen gleich groß.
        final cell =
            (constraints.maxWidth - (columns - 1) * GainerSpacing.xs) /
                columns -
            6 -
            2 * gainerChoiceChipPadding -
            gainerChoiceChipLeadingExtent(context);
        final widest = _widestLabel(context, scaler);
        if (widest <= cell || cell <= 0) return grid;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scaler.scale(1) * cell / widest),
          ),
          child: grid,
        );
      },
    );
  }

  /// Vorschläge zeilenweise zu je [columns] Spalten.
  Widget _grid() {
    final rows = <List<Duration>>[
      for (var start = 0; start < presets.length; start += columns)
        presets.sublist(start, math.min(start + columns, presets.length)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.xs),
          _row(row),
        ],
      ],
    );
  }

  /// Eine Zeile; fehlende Vorschläge der letzten Zeile bleiben leer.
  Widget _row(List<Duration> row) => Row(
    children: [
      for (var column = 0; column < columns; column++) ...[
        if (column > 0) const SizedBox(width: GainerSpacing.xs),
        Expanded(
          child: column < row.length
              ? _chip(row[column])
              : const SizedBox.shrink(),
        ),
      ],
    ],
  );

  /// Breite der längsten Beschriftung in [scaler].
  double _widestLabel(BuildContext context, TextScaler scaler) {
    var widest = 0.0;
    for (final preset in presets) {
      final painter = TextPainter(
        text: TextSpan(
          text: GainerDurationPicker.format(preset),
          style: GainerTypography.buttonCompact.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  Widget _chip(Duration preset) => GainerChoiceChip(
    key: ValueKey('gainer-duration-preset-${preset.inSeconds}'),
    label: GainerDurationPicker.format(preset),
    selected: preset == value,
    onTap: () {
      GainerHaptics.selection();
      onChanged(preset);
    },
  );
}

/// Minus/Plus als Werkzeugtaste (44 × 44, Radius 12, Feld mit Symbol in
/// Textfarbe); gedrückt halten wiederholt den Schritt, außer
/// mit `repeatOnHold: false`.
class GainerStepperButton extends StatefulWidget {
  const GainerStepperButton({
    required this.icon,
    required this.semanticLabel,
    required this.onStep,
    this.text,
    this.unit,
    this.repeatOnHold = true,
    this.size,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onStep;

  /// Kantenlänge der Taste; Standard ist die Werkzeugtaste (44 pt, Radius
  /// 12). Ab 52 pt ist sie eine Fenstertaste mit Radius 14, in der auch
  /// „−15 s“ auf eine Zeile passt (Spec 5.2, 9.3).
  final double? size;

  /// false: Langes Halten zählt wie ein Tipp genau einen Schritt, etwa für
  /// grobe Schritte wie ±15 s am Pausentimer, wo alle 110 ms ein Schritt zu
  /// viel wäre.
  final bool repeatOnHold;

  /// Statt des Symbols ein kurzer Text wie „−5“, der die Schrittweite zeigt.
  final String? text;

  /// Einheit klein unter [text], etwa „min“, damit „−5“ eindeutig ist.
  final String? unit;

  @override
  State<GainerStepperButton> createState() => _GainerStepperButtonState();
}

class _GainerStepperButtonState extends State<GainerStepperButton> {
  Timer? _repeat;
  var _pressed = false;

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
    if (mounted && _pressed) setState(() => _pressed = false);
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onStep != null;
    final face = _face(context, enabled: enabled);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onStep,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled
            ? (_) {
                _stop();
                GainerHaptics.selection();
                widget.onStep?.call();
              }
            : null,
        onTapCancel: _stop,
        onLongPressStart: enabled && widget.repeatOnHold
            ? (_) {
                _repeat = Timer.periodic(
                  const Duration(milliseconds: 110),
                  (_) => widget.onStep?.call(),
                );
              }
            : null,
        onLongPressEnd: widget.repeatOnHold ? (_) => _stop() : null,
        child: face,
      ),
    );
  }

  /// Feld der Taste mit Symbol oder Text.
  Widget _face(BuildContext context, {required bool enabled}) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Das Symbol wächst mit der Schrift, die Taste bleibt mindestens 44 pt.
    final glyph = GainerDesign.glyph(context, 22);
    final minSide = widget.size ?? GainerSizes.toolKey;
    final side = glyph * 2 > minSide ? glyph * 2 : minSide;
    final radius = minSide >= GainerSizes.windowKey
        ? GainerRadii.windowKey
        : GainerRadii.toolKey;
    final tint = enabled ? colors.accent : colors.disabledText;
    final pressed = _pressed && enabled;
    // Gedrückt dunkelt das Feld zum Druckschatten ab und rückt 1 pt nach
    // unten; bei reduzierter Bewegung nur die Farbe (Spec 7).
    return AnimatedContainer(
      duration: pressed
          ? const Duration(milliseconds: 80)
          : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      width: side,
      height: side,
      transform: pressed && !reduceMotion
          ? Matrix4.translationValues(0, 1, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: pressed
            ? Color.lerp(colors.elevatedSurface, colors.pressShade, 0.08)
            : colors.elevatedSurface,
        borderRadius: BorderRadius.circular(radius),
      ),
      // Mit „Kontrast erhöhen“ trägt das Feld seine Kontur.
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.fieldBorder),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: _content(tint, glyph),
    );
  }

  /// Symbol oder kurzer Text wie „−5“ mit Einheit darunter.
  Widget _content(Color tint, double glyph) => switch (widget.text) {
    final text? => Padding(
      padding: const EdgeInsets.all(GainerSpacing.xxs),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              style: GainerTypography.footnote.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: tint,
                height: 1.1,
              ),
            ),
            if (widget.unit case final unit?)
              Text(
                unit,
                style: GainerTypography.footnote.copyWith(
                  color: tint,
                  height: 1,
                ),
              ),
          ],
        ),
      ),
    ),
    null => Icon(widget.icon, size: glyph, color: tint),
  };
}
