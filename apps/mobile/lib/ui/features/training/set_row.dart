import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'timed_values_format.dart';

/// Zahlenfelder einer Satzzeile.
enum SetField { weight, repetitions, distance, duration, rir }

/// Wertfelder einer Übungsart in Anzeigereihenfolge. RIR gibt es nur zu
/// Wiederholungen.
List<SetField> setFieldsOf(ExerciseKind kind, {required bool showRir}) => [
  if (kind.hasWeight) SetField.weight,
  ...switch (kind.measure) {
    SetMeasure.repetitions => [SetField.repetitions, if (showRir) SetField.rir],
    SetMeasure.duration => const [SetField.duration],
    SetMeasure.carry => const [SetField.distance, SetField.duration],
  },
];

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
    _select(nodes[target]);
    return true;
  }

  /// Setzt den Fokus in das Feld und markiert seinen Inhalt.
  void select(String setId, SetField field) => _select(node(setId, field));

  static void _select(SetFieldFocusNode node) {
    // Nur ein gebautes Feld bekommt den Fokus; sonst bliebe die Markierung
    // liegen und griffe bei einem späteren, ungefragten Fokus.
    node.selectOnNextFocus = node.context != null;
    node.requestFocus();
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

/// Beendet eine laufende Eingabe in einem Zahlenfeld des Trainings: Das Feld
/// speichert seinen Text und gibt den Fokus ab, die Tastatur schließt. Ohne
/// fokussiertes Zahlenfeld passiert nichts.
Future<void> endSetFieldInput() async {
  final focused = FocusManager.instance.primaryFocus;
  if (focused is! SetFieldFocusNode) return;
  focused.unfocus();
  await WidgetsBinding.instance.endOfFrame;
}

/// Spaltenmaße des Satzrasters. Kopfzeile und Satzzeilen teilen sie, damit
/// „KG“ und „WDH.“ genau über ihren Feldern stehen.
abstract final class SetGrid {
  /// Breite der Satznummer und der Statusspalte: so breit wie die
  /// Trefferfläche des Hakens (52 pt, Spec 9.3).
  static const double sideWidth = GainerSizes.setSide;
  static const double gap = GainerSpacing.setGap;
  static const int valueFlex = 3;
  static const int rirFlex = 2;

  /// Zahlen bleiben bis zu dieser Schriftgröße in ihren Feldern lesbar; darüber
  /// würde ein Feld seine Ziffern abschneiden.
  static const double maxTextScale = 1.5;
}

/// Spaltenüberschrift einmal je Übung als Kennungen: „SATZ“, Gewicht,
/// „WDH.“, optional „RIR“, bei Zeit und Strecke „SEK.“ und „METER“. Die Statusspalte rechts bleibt ohne Text.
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
    Widget cell(String text) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: GainerKennung(text, textAlign: TextAlign.center),
      ),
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
              for (final field in setFieldsOf(kind, showRir: showRir)) ...[
                Expanded(
                  flex: _flexOf(field),
                  child: cell(_columnTitle(field, kind, unit)),
                ),
                const SizedBox(width: SetGrid.gap),
              ],
              const SizedBox(width: SetGrid.sideWidth),
            ],
          ),
        ),
      ),
    );
  }
}

int _flexOf(SetField field) =>
    field == SetField.rir ? SetGrid.rirFlex : SetGrid.valueFlex;

String _columnTitle(SetField field, ExerciseKind kind, WeightUnit unit) =>
    switch (field) {
      SetField.weight => setWeightLabel(kind, unit),
      SetField.repetitions => 'Wdh.',
      SetField.distance => 'Meter',
      SetField.duration => 'Sek.',
      SetField.rir => 'RIR',
    };

/// Aktionen des Statusfelds einer Satzzeile, in dieser Rangfolge: Ein Tipp
/// löst die erste vorhandene aus.
class SetStatusActions {
  const SetStatusActions({this.applyPrevious, this.complete, this.reopen});

  /// Keine Aktion: Das Statusfeld ist nur Anzeige.
  static const none = SetStatusActions();

  /// Übernimmt den Vorwert in leere Felder.
  final VoidCallback? applyPrevious;

  /// Schließt die laufende Eingabe eines durch Tippen vollständigen Satzes
  /// ab und erfasst ihn (#1137).
  final VoidCallback? complete;

  /// Öffnet einen erfassten Satz wieder, solange nur die Vorwerte drinstehen.
  final VoidCallback? reopen;
}

/// Eintrag im Satzmenü, Zeilenaktion am aktuellen Satz und Titel des
/// Editors einer Satznotiz.
const setNoteTitle = 'Notiz zum Satz';

