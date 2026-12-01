import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Zahlenfelder einer Satzzeile.
enum SetField { weight, repetitions, rir }

/// Fokusknoten eines Zahlenfelds. [selectOnNextFocus] markiert beim nächsten
/// Fokusgewinn einmal den ganzen Inhalt, etwa nach „Weiter“ in der Leiste.
/// Ein Fokus, den iOS beim Zurückkehren in die App wiederherstellt, markiert
/// nichts.
class SetFieldFocusNode extends FocusNode {
  bool selectOnNextFocus = false;
}

/// Fokusknoten aller Zahlenfelder der Seite. Die Leiste über der Tastatur
/// springt in Lesereihenfolge von Feld zu Feld, nicht über die Traversierung
/// des Widgetbaums.
class SetFieldFocus {
  final Map<String, SetFieldFocusNode> _nodes = {};

  SetFieldFocusNode node(String setId, SetField field) =>
      _nodes.putIfAbsent('$setId:${field.name}', SetFieldFocusNode.new);

  /// Ob ein Zahlenfeld des Satzes [setId] den Fokus hat.
  bool hasFocusIn(String setId) {
    final focused = FocusManager.instance.primaryFocus;
    return focused != null &&
        SetField.values.any((field) => identical(node(setId, field), focused));
  }

