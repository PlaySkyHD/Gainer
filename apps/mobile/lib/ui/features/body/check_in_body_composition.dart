import 'package:flutter/cupertino.dart';

import '../../../data/repositories/health/check_in_health_coordinator.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Kurze Erklärung unter der fettfreien Masse.
const leanBodyMassFootnote =
    'Fettfreie Masse: alles außer Fett, nicht die Muskelmasse der Waage.';

/// Eingabe von Körperfett (%) und fettfreier Masse im Check-in-Formular.
///
/// Gespeicherte Werte haben Vorrang. Apple Health füllt nur Felder, die leer
/// sind und noch nie bearbeitet wurden; eine verspätete Health-Antwort
/// überschreibt weder eine Eingabe noch ein bewusstes Leeren.
class CheckInBodyComposition {
  final TextEditingController bodyFat = TextEditingController();
  final TextEditingController leanMass = TextEditingController();

  /// Aufgeklappt unter „Weitere Messwerte“; offen, sobald Werte da sind.
  final ValueNotifier<bool> expanded = ValueNotifier(false);
  bool _bodyFatEdited = false;
  bool _leanMassEdited = false;
  String? _healthBodyFatText;
  String? _healthLeanMassText;

  void dispose() {
    bodyFat.dispose();
    leanMass.dispose();
    expanded.dispose();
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
    expanded.value = hasValues;
  }

  bool get hasValues =>
      bodyFat.text.trim().isNotEmpty || leanMass.text.trim().isNotEmpty;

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
    if (changed) expanded.value = true;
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

  /// Fußzeile unter den Feldern: Herkunft aus Apple Health und Erklärung.
  String footer() {
    final fromHealth = [
      if (bodyFatFromHealth) 'Körperfett',
      if (leanMassFromHealth) 'fettfreie Masse',
    ];
    return [
      if (fromHealth.isNotEmpty) '${fromHealth.join(' und ')} aus Apple Health',
      leanBodyMassFootnote,
    ].join('\n');
  }

  /// Eingabe für das Repository. Ein leeres Feld leert den gespeicherten Wert
  /// ausdrücklich; unlesbare Eingabe wird NaN und scheitert an der Prüfung.
  BodyCompositionInput input(
    DailyCheckIn? existing,
    double Function(double value) toKg,
  ) {
    final fatEmpty = bodyFat.text.trim().isEmpty;
    final leanEmpty = leanMass.text.trim().isEmpty;
    return BodyCompositionInput(
      bodyFatPercent: fatEmpty ? null : _parse(bodyFat) ?? double.nan,
      clearBodyFat: fatEmpty && existing?.bodyFatPercent != null,
      leanBodyMassKg: leanEmpty ? null : toKg(_parse(leanMass) ?? double.nan),
      clearLeanBodyMass: leanEmpty && existing?.leanBodyMassKg != null,
    );
  }

  /// „Weitere Messwerte“: eingeklappt eine Zeile mit den Werten, aufgeklappt
  /// Körperfett (%) und fettfreie Masse. Feldfehler klappen sie auf.
  Widget section({
    required String unitLabel,
    required Map<String, String> errors,
  }) => ListenableBuilder(
    listenable: Listenable.merge([bodyFat, leanMass, expanded]),
    builder: (context, _) {
      final hasErrors =
          errors.containsKey('bodyFatPercent') ||
          errors.containsKey('leanBodyMassKg');
      final open = expanded.value || hasErrors;
      return GainerGroupedSection(
        key: const ValueKey('body-checkin-composition'),
        footer: open ? footer() : null,
        children: [
          _toggleRow(context, open: open, unitLabel: unitLabel),
          if (open) ...[
            GainerTextFieldRow(
              label: 'Körperfett',
              controller: bodyFat,
              placeholder: 'Optional',
              unit: '%',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              errorText: errors['bodyFatPercent'],
              fieldKey: const ValueKey('body-checkin-body-fat'),
              onChanged: (_) => markBodyFatEdited(),
            ),
            GainerTextFieldRow(
              label: 'Fettfreie Masse',
              controller: leanMass,
              placeholder: 'Optional',
              unit: unitLabel,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              errorText: errors['leanBodyMassKg'],
              fieldKey: const ValueKey('body-checkin-lean-mass'),
              onChanged: (_) => markLeanMassEdited(),
            ),
          ],
        ],
      );
    },
  );

  Widget _toggleRow(
    BuildContext context, {
    required bool open,
    required String unitLabel,
  }) {
    final colors = GainerDesign.colorsOf(context);
    final summary = [
      if (bodyFat.text.trim().isNotEmpty) '${bodyFat.text.trim()} %',
      if (leanMass.text.trim().isNotEmpty) '${leanMass.text.trim()} $unitLabel',
    ].join(' · ');
    return Semantics(
      expanded: open,
      child: GainerListRow(
        key: const ValueKey('body-checkin-more'),
        title: 'Weitere Messwerte',
        // Eingeklappt sagt die Zeile, was darunter liegt, oder zeigt die Werte.
        subtitle: open
            ? null
            : summary.isEmpty
            ? 'Körperfett, fettfreie Masse'
            : summary,
        trailing: AnimatedRotation(
          turns: open ? .5 : 0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: Icon(
            CupertinoIcons.chevron_down,
            size: 16,
            color: colors.placeholderText,
          ),
        ),
        onTap: () {
          GainerHaptics.selection();
          expanded.value = !open;
        },
      ),
    );
  }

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