/// Eine Satzzeile im Raster `[Satz] [Gewicht] [Wdh.] [(RIR)] [Status]`, bei
/// Übungen auf Zeit oder Strecke mit Metern und Sekunden ([setFieldsOf])
/// (Spec 9.3). Gültige Eingaben werden sofort an die Callbacks gemeldet;
/// ungültige markiert das Feld und ändern nichts. Die Satznummer öffnet das
/// Satzmenü, der Status rechts übernimmt den Vorwert. Eine Satznotiz steht
/// nur dann unter der Zeile, wenn es eine gibt; die Satznummer trägt dann
/// ein kleines Notiz-Symbol.
///
/// - Erfasst: Werte ohne Feldfläche auf der Tönung `doneTint` (R5 D.6), der
///   Haken ist ein Signalquadrat.
/// - [current] (erster offener Satz des Trainings): Zeilenkontur in
///   Textfarbe, Satznummer als Feld mit Rahmen in Textfarbe, Haken als
///   Rahmen in Textfarbe. Darunter stehen „zuletzt 95 × 8“ und, solange der
///   Satz keine Notiz hat, die leise Zeilenaktion „Notiz zum Satz“, bei
///   Übungen mit Sekundenfeld davor „Stoppuhr“ ([onStopwatch]).
/// - Sonst offen: Haken als Rahmen in Steuerfarbe.
///
/// In jedem offenen Satz stehen Vorwerte dezent als Platzhalter in leeren
/// Feldern, je Feld mit „Vorschlag“ darunter (#648); gespeichert werden sie
/// erst, wenn der Nutzer sie einträgt oder übernimmt.
class SetRow extends StatelessWidget {
  const SetRow({
    required this.loggedSet,
    required this.label,
    required this.kind,
    required this.unit,
    required this.showRir,
    required this.focusOf,
    required this.onChanged,
    required this.onNotesTap,
    required this.menuSections,
    this.status = SetStatusActions.none,
    this.previous,
    this.placeholder,
    this.recorded = false,
    this.current = false,
    this.checkGroup,
    this.onEditingChanged,
    this.onInputSettled,
    this.onStopwatch,
    super.key,
  });

  final LoggedSet loggedSet;

  /// Satzlabel: Nummer, „W“ oder „D“.
  final String label;
  final ExerciseKind kind;
  final WeightUnit unit;
  final bool showRir;

  /// Vorwert an derselben Position; zeigt sich nur in leeren Feldern, dezent
  /// und als „Vorschlag“ gekennzeichnet.
  final LoggedSet? previous;

  /// Angezeigte Platzhalter der leeren Felder: der Vorschlag der
  /// Trainingsanalyse oder ohne ihn [previous]. Die Fußzeile „zuletzt …“
  /// zeigt weiter [previous].
  final LoggedSet? placeholder;

  /// Fokusknoten je Feld.
  final FocusNode Function(SetField field) focusOf;

  /// Gültige Eingabe eines Feldes; `null` leert es. Gewicht in kg.
  final void Function(SetField field, num? value) onChanged;

  /// Aktionen des Statusfelds rechts; ohne Aktion ist es nur Anzeige.
  final SetStatusActions status;
  final VoidCallback onNotesTap;

  /// Einträge des Satzmenüs, das als Pull-down an der Satznummer aufgeht.
  /// Jede Gruppe ist durch einen Trenner abgesetzt; destruktive Einträge
  /// stehen in der letzten Gruppe.
  final List<List<GainerMenuItem>> menuSections;

  /// Satz hat alle Pflichtwerte; der Status zeigt dann einen gefüllten Haken.
  final bool recorded;

  /// Erster offener Satz des laufenden Trainings: Satznummer mit Rahmen,
  /// Zeilenkontur in Textfarbe und „zuletzt …“ darunter.
  final bool current;

  /// Signalgruppe der erledigten Haken einer Übung (`sets-<blockId>`): Sie
  /// zählen zusammen als eine Fortschrittsanzeige (Spec 1, 6.1).
  final Object? checkGroup;

  /// Meldet, ob gerade ein Zahlenfeld dieser Zeile den Fokus hat.
  final ValueChanged<bool>? onEditingChanged;

  /// Ein Zahlenfeld dieser Zeile hat den Fokus abgegeben, nachdem es seinen
  /// Wert übernommen hat: Die Eingabe ist abgeschlossen (#816).
  final VoidCallback? onInputSettled;

  /// Öffnet die Stoppuhr des aktuellen Satzes; ohne sie fehlt die Aktion.
  final VoidCallback? onStopwatch;

