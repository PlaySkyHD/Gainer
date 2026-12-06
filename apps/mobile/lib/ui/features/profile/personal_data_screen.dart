import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/profile/personal_data.dart';
import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import 'caffeine_settings_section.dart';
import 'personal_data_view_model.dart';

/// Öffnet „Persönliche Daten“ höchstens einmal. Aus Mehr, Cardio und Training
/// als normale Seite; mit [prompted] als Vollbild mit „Später“, wenn die App
/// die Seite von selbst öffnet. [onShown] läuft, sobald sie sichtbar ist.
Future<void> openPersonalData(
  BuildContext context,
  PersonalData personalData, {
  bool prompted = false,
  bool rootNavigator = false,
  VoidCallback? onShown,
}) => pushSingleInstance<void>(
  context,
  key: 'personal-data',
  rootNavigator: prompted || rootNavigator,
  fullscreenDialog: prompted,
  builder: (_) => PersonalDataScreen(
    personalData: personalData,
    prompted: prompted,
    onShown: onShown,
  ),
);

/// Alle Angaben über die Person an einer Stelle: Basisdaten für den
/// Kalorienrechner, Herzdaten für Cardio-Zonen, die Gewichtseinheit und die
/// Koffein-Einstellungen.
class PersonalDataScreen extends StatefulWidget {
  const PersonalDataScreen({
    required this.personalData,
    this.prompted = false,
    this.onShown,
    super.key,
  });

  final PersonalData personalData;

  /// Von selbst geöffnet: Vollbild mit „Später“ statt Zurück.
  final bool prompted;
  final VoidCallback? onShown;

  @override
  State<PersonalDataScreen> createState() => _PersonalDataScreenState();
}

class _PersonalDataScreenState extends State<PersonalDataScreen> {
  late final PersonalDataViewModel _model = PersonalDataViewModel(
    widget.personalData,
  );

