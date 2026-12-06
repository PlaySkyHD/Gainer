import 'package:flutter/cupertino.dart';

import '../../../data/repositories/profile/personal_data.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_settings.dart';
import '../../../domain/models/nutrition/nutrition.dart' show NutritionTime;
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import 'caffeine_half_life_estimate_sheet.dart';
import 'personal_data_view_model.dart';

/// Öffnet die Koffein-Einstellungen als eigene Seite, etwa aus dem
/// Koffein-Sheet des Ernährungstags. Dieselben Zeilen stehen auf
/// „Persönliche Daten“.
Future<void> openCaffeineSettings(
  BuildContext context,
  PersonalData personalData,
) => pushSingleInstance<void>(
  context,
  key: 'caffeine-settings',
  fullscreenDialog: false,
  builder: (_) => CaffeineSettingsScreen(personalData: personalData),
);

/// Seite „Koffein“ mit Halbwertszeit, Schlafenszeit und Toleranz.
class CaffeineSettingsScreen extends StatefulWidget {
  const CaffeineSettingsScreen({required this.personalData, super.key});

  final PersonalData personalData;

  @override
  State<CaffeineSettingsScreen> createState() => _CaffeineSettingsScreenState();
}

class _CaffeineSettingsScreenState extends State<CaffeineSettingsScreen> {
  late final PersonalDataViewModel _model = PersonalDataViewModel(
    widget.personalData,
  );

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => GainerScaffold(
      title: 'Koffein',
      // Der Seitentitel nennt die Gruppe schon.
      children: [CaffeineSettingsSection(model: _model, header: null)],
    ),
  );
}

/// Gruppe „Koffein“: die wirksamen Werte, „Standard“, solange keiner
/// gewählt ist. Jede Änderung speichert sofort im Profil.
class CaffeineSettingsSection extends StatelessWidget {
  const CaffeineSettingsSection({
    required this.model,
    this.header = 'Koffein',
    super.key,
  });

  final PersonalDataViewModel model;
  final String? header;

  static const _standard = 'Standard';

  @override
  Widget build(BuildContext context) {
    final stored = model.caffeineValues;
    return GainerGroupedSection(
      header: header,
      footer:
          'Für die geschätzte Koffeinkurve im Ernährungstag. Wie schnell '
          'Koffein abgebaut wird, ist sehr individuell.',
      children: [
        GainerListRow(
          key: const ValueKey('caffeine-half-life'),
          title: 'Halbwertszeit',
          subtitle: stored.halfLifeHours == null ? _standard : null,
          value: model.caffeineHalfLifeLabel,
          showChevron: true,
          onTap: () => _editHalfLife(context),
        ),
        GainerListRow(
          key: const ValueKey('caffeine-bedtime'),
          title: 'Schlafenszeit',
          subtitle: stored.bedtime == null ? _standard : null,
          value: model.caffeineBedtimeLabel,
          showChevron: true,
          onTap: () => _editBedtime(context),
        ),
        GainerListRow(
          key: const ValueKey('caffeine-tolerance'),
          title: 'Toleranz',
          subtitle: stored.toleranceMilligrams == null ? _standard : null,
          value: model.caffeineToleranceLabel,
          showChevron: true,
          onTap: () => _editTolerance(context),
        ),
      ],
    );
  }