  @override
  Widget build(BuildContext context) {
    final set = loggedSet;
    final colors = GainerDesign.colorsOf(context);
    final notes = set.notes?.trim() ?? '';
    final draft = current && !recorded;
    // Offene Zeilen mit Vorwert halten den Platz der Beschriftung
    // „Vorschlag“ unter allen Wertfeldern frei: Beim Tippen springt nichts.
    final reserveSuggestion =
        !recorded &&
        setFieldsOf(
          kind,
          showRir: false,
        ).any((field) => _placeholderOf(field) != null);

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SetNumber(
          label: label,
          colors: colors,
          current: draft,
          hasNote: notes.isNotEmpty,
          menuSections: menuSections,
        ),
        const SizedBox(width: SetGrid.gap),
        for (final field in setFieldsOf(kind, showRir: showRir)) ...[
          Expanded(
            flex: _flexOf(field),
            child: _input(field, reserveSuggestion),
          ),
          const SizedBox(width: SetGrid.gap),
        ],
        _SetStatus(
          label: label,
          recorded: recorded,
          current: current,
          group: checkGroup,
          actions: status,
        ),
      ],
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: SetGrid.maxTextScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Der aktuelle Satz trägt eine Kontur in Textfarbe; sie liegt über
          // der Zeile, damit nichts verrutscht. Eine erledigte Zeile steht
          // auf der Tönung `doneTint` (in Graphit hell, mit „Kontrast
          // erhöhen“ und in Iris gleich der Panelfläche, also unsichtbar);
          // auch ihre Fehlerzeile liegt darauf.
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: recorded
                  ? colors.doneTint
                  : colors.doneTint.withValues(alpha: 0),
              borderRadius: _doneRadius,
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: _currentRadius,
              border: Border.all(
                color: draft
                    ? colors.primaryText
                    : colors.primaryText.withValues(alpha: 0),
                width: 1.5,
              ),
            ),
            child: row,
          ),
          if (draft)
            _CurrentSetFooter(
              setId: set.setId,
              lastTime: previousSetText(previous, kind, unit),
              hasNote: notes.isNotEmpty,
              onNoteTap: onNotesTap,
              onStopwatch: onStopwatch,
            ),
          if (notes.isNotEmpty) _SetNote(notes: notes, onTap: onNotesTap),
        ],
      ),
    );
  }

  Widget _input(SetField field, bool reserveSuggestion) => switch (field) {
    SetField.weight => _NumberInput<double>(
      label: _spokenWeightLabel(kind, unit),
      text: _weightText(loggedSet.weightKg),
      placeholder: _placeholderOf(field),
      reserveSuggestion: reserveSuggestion,
      recorded: recorded,
      maxChars: 5,
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      focusNode: focusOf(field),
      parse: (text, {required committing}) =>
          _parseWeight(text, unit, committing: committing),
      format: _weightText,
      onCommit: (value) => onChanged(field, value),
      onFocusChanged: _focusChanged,
      onSettled: onInputSettled,
    ),
    SetField.repetitions => _wholeInput(
      field,
      label: 'Wdh.',
      value: loggedSet.repetitions,
      reserveSuggestion: reserveSuggestion,
      parse: _parseRepetitions,
    ),
    SetField.distance => _wholeInput(
      field,
      label: 'Meter',
      value: loggedSet.distanceMeters,
      reserveSuggestion: reserveSuggestion,
      parse: (text) => _parseWhole(text, maxSetDistanceMeters),
    ),
    SetField.duration => _wholeInput(
      field,
      label: 'Sekunden',
      value: loggedSet.durationSeconds,
      reserveSuggestion: reserveSuggestion,
      parse: (text) => _parseWhole(text, maxSetDurationSeconds),
    ),
    SetField.rir => _NumberInput<double>(
      label: 'RIR',
      text: _rirText(loggedSet.rir),
      reserveSuggestion: reserveSuggestion,
      recorded: recorded,
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      focusNode: focusOf(field),
      parse: (text, {required committing}) => _parseRir(text),
      format: _rirText,
      onCommit: (value) => onChanged(field, value),
      onFocusChanged: _focusChanged,
      onSettled: onInputSettled,
    ),
  };

  /// Feld für ganze Zahlen: Wiederholungen, Meter oder Sekunden.
  Widget _wholeInput(
    SetField field, {
    required String label,
    required int? value,
    required bool reserveSuggestion,
    required _Parsed<int> Function(String text) parse,
  }) => _NumberInput<int>(
    label: label,
    text: value?.toString() ?? '',
    placeholder: _placeholderOf(field),
    reserveSuggestion: reserveSuggestion,
    recorded: recorded,
    keyboard: TextInputType.number,
    focusNode: focusOf(field),
    parse: (text, {required committing}) => parse(text),
    format: (value) => value?.toString() ?? '',
    onCommit: (value) => onChanged(field, value),
    onFocusChanged: _focusChanged,
    onSettled: onInputSettled,
  );

  /// Angezeigter Vorschlag eines Feldes; ohne einen `null`. Meter und Sekunden
  /// schlägt nur ein Satz ohne beide vor (`withPreviousValues`).
  String? _placeholderOf(SetField field) {
    final shown = placeholder ?? previous;
    if (shown == null) return null;
    final measured =
        loggedSet.durationSeconds != null || loggedSet.distanceMeters != null;
    return switch (field) {
      SetField.weight =>
        shown.weightKg == null ? null : formatWeight(shown.weightKg!, unit),
      SetField.repetitions => shown.repetitions?.toString(),
      SetField.distance => measured ? null : shown.distanceMeters?.toString(),
      SetField.duration => measured ? null : shown.durationSeconds?.toString(),
      SetField.rir => null,
    };
  }

  void _focusChanged(bool focused) => onEditingChanged?.call(focused);

  /// Gewicht als Feldtext; ohne Wert leer.
  String _weightText(double? kg) => kg == null ? '' : formatWeight(kg, unit);
}

