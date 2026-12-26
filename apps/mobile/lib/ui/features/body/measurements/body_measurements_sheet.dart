import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/body_measurement.dart';
import '../../../../domain/models/german_number_format.dart';
import '../../../../domain/models/training/training_schedule.dart'
    show LocalDay;
import '../../../core/components/components.dart';
import '../../../core/scroll_into_view.dart';
import '../../../core/theme.dart';
import '../check_in_date_chips.dart';
import 'body_measurement_format.dart';
import 'body_measurements_draft.dart';
import 'body_measurements_view_model.dart';

/// Formular „Maße“ für [localDate], ohne Angabe für heute.
Future<void> showBodyMeasurementsSheet(
  BuildContext context, {
  required BodyMeasurementsViewModel measurements,
  required DateTime today,
  String? localDate,
}) async {
  // Nicht über showGainerSheet: Wischen soll bei Eingaben nachfragen.
  final saved = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (_) => GainerSwipeToDismiss(
      respectPopScope: true,
      child: GainerSheetFrame(
        child: BodyMeasurementsSheet(
          measurements: measurements,
          today: today,
          localDate: localDate ?? LocalDay.of(today).toIso(),
        ),
      ),
    ),
  );
  if (saved == true && context.mounted) {
    unawaited(showGainerConfirmation(context, 'Maße gesichert'));
  }
}

const _torso = [BodyMeasure.waist, BodyMeasure.hip, BodyMeasure.chest];
const _limbs = [
  BodyMeasure.upperArmLeft,
  BodyMeasure.upperArmRight,
  BodyMeasure.thighLeft,
  BodyMeasure.thighRight,
];

/// Ein Feld je Maß, leer heißt nicht gemessen. Gespeichert werden nur Felder,
/// die vom Stand des Tages abweichen; der Vorwert steht nur als Platzhalter da.
class BodyMeasurementsSheet extends StatefulWidget {
  const BodyMeasurementsSheet({
    required this.measurements,
    required this.today,
    required this.localDate,
    super.key,
  });

  final BodyMeasurementsViewModel measurements;
  final DateTime today;
  final String localDate;

  @override
  State<BodyMeasurementsSheet> createState() => _BodyMeasurementsSheetState();
}

class _BodyMeasurementsSheetState extends State<BodyMeasurementsSheet> {
  late String _localDate = widget.localDate;
  late final _draft = BodyMeasurementsDraft(
    widget.measurements.dayOf(_localDate),
  );
  late final Map<BodyMeasure, TextEditingController> _fields = {
    for (final measure in BodyMeasure.values)
      measure: TextEditingController(text: _draft.text(measure)),
  };
  late final Listenable _input = Listenable.merge(_fields.values);

  /// Ziele, die ein Fehler ins Bild holt, auch über der Tastatur.
  final _rowKeys = {
    for (final measure in BodyMeasure.values) measure: GlobalKey(),
  };
  final _failureKey = GlobalKey();

  Set<BodyMeasure> _invalid = const {};
  bool _saving = false;
  bool _failed = false;

  /// Zählt gescheiterte Versuche; ein erneuter Fehler wird wieder angesagt.
  int _failures = 0;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  void _changeDay(DateTime day) => setState(() {
    _localDate = LocalDay.of(day).toIso();
    _draft.changeDay(widget.measurements.dayOf(_localDate));
    for (final MapEntry(key: measure, value: field) in _fields.entries) {
      final text = _draft.text(measure);
      if (field.text != text) field.text = text;
    }
  });

  void _onChanged(BodyMeasure measure, String text) {
    _draft.edit(measure, text);
    if (_invalid.contains(measure)) {
      setState(() => _invalid = {..._invalid}..remove(measure));
    }
  }

  /// Der letzte frühere Wert; nach einem Tageswechsel der Wert des Tages, den
  /// die mitgenommene Eingabe verdeckt hat.
  String? _placeholder(BodyMeasure measure) =>
      switch (_draft.coveredValue(measure) ??
      widget.measurements.valueBefore(measure, _localDate)) {
        final value? => formatGermanNumber(value),
        null => null,
      };