  /// Verschiebt den Fokus vom aktuell fokussierten Feld zum Nachbarn in [order].
  /// Das Ziel markiert seinen Inhalt, damit eine Ziffer ihn ersetzt.
  /// Liefert false, wenn kein Feld aus [order] den Fokus hat oder es keinen
  /// Nachbarn gibt.
  bool move(Iterable<(String, SetField)> order, {required bool forward}) {
    final focused = FocusManager.instance.primaryFocus;
    final nodes = [for (final (setId, field) in order) node(setId, field)];
    final index = nodes.indexWhere((node) => identical(node, focused));
    if (index < 0) return false;
    final target = index + (forward ? 1 : -1);
    if (target < 0 || target >= nodes.length) return false;
    // Nur ein gebautes Feld bekommt den Fokus; sonst bliebe die Markierung
    // liegen und griffe bei einem späteren, ungefragten Fokus.
    nodes[target].selectOnNextFocus = nodes[target].context != null;
    nodes[target].requestFocus();
    return true;
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

/// Spaltenmaße des Satzrasters. Kopfzeile und Satzzeilen teilen sie, damit
/// „Kg“ und „Wdh.“ genau über ihren Feldern stehen.
abstract final class SetGrid {
  /// Breite der Satznummer und der Statusspalte (Tap-Ziel 44 pt).
  static const double sideWidth = 44;
  static const double gap = GainerSpacing.xs;
  static const int valueFlex = 3;
  static const int rirFlex = 2;

  /// Zahlen bleiben bis zu dieser Schriftgröße in ihren Feldern lesbar; darüber
  /// würde ein Feld seine Ziffern abschneiden.
  static const double maxTextScale = 1.5;
}

/// Spaltenüberschrift einmal je Übung: „Satz“, Gewicht, „Wdh.“, optional
/// „RIR“. Die Statusspalte rechts bleibt ohne Text.
class SetGridHeader extends StatelessWidget {
  const SetGridHeader({
    required this.kind,
    required this.unit,
    required this.showRir,
    super.key,
  });

  final ExerciseKind kind;
  final WeightUnit unit;
  final bool showRir;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
      fontWeight: FontWeight.w600,
    );
    Widget cell(String text) => Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    // Die Felder sagen ihre Beschriftung selbst an; die Kopfzeile ist nur Optik.
    return ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: SetGrid.maxTextScale,
        child: Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
          child: Row(
            children: [
              SizedBox(width: SetGrid.sideWidth, child: cell('Satz')),
              const SizedBox(width: SetGrid.gap),
              if (kind != ExerciseKind.bodyweightOnly) ...[
                Expanded(
                  flex: SetGrid.valueFlex,
                  child: cell(setWeightLabel(kind, unit)),
                ),
                const SizedBox(width: SetGrid.gap),
              ],
              Expanded(flex: SetGrid.valueFlex, child: cell('Wdh.')),
              if (showRir) ...[
                const SizedBox(width: SetGrid.gap),
                Expanded(flex: SetGrid.rirFlex, child: cell('RIR')),
              ],
              const SizedBox(width: SetGrid.gap),
              const SizedBox(width: SetGrid.sideWidth),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eine Satzzeile im Raster `[Satz] [Gewicht] [Wdh.] [(RIR)] [Status]`.
/// Gültige Eingaben werden sofort an die Callbacks gemeldet; ungültige
/// markiert das Feld und ändern nichts. Die Satznummer öffnet das Satzmenü,
/// der Status rechts übernimmt den Vorwert. Eine Satznotiz steht nur dann
/// unter der Zeile, wenn es eine gibt.
class SetRow extends StatelessWidget {
  const SetRow({
    required this.loggedSet,
    required this.label,
    required this.kind,
    required this.unit,
    required this.showRir,
    required this.weightFocus,
    required this.repetitionsFocus,
    required this.rirFocus,
    required this.onWeightChanged,
    required this.onRepetitionsChanged,
    required this.onRirChanged,
    required this.onLabelTap,
    required this.onNotesTap,
    required this.menuSections,
    this.onReopen,
    this.previous,
    this.recorded = false,
    this.onEditingChanged,
    super.key,
  });

  final LoggedSet loggedSet;

  /// Satzlabel: Nummer, „W“ oder „D“.
  final String label;
  final ExerciseKind kind;
  final WeightUnit unit;
  final bool showRir;

  /// Vorwert an derselben Position; zeigt sich nur in leeren Feldern.
  final LoggedSet? previous;
  final FocusNode weightFocus;
  final FocusNode repetitionsFocus;
  final FocusNode rirFocus;
  final ValueChanged<double?> onWeightChanged;
  final ValueChanged<int?> onRepetitionsChanged;
  final ValueChanged<double?> onRirChanged;

  /// Übernimmt den Vorwert. null, wenn es nichts zu übernehmen gibt: Dann ist
  /// der Status nur Anzeige.
  final VoidCallback? onLabelTap;

  /// Öffnet einen erfassten Satz wieder, solange nur die Vorwerte drinstehen.
  /// null: Der Haken ist nur Anzeige. [onLabelTap] hat Vorrang.
  final VoidCallback? onReopen;
  final VoidCallback onNotesTap;

  /// Einträge des Satzmenüs, das als Pull-down an der Satznummer aufgeht.
  /// Jede Gruppe ist durch einen Trenner abgesetzt; destruktive Einträge
  /// stehen in der letzten Gruppe.
  final List<List<GainerMenuItem>> menuSections;

  /// Satz hat alle Pflichtwerte; der Status zeigt dann einen gefüllten Haken.
  final bool recorded;

  /// Meldet, ob gerade ein Zahlenfeld dieser Zeile den Fokus hat.
  final ValueChanged<bool>? onEditingChanged;

  @override
  Widget build(BuildContext context) {
    final set = loggedSet;
    final colors = GainerDesign.colorsOf(context);
    final weightPlaceholder = previous?.weightKg == null
        ? null
        : formatWeight(previous!.weightKg!, unit);
    final repetitionsPlaceholder = previous?.repetitions?.toString();
    final notes = set.notes?.trim() ?? '';

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SetNumber(label: label, colors: colors, menuSections: menuSections),
        const SizedBox(width: SetGrid.gap),
        if (kind != ExerciseKind.bodyweightOnly) ...[
          Expanded(
            flex: SetGrid.valueFlex,
            child: _NumberInput<double>(
              label: setWeightLabel(kind, unit),
              text: set.weightKg == null
                  ? ''
                  : formatWeight(set.weightKg!, unit),
              placeholder: weightPlaceholder,
              recorded: recorded,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              focusNode: weightFocus,
              parse: (text, {required committing}) =>
                  _parseWeight(text, unit, committing: committing),
              format: (value) => value == null ? '' : formatWeight(value, unit),
              onCommit: onWeightChanged,
              onFocusChanged: _focusChanged,
            ),
          ),
          const SizedBox(width: SetGrid.gap),
        ],
        Expanded(
          flex: SetGrid.valueFlex,
          child: _NumberInput<int>(
            label: 'Wdh.',
            text: set.repetitions?.toString() ?? '',
            placeholder: repetitionsPlaceholder,
            recorded: recorded,
            keyboard: TextInputType.number,
            focusNode: repetitionsFocus,
            parse: (text, {required committing}) => _parseRepetitions(text),
            format: (value) => value?.toString() ?? '',
            onCommit: onRepetitionsChanged,
            onFocusChanged: _focusChanged,
          ),
        ),
        if (showRir) ...[
          const SizedBox(width: SetGrid.gap),
          Expanded(
            flex: SetGrid.rirFlex,
            child: _NumberInput<double>(
              label: 'RIR',
              text: set.rir == null ? '' : formatRir(set.rir!),
              recorded: recorded,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              focusNode: rirFocus,
              parse: (text, {required committing}) => _parseRir(text),
              format: (value) => value == null ? '' : formatRir(value),
              onCommit: onRirChanged,
              onFocusChanged: _focusChanged,
            ),
          ),
        ],
        const SizedBox(width: SetGrid.gap),
        _SetStatus(
          label: label,
          colors: colors,
          recorded: recorded,
          onTap: onLabelTap,
          onReopen: onReopen,
        ),
      ],
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: SetGrid.maxTextScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              // Ein erfasster Satz liegt auf einer getönten Fläche; offene
              // Sätze zeigen ihre Felder als graue Eingabeboxen.
              color: recorded
                  ? colors.accent.withValues(alpha: 0.12)
                  : CupertinoColors.transparent,
              borderRadius: BorderRadius.circular(_fieldRadius + 2),
            ),
            child: row,
          ),
          if (notes.isNotEmpty) _SetNote(notes: notes, onTap: onNotesTap),
        ],
      ),
    );
  }

  void _focusChanged(bool focused) => onEditingChanged?.call(focused);
}

