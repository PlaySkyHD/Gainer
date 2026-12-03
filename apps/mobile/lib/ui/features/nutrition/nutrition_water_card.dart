import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/nutrition/water_intake.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'nutrition_averages_view.dart';

/// Milliliter deutsch formatiert, z. B. `1.250`.
String formatWaterMl(int value) => formatNutritionNumber(value.toDouble());

/// Wasser des Tages: Menge und Ziel, Fortschritt und Schnellknöpfe (D8).
/// Antippen der Menge öffnet die Korrektur.
class NutritionWaterCard extends StatelessWidget {
  const NutritionWaterCard({
    required this.amountMl,
    required this.goalMl,
    required this.onAdd,
    required this.onEdit,
    this.error,
    super.key,
  });

  final int amountMl;
  final int goalMl;
  final ValueChanged<int> onAdd;
  final VoidCallback onEdit;

  /// Fehler der letzten Wasseränderung, unter den Knöpfen.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final label = '${formatWaterMl(amountMl)} / ${formatWaterMl(goalMl)} ml';
    final buttons = [
      for (final amount in WaterIntakeLimits.quickAmountsMl)
        GainerPillButton(
          key: ValueKey('nutrition-water-add-$amount'),
          label: '+$amount ml',
          variant: GainerPillVariant.tonal,
          compact: true,
          expand: !large,
          onPressed: WaterIntakeLimits.canAdd(amountMl, amount)
              ? () => onAdd(amount)
              : null,
        ),
    ];
    return GainerGroupedSection(
      children: [
        Semantics(
          liveRegion: true,
          // Bei großer Schrift steht die Menge unter dem Titel, sonst bricht
          // „Wasser“ mitten im Wort um.
          child: GainerListRow(
            key: const ValueKey('nutrition-water-amount'),
            title: 'Wasser',
            leadingIcon: CupertinoIcons.drop,
            value: large ? null : label,
            subtitle: large ? label : null,
            showChevron: true,
            onTap: onEdit,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.s,
            GainerSpacing.m,
            GainerSpacing.m,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GainerProgressBar(
                consumed: amountMl.toDouble(),
                target: goalMl.toDouble(),
                warnWhenExceeded: false,
              ),
              const SizedBox(height: GainerSpacing.s),
              // Bei großer Schrift brechen die Knöpfe um statt überzulaufen.
              if (large)
                Wrap(
                  spacing: GainerSpacing.xs,
                  runSpacing: GainerSpacing.xs,
                  children: buttons,
                )
              else
                Row(
                  children: [
                    for (var i = 0; i < buttons.length; i++) ...[
                      if (i > 0) const SizedBox(width: GainerSpacing.xs),
                      Expanded(child: buttons[i]),
                    ],
                  ],
                ),
              // Fehler mit Fehlersymbol (Spec 3.4), angesagt und spürbar.
              if (error case final message?)
                GainerErrorText(
                  message,
                  key: const ValueKey('nutrition-water-error'),
                  padding: const EdgeInsets.only(top: GainerSpacing.xs),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Speichert die Tagesmenge; liefert null bei Erfolg, sonst die Fehlermeldung.
typedef WaterAmountSave = Future<String?> Function(int amountMl);

/// Speichert das Tagesziel (gerätelokal, ohne Sync).
typedef WaterGoalSave = Future<void> Function(int goalMl);

/// Öffnet das Sheet „Wasser“: Tagesmenge korrigieren und, mit [goalMl] und
/// [onGoalSave], das Tagesziel setzen. Gelingt [onSave], schließt das Sheet;
/// sonst bleibt es offen und zeigt den Fehler.
Future<void> showWaterAmountSheet(
  BuildContext context, {
  required int currentMl,
  required WaterAmountSave onSave,
  int? goalMl,
  WaterGoalSave? onGoalSave,
}) => showGainerSheet<void>(
  context: context,
  builder: (_) => WaterAmountSheet(
    currentMl: currentMl,
    onSave: onSave,
    goalMl: goalMl,
    onGoalSave: onGoalSave,
  ),
);

/// Inhalt des Sheets „Wasser“; öffentlich für Tests und Vorschauen. Seit
/// die Einstellungsseite entfallen ist, steht hier auch das Tagesziel.
class WaterAmountSheet extends StatefulWidget {
  const WaterAmountSheet({
    required this.currentMl,
    required this.onSave,
    this.goalMl,
    this.onGoalSave,
    super.key,
  });

  final int currentMl;
  final WaterAmountSave onSave;

  /// Aktuelles Tagesziel; ohne [onGoalSave] fehlt die Zeile.
  final int? goalMl;
  final WaterGoalSave? onGoalSave;

  @override
  State<WaterAmountSheet> createState() => _WaterAmountSheetState();
}

class _WaterAmountSheetState extends State<WaterAmountSheet> {
  late final _amount = TextEditingController(text: '${widget.currentMl}');
  late final _goal = TextEditingController(text: '${widget.goalMl ?? ''}');
  bool _saving = false;
  String? _saveError;

  bool get _showsGoal => widget.goalMl != null && widget.onGoalSave != null;

  @override
  void dispose() {
    _amount.dispose();
    _goal.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_amount.text.trim());

  int? get _goalValue => int.tryParse(_goal.text.trim());

  bool get _valid {
    final value = _value;
    return value != null && WaterIntakeLimits.isValidDaily(value);
  }

  bool get _goalValid {
    if (!_showsGoal) return true;
    final goal = _goalValue;
    return goal != null && WaterIntakeLimits.isValidGoal(goal);
  }

  String? get _error => _amount.text.trim().isEmpty || _valid
      ? null
      : 'Erlaubt sind 0 bis ${formatWaterMl(WaterIntakeLimits.maxDailyMl)} ml.';

  String? get _goalError => _goal.text.trim().isEmpty || _goalValid
      ? null
      : 'Erlaubt sind ${formatWaterMl(WaterIntakeLimits.minGoalMl)} bis '
            '${formatWaterMl(WaterIntakeLimits.maxGoalMl)} ml.';

  /// Speichert ein geändertes, gültiges Tagesziel. Liefert false, wenn der
  /// lokale Speicher es ablehnt; dann steht der Fehler im Sheet.
  Future<bool> _saveGoal(int goal) async {
    try {
      await widget.onGoalSave?.call(goal);
      return true;
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Tagesziel nicht gesichert. Bitte versuche es erneut.';
        });
      }
      return false;
    }
  }

  /// Speichert die Tagesmenge [value] und mit [withGoal] ein geändertes,
  /// gültiges Tagesziel. Scheitert das Ziel, bleibt auch die Menge
  /// unverändert.
  Future<void> _save(int value, {bool withGoal = true}) async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    // Das Ziel ist gerätelokal und gilt sofort, ohne Sync. Bleibt die Menge
    // gleich, wird sie nicht erneut gespeichert: Sonst entstünde eine
    // Sync-Mutation nur für das Ziel.
    final goal = _goalValue;
    if (withGoal &&
        _showsGoal &&
        _goalValid &&
        goal != widget.goalMl &&
        goal != null) {
      if (!await _saveGoal(goal) || !mounted) return;
      if (value == widget.currentMl) {
        Navigator.of(context).pop();
        unawaited(showGainerConfirmation(context, 'Tagesziel gesichert.'));
        return;
      }
    }
    final error = await widget.onSave(value);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _saveError = error;
      });
    }
  }

  /// Zurücksetzen verwirft die ganze Tagesmenge; deshalb fragt es nach. Es
  /// ändert nur die Menge, ein eingetipptes Tagesziel bleibt ungespeichert.
  Future<void> _confirmReset() async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Wasser zurücksetzen?',
      message:
          'Die ${formatWaterMl(widget.currentMl)} ml dieses Tages werden auf 0 ml gesetzt.',
      deleteLabel: 'Zurücksetzen',
    );
    if (!confirmed || !mounted) return;
    await _save(0, withGoal: false);
  }

  /// Tagesziel in ml (250 bis 10.000), gilt nur auf diesem Gerät.
  Widget _goalSection() => GainerGroupedSection(
    footer: 'Gilt nur auf diesem iPhone.',
    children: [
      GainerTextFieldRow(
        label: 'Tagesziel',
        unit: 'ml',
        controller: _goal,
        fieldKey: const ValueKey('nutrition-water-goal'),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
        onChanged: (_) => setState(() {}),
        errorText: _goalError,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: 'Wasser',
            // Der kurze Titel lässt „Sichern“ auch bei großer Schrift ganz.
            compactTrailing: true,
            trailing: GainerPillButton(
              key: const ValueKey('nutrition-water-save'),
              label: 'Sichern',
              isLoading: _saving,
              onPressed: _valid && _goalValid && !_saving
                  ? () => _save(_value!)
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.m,
              GainerSpacing.m,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_saveError case final message?)
                  GainerErrorText(
                    message,
                    key: const ValueKey('nutrition-water-save-error'),
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                GainerGroupedSection(
                  footer:
                      'Korrigiere die Menge des Tages, etwa wenn ein Glas '
                      'doppelt gezählt ist.',
                  children: [
                    GainerTextFieldRow(
                      label: 'Tagesmenge',
                      unit: 'ml',
                      controller: _amount,
                      fieldKey: const ValueKey('nutrition-water-field'),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(5),
                      ],
                      onChanged: (_) => setState(() {}),
                      errorText: _error,
                    ),
                  ],
                ),
                if (_showsGoal) ...[
                  const SizedBox(height: GainerSpacing.m),
                  _goalSection(),
                ],
                const SizedBox(height: GainerSpacing.l),
                GainerPillButton(
                  key: const ValueKey('nutrition-water-reset'),
                  label: 'Auf 0 ml zurücksetzen',
                  variant: GainerPillVariant.destructive,
                  expand: true,
                  onPressed: widget.currentMl == 0 || _saving
                      ? null
                      : _confirmReset,
                ),
                if (widget.currentMl == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: GainerSpacing.xs),
                    child: Text(
                      'Für diesen Tag ist noch kein Wasser erfasst.',
                      textAlign: TextAlign.center,
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