/// RIR als Feldtext; ohne Wert leer.
String _rirText(double? rir) => rir == null ? '' : formatRir(rir);

/// Spaltenname des Gewichts je Übungsart.
String setWeightLabel(ExerciseKind kind, WeightUnit unit) {
  final base = unit == WeightUnit.kg ? 'Kg' : 'Lbs';
  return switch (kind) {
    ExerciseKind.assisted => 'Unterst. $base',
    ExerciseKind.bodyweightLoaded || ExerciseKind.durationLoaded => '+$base',
    _ => base,
  };
}

/// VoiceOver-Name des Gewichtsfelds: „Gewicht in Kilogramm“ statt „Kg“.
String _spokenWeightLabel(ExerciseKind kind, WeightUnit unit) {
  final base = switch (kind) {
    ExerciseKind.assisted => 'Unterstützung',
    ExerciseKind.bodyweightLoaded ||
    ExerciseKind.durationLoaded => 'Zusatzgewicht',
    _ => 'Gewicht',
  };
  return '$base in ${spokenWeightUnit(unit)}';
}

/// Rundung der getönten erledigten Zeile (R5 D.6).
const _doneRadius = BorderRadius.all(Radius.circular(GainerRadii.field));

/// Rundung der Kontur des aktuellen Satzes.
const _currentRadius = BorderRadius.all(Radius.circular(GainerRadii.field + 2));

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

/// Ganze Sekunden oder Meter von 1 bis [max].
_Parsed<int> _parseWhole(String text, int max) {
  try {
    return (value: parseWholeInput(text, max), error: null, pending: false);
  } on FormatException {
    return (value: null, error: '1 bis $max', pending: false);
  }
}

_Parsed<double> _parseRir(String text) {
  try {
    return (value: parseRirInput(text), error: null, pending: false);
  } on FormatException {
    return (value: null, error: 'RIR von 0 bis $maxRir', pending: false);
  }
}

/// Höhe einer Satzzeile; Satznummer und Haken haben hier ihre Trefferfläche.
const _rowHeight = GainerSizes.setRow;

/// Satznummer („1“, „W“, „D“) als Pull-down-Taste: Feld (mindestens 26 hoch,
/// Radius 6) mit der Ziffer und dem Menüpfeil in Steuerfarbe, mittig in der
/// 52 pt breiten Spalte unter „SATZ“; die Trefferfläche ist die ganze Spalte
/// in Zeilenhöhe. Ziffer und Pfeil wachsen mit der Textgröße bis 1,5-fach
/// (Deckel der Satzzeile). Der aktuelle Satz trägt einen 1,5-pt-Rahmen und
/// die Ziffer in Textfarbe, kein Signal (R5 E #4): Signal bleibt für die
/// Haken und die Pause. Ein Satz mit Notiz trägt oben rechts ein kleines
/// Notiz-Symbol. Ein Tipp öffnet das Satzmenü als Pull-down direkt an der
/// Nummer, mit Satzart, Notiz, Duplizieren, Verschieben und Entfernen;
/// VoiceOver nennt den Inhalt als Hinweis.
class _SetNumber extends StatelessWidget {
  const _SetNumber({
    required this.label,
    required this.colors,
    required this.current,
    required this.hasNote,
    required this.menuSections,
  });

  final String label;
  final GainerColors colors;
  final bool current;
  final bool hasNote;
  final List<List<GainerMenuItem>> menuSections;

  /// Grundgröße des Menüpfeils; wächst wie SF Symbols mit der Schrift.
  static const double _caretSize = 10;
  static const double _caretGap = 3;

  /// Grundgröße des Notiz-Symbols an der Taste.
  static const double _badgeSize = 11;