/// Spaltenname des Gewichts je Übungsart.
String setWeightLabel(ExerciseKind kind, WeightUnit unit) {
  final base = unit == WeightUnit.kg ? 'Kg' : 'Lbs';
  return switch (kind) {
    ExerciseKind.assisted => 'Unterst. $base',
    ExerciseKind.bodyweightLoaded => '+$base',
    _ => base,
  };
}

/// Ergebnis einer Feldeingabe. `pending` bedeutet: noch unvollständig (etwa
/// „102,“), also weder gültig noch fehlerhaft.
typedef _Parsed<T> = ({T? value, String? error, bool pending});

typedef _Parser<T> = _Parsed<T> Function(
  String text, {
  required bool committing,
});

_Parsed<double> _parseWeight(
  String text,
  WeightUnit unit, {
  required bool committing,
}) {
  var input = text.trim();
  if (input.endsWith(',') || input.endsWith('.')) {
    if (!committing) return (value: null, error: null, pending: true);
    input = input.substring(0, input.length - 1);
  }
  try {
    return (value: parseWeightInput(input, unit), error: null, pending: false);
  } on FormatException {
    return (value: null, error: 'Kein gültiges Gewicht', pending: false);
  }
}

_Parsed<int> _parseRepetitions(String text) {
  try {
    return (value: parseRepetitionsInput(text), error: null, pending: false);
  } on FormatException {
    return (value: null, error: 'Nur ganze Zahlen', pending: false);
  }
}

_Parsed<double> _parseRir(String text) {
  try {
    return (value: parseRirInput(text), error: null, pending: false);
  } on FormatException {
    return (value: null, error: 'RIR von 0 bis $maxRir', pending: false);
  }
}

/// Mindesthöhe des Tap-Ziels je Zahlenfeld.
const _fieldHeight = 44.0;
const _fieldRadius = 10.0;

/// Satznummer („1“, „W“, „D“) im Kreis. Ein Tipp öffnet das Satzmenü als
/// Pull-down direkt an der Nummer, mit Satzart, Notiz, Duplizieren,
/// Verschieben und Entfernen.
class _SetNumber extends StatelessWidget {
  const _SetNumber({
    required this.label,
    required this.colors,
    required this.menuSections,
  });

  final String label;
  final GainerColors colors;
  final List<List<GainerMenuItem>> menuSections;

