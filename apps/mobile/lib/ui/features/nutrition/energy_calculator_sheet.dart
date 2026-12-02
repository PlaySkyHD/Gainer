import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/activity_suggestions.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../profile/personal_data_screen.dart';
import '../profile/personal_data_view_model.dart' show personalDataMissingText;
import 'energy_calculator_labels.dart';
import 'energy_calculator_view_model.dart';
import 'energy_result_section.dart';
import 'energy_session_sheet.dart';
import 'nutrition_targets_editor.dart' show plainNumberInput;

/// Öffnet den Bedarfsrechner. Übernimmt der Nutzer das Ergebnis, schließt das
/// Sheet, eine Bestätigung nennt das neue Kalorienziel, und das Ergebnis ist
/// true. Mit [recalculation] ist es die Neuberechnung aus dem Hinweis:
/// aktuelle Vorschläge statt früher übernommener und große Sprünge auf
/// ±200 kcal begrenzt.
Future<bool> showEnergyCalculatorSheet(
  BuildContext context, {
  required EnergyCalculatorFeature feature,
  RecalculationHint? recalculation,
}) async {
  final confirmation = await showGainerSheet<String>(
    context: context,
    heightFactor: 0.92,
    builder: (_) =>
        EnergyCalculatorSheet(feature: feature, recalculation: recalculation),
  );
  if (confirmation == null) return false;
  if (context.mounted) {
    unawaited(showGainerConfirmation(context, confirmation));
  }
  return true;
}

/// Fragt nach dem Sichern eines Körperziels, ob das Kalorienziel berechnet
/// werden soll; true heißt „Berechnen“.
Future<bool> showEnergyCalculatorOffer(BuildContext context) async =>
    await showGainerSheet<bool>(
      context: context,
      builder: (_) => const _CalculatorOffer(),
    ) ??
    false;