  Future<void> _editHalfLife(BuildContext context) => showGainerSheet<void>(
    context: context,
    builder: (_) => CaffeineSettingSheet<double>(
      title: 'Halbwertszeit',
      initial: model.caffeine.halfLifeHours,
      caption:
          'Erlaubt sind 1,5 bis 10 Stunden in Schritten von 0,5 Stunden. '
          'Standard 5 h.',
      editor: (value, onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CaffeineStepper(
            valueKey: const ValueKey('caffeine-half-life-value'),
            label: formatCaffeineHalfLife(value),
            spokenUnit: '${formatGermanNumber(value)} Stunden',
            onDecrease: value > CaffeineLimits.minHalfLifeHours
                ? () => onChanged(value - CaffeineLimits.halfLifeStepHours)
                : null,
            onIncrease: value < CaffeineLimits.maxHalfLifeHours
                ? () => onChanged(value + CaffeineLimits.halfLifeStepHours)
                : null,
            stepLabel: '0,5 Stunden',
          ),
          const SizedBox(height: GainerSpacing.s),
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              label: 'Halbwertszeit schätzen',
              button: true,
              onTap: () => _estimateHalfLife(context, onChanged),
              excludeSemantics: true,
              child: GainerTextAction(
                key: const ValueKey('caffeine-half-life-estimate'),
                label: 'Schätzen',
                onPressed: () => _estimateHalfLife(context, onChanged),
              ),
            ),
          ),
        ],
      ),
      onSave: model.saveCaffeineHalfLife,
    ),
  );

  /// Der Assistent speichert ein neues Ergebnis selbst; der −/+-Wert folgt
  /// ihm, damit „Sichern“ es nicht wieder überschreibt. Das gilt auch, wenn
  /// das Sheet während des Speicherns weggewischt wurde.
  Future<void> _estimateHalfLife(
    BuildContext context,
    ValueChanged<double> onChanged,
  ) async {
    double? saving;
    final hours = await showCaffeineHalfLifeEstimate(
      context,
      current: model.caffeine.halfLifeHours,
      onSave: (hours) async {
        saving = hours;
        final error = await model.saveCaffeineHalfLife(hours);
        if (error != null) saving = null;
        return error;
      },
    );
    if (hours ?? saving case final value?) onChanged(value);
  }

  Future<void> _editTolerance(BuildContext context) => showGainerSheet<void>(
    context: context,
    builder: (_) => CaffeineSettingSheet<int>(
      title: 'Toleranz',
      initial: model.caffeine.toleranceMilligrams,
      caption:
          'Restmenge zur Schlafenszeit, ab der die App einen Hinweis zeigt. '
          'Erlaubt sind 0 bis 200 mg in Schritten von 5 mg. Standard 30 mg.',
      editor: (value, onChanged) => _CaffeineStepper(
        valueKey: const ValueKey('caffeine-tolerance-value'),
        label: '$value mg',
        spokenUnit: '$value Milligramm',
        onDecrease: value > CaffeineLimits.minToleranceMilligrams
            ? () => onChanged(value - CaffeineLimits.toleranceStepMilligrams)
            : null,
        onIncrease: value < CaffeineLimits.maxToleranceMilligrams
            ? () => onChanged(value + CaffeineLimits.toleranceStepMilligrams)
            : null,
        stepLabel: '5 Milligramm',
      ),
      onSave: model.saveCaffeineTolerance,
    ),
  );

  Future<void> _editBedtime(BuildContext context) => showGainerSheet<void>(
    context: context,
    builder: (_) => CaffeineSettingSheet<NutritionTime>(
      title: 'Schlafenszeit',
      initial: model.caffeine.bedtime,
      caption: 'Vor 12:00 gilt sie als nach Mitternacht. Standard 23:00 Uhr.',
      editor: (value, onChanged) => GainerTimeOfDayPicker(
        minuteOfDay: value.hour * 60 + value.minute,
        onChanged: (minutes) =>
            onChanged(NutritionTime(minutes ~/ 60, minutes % 60)),
      ),
      onSave: model.saveCaffeineBedtime,
    ),
  );
}

/// Sheet für eine Koffein-Einstellung: Auswahl, „Sichern“ und „Standard
/// verwenden“ (leert die Angabe).
class CaffeineSettingSheet<T extends Object> extends StatefulWidget {
  const CaffeineSettingSheet({
    required this.title,
    required this.initial,
    required this.caption,
    required this.editor,
    required this.onSave,
    super.key,
  });

  final String title;
  final T initial;
  final String caption;
  final Widget Function(T value, ValueChanged<T> onChanged) editor;

  /// Speichert den Wert (null: Standard); liefert einen Fehlertext oder
  /// null.
  final Future<String?> Function(T? value) onSave;

  @override
  State<CaffeineSettingSheet<T>> createState() =>
      _CaffeineSettingSheetState<T>();
}

class _CaffeineSettingSheetState<T extends Object>
    extends State<CaffeineSettingSheet<T>> {
  late T _value = widget.initial;
  bool _saving = false;
  String? _error;

  Future<void> _save(T? value) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(value);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: GainerSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: widget.title,
            trailing: GainerPillButton(
              key: const ValueKey('caffeine-setting-save'),
              label: 'Sichern',
              compact: true,
              isLoading: _saving,
              onPressed: _saving ? null : () => _save(_value),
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
                if (_error case final message?)
                  GainerErrorText(
                    message,
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                widget.editor(_value, (next) => setState(() => _value = next)),
                const SizedBox(height: GainerSpacing.m),
                Text(
                  widget.caption,
                  style: GainerTypography.footnote.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                const SizedBox(height: GainerSpacing.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GainerTextAction(
                    key: const ValueKey('caffeine-setting-default'),
                    label: 'Standard verwenden',
                    onPressed: _saving ? null : () => _save(null),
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

/// Minus, der Wert und Plus in einer Karte; die Tasten sind an den Grenzen
/// deaktiviert.
class _CaffeineStepper extends StatelessWidget {
  const _CaffeineStepper({
    required this.valueKey,
    required this.label,
    required this.spokenUnit,
    required this.onDecrease,
    required this.onIncrease,
    required this.stepLabel,
  });

  final Key valueKey;
  final String label;
  final String spokenUnit;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final String stepLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.s,
        vertical: GainerSpacing.m,
      ),
      child: Row(
        children: [
          GainerStepperButton(
            icon: CupertinoIcons.minus,
            semanticLabel: '$stepLabel weniger',
            onStep: onDecrease,
          ),
          Expanded(
            child: Semantics(
              label: spokenUnit,
              liveRegion: true,
              excludeSemantics: true,
              child: Text(
                label,
                key: valueKey,
                textAlign: TextAlign.center,
                style: GainerTypography.readoutM.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
          ),
          GainerStepperButton(
            icon: CupertinoIcons.plus,
            semanticLabel: '$stepLabel mehr',
            onStep: onIncrease,
          ),
        ],
      ),
    );
  }
}