  @override
  Widget build(BuildContext context) {
    final sections = [
      for (final section in menuSections)
        if (section.isNotEmpty) section,
    ];
    final hint = 'Satz $label: Art, Notiz, Duplizieren, Entfernen';
    // Eigener Scope: Ohne Fokus darin fordert das Menü beim Öffnen keinen
    // Fokus an (`FocusScopeNode.setFirstFocus`). Ein Zahlenfeld behält so
    // Fokus und Tastatur, und die Liste wird nicht höher. Am Ende der Liste
    // federte sie sonst zurück, und das Menü schlösse sich beim Scrollen
    // (#1108).
    return FocusScope(
      child: CupertinoMenuAnchor(
        menuChildren: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) const CupertinoMenuDivider(),
            for (final item in sections[i]) _menuEntry(item),
          ],
        ],
        builder: (context, controller, _) => GainerPressable(
          onTap: () =>
              controller.isOpen ? controller.close() : controller.open(),
          semanticLabel: 'Satzmenü',
          semanticHint: hasNote ? '$hint; mit Notiz' : hint,
          effect: GainerPressEffect.dim,
          child: SizedBox(
            width: SetGrid.sideWidth,
            height: _rowHeight,
            child: Center(child: _withBadge(context, _face(context))),
          ),
        ),
      ),
    );
  }

  /// Ziffer und Pfeil in einem Feld; zu breite Inhalte („10“ bei großer
  /// Schrift) schrumpfen in die Spalte.
  Widget _face(BuildContext context) {
    return Container(
      key: const ValueKey('set-number-face'),
      constraints: const BoxConstraints(
        minHeight: GainerSizes.setLabel,
        maxWidth: SetGrid.sideWidth,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.xxs + 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        border: current
            ? Border.all(color: colors.primaryText, width: 1.5)
            : null,
        borderRadius: BorderRadius.circular(GainerRadii.setLabel),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GainerTypography.label.copyWith(
                color: current ? colors.primaryText : colors.secondaryText,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: _caretGap),
            ExcludeSemantics(
              child: Icon(
                CupertinoIcons.chevron_down,
                size: GainerDesign.glyph(context, _caretSize),
                color: colors.control,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Notiz-Symbol oben rechts an der Taste; es nimmt keine Breite ein.
  Widget _withBadge(BuildContext context, Widget face) {
    if (!hasNote) return face;
    final size = GainerDesign.glyph(context, _badgeSize);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        face,
        Positioned(
          top: -size / 2,
          right: -size / 2,
          child: ExcludeSemantics(
            child: Icon(
              CupertinoIcons.text_bubble_fill,
              key: const ValueKey('set-note-badge'),
              size: size,
              color: colors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _menuEntry(GainerMenuItem item) {
    final iconColor = item.destructive ? colors.destructive : null;
    final onPressed = item.onPressed;
    return CupertinoMenuItem(
      key: item.key,
      // Erst endet eine laufende Eingabe wie beim Statusfeld; sonst schriebe
      // das Feld beim späteren Verlassen seinen Text über die Änderung.
      onPressed: onPressed == null
          ? null
          : () async {
              await endSetFieldInput();
              onPressed();
            },
      isDestructiveAction: item.destructive,
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      trailing: item.icon == null ? null : Icon(item.icon, color: iconColor),
      child: Text(item.label),
    );
  }
}

/// Status eines Satzes rechts in der Zeile, ein Quadrat 40 × 40 mit 52 pt
/// Trefferfläche (Spec 9.3):
/// - erfasst: Signal mit Tintenhaken; beim Erfassen füllt es sich in 140 ms
///   von unten, danach erscheint der Haken (80 ms)
/// - aktueller Satz: 2-pt-Rahmen in Textfarbe, sonst in Steuerfarbe
///
/// Gibt es einen Vorwert, der leere Felder füllen würde, übernimmt ein Tipp
/// ihn. Ist der Satz durch Tippen vollständig, aber die Eingabe noch offen,
/// hakt ein Tipp ihn ab (#1137). Ein erfasster Satz mit genau den Vorwerten
/// öffnet sich per Tipp wieder; sonst ist der Status nur Anzeige.
class _SetStatus extends StatefulWidget {
  const _SetStatus({
    required this.label,
    required this.recorded,
    required this.current,
    required this.group,
    required this.actions,
  });

  final String label;
  final bool recorded;
  final bool current;
  final Object? group;
  final SetStatusActions actions;

  /// Füllen von unten.
  static const fill = Duration(milliseconds: 140);

  /// Erscheinen des Hakens nach dem Füllen.
  static const check = Duration(milliseconds: 80);

  @override
  State<_SetStatus> createState() => _SetStatusState();
}

class _SetStatusState extends State<_SetStatus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: _SetStatus.fill + _SetStatus.check,
    value: widget.recorded ? 1 : 0,
  );

  @override
  void didUpdateWidget(_SetStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recorded == oldWidget.recorded) return;
    if (!widget.recorded) {
      _progress.value = 0;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
    } else {
      _progress.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tap = widget.actions.applyPrevious;
    final reopen = widget.actions.reopen;
    final label = widget.label;
    final icon = SizedBox(
      width: SetGrid.sideWidth,
      height: _rowHeight,
      child: Center(
        child: AnimatedBuilder(
          animation: _progress,
          builder: (context, _) => _square(GainerDesign.colorsOf(context)),
        ),
      ),
    );
    final state = widget.recorded ? ', erfasst' : '';
    final complete = widget.actions.complete;
    if (tap == null && complete != null) {
      return GainerPressable(
        onTap: complete,
        semanticLabel: 'Satz $label, abhaken',
        effect: GainerPressEffect.dim,
        child: icon,
      );
    }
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

  Widget _square(GainerColors colors) {
    const total = 220.0;
    final elapsed = _progress.value * total;
    final fill = (elapsed / 140).clamp(0.0, 1.0);
    final check = ((elapsed - 140) / 80).clamp(0.0, 1.0);
    final radius = BorderRadius.circular(GainerRadii.check);
    final frame = Container(
      width: GainerSizes.setCheck,
      height: GainerSizes.setCheck,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: widget.current ? colors.primaryText : colors.control,
          width: 2,
        ),
      ),
    );
    if (!widget.recorded) return frame;
    final contour = colors.signalEdge == colors.signal
        ? null
        : Border.all(color: colors.signalEdge);
    final square = SizedBox.square(
      dimension: GainerSizes.setCheck,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (fill < 1) frame,
          // Füllt sich von unten, in der Form des Quadrats geschnitten.
          ClipRRect(
            borderRadius: radius,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: GainerSizes.setCheck * fill,
                  child: ColoredBox(color: colors.signal),
                ),
              ],
            ),
          ),
          if (fill >= 1)
            DecoratedBox(
              decoration: BoxDecoration(borderRadius: radius, border: contour),
            ),
          Center(
            child: Opacity(
              opacity: check,
              child: GainerGlyphIcon(
                GainerGlyph.squareCheck,
                size: 26,
                color: colors.onSignal,
              ),
            ),
          ),
        ],
      ),
    );
    return GainerSignalSurface(
      kind: GainerSignalKind.running,
      group: widget.group,
      child: square,
    );
  }
}