class _CalculatorOffer extends StatelessWidget {
  const _CalculatorOffer();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Kalorienziel berechnen?'),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Passend zum Körperziel, aus deinen persönlichen Daten und '
                  'deiner Aktivität.',
                  textAlign: TextAlign.center,
                  style: GainerTypography.body.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                const SizedBox(height: GainerSpacing.m),
                GainerPillButton(
                  key: const ValueKey('energy-offer-calculate'),
                  label: 'Berechnen',
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: GainerSpacing.s),
                GainerPillButton(
                  key: const ValueKey('energy-offer-later'),
                  label: 'Später',
                  variant: GainerPillVariant.tonal,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Inhalt des Rechners: eine scrollbare Seite mit Profil, Aktivität, Ziel,
/// Ergebnis und Übernahme. Öffentlich für Tests und Vorschauen.
class EnergyCalculatorSheet extends StatefulWidget {
  const EnergyCalculatorSheet({
    required this.feature,
    this.recalculation,
    super.key,
  });

  final EnergyCalculatorFeature feature;
  final RecalculationHint? recalculation;

  @override
  State<EnergyCalculatorSheet> createState() => _EnergyCalculatorSheetState();
}

class _EnergyCalculatorSheetState extends State<EnergyCalculatorSheet> {
  late final EnergyCalculatorViewModel _model = EnergyCalculatorViewModel(
    widget.feature,
    recalculation: widget.recalculation,
  );
  final _weight = TextEditingController();
  final _bodyFat = TextEditingController();
  final _review = _ReviewControllers();

  /// Einheit, in der der Text des Gewichtsfelds steht; null vor dem Laden.
  WeightUnit? _weightUnit;

  /// Das Körperfett aus dem Check-in steht schon im Feld.
  bool _bodyFatFilled = false;

  @override
  void initState() {
    super.initState();
    _model.addListener(_sync);
    unawaited(_model.load());
  }

  @override
  void dispose() {
    _model
      ..removeListener(_sync)
      ..dispose();
    _weight.dispose();
    _bodyFat.dispose();
    _review.dispose();
    super.dispose();
  }

  /// Hält das Gewichtsfeld und die nicht geänderten Felder der Übernahme auf
  /// dem Stand der Rechnung.
  void _sync() {
    if (!_model.isLoading) {
      _syncWeight();
      _syncBodyFat();
    }
    _review.sync(_model);
  }

  /// Füllt das Gewicht nach dem Laden und nach jedem Einheitenwechsel aus dem
  /// Wert in kg; sonst bleibt der getippte Text.
  void _syncWeight() {
    final unit = _model.weightUnit;
    if (unit == _weightUnit) return;
    _weightUnit = unit;
    final text = _model.weightText;
    if (text != null) _weight.text = text;
  }

  /// Füllt das Körperfett einmal nach dem Laden aus dem Check-in; danach
  /// bleibt der getippte Text.
  void _syncBodyFat() {
    if (_bodyFatFilled || !_model.bodyFatFromCheckIn) return;
    _bodyFatFilled = true;
    _bodyFat.text = _model.bodyFatText;
  }

  Future<void> _openProfile(BuildContext context) => openPersonalData(
    context,
    widget.feature.personalData,
    rootNavigator: true,
  );

  Future<void> _editSession(BuildContext context, int? index) async {
    final sessions = _model.choices.sessions;
    final result = await showEnergySessionSheet(
      context,
      initial: index == null ? null : sessions[index].session,
    );
    if (!mounted) return;
    switch (result) {
      case EnergySessionSaved(:final session):
        _model.saveSession(index, session);
      case EnergySessionRemoved() when index != null:
        _model.removeSession(index);
      case _:
    }
  }

  Future<void> _adopt(BuildContext context) async {
    final confirmation = await _model.adopt();
    if (confirmation == null || !context.mounted) return;
    Navigator.of(context).pop(confirmation);
  }

  /// Trägt die berechneten kcal in beide Felder ein; die übrigen Felder folgen
  /// beim nächsten Abgleich.
  void _adoptFullValue() {
    _model.adoptFullValue();
    final original = _model.record?.limit?.original;
    if (original == null) return;
    for (final (day, values) in [
      (EnergyReviewDay.trainingDay, original.trainingDay),
      (EnergyReviewDay.restDay, original.restDay),
    ]) {
      if (values == null) continue;
      _review.of(day, EnergyReviewValue.kilocalories).text = plainNumberInput(
        values.kilocalories,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => Column(
      children: [
        const GainerSheetHeader(title: 'Kalorienziel'),
        Expanded(child: _content(context)),
      ],
    ),
  );

  Widget _content(BuildContext context) {
    final model = _model;
    final notice = _notice(model);
    if (notice != null) return notice;
    return ListView(
      key: const ValueKey('energy-calculator-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.l,
      ),
      children: [
        _ProfileSection(
          model: model,
          weight: _weight,
          bodyFat: _bodyFat,
          onOpenProfile: () => _openProfile(context),
        ),
        const SizedBox(height: GainerSpacing.l),
        _ActivitySection(
          model: model,
          onEditSession: (index) => _editSession(context, index),
        ),
        const SizedBox(height: GainerSpacing.l),
        _GoalSection(model: model),
        const SizedBox(height: GainerSpacing.l),
        ..._result(context, model),
      ],
    );
  }

  /// Laden, Ladefehler oder kein Körperziel statt des Rechners.
  Widget? _notice(EnergyCalculatorViewModel model) {
    if (model.isLoading) {
      return const Center(child: CupertinoActivityIndicator());
    }
    final message =
        model.loadError ??
        (model.goal == null ? 'Lege zuerst ein Körperziel an.' : null);
    if (message == null) return null;
    return Padding(
      padding: const EdgeInsets.all(GainerSpacing.m),
      child: GainerErrorText(
        message,
        key: const ValueKey('energy-calculator-notice'),
      ),
    );
  }

  List<Widget> _result(BuildContext context, EnergyCalculatorViewModel model) {
    final derivation = model.derivation;
    if (derivation == null) {
      return [_MissingResult(model: model)];
    }
    return [
      EnergyResultSection(
        derivation: derivation,
        observedWindow: model.observedWindow,
      ),
      const SizedBox(height: GainerSpacing.l),
      _ReviewSection(
        model: model,
        controllers: _review,
        onAdopt: () => _adopt(context),
        onAdoptFullValue: _adoptFullValue,
      ),
    ];
  }
}

/// Größe, Alter und Geschlecht aus den persönlichen Daten, Gewicht und
/// Körperfett nur für diese Rechnung.
class _ProfileSection extends StatelessWidget {
  const _ProfileSection({
    required this.model,
    required this.weight,
    required this.bodyFat,
    required this.onOpenProfile,
  });

  final EnergyCalculatorViewModel model;
  final TextEditingController weight;
  final TextEditingController bodyFat;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final missing = model.missingProfile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Profil',
          children: missing.isEmpty
              ? _profileRows()
              : [
                  GainerListRow(
                    key: const ValueKey('energy-profile-complete'),
                    title: 'Profil vervollständigen',
                    subtitle: personalDataMissingText(missing),
                    leadingIcon: CupertinoIcons.person_crop_circle_badge_exclam,
                    showChevron: true,
                    onTap: onOpenProfile,
                  ),
                ],
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          footer: _weightFooter(),
          children: [
            GainerTextFieldRow(
              label: 'Gewicht',
              controller: weight,
              placeholder: 'Eintragen',
              unit: model.weightUnit.label,
              keyboardType: _decimalKeyboard,
              fieldKey: const ValueKey('energy-weight'),
              onChanged: model.setWeightText,
            ),
            GainerTextFieldRow(
              label: 'Körperfett',
              controller: bodyFat,
              placeholder: 'Optional',
              unit: '%',
              keyboardType: _decimalKeyboard,
              fieldKey: const ValueKey('energy-body-fat'),
              onChanged: model.setBodyFatText,
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _profileRows() {
    final profile = model.profile;
    return [
      GainerListRow(
        title: 'Alter',
        value: switch (model.age) {
          final age? => '$age Jahre',
          null => '–',
        },
        showChevron: true,
        onTap: onOpenProfile,
      ),
      GainerListRow(
        title: 'Größe',
        value: '${formatGermanNumber(profile.heightCm ?? 0)} cm',
        showChevron: true,
        onTap: onOpenProfile,
      ),
      GainerListRow(
        title: 'Geschlecht',
        value: profile.sex == ProfileSex.female ? 'Weiblich' : 'Männlich',
        showChevron: true,
        onTap: onOpenProfile,
      ),
    ];
  }

  String _weightFooter() {
    const scope = 'Gewicht und Körperfett gelten nur für diese Rechnung.';
    final checkIn = model.checkIn;
    if (checkIn == null) return 'Noch kein Gewicht im Check-in. $scope';
    final bodyFat = model.bodyFatFromCheckIn ? model.bodyFatCheckIn : null;
    // Das Datum endet schon mit einem Punkt: „vom 29. Nov.“.
    if (model.weightFromCheckIn && bodyFat?.localDate == checkIn.localDate) {
      return 'Gewicht und Körperfett aus dem Check-in vom '
          '${_shortDate(checkIn.localDate)} $scope';
    }
    final sources = [
      if (model.weightFromCheckIn)
        'Gewicht aus dem Check-in vom ${_shortDate(checkIn.localDate)}',
      if (bodyFat != null)
        'Körperfett aus dem Check-in vom ${_shortDate(bodyFat.localDate)}',
    ];
    return sources.isEmpty ? scope : '${sources.join(' ')} $scope';
  }
}

/// Genau oder Schnell; im Genau-Modus Alltagsstufe und Einheiten.
class _ActivitySection extends StatelessWidget {
  const _ActivitySection({required this.model, required this.onEditSession});

  final EnergyCalculatorViewModel model;
  final ValueChanged<int?> onEditSession;

  @override
  Widget build(BuildContext context) {
    final detailed = model.choices.mode == EnergyMode.detailed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSectionHeader(title: 'Aktivität'),
        const SizedBox(height: GainerSpacing.xs),
        GainerSegmentedControl<EnergyMode>(
          key: const ValueKey('energy-mode'),
          options: const {
            EnergyMode.detailed: 'Genau',
            EnergyMode.quick: 'Schnell',
          },
          value: model.choices.mode,
          onChanged: model.setMode,
        ),
        const SizedBox(height: GainerSpacing.s),
        if (detailed) ...[
          _DailyLevelSection(model: model),
          const SizedBox(height: GainerSpacing.m),
          _SessionsSection(model: model, onEdit: onEditSession),
        ] else
          _PalSection(model: model),
      ],
    );
  }
}

class _DailyLevelSection extends StatelessWidget {
  const _DailyLevelSection({required this.model});

  final EnergyCalculatorViewModel model;

  @override
  Widget build(BuildContext context) {
    final selected = model.choices.dailyActivityLevel;
    return GainerGroupedSection(
      header: 'Alltag',
      footer: _footnote(),
      children: [
        for (final level in EnergyDailyActivityLevel.values)
          GainerListRow(
            key: ValueKey('energy-daily-${level.name}'),
            title: EnergyLabels.dailyLevel(level),
            subtitle: EnergyLabels.dailyLevelSteps(level),
            selected: level == selected,
            onTap: () => model.setDailyActivityLevel(level),
          ),
      ],
    );
  }

  /// Herleitung des Vorschlags; weicht die Wahl ab, als Vorschlag benannt.
  String _footnote() {
    final suggestion = model.suggestion;
    final text = suggestion == null
        ? null
        : ActivitySuggestions.stepText(suggestion);
    if (text == null) {
      return 'Zu wenige Tage mit Schritten für einen Vorschlag. Wähle deine '
          'Alltagsstufe.';
    }
    final matches =
        model.choices.dailyActivityLevel == suggestion?.dailyActivityLevel;
    return matches ? text : 'Vorschlag: $text';
  }
}

class _SessionsSection extends StatelessWidget {
  const _SessionsSection({required this.model, required this.onEdit});

  final EnergyCalculatorViewModel model;
  final ValueChanged<int?> onEdit;

  @override
  Widget build(BuildContext context) {
    final sessions = model.choices.sessions;
    return GainerGroupedSection(
      header: 'Training',
      footer: sessions.isEmpty
          ? 'Keine Einheiten. Füge regelmäßiges Training hinzu.'
          : null,
      children: [
        for (var index = 0; index < sessions.length; index++)
          GainerListRow(
            key: ValueKey('energy-session-$index'),
            title: EnergyLabels.sessionKind(sessions[index].session.kind),
            subtitle: _subtitle(sessions[index]),
            showChevron: true,
            onTap: () => onEdit(index),
          ),
        if (model.canAddSession)
          GainerListRow(
            key: const ValueKey('energy-session-add'),
            title: 'Einheit hinzufügen',
            leadingIcon: CupertinoIcons.add,
            isAction: true,
            onTap: () => onEdit(null),
          ),
      ],
    );
  }

  /// Werte der Einheit, beim Vorschlag mit seiner Herleitung.
  /// Die Herleitung steht nur bei einer Einheit, die dem aktuellen Vorschlag
  /// entspricht. Ein aus der letzten Zielphase übernommener Vorschlag kann
  /// veraltet sein und ist nur als solcher benannt.
  String _subtitle(EnergySessionChoice choice) {
    final values = EnergyLabels.session(choice.session);
    if (choice.origin != EnergyValueOrigin.suggested) return values;
    final suggestion = model.suggestion;
    final current =
        suggestion != null &&
        suggestion.sessions.any(
          (item) => sameEnergySession(item, choice.session),
        );
    if (!current) return '$values\nVorschlag der letzten Berechnung';
    return '$values\n${ActivitySuggestions.sessionText(suggestion, choice.session)}';
  }
}

class _PalSection extends StatelessWidget {
  const _PalSection({required this.model});

  final EnergyCalculatorViewModel model;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    header: 'Aktivitätsstufe',
    footer: 'Sport steckt im Faktor; es gibt ein Ziel für alle Tage.',
    children: [
      for (final level in EnergyPalLevel.values)
        GainerListRow(
          key: ValueKey('energy-pal-${level.name}'),
          title: EnergyLabels.palLevel(level),
          value: EnergyLabels.palFactor(level),
          selected: level == model.choices.palLevel,
          onTap: () => model.setPalLevel(level),
        ),
    ],
  );
}

/// Richtung aus dem Körperziel, Tempo wählbar außer beim Halten.
class _GoalSection extends StatelessWidget {
  const _GoalSection({required this.model});

  final EnergyCalculatorViewModel model;

  @override
  Widget build(BuildContext context) {
    final kind = model.goal!.value.kind;
    final goal = EnergyDerivationRecord.goalFor(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Ziel',
          children: [
            GainerListRow(
              key: const ValueKey('energy-goal'),
              title: 'Richtung',
              value: EnergyLabels.goal(goal),
            ),
          ],
        ),
        if (goal != EnergyGoal.maintain) ...[
          const SizedBox(height: GainerSpacing.s),
          GainerSegmentedControl<EnergyRate>(
            key: const ValueKey('energy-rate'),
            options: {
              for (final rate in EnergyRate.values)
                rate: EnergyLabels.rate(rate),
            },
            value: model.choices.rate,
            onChanged: model.setRate,
          ),
        ],
      ],
    );
  }
}

/// Statt des Ergebnisses: was fehlt oder nicht stimmt.
class _MissingResult extends StatelessWidget {
  const _MissingResult({required this.model});