  @override
  Widget build(BuildContext context) {
    final sections = [
      for (final section in menuSections)
        if (section.isNotEmpty) section,
    ];
    return CupertinoMenuAnchor(
      menuChildren: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const CupertinoMenuDivider(),
          for (final item in sections[i]) _menuEntry(item),
        ],
      ],
      builder: (context, controller, _) => GainerPressable(
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        semanticLabel: 'Satzmenü',
        semanticHint: 'Satz $label',
        effect: GainerPressEffect.dim,
        child: SizedBox(
          width: SetGrid.sideWidth,
          height: _fieldHeight,
          child: Center(
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                shape: BoxShape.circle,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: GainerTypography.label.copyWith(
                    color: colors.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuEntry(GainerMenuItem item) => CupertinoMenuItem(
    key: item.key,
    onPressed: item.onPressed,
    isDestructiveAction: item.destructive,
    subtitle: item.subtitle == null ? null : Text(item.subtitle!),
    trailing: item.icon == null
        ? null
        : Icon(item.icon, color: item.destructive ? colors.destructive : null),
    child: Text(item.label),
  );
}

/// Status eines Satzes rechts in der Zeile: gefüllter Haken, wenn alle
/// Pflichtwerte stehen, sonst ein leerer Kreis. Gibt es einen Vorwert, der
/// leere Felder füllen würde, übernimmt ein Tipp ihn. Ein erfasster Satz mit
/// genau den Vorwerten öffnet sich per Tipp wieder; sonst ist der Status nur
/// Anzeige.
class _SetStatus extends StatelessWidget {
  const _SetStatus({
    required this.label,
    required this.colors,
    required this.recorded,
    required this.onTap,
    required this.onReopen,
  });

  final String label;
  final GainerColors colors;
  final bool recorded;
  final VoidCallback? onTap;
  final VoidCallback? onReopen;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    final reopen = onReopen;
    final icon = SizedBox(
      width: SetGrid.sideWidth,
      height: _fieldHeight,
      child: Center(
        child: Icon(
          recorded
              ? CupertinoIcons.checkmark_circle_fill
              : CupertinoIcons.circle,
          size: 28,
          color: recorded || tap != null
              ? colors.accent
              : colors.placeholderText,
        ),
      ),
    );
    final state = recorded ? ', erfasst' : '';
    if (tap == null && reopen != null) {
      return GainerPressable(
        onTap: reopen,
        semanticLabel: 'Satz $label$state, wieder öffnen',
        effect: GainerPressEffect.dim,
        child: icon,
      );
    }
    if (tap == null) {
      return Semantics(
        label: 'Satz $label$state',
        excludeSemantics: true,
        child: icon,
      );
    }
    return GainerPressable(
      onTap: tap,
      semanticLabel: 'Satz $label$state, Vorwert übernehmen',
      effect: GainerPressEffect.dim,
      child: icon,
    );
  }
}

/// Satznotiz unter der Zeile; erscheint nur, wenn es eine gibt. Antippen
/// öffnet den Notizeditor.
class _SetNote extends StatelessWidget {
  const _SetNote({required this.notes, required this.onTap});

  final String notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerPressable(
      onTap: onTap,
      semanticLabel: 'Notizen: $notes',
      effect: GainerPressEffect.dim,
      minSize: 32,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          SetGrid.sideWidth + SetGrid.gap,
          GainerSpacing.xxs,
          SetGrid.sideWidth + SetGrid.gap,
          GainerSpacing.xxs,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                CupertinoIcons.text_bubble,
                size: 14,
                color: colors.secondaryText,
              ),
            ),
            const SizedBox(width: GainerSpacing.xxs),
            Expanded(
              child: Text(
                notes,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GainerTypography.label.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zahlenfeld als Eingabebox. Der Wert wird beim Verlassen des Feldes
/// übernommen; ungültige Eingaben bleiben stehen und werden rot. Ein Vorwert
/// steht als Platzhalter in normaler Schrift, ein eingetragener Wert halbfett.
class _NumberInput<T> extends StatefulWidget {
  const _NumberInput({
    required this.label,
    required this.text,
    required this.keyboard,
    required this.focusNode,
    required this.parse,
    required this.format,
    required this.onCommit,
    required this.onFocusChanged,
    this.placeholder,
    this.recorded = false,
  });

  /// Spaltenname; VoiceOver sagt ihn als Beschriftung des Feldes an.
  final String label;

  /// Gespeicherter Wert als Anzeigetext.
  final String text;
  final String? placeholder;

  /// Satz ist erfasst: Die Box tritt zurück, die Zeile ist getönt.
  final bool recorded;
  final TextInputType keyboard;
  final FocusNode focusNode;
  final _Parser<T> parse;
  final String Function(T? value) format;
  final ValueChanged<T?> onCommit;
  final ValueChanged<bool> onFocusChanged;

  @override
  State<_NumberInput<T>> createState() => _NumberInputState<T>();
}

class _NumberInputState<T> extends State<_NumberInput<T>> {
  final _controller = TextEditingController();
  String? _error;
  bool _focused = false;

  /// Ob das Feld schon beim Aufsetzen des Fingers den Fokus hatte. Erst nach
  /// dem Tipp ist das nicht mehr ablesbar: Dann hat das Feld ihn schon.
  bool _focusedAtPointerDown = false;

  FocusNode get _focus => widget.focusNode;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.text;
    _focus.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(_NumberInput<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChanged);
      _focus.addListener(_handleFocusChanged);
    }
    // Während der Eingabe oder bei einem ungültigen Text bleibt der Text des
    // Nutzers stehen; sonst folgt das Feld dem gespeicherten Wert.
    if (!_focus.hasFocus && _error == null && _controller.text != widget.text) {
      _controller.text = widget.text;
    }
  }

  @override
  void dispose() {
    // Der Fokusknoten gehört dem Screen und wird dort entsorgt.
    _focus.removeListener(_handleFocusChanged);
    _controller.dispose();
    super.dispose();
  }

  void _handleChanged(String text) {
    final result = widget.parse(text, committing: false);
    if (result.pending) {
      if (_error != null) setState(() => _error = null);
      return;
    }
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    if (_error != null) setState(() => _error = null);
    widget.onCommit(result.value);
  }

  /// Ein Tipp in ein Feld ohne Fokus markiert den Inhalt: Eine Ziffer ersetzt
  /// dann den Wert, statt aus „8“ eine „87“ zu machen. Ein Tipp in das schon
  /// fokussierte Feld setzt wie gewohnt den Cursor.
  void _handleTap() {
    if (!_focusedAtPointerDown) _selectAllAfterFrame();
  }

  /// Markiert nach dem Frame, damit die Cursorplatzierung des Tipps sie nicht
  /// gleich wieder aufhebt.
  void _selectAllAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final text = _controller.text;
      if (!mounted || !_focus.hasFocus || text.isEmpty) return;
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: text.length,
      );
    });
  }

  void _handleFocusChanged() {
    widget.onFocusChanged(_focus.hasFocus);
    if (_focused != _focus.hasFocus) setState(() => _focused = _focus.hasFocus);
    // Nur ein Sprung über „Weiter“ oder „Zurück“ markiert; ein von iOS
    // wiederhergestellter Fokus lässt Cursor und Auswahl, wie sie waren.
    final node = _focus;
    if (node is SetFieldFocusNode && node.selectOnNextFocus) {
      node.selectOnNextFocus = false;
      if (node.hasFocus) _selectAllAfterFrame();
    }
    if (_focus.hasFocus) return;
    final result = widget.parse(_controller.text, committing: true);
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    if (_error != null) setState(() => _error = null);
    widget.onCommit(result.value);
    _controller.text = widget.format(result.value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final placeholder = widget.placeholder;
    final showsPlaceholder = widget.text.isEmpty && placeholder != null;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: widget.label,
          value: showsPlaceholder ? 'Vorwert $placeholder' : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _fieldHeight),
            child: Listener(
              onPointerDown: (_) => _focusedAtPointerDown = _focus.hasFocus,
              child: CupertinoTextField(
                controller: _controller,
                focusNode: _focus,
                onTap: _handleTap,
                keyboardType: widget.keyboard,
                placeholder: placeholder,
                textAlign: TextAlign.center,
                // Vorwert: normale Schrift in Sekundärfarbe; eigener Wert:
                // halbfett in Primärfarbe. Der Unterschied liegt nicht nur in
                // der Farbe.
                placeholderStyle: GainerTypography.value.copyWith(
                  color: colors.secondaryText,
                ),
                style: GainerTypography.value.copyWith(
                  color: colors.primaryText,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textAlignVertical: TextAlignVertical.center,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                decoration: _box(colors, error: error != null),
                onChanged: _handleChanged,
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: GainerSpacing.xxs),
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: GainerTypography.caption.copyWith(
                color: colors.destructive,
              ),
            ),
          ),
      ],
    );
  }

  /// Offene Felder sind graue Boxen; in einem erfassten Satz tritt die Box
  /// zurück. Fokus zeigt ein Akzentrahmen, ein Fehler ein roter.
  BoxDecoration _box(GainerColors colors, {required bool error}) {
    final outlined = error || _focused;
    return BoxDecoration(
      color: widget.recorded && !outlined
          ? CupertinoColors.transparent
          : colors.elevatedSurface,
      borderRadius: BorderRadius.circular(_fieldRadius),
      border: Border.all(
        color: outlined
            ? (error ? colors.destructive : colors.accent)
            : CupertinoColors.transparent,
        width: 1.5,
      ),
    );
  }
}