/// Fuß des aktuellen Satzes (R5 E #4): „zuletzt 95 × 8“ in `footnote`
/// Sekundärtext und daneben, solange der Satz keine Notiz hat, die leise
/// Zeilenaktion „Notiz zum Satz“ (Sprechblase, 500). Passen beide nicht
/// nebeneinander (320 pt, große Schrift), steht die Aktion darunter. Die
/// Felder sagen ihre Vorwerte selbst an („Vorwert 95“), deshalb ist
/// „zuletzt …“ nur Optik.
class _CurrentSetFooter extends StatelessWidget {
  const _CurrentSetFooter({
    required this.setId,
    required this.lastTime,
    required this.hasNote,
    required this.onNoteTap,
    this.onStopwatch,
  });

  final String setId;

  /// „95 × 8“; ohne Vorwert null.
  final String? lastTime;

  /// Der Satz hat schon eine Notiz: Sie steht selbst unter der Zeile und
  /// öffnet sich per Tipp, die Aktion entfällt.
  final bool hasNote;

  /// Öffnet die Satznotiz.
  final VoidCallback onNoteTap;

  /// Öffnet die Stoppuhr; `null` ohne Sekundenfeld.
  final VoidCallback? onStopwatch;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final text = lastTime;
    if (text == null && hasNote && onStopwatch == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(left: SetGrid.sideWidth + SetGrid.gap),
      child: OverflowBar(
        spacing: GainerSpacing.m,
        children: [
          if (text != null)
            ExcludeSemantics(
              child: Text(
                'zuletzt $text',
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          if (onStopwatch case final open?)
            IntrinsicWidth(
              child: GainerTextAction(
                key: ValueKey('set-stopwatch-$setId'),
                label: 'Stoppuhr',
                glyph: CupertinoIcons.stopwatch,
                onPressed: open,
              ),
            ),
          if (!hasNote)
            // So breit wie ihr Inhalt; sonst füllte sie die Zeile und die
            // Leiste stapelte immer.
            IntrinsicWidth(
              child: GainerTextAction(
                key: ValueKey('set-note-$setId'),
                label: setNoteTitle,
                glyph: CupertinoIcons.text_bubble,
                onPressed: onNoteTap,
              ),
            ),
        ],
      ),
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

/// Zahlenfeld als Eingabebox. Jede gültige Eingabe wird sofort übernommen
/// ([onCommit]), beim Verlassen des Feldes noch einmal der vollständige Text;
/// danach meldet [onSettled] den Abschluss der Eingabe. Ungültige Eingaben
/// bleiben stehen und werden rot. Ein Vorwert
/// steht in jedem Satz als Platzhalter in normaler Schrift und
/// Platzhalterfarbe mit „Vorschlag“ darunter, ein eingetragener Wert
/// halbfett. Ob ein Vorschlag sichtbar ist, folgt dem angezeigten Text: Das
/// erste eigene Zeichen nimmt ihn weg, auch wenn es noch nichts speichert.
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
    this.onSettled,
    this.placeholder,
    this.reserveSuggestion = false,
    this.recorded = false,
    this.maxChars = 3,
  });

  /// Spaltenname; VoiceOver sagt ihn als Beschriftung des Feldes an.
  final String label;

  /// Gespeicherter Wert als Anzeigetext.
  final String text;
  final String? placeholder;

  /// Die Zeile hält unter dem Feld Platz für „Vorschlag“ frei, auch wenn
  /// dieses Feld gerade keinen Vorschlag zeigt.
  final bool reserveSuggestion;

  /// Satz ist erfasst: Die Feldfläche tritt zurück.
  final bool recorded;

  /// Zeichen, die ohne Scrollen ins Feld passen sollen, etwa 5 für „102,5“.
  final int maxChars;
  final TextInputType keyboard;
  final FocusNode focusNode;
  final _Parser<T> parse;
  final String Function(T? value) format;
  final ValueChanged<T?> onCommit;
  final ValueChanged<bool> onFocusChanged;

  /// Das Feld hat den Fokus abgegeben; die Eingabe ist abgeschlossen.
  final VoidCallback? onSettled;

  @override
  State<_NumberInput<T>> createState() => _NumberInputState<T>();
}

class _NumberInputState<T> extends State<_NumberInput<T>> {
  final _controller = TextEditingController();
  String? _error;
  bool _focused = false;