  final EnergyCalculatorViewModel model;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    header: 'Ergebnis',
    footer: EnergyLabels.disclaimer,
    children: [
      GainerListRow(
        key: const ValueKey('energy-result-missing'),
        title: _text(model.calculationError),
        leadingIcon: CupertinoIcons.info_circle,
      ),
    ],
  );

  static String _text(EnergyCalculationException? error) =>
      switch (error?.code) {
        EnergyCalculationErrors.ageBelow18 =>
          'Der Rechner ist für Erwachsene ab 18 Jahren. Ein Ergebnis gibt es '
              'erst dann.',
        EnergyCalculationErrors.macrosExceedEnergy =>
          'Eiweiß und Fett übersteigen das Kalorienziel. Prüfe Gewicht und '
              'Ziel.',
        EnergyCalculationErrors.invalidInput =>
          'Bitte prüfen: ${_fieldNames(error!.fields)}.',
        _ when (error?.fields ?? const []).isEmpty =>
          'Das Ergebnis erscheint, sobald alles da ist.',
        _ =>
          'Das Ergebnis erscheint, sobald alles da ist: '
              '${_fieldNames(error!.fields)}.',
      };

  static String _fieldNames(List<String> fields) =>
      {for (final field in fields) _fieldName(field)}.join(', ');