  /// „bisher 90 cm“, wenn Sichern einen nie gezeigten Wert ersetzt.
  String? _replacedHint(BodyMeasure measure) =>
      switch (_draft.replacedValue(measure)) {
        final value? => 'bisher ${formatCentimeters(value)}',
        null => null,
      };

  Future<void> _save() async {
    final changes = _draft.changes;
    final invalid = _draft.invalid;
    setState(() {
      _invalid = invalid;
      _failed = false;
      _saving = invalid.isEmpty;
    });
    if (invalid.isNotEmpty) {
      _showInvalid(invalid.first);
      return;
    }
    final saved = await widget.measurements.save(_localDate, changes);
    if (!mounted) return;
    if (saved) {
      _closeSaved();
      return;
    }
    setState(() {
      _saving = false;
      _failed = true;
      _failures++;
    });
    scrollIntoViewAfterFrame(this, _failureKey);
  }

  /// Schließt das Sheet samt einer noch offenen Rückfrage. `pop(true)` allein
  /// träfe die Rückfrage und gälte dort als „Verwerfen“. Ist das Sheet schon
  /// verworfen und blendet nur noch aus, bleibt die Seite darunter stehen.
  void _closeSaved() {
    final sheet = ModalRoute.of(context);
    if (sheet == null || !sheet.isActive) return;
    Navigator.of(context)
      ..popUntil((route) => route == sheet)
      ..pop(true);
  }

  /// Der erste Fehler kann außerhalb des Bilds liegen: hinscrollen und für
  /// VoiceOver ansagen, denn die Zeile selbst meldet ihn nicht.
  void _showInvalid(BodyMeasure measure) {
    unawaited(GainerHaptics.warning());
    unawaited(
      gainerAnnounce(
        context,
        '${measure.label}: ${_limitText(measure)}',
        assertive: true,
      ),
    );
    scrollIntoViewAfterFrame(this, _rowKeys[measure]!);
  }

  static String _limitText(BodyMeasure measure) =>
      'Zwischen ${measure.minimum} und ${measure.maximum} cm, höchstens eine '
      'Nachkommastelle.';

  @override
  Widget build(BuildContext context) => GainerSheetDiscardGuard(
    isDirty: () => _draft.isDirty,
    listenable: _input,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerSheetHeader(
          title: 'Maße',
          trailing: ListenableBuilder(
            listenable: _input,
            builder: (context, _) => GainerPillButton(
              key: const ValueKey('measurements-save'),
              label: 'Sichern',
              isLoading: _saving,
              onPressed: _saving || !_draft.hasText ? null : _save,
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_failed)
                  GainerErrorText(
                    'Die Maße konnten nicht gesichert werden. Versuche es '
                    'noch einmal.',
                    key: _failureKey,
                    occurrence: _failures,
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                CheckInDateChips(
                  value: DateTime.parse(_localDate),
                  today: widget.today,
                  onChanged: _saving ? null : _changeDay,
                ),
                const SizedBox(height: GainerSpacing.m),
                _section('Rumpf', _torso),
                const SizedBox(height: GainerSpacing.l),
                _section(
                  'Arme und Beine',
                  _limbs,
                  footer:
                      'Leer heißt nicht gemessen. Miss immer an derselben '
                      'Stelle; das Band liegt an, ohne einzuschnüren.',
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _section(
    String header,
    List<BodyMeasure> measures, {
    String? footer,
  }) => GainerGroupedSection(
    header: header,
    footer: footer,
    children: [for (final measure in measures) _field(measure)],
  );

  Widget _field(BodyMeasure measure) => ListenableBuilder(
    listenable: _fields[measure]!,
    builder: (context, _) => GainerTextFieldRow(
      key: _rowKeys[measure],
      label: measure.label,
      controller: _fields[measure],
      placeholder: _placeholder(measure),
      unit: 'cm',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      fieldKey: ValueKey('measurements-${measure.name}'),
      errorText: _invalid.contains(measure) ? _limitText(measure) : null,
      hintText: _replacedHint(measure),
      onChanged: (text) => _onChanged(measure, text),
    ),
  );
}