  @override
  void initState() {
    super.initState();
    if (widget.onShown case final shown?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) shown();
      });
    }
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _report(String? error) async {
    if (error == null || !mounted) return;
    await showGainerConfirmation(
      context,
      error,
      kind: GainerConfirmationKind.error,
    );
  }

  Future<void> _pickBirthDate() async {
    final picked = await showGainerDatePicker(
      context: context,
      title: 'Geburtsdatum',
      initial: _model.birthDatePickerStart,
      minimum: _model.birthDateMinimum,
      maximum: _model.birthDateMaximum,
      // Heute oder gestern ergeben als Geburtsdatum keinen Sinn.
      shortcuts: const [],
    );
    if (picked == null) return;
    await _report(await _model.saveBirthDate(picked));
  }

  Future<void> _editNumber(PersonalDataNumberField field) =>
      showGainerSheet<void>(
        context: context,
        builder: (_) => PersonalDataNumberSheet(
          field: field,
          current: _model.profile.valueOf(field.profileField) as num?,
          onSave: (value) => switch (field) {
            PersonalDataNumberField.height => _model.saveHeight(
              value?.toDouble(),
            ),
            PersonalDataNumberField.maxHeartRate => _model.saveMaxHeartRate(
              value?.toInt(),
            ),
            PersonalDataNumberField.restingHeartRate =>
              _model.saveRestingHeartRate(value?.toInt()),
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => GainerScaffold(
        title: 'Persönliche Daten',
        // Von selbst geöffnet führt nur „Später“ zurück.
        leading: widget.prompted ? const SizedBox.shrink() : null,
        trailing: [
          if (widget.prompted)
            GainerPillButton(
              key: const ValueKey('personal-data-later'),
              label: 'Später',
              variant: GainerPillVariant.tonal,
              compact: true,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
        ],
        children: _children(),
      ),
    );
  }

  List<Widget> _children() {
    final model = _model;
    final stackBirthDate =
        model.birthDateLabel != null &&
        MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return [
      GainerGroupedSection(
        header: 'Basisdaten',
        footer:
            'Nur für den Kalorienrechner, dessen Formeln mit diesen zwei '
            'Werten rechnen.',
        children: [
          GainerListRow(
            key: const ValueKey('personal-data-birth-date'),
            title: 'Geburtsdatum',
            // Bei großer Schrift steht das Datum unter dem Titel, sonst
            // bricht „Geburtsdatum“ mitten im Wort um.
            subtitle: stackBirthDate
                ? [?model.birthDateLabel, ?model.ageLabel].join(' · ')
                : model.legacyAgeHint ?? model.ageLabel,
            value: stackBirthDate ? null : model.birthDateLabel,
            trailing: model.isMissing(UserProfileField.birthDate)
                ? const _MissingLabel()
                : null,
            showChevron: true,
            onTap: _pickBirthDate,
          ),
          GainerListRow(
            key: const ValueKey('personal-data-height'),
            title: 'Größe',
            value: model.heightLabel,
            trailing: model.isMissing(UserProfileField.heightCm)
                ? const _MissingLabel()
                : null,
            showChevron: true,
            onTap: () => _editNumber(PersonalDataNumberField.height),
          ),
          _SegmentRow<ProfileSex>(
            key: const ValueKey('personal-data-sex'),
            title: 'Geschlecht',
            missing: model.isMissing(UserProfileField.sex),
            value: model.profile.sex,
            options: const {
              ProfileSex.male: 'männlich',
              ProfileSex.female: 'weiblich',
            },
            onChanged: (sex) async => _report(await model.saveSex(sex)),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Herz',
        footer: 'Für Cardio-Zonen.',
        children: [
          GainerListRow(
            key: const ValueKey('personal-data-max-heart-rate'),
            title: 'Max. Herzfrequenz',
            subtitle: model.maxHeartRateEstimate,
            value:
                model.maxHeartRateLabel ??
                (model.maxHeartRateEstimate == null ? 'Optional' : null),
            showChevron: true,
            onTap: () => _editNumber(PersonalDataNumberField.maxHeartRate),
          ),
          GainerListRow(
            key: const ValueKey('personal-data-resting-heart-rate'),
            title: 'Ruhepuls',
            value: model.restingHeartRateLabel ?? 'Optional',
            showChevron: true,
            onTap: () => _editNumber(PersonalDataNumberField.restingHeartRate),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Einheiten',
        footer: 'Gilt für alle Gewichte in der App.',
        children: [
          _SegmentRow<WeightUnit>(
            key: const ValueKey('personal-data-weight-unit'),
            title: 'Gewicht',
            value: model.weightUnit,
            options: const {WeightUnit.kg: 'kg', WeightUnit.lbs: 'lbs'},
            onChanged: (unit) async =>
                _report(await model.saveWeightUnit(unit)),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      CaffeineSettingsSection(model: model),
    ];
  }
}

/// „Fehlt“ für eine leere Pflichtangabe: Textfarbe 600 statt Akzentfarbe
/// (Graphit); tippbare Zeilen tragen dazu ihren Chevron.
class _MissingLabel extends StatelessWidget {
  const _MissingLabel();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Fehlt',
      style: GainerTypography.value.copyWith(
        color: GainerDesign.colorsOf(context).primaryText,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Titel über einer Segmentauswahl; die Auswahl speichert sofort.
class _SegmentRow<T extends Object> extends StatelessWidget {
  const _SegmentRow({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.missing = false,
    super.key,
  });

  final String title;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.all(GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                  ),
                ),
              ),
              if (missing) const _MissingLabel(),
            ],
          ),
          const SizedBox(height: GainerSpacing.xs),
          GainerSegmentedControl<T>(
            value: value,
            options: options,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Zahlenangaben der Seite mit Grenzen und Einheit.
enum PersonalDataNumberField {
  height(
    UserProfileField.heightCm,
    'Größe',
    'cm',
    UserProfileLimits.minHeightCm,
    UserProfileLimits.maxHeightCm,
    decimals: 1,
  ),
  maxHeartRate(
    UserProfileField.maxHeartRateBpm,
    'Max. Herzfrequenz',
    'bpm',
    UserProfileLimits.minMaxHeartRateBpm,
    UserProfileLimits.maxMaxHeartRateBpm,
  ),
  restingHeartRate(
    UserProfileField.restingHeartRateBpm,
    'Ruhepuls',
    'bpm',
    UserProfileLimits.minRestingHeartRateBpm,
    UserProfileLimits.maxRestingHeartRateBpm,
  );

  const PersonalDataNumberField(
    this.profileField,
    this.label,
    this.unit,
    this.min,
    this.max, {
    this.decimals = 0,
  });

  final UserProfileField profileField;
  final String label;
  final String unit;
  final int min;
  final int max;
  final int decimals;

  /// Leer heißt „leeren“; `null` bei ungültiger Eingabe.
  ({num? value})? parse(String text) {
    final trimmed = text.trim().replaceAll(',', '.');
    if (trimmed.isEmpty) return (value: null);
    final value = num.tryParse(trimmed);
    if (value == null || value < min || value > max) return null;
    final scaled = value * _scale;
    if ((scaled - scaled.round()).abs() > 1e-6) return null;
    return (value: decimals == 0 ? value.toInt() : value.toDouble());
  }

  int get _scale => decimals == 0 ? 1 : 10;

  String get rangeText => decimals == 0
      ? 'Erlaubt sind $min bis $max $unit.'
      : 'Erlaubt sind $min bis $max $unit mit höchstens einer '
            'Nachkommastelle.';
}

/// Sheet für eine Zahlenangabe; leer gespeichert leert sie.
class PersonalDataNumberSheet extends StatefulWidget {
  const PersonalDataNumberSheet({
    required this.field,
    required this.current,
    required this.onSave,
    super.key,
  });

  final PersonalDataNumberField field;
  final num? current;

  /// Liefert einen Fehlertext oder `null`.
  final Future<String?> Function(num? value) onSave;

  @override
  State<PersonalDataNumberSheet> createState() =>
      _PersonalDataNumberSheetState();
}

class _PersonalDataNumberSheetState extends State<PersonalDataNumberSheet> {
  late final _controller = TextEditingController(
    text: switch (widget.current) {
      final value? => _format(value),
      null => '',
    },
  );
  bool _saving = false;
  String? _saveError;

  String _format(num value) => widget.field.decimals == 0
      ? '${value.toInt()}'
      : value.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

  ({num? value})? get _parsed => widget.field.parse(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(num? value) async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final error = await widget.onSave(value);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _saveError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final parsed = _parsed;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: field.label,
            trailing: GainerPillButton(
              key: const ValueKey('personal-data-number-save'),
              label: 'Sichern',
              isLoading: _saving,
              onPressed: parsed != null && !_saving
                  ? () => _save(parsed.value)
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
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                GainerGroupedSection(
                  footer: 'Leer lassen, um die Angabe zu entfernen.',
                  children: [
                    GainerTextFieldRow(
                      label: field.label,
                      unit: field.unit,
                      controller: _controller,
                      fieldKey: const ValueKey('personal-data-number-field'),
                      placeholder: 'Optional',
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: field.decimals > 0,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(field.decimals > 0 ? r'[0-9,.]' : r'[0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(5),
                      ],
                      onChanged: (_) => setState(() {}),
                      errorText: parsed == null ? field.rangeText : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
