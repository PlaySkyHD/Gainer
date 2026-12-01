import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'energy_calculator_labels.dart';

/// Ergebnis des Einheiten-Sheets.
sealed class EnergySessionResult {
  const EnergySessionResult();
}

final class EnergySessionSaved extends EnergySessionResult {
  const EnergySessionSaved(this.session);

  final EnergySession session;
}

final class EnergySessionRemoved extends EnergySessionResult {
  const EnergySessionRemoved();
}

/// Bearbeitet eine regelmäßige Einheit des Rechners; ohne [initial] legt es
/// eine neue an. Null heißt abgebrochen.
Future<EnergySessionResult?> showEnergySessionSheet(
  BuildContext context, {
  EnergySession? initial,
}) => showGainerSheet<EnergySessionResult>(
  context: context,
  builder: (_) => EnergySessionSheet(initial: initial),
);

/// Art, Häufigkeit pro Woche, Dauer und Intensität einer Einheit.
class EnergySessionSheet extends StatefulWidget {
  const EnergySessionSheet({this.initial, super.key});

  final EnergySession? initial;

  @override
  State<EnergySessionSheet> createState() => _EnergySessionSheetState();
}

class _EnergySessionSheetState extends State<EnergySessionSheet> {
  static const _maxPerWeek = 21.0;
  static const _minMinutes = 5;
  static const _maxMinutes = 180;

  late String _kind = widget.initial?.kind ?? EnergyActivityKinds.strength;
  late EnergyIntensity _intensity =
      widget.initial?.intensity ?? EnergyIntensity.moderate;
  late final _perWeek = TextEditingController(
    text: switch (widget.initial) {
      final session? => formatGermanNumber(session.perWeek, maxDecimals: 2),
      null => '',
    },
  );
  late final _minutes = TextEditingController(
    text: widget.initial?.minutes.toString() ?? '',
  );

  @override
  void dispose() {
    _perWeek.dispose();
    _minutes.dispose();
    super.dispose();
  }

  /// Über 0 bis 21 mit höchstens zwei Nachkommastellen, wie der Rechner.
  double? get _perWeekValue {
    final value = double.tryParse(_perWeek.text.trim().replaceAll(',', '.'));
    if (value == null || value <= 0 || value > _maxPerWeek) return null;
    final hundredths = value * 100;
    return (hundredths - hundredths.roundToDouble()).abs() < 1e-9
        ? value
        : null;
  }

  int? get _minutesValue {
    final value = int.tryParse(_minutes.text.trim());
    if (value == null || value < _minMinutes || value > _maxMinutes) {
      return null;
    }
    return value;
  }

  EnergySession? get _session {
    final perWeek = _perWeekValue;
    final minutes = _minutesValue;
    if (perWeek == null || minutes == null) return null;
    return EnergySession(
      kind: _kind,
      perWeek: perWeek,
      minutes: minutes,
      intensity: _intensity,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerSheetHeader(
          title: widget.initial == null ? 'Einheit hinzufügen' : 'Einheit',
          trailing: GainerPillButton(
            key: const ValueKey('energy-session-save'),
            label: 'Sichern',
            onPressed: session == null
                ? null
                : () => Navigator.of(context)
                      .pop<EnergySessionResult>(EnergySessionSaved(session)),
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
              children: _sections(context),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _sections(BuildContext context) => [
    GainerGroupedSection(
      footer: _footer(),
      children: [
        GainerTextFieldRow(
          label: 'Pro Woche',
          unit: '×',
          controller: _perWeek,
          placeholder: 'z. B. 2',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          fieldKey: const ValueKey('energy-session-per-week'),
          onChanged: (_) => setState(() {}),
        ),
        GainerTextFieldRow(
          label: 'Dauer',
          unit: 'min',
          controller: _minutes,
          placeholder: 'z. B. 60',
          keyboardType: TextInputType.number,
          fieldKey: const ValueKey('energy-session-minutes'),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.m),
    const GainerSectionHeader(title: 'Intensität'),
    const SizedBox(height: GainerSpacing.xs),
    GainerSegmentedControl<EnergyIntensity>(
      key: const ValueKey('energy-session-intensity'),
      options: {
        for (final intensity in EnergyIntensity.values)
          intensity: EnergyLabels.intensity(intensity),
      },
      value: _intensity,
      onChanged: (value) => setState(() => _intensity = value),
    ),
    const SizedBox(height: GainerSpacing.m),
    GainerGroupedSection(
      header: 'Art',
      children: [
        for (final kind in EnergyLabels.sessionKinds)
          GainerListRow(
            key: ValueKey('energy-session-kind-$kind'),
            title: EnergyLabels.sessionKind(kind),
            selected: kind == _kind,
            onTap: () => setState(() => _kind = kind),
          ),
      ],
    ),
    if (widget.initial != null) ...[
      const SizedBox(height: GainerSpacing.m),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('energy-session-remove'),
            title: 'Einheit entfernen',
            isDestructive: true,
            onTap: () =>
                Navigator.of(context)
                    .pop<EnergySessionResult>(const EnergySessionRemoved()),
          ),
        ],
      ),
    ],
  ];

  /// Erklärt die Grenzen, sobald eine Eingabe nicht passt.
  String? _footer() {
    final perWeekGiven = _perWeek.text.trim().isNotEmpty;
    final minutesGiven = _minutes.text.trim().isNotEmpty;
    return [
      if (perWeekGiven && _perWeekValue == null)
        'Pro Woche: über 0 bis 21, höchstens zwei Nachkommastellen.',
      if (minutesGiven && _minutesValue == null) 'Dauer: 5 bis 180 Minuten.',
    ].join('\n').nullIfEmpty;
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