  /// Ob das Feld gerade keinen Text zeigt; nur dann ist ein Vorwert sichtbar.
  bool _empty = true;

  /// Ob das Feld schon beim Aufsetzen des Fingers den Fokus hatte. Erst nach
  /// dem Tipp ist das nicht mehr ablesbar: Dann hat das Feld ihn schon.
  bool _focusedAtPointerDown = false;

  /// Ob der Nutzer seit dem Fokussieren getippt hat. Ohne eigene Eingabe
  /// folgt das Feld auch mit Fokus dem gespeicherten Wert (Vorwerte, Uhr) und
  /// schreibt beim Verlassen nichts zurück (#816).
  bool _edited = false;

  FocusNode get _focus => widget.focusNode;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.text;
    _empty = _controller.text.isEmpty;
    _controller.addListener(_handleTextChanged);
    _focus.addListener(_handleFocusChanged);
  }

  /// Baut neu, sobald das Feld leer wird oder Text bekommt, auch bei
  /// unvollständigem oder ungültigem Text, der noch nichts speichert.
  void _handleTextChanged() {
    final empty = _controller.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  @override
  void didUpdateWidget(_NumberInput<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChanged);
      _focus.addListener(_handleFocusChanged);
    }
    // Während der Eingabe oder bei einem ungültigen Text bleibt der Text des
    // Nutzers stehen; sonst folgt das Feld dem gespeicherten Wert, auch ein
    // fokussiertes Feld ohne eigene Eingabe.
    final typing = _focus.hasFocus && _edited;
    if (!typing && _error == null && _controller.text != widget.text) {
      final text = widget.text;
      if (!_focus.hasFocus) {
        _controller.text = text;
      } else {
        // Mit Fokus markiert wie nach einem Tipp ins Feld: Die nächste Ziffer
        // ersetzt den übernommenen Wert, statt ihn zu verlängern.
        _controller.value = TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: 0, extentOffset: text.length),
        );
      }
    }
  }

  @override
  void dispose() {
    // Der Fokusknoten gehört dem Screen und wird dort entsorgt.
    _focus.removeListener(_handleFocusChanged);
    _controller.removeListener(_handleTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _handleChanged(String text) {
    _edited = true;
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
    // Ohne eigene Eingabe gibt es nichts zu übernehmen; der Text könnte einen
    // inzwischen von außen gesetzten Wert sonst überschreiben.
    if (_edited) _commitOnLeave();
    _edited = false;
    // Auch mit Fehler: Gespeichert ist der zuletzt gültige Wert, und die
    // Eingabe ist vorbei.
    widget.onSettled?.call();
  }

  /// Übernimmt beim Verlassen den vollständigen Text, etwa „12,“ als 12.
  void _commitOnLeave() {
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
    final suggests = _empty && placeholder != null;
    final error = _error;
    const margin = (_rowHeight - GainerSizes.setField) / 2;
    final reserve = widget.reserveSuggestion && error == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Die Zeile ist 52 hoch, das Feld 42: Ein Tipp in den Rand darüber
        // oder darunter trifft das Feld trotzdem. Mit Vorschlag steht dessen
        // Beschriftung im unteren Rand, außerhalb der Eingabefläche.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focusFromMargin,
          child: Padding(
            padding: EdgeInsets.only(top: margin, bottom: reserve ? 0 : margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label: widget.label,
                  value: suggests
                      ? 'Vorwert $placeholder, Vorschlag, noch nicht eingetragen'
                      : null,
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _field(context, colors, constraints.maxWidth, error),
                  ),
                ),
                if (reserve) _SuggestionLabel(visible: suggests),
              ],
            ),
          ),
        ),
        if (error != null) _ErrorLine(error),
      ],
    );
  }

  void _focusFromMargin() {
    if (_focus.hasFocus) return;
    _focus.requestFocus();
    _selectAllAfterFrame();
  }

  /// Zahl in Geist Mono (`readoutM`, Spec 4.2): eingetragen halbfett, ein
  /// Vorwert als Platzhalter in Regular und Platzhalterfarbe, auch im
  /// aktuellen Satz und unabhängig vom Fokus (#648). Die Schrift wächst
  /// bis 1,3-fach und schrumpft in schmalen Spalten, damit fünf Zeichen
  /// („102,5“) ins Feld passen.
  Widget _field(
    BuildContext context,
    GainerColors colors,
    double width,
    String? error,
  ) {
    final base = GainerTypography.readoutM.fontSize ?? 22;
    final scaled = math.min(
      MediaQuery.textScalerOf(context).scale(base),
      base * GainerReadout.maxTextScale,
    );
    final fits = (width - 2 * _fieldInset) / (widget.maxChars * 0.62);
    final fontSize = math.max(12.0, math.min(scaled, fits));
    return MediaQuery.withNoTextScaling(
      child: Listener(
        onPointerDown: (_) => _focusedAtPointerDown = _focus.hasFocus,
        // Feld 42 hoch (Spec 9.3), auch wenn die Schrift kleiner wird.
        child: SizedBox(
          height: GainerSizes.setField,
          child: CupertinoTextField(
            controller: _controller,
            focusNode: _focus,
            onTap: _handleTap,
            keyboardType: widget.keyboard,
            placeholder: widget.placeholder,
            textAlign: TextAlign.center,
            // Vorwert: Regular in Platzhalterfarbe mit „Vorschlag“ darunter;
            // eigener Wert: halbfett in Textfarbe. Der Unterschied liegt
            // nicht nur in der Farbe.
            placeholderStyle: GainerTypography.readoutMPlaceholder.copyWith(
              fontSize: fontSize,
              color: colors.placeholderText,
            ),
            style: GainerTypography.readoutM.copyWith(
              fontSize: fontSize,
              color: colors.primaryText,
            ),
            cursorColor: colors.primaryText,
            textAlignVertical: TextAlignVertical.center,
            padding: const EdgeInsets.symmetric(horizontal: _fieldInset),
            decoration: _box(colors, error: error != null),
            onChanged: _handleChanged,
          ),
        ),
      ),
    );
  }

  /// Offene Felder sind Feldflächen (Radius 8, 42 hoch); in einem erfassten
  /// Satz stehen die Werte ohne Fläche. Fokus zeigt ein 2-pt-Rand in
  /// Textfarbe, ein Fehler ein roter; mit „Kontrast erhöhen“ trägt das Feld
  /// seine Kontur.
  BoxDecoration _box(GainerColors colors, {required bool error}) {
    final outlined = error || _focused;
    final Color border;
    if (error) {
      border = colors.destructive;
    } else if (_focused) {
      border = colors.primaryText;
    } else {
      border = widget.recorded
          ? CupertinoColors.transparent
          : colors.fieldBorder;
    }
    return BoxDecoration(
      color: widget.recorded && !outlined
          ? CupertinoColors.transparent
          : colors.elevatedSurface,
      borderRadius: BorderRadius.circular(GainerRadii.field),
      border: Border.all(color: border, width: outlined ? 2 : 1),
    );
  }
}