  static String _fieldName(String field) => switch (field) {
    'sex' || 'birthDate' || 'heightCm' => 'Profil',
    'weightKg' => 'Gewicht',
    'bodyFatPercent' => 'Körperfett (2–70 %)',
    'dailyActivityLevel' => 'Alltagsstufe',
    'palLevel' => 'Aktivitätsstufe',
    'sessions' => 'Einheiten',
    'goal' => 'Körperziel',
    _ => field,
  };
}

/// Controller der Übernahme-Felder je Tag und Wert.
class _ReviewControllers {
  final _controllers =
      <(EnergyReviewDay, EnergyReviewValue), TextEditingController>{};

  TextEditingController of(EnergyReviewDay day, EnergyReviewValue value) =>
      _controllers[(day, value)] ??= TextEditingController();

  /// Nicht geänderte Felder zeigen die übernommenen Werte; vorbelegte
  /// Anpassungen erscheinen einmal in ihrem Feld.
  void sync(EnergyCalculatorViewModel model) {
    final targets = model.record?.targets;
    if (targets == null) return;
    for (final day in EnergyReviewDay.values) {
      final values = day == EnergyReviewDay.trainingDay
          ? targets.trainingDay
          : targets.restDay;
      if (values == null) continue;
      for (final value in EnergyReviewValue.values) {
        _syncField(model, day, value, _valueOf(values, value));
      }
    }
  }

