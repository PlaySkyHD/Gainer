import 'package:flutter/cupertino.dart';

import '../../../data/repositories/health/check_in_health_coordinator.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../core/components/components.dart';

/// Fußnote unter der fettfreien Masse.
const leanBodyMassFootnote =
    'Alles außer Fett: Muskeln, Knochen, Wasser, Organe. Nicht die '
    'Muskelmasse deiner Waage.';

/// Eingabe von Körperfett (%) und fettfreier Masse im Check-in-Formular.
///
/// Gespeicherte Werte haben Vorrang. Apple Health füllt nur Felder, die leer
/// sind und noch nie bearbeitet wurden; eine verspätete Health-Antwort
/// überschreibt weder eine Eingabe noch ein bewusstes Leeren.
class CheckInBodyComposition {
  final TextEditingController bodyFat = TextEditingController();
  final TextEditingController leanMass = TextEditingController();
  bool _bodyFatEdited = false;
  bool _leanMassEdited = false;
  String? _healthBodyFatText;
  String? _healthLeanMassText;

  void dispose() {
    bodyFat.dispose();
    leanMass.dispose();
  }

  /// Setzt das Formular auf den gespeicherten Check-in zurück (neuer Tag).
  void reset(DailyCheckIn? existing, double Function(double kg) fromKg) {
    _bodyFatEdited = false;
    _leanMassEdited = false;
    _healthBodyFatText = null;
    _healthLeanMassText = null;
    bodyFat.text = existing?.bodyFatPercent == null
        ? ''
        : editableNumber(existing!.bodyFatPercent!);
    leanMass.text = existing?.leanBodyMassKg == null
        ? ''
        : editableNumber(fromKg(existing!.leanBodyMassKg!));
  }

  void markBodyFatEdited() => _bodyFatEdited = true;

  void markLeanMassEdited() => _leanMassEdited = true;

  /// Übernimmt Health-Werte in leere, nie bearbeitete Felder. Ungültige Proben
  /// und eine fettfreie Masse ab dem Gewicht ([weightKg], falls bekannt) werden
  /// nicht vorbelegt. Liefert true, wenn sich ein Feld geändert hat.
  bool applyHealth(
    CheckInHealthSnapshot health, {
    required double Function(double kg) fromKg,
    required double? weightKg,
  }) {
    var changed = false;
    final fat = health.bodyFatPercent;
    if (!_bodyFatEdited &&
        bodyFat.text.trim().isEmpty &&
        fat != null &&
        fat >= 2 &&
        fat <= 70) {
      _healthBodyFatText = bodyFat.text = editableNumber(fat);
      changed = true;
    }
    final lean = health.leanBodyMassKg;
    if (!_leanMassEdited &&
        leanMass.text.trim().isEmpty &&
        lean != null &&
        lean > 0 &&
        (weightKg == null || lean < weightKg)) {
      _healthLeanMassText = leanMass.text = editableNumber(fromKg(lean));
      changed = true;
    }
    return changed;
  }

  /// Rechnet die Eingaben in die neue Einheit um (nur die fettfreie Masse).
  void changeUnit(double Function(double value) convert) {
    final value = _parse(leanMass);
    if (value != null) leanMass.text = editableNumber(convert(value));
  }

  bool get bodyFatFromHealth =>
      _healthBodyFatText != null && bodyFat.text == _healthBodyFatText;

  bool get leanMassFromHealth =>
      _healthLeanMassText != null && leanMass.text == _healthLeanMassText;

  /// Fußzeile unter den Feldern: Health-Kennzeichnung und Fußnote.
  String footer() => [
    if (bodyFatFromHealth) 'Körperfett aus Apple Health',
    if (leanMassFromHealth) 'Fettfreie Masse aus Apple Health',
    leanBodyMassFootnote,
  ].join('\n');

  /// Eingabe für das Repository. Ein leeres Feld leert den gespeicherten Wert
  /// ausdrücklich; unlesbare Eingabe wird NaN und scheitert an der Prüfung.
  ({double? bodyFat, bool clearBodyFat, double? leanMassKg, bool clearLeanMass})
  input(DailyCheckIn? existing, double Function(double value) toKg) {
    final fat = _parse(bodyFat);
    final lean = _parse(leanMass);
    final fatEmpty = bodyFat.text.trim().isEmpty;
    final leanEmpty = leanMass.text.trim().isEmpty;
    return (
      bodyFat: fatEmpty ? null : fat ?? double.nan,
      clearBodyFat: fatEmpty && existing?.bodyFatPercent != null,
      leanMassKg: leanEmpty ? null : toKg(lean ?? double.nan),
      clearLeanMass: leanEmpty && existing?.leanBodyMassKg != null,
    );
  }

  /// Zwei Zeilen unter dem Gewicht: Körperfett (%) und fettfreie Masse.
  Widget section({
    required String unitLabel,
    required Map<String, String> errors,
  }) => ListenableBuilder(
    listenable: Listenable.merge([bodyFat, leanMass]),
    builder: (context, _) => GainerGroupedSection(
      key: const ValueKey('body-checkin-composition'),
      footer: footer(),
      children: [
        GainerTextFieldRow(
          label: 'Körperfett',
          controller: bodyFat,
          placeholder: 'Optional',
          unit: '%',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: errors['bodyFatPercent'],
          fieldKey: const ValueKey('body-checkin-body-fat'),
          onChanged: (_) => markBodyFatEdited(),
        ),
        GainerTextFieldRow(
          label: 'Fettfreie Masse',
          controller: leanMass,
          placeholder: 'Optional',
          unit: unitLabel,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: errors['leanBodyMassKg'],
          fieldKey: const ValueKey('body-checkin-lean-mass'),
          onChanged: (_) => markLeanMassEdited(),
        ),
      ],
    ),
  );

  static double? _parse(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));
}

/// Zahl mit Komma für ein Eingabefeld, ohne überflüssige Nullen („15,2“).
String editableNumber(double value) {
  final text = value.toStringAsFixed(2);
  final trimmed = text.contains('.')
      ? text.replaceFirst(RegExp(r'\.?0+$'), '')
      : text;
  return trimmed.replaceAll('.', ',');
}