/// Innenabstand links und rechts im Zahlenfeld.
const _fieldInset = 4.0;

/// Schlüssel einer sichtbaren Beschriftung „Vorschlag“.
const suggestionLabelKey = ValueKey('set-suggestion-label');

/// „Vorschlag“ unter einem Feld mit sichtbarem Vorwert, zentriert in Caption
/// und Sekundärtext. Ohne Vorschlag bleibt der Platz unsichtbar frei, damit
/// die Zeile beim Tippen nicht springt. Das Feld sagt den Vorschlag selbst an.
class _SuggestionLabel extends StatelessWidget {
  const _SuggestionLabel({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ExcludeSemantics(
      child: Visibility(
        visible: visible,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 1, bottom: 2),
          // Schmale Spalten (320 pt, große Schrift) verkleinern das Wort,
          // statt es abzuschneiden.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Vorschlag',
              // Nur der sichtbare Vorschlag trägt den Schlüssel.
              key: visible ? suggestionLabelKey : null,
              textAlign: TextAlign.center,
              style: GainerTypography.caption.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fehler unter einem Zahlenfeld: Achteck und Text in Rot (Spec 3.4).
class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1, right: 2),
            child: GainerGlyphIcon(
              GainerGlyph.error,
              size: GainerDesign.glyph(context, 12),
              color: colors.destructive,
            ),
          ),
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: GainerTypography.caption.copyWith(
                color: colors.destructive,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
