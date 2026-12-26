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
import 'body_measurements_view_model.dart';

/// Formular „Maße“ für [localDate], ohne Angabe für heute.
Future<void> showBodyMeasurementsSheet(
  BuildContext context, {
  required BodyMeasurementsViewModel measurements,
  required DateTime today,
  String? localDate,
}) async {
  final saved = await showGainerSheet<bool>(
    context: context,
    builder: (_) => BodyMeasurementsSheet(
      measurements: measurements,
      today: today,
      localDate: localDate ?? LocalDay.of(today).toIso(),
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
  late Map<BodyMeasure, String> _stored = _storedTexts();
  late final Map<BodyMeasure, TextEditingController> _fields = {
    for (final measure in BodyMeasure.values)
      measure: TextEditingController(text: _stored[measure]),
  };
  late final Listenable _input = Listenable.merge(_fields.values);

  /// Ziele, die ein Fehler ins Bild holt, auch über der Tastatur.
  final _rowKeys = {
    for (final measure in BodyMeasure.values) measure: GlobalKey(),
  };
  final _failureKey = GlobalKey();

  /// Vom Nutzer bearbeitete Felder; wer zum Stand des Tages zurücktippt, nimmt
  /// das zurück. Sie behalten beim Datumswechsel ihren Text, auch wenn er dem
  /// Wert des neuen Tages gleicht.
  final _edited = <BodyMeasure>{};

  /// Felder, deren Eingabe vom vorigen Tag stammt. Wer sie leert, nimmt nur
  /// die Eingabe zurück: Den Wert dieses Tages hat das Feld nie gezeigt.
  final _carried = <BodyMeasure>{};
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

  Map<BodyMeasure, String> _storedTexts() {
    final day = widget.measurements.dayOf(_localDate);
    return {
      for (final measure in BodyMeasure.values)
        measure: switch (day?[measure]) {
          final value? => formatGermanNumber(value),
          null => '',
        },
    };
  }

  /// Bearbeitet und verschieden vom Stand des Tages: wird gespeichert.
  bool _isChanged(BodyMeasure measure) =>
      _edited.contains(measure) && !_isStored(measure, _fields[measure]!.text);

  /// Ob [text] dem Stand des Tages gleicht, auch als „82.5“ oder „82,50“.
  bool _isStored(BodyMeasure measure, String text) {
    final stored = _stored[measure]!;
    if (text.trim() == stored) return true;
    final value = measure.parse(text);
    return value != null && value == measure.parse(stored);
  }

  bool get _isDirty => BodyMeasure.values.any(_isChanged);

  bool get _hasValue =>
      _fields.values.any((field) => field.text.trim().isNotEmpty);

  /// Bearbeitete Felder bleiben, die übrigen zeigen den neuen Tag. Ein
  /// geleertes Feld geht nicht mit, sonst löschte es dort einen Wert.
  void _changeDay(DateTime day) => setState(() {
    _localDate = LocalDay.of(day).toIso();
    _stored = _storedTexts();
    _edited.removeWhere((measure) => _fields[measure]!.text.trim().isEmpty);
    for (final measure in BodyMeasure.values) {
      if (!_edited.contains(measure)) {
        _fields[measure]!.text = _stored[measure]!;
      }
    }
    _carried
      ..clear()
      ..addAll(_edited);
  });

  void _onChanged(BodyMeasure measure, String text) {
    final withdrawn = text.trim().isEmpty && _carried.contains(measure);
    if (withdrawn || _isStored(measure, text)) {
      _edited.remove(measure);
    } else {
      _edited.add(measure);
    }
    if (_invalid.contains(measure)) {
      setState(() => _invalid = {..._invalid}..remove(measure));
    }
  }

  /// Der letzte frühere Wert; nach einem Tageswechsel der Wert des Tages, den
  /// die mitgenommene Eingabe verdeckt hat.
  String? _placeholder(BodyMeasure measure) {
    final stored = _stored[measure]!;
    if (_carried.contains(measure) && stored.isNotEmpty) return stored;
    return switch (widget.measurements.valueBefore(measure, _localDate)) {
      final value? => formatGermanNumber(value),
      null => null,
    };
  }

  Future<void> _save() async {
    final changes = <BodyMeasure, double?>{};
    final invalid = <BodyMeasure>{};
    for (final measure in BodyMeasure.values.where(_isChanged)) {
      final text = _fields[measure]!.text;
      final value = measure.parse(text);
      if (value == null && text.trim().isNotEmpty) invalid.add(measure);
      changes[measure] = value;
    }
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
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _failed = true;
      _failures++;
    });
    scrollIntoViewAfterFrame(this, _failureKey);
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
    isDirty: () => _isDirty,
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
              onPressed: _saving || !_hasValue ? null : _save,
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

  Widget _field(BodyMeasure measure) => GainerTextFieldRow(
    key: _rowKeys[measure],
    label: measure.label,
    controller: _fields[measure],
    placeholder: _placeholder(measure),
    unit: 'cm',
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    fieldKey: ValueKey('measurements-${measure.name}'),
    errorText: _invalid.contains(measure) ? _limitText(measure) : null,
    onChanged: (text) => _onChanged(measure, text),
  );
}