  void _syncField(
    EnergyCalculatorViewModel model,
    EnergyReviewDay day,
    EnergyReviewValue value,
    double adopted,
  ) {
    final controller = of(day, value);
    if (model.isEdited(day, value) && controller.text.isNotEmpty) return;
    final text = plainNumberInput(adopted);
    if (controller.text != text) controller.text = text;
  }

  static double _valueOf(EnergyDayValues values, EnergyReviewValue value) =>
      switch (value) {
        EnergyReviewValue.kilocalories => values.kilocalories,
        EnergyReviewValue.proteinG => values.proteinG,
        EnergyReviewValue.carbsG => values.carbsG,
        EnergyReviewValue.fatG => values.fatG,
      };

  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
  }
}

/// Die übernommenen Ziele zum Anpassen und „Als Zielphase übernehmen“.
class _ReviewSection extends StatelessWidget {
  const _ReviewSection({
    required this.model,
    required this.controllers,
    required this.onAdopt,
    required this.onAdoptFullValue,
  });

  final EnergyCalculatorViewModel model;
  final _ReviewControllers controllers;
  final VoidCallback onAdopt;
  final VoidCallback onAdoptFullValue;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final detailed = model.derivation?.results.targets.restDayKcal != null;
    final error = _errorText();
    final limit = model.record?.limit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Titel des Abschnitts in Geist statt als Kennung: Darunter folgen
        // die Kennungen der Tage („TRAININGSTAG“), zwei Kennungen direkt
        // untereinander läsen sich wie eine.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
          child: Semantics(
            header: true,
            child: Text(
              'Übernehmen',
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        if (limit != null) ...[
          _limitGroup(limit),
          const SizedBox(height: GainerSpacing.m),
        ],
        _dayGroup(
          detailed ? 'Trainingstag' : 'Ziel pro Tag',
          EnergyReviewDay.trainingDay,
        ),
        if (detailed) ...[
          const SizedBox(height: GainerSpacing.m),
          _dayGroup('Ruhetag', EnergyReviewDay.restDay),
        ],
        if (error != null)
          GainerErrorText(
            error,
            key: const ValueKey('energy-review-error'),
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('energy-adopt'),
          label: 'Als Zielphase übernehmen',
          expand: true,
          isLoading: model.isSaving,
          onPressed: model.record != null && !model.isSaving ? onAdopt : null,
        ),
        const SizedBox(height: GainerSpacing.s),
        Text(
          'Gilt ab heute. Die bisherige Zielphase bleibt im Verlauf.',
          textAlign: TextAlign.center,
          style: GainerTypography.caption.copyWith(color: colors.secondaryText),
        ),
      ],
    );
  }

  /// Die Begrenzung: was berechnet ist, warum weniger vorgeschlagen wird und
  /// der Weg zum vollen Wert.
  Widget _limitGroup(EnergyAppliedLimit limit) => GainerGroupedSection(
    footer: EnergyLabels.limitExplanation,
    children: [
      GainerListRow(
        key: const ValueKey('energy-limit'),
        title:
            'Begrenzt auf ±${formatGermanNumber(limit.maxChangeKcal)} kcal '
            'um das bisherige Ziel',
        subtitle: 'Berechnet: ${EnergyLabels.dayKilocalories(limit.original)}',
        leadingIcon: CupertinoIcons.arrow_up_arrow_down,
      ),
      if (model.canAdoptFullValue)
        GainerListRow(
          key: const ValueKey('energy-limit-full'),
          title: 'Vollen Wert übernehmen',
          leadingIcon: CupertinoIcons.arrow_right_to_line,
          onTap: onAdoptFullValue,
        ),
    ],
  );

  String? _errorText() {
    if (model.saveError case final message?) return message;
    final error = model.reviewError;
    if (error == null) return null;
    if (error.code == EnergyCalculationErrors.macrosExceedEnergy) {
      return 'Protein und Fett lassen keine Kohlenhydrate übrig.';
    }
    return 'Jeder Wert muss eine Zahl über 0 sein, höchstens 20.000 kcal und '
        '2.000 g.';
  }

  Widget _dayGroup(String title, EnergyReviewDay day) {
    final prefix = day == EnergyReviewDay.trainingDay ? 'training' : 'rest';
    return GainerGroupedSection(
      header: title,
      footer: _macroFooter(day),
      children: [
        for (final (value, label, unit) in const [
          (EnergyReviewValue.kilocalories, 'Kalorien', 'kcal'),
          (EnergyReviewValue.proteinG, 'Protein', 'g'),
          (EnergyReviewValue.carbsG, 'Kohlenhydrate', 'g'),
          (EnergyReviewValue.fatG, 'Fett', 'g'),
        ])
          GainerTextFieldRow(
            label: label,
            unit: unit,
            controller: controllers.of(day, value),
            keyboardType: _decimalKeyboard,
            fieldKey: ValueKey('energy-review-$prefix-${value.name}'),
            onChanged: (text) => model.setReviewText(day, value, text),
          ),
      ],
    );
  }

  /// Energie der Makros; weicht sie mehr als 10 % ab, steht das dabei.
  String? _macroFooter(EnergyReviewDay day) {
    final targets = model.record?.targets;
    final values = day == EnergyReviewDay.trainingDay
        ? targets?.trainingDay
        : targets?.restDay;
    if (values == null) return null;
    final energy = values.proteinG * 4 + values.carbsG * 4 + values.fatG * 9;
    final text = 'Aus den Makros: ${EnergyLabels.kcal(energy)}.';
    final off =
        (energy - values.kilocalories).abs() / values.kilocalories > 0.1;
    return off ? '$text Das sind mehr als 10 % neben den Kalorien.' : text;
  }
}

const _decimalKeyboard = TextInputType.numberWithOptions(decimal: true);

/// `YYYY-MM-DD` → „30. Nov.“ nach der Datumsregel.
String _shortDate(String isoDate) {
  final date = DateTime.tryParse(isoDate);
  return date == null ? isoDate : formatGermanDate(date);
}
