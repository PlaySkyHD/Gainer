import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/activity_adjustment.dart';
import '../../../domain/models/nutrition/day_target.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Texte des Aktivitätsausgleichs eines Tages für Zeile, Sheet und
/// VoiceOver. Das Vorzeichen steht immer im Text, nie nur in der Farbe.
class ActivityAdjustmentTexts {
  const ActivityAdjustmentTexts(this.adjustment);

  final ActivityAdjustment adjustment;

  static const title = 'Aktivitätsausgleich';

  /// „+390 kcal“, „−135 kcal“ oder „0 kcal“; null, solange es keinen Wert
  /// gibt (keine Daten, zu wenig Verlauf).
  String? get value =>
      adjustment.isApplied ? '${signed(adjustment.adjustmentKcal)} kcal' : null;

  /// Grund unter dem Titel, mit „begrenzt“ an der Grenze.
  String get reason => switch (adjustment.status) {
    ActivityAdjustmentStatus.applied => _appliedReason(),
    ActivityAdjustmentStatus.insufficientHistory =>
      'ab $activityAdjustmentMinimumDays ${_daysOf(adjustment.referenceKind)} '
          'mit Daten (bisher ${adjustment.baselineDays ?? 0})',
    ActivityAdjustmentStatus.noData => 'gestern keine Aktivitätsdaten',
    ActivityAdjustmentStatus.off => 'aus',
  };

  /// „Aktivitätsausgleich, plus 390 Kilokalorien, gestern 520 Kilokalorien
  /// mehr bewegt als üblich“.
  String get spoken => [
    title,
    if (adjustment.isApplied) _spokenValue(adjustment.adjustmentKcal),
    reason.replaceAll('kcal', 'Kilokalorien').replaceAll(' · ', ', '),
  ].join(', ');

  String _appliedReason() {
    final deviation = adjustment.deviationKcal ?? 0;
    final moved = switch (adjustment.adjustmentKcal) {
      0 => 'gestern wie üblich bewegt',
      _ when deviation > 0 =>
        'gestern ${formatGermanNumber(deviation)} kcal mehr bewegt als üblich',
      _ =>
        'gestern ${formatGermanNumber(-deviation)} kcal weniger bewegt als '
            'üblich',
    };
    if (!adjustment.limited) return moved;
    if (adjustment.limitedAtMinimum) {
      return '$moved · begrenzt · Uhr gestern nicht getragen?';
    }
    return '$moved · begrenzt';
  }

  /// „Ruhetagen“, „Trainingstagen“ oder ohne Tagesart „Tagen“.
  static String _daysOf(NutritionDayKind? kind) => switch (kind) {
    NutritionDayKind.rest => 'Ruhetagen',
    NutritionDayKind.training => 'Trainingstagen',
    null => 'Tagen',
  };

  static String _spokenValue(int kcal) => switch (kcal) {
    > 0 => 'plus ${formatGermanNumber(kcal)} Kilokalorien',
    < 0 => 'minus ${formatGermanNumber(-kcal)} Kilokalorien',
    _ => '0 Kilokalorien',
  };

  /// „+390“, „−135“ oder „0“ mit typografischem Minus.
  static String signed(int value) => switch (value) {
    > 0 => '+${formatGermanNumber(value)}',
    < 0 => '−${formatGermanNumber(-value)}',
    _ => '0',
  };
}

/// Zeile „Aktivitätsausgleich“ unter der Tageskarte: Wert rechts, Grund
/// darunter, Plus zusätzlich in Akzentfarbe, Minus neutral. Ab Textgröße 1,5
/// stapelt [GainerListRow] Titel und Wert. Ein Tipp öffnet die Herleitung.
class NutritionActivityAdjustmentRow extends StatelessWidget {
  const NutritionActivityAdjustmentRow({
    required this.adjustment,
    required this.onTap,
    super.key,
  });

  final ActivityAdjustment adjustment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = ActivityAdjustmentTexts(adjustment);
    final colors = GainerDesign.colorsOf(context);
    return GainerGroupedSection(
      children: [
        Semantics(
          container: true,
          button: true,
          label: texts.spoken,
          hint: 'Herleitung anzeigen',
          onTap: onTap,
          excludeSemantics: true,
          child: GainerListRow(
            key: const ValueKey('nutrition-activity-adjustment-row'),
            title: ActivityAdjustmentTexts.title,
            subtitle: texts.reason,
            value: texts.value,
            valueColor: adjustment.adjustmentKcal > 0
                ? colors.accentText
                : null,
            showChevron: true,
            onTap: onTap,
          ),
        ),
      ],
    );
  }
}

/// Öffnet die Herleitung des Ausgleichs von [target]. [todayActiveEnergyKcal]
/// zeigt am heutigen Tag die Vorschau „Heute bisher … · zählt morgen“;
/// [onOpenTargets] öffnet den Ziel-Editor.
Future<void> showActivityAdjustmentSheet(
  BuildContext context, {
  required NutritionDayTargetResult target,
  required bool isToday,
  int? todayActiveEnergyKcal,
  VoidCallback? onOpenTargets,
}) => showGainerSheet<void>(
  context: context,
  heightFactor: 0.85,
  builder: (_) => ActivityAdjustmentSheet(
    target: target,
    isToday: isToday,
    todayActiveEnergyKcal: todayActiveEnergyKcal,
    onOpenTargets: onOpenTargets,
  ),
);

/// Inhalt des Sheets „Aktivitätsausgleich“: Basis, Gestern, Anrechnung, am
/// heutigen Tag die Vorschau, Begründung und der Weg zu den Zielen.
class ActivityAdjustmentSheet extends StatelessWidget {
  const ActivityAdjustmentSheet({
    required this.target,
    required this.isToday,
    this.todayActiveEnergyKcal,
    this.onOpenTargets,
    super.key,
  });

  final NutritionDayTargetResult target;
  final bool isToday;
  final int? todayActiveEnergyKcal;
  final VoidCallback? onOpenTargets;

  static const footer =
      'Der Körper gleicht Energie über Tage aus. Deshalb zählt der fertige '
      'Tag, und dein Ziel bleibt heute stabil. 75 %, weil der Körper einen '
      'Teil ausgleicht und Uhren schätzen. Höchstens +1.000 und −250 kcal.';

  ActivityAdjustment get _adjustment => target.activityAdjustment;

  @override
  Widget build(BuildContext context) {
    final preview = todayActiveEnergyKcal;
    return Column(
      children: [
        const GainerSheetHeader(title: ActivityAdjustmentTexts.title),
        Expanded(
          child: ListView(
            key: const ValueKey('activity-adjustment-sheet-list'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            children: [
              _basis(),
              const SizedBox(height: GainerSpacing.l),
              _yesterday(),
              const SizedBox(height: GainerSpacing.l),
              _credit(),
              if (isToday && preview != null) ...[
                const SizedBox(height: GainerSpacing.l),
                _preview(preview),
              ],
              if (onOpenTargets case final open?) ...[
                const SizedBox(height: GainerSpacing.l),
                _settings(context, open),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _basis() => GainerGroupedSection(
    header: 'Basis',
    children: [
      GainerListRow(
        key: const ValueKey('activity-adjustment-base'),
        title: switch (target.kind) {
          NutritionDayKind.rest => 'Ziel Ruhetag',
          NutritionDayKind.training => 'Ziel Trainingstag',
          null => 'Ziel',
        },
        value: _kcal(target.baseTarget.kilocalories.round()),
      ),
    ],
  );

  Widget _yesterday() {
    final adjustment = _adjustment;
    final energy = adjustment.activeEnergyKcal;
    final baseline = adjustment.baselineKcal;
    final deviation = adjustment.deviationKcal;
    return GainerGroupedSection(
      header: 'Gestern',
      children: [
        GainerListRow(
          key: const ValueKey('activity-adjustment-energy'),
          title: 'Aktive Energie',
          value: energy == null ? 'keine Daten' : _kcal(energy),
        ),
        if (energy != null)
          GainerListRow(
            key: const ValueKey('activity-adjustment-baseline'),
            title: switch (adjustment.referenceKind) {
              NutritionDayKind.rest => 'Mittel der Ruhetage',
              NutritionDayKind.training => 'Mittel der Trainingstage',
              null => 'Mittel',
            },
            subtitle: baseline == null
                ? ActivityAdjustmentTexts(adjustment).reason
                : 'Ø aus ${adjustment.baselineDays} Tagen',
            value: baseline == null ? null : _kcal(baseline.round()),
          ),
        if (deviation != null)
          GainerListRow(
            key: const ValueKey('activity-adjustment-deviation'),
            title: 'Abweichung',
            value: '${ActivityAdjustmentTexts.signed(deviation)} kcal',
          ),
      ],
    );
  }

  Widget _credit() {
    final adjustment = _adjustment;
    final goal = target.target;
    final carbs = adjustment.carbohydrateGrams;
    return GainerGroupedSection(
      header: 'Anrechnung',
      footer: footer,
      children: [
        GainerListRow(
          key: const ValueKey('activity-adjustment-credit'),
          title: 'Ausgleich $activityAdjustmentCreditPercent %',
          subtitle: adjustment.limited
              ? 'begrenzt auf −250 bis +1.000 kcal'
              : _unappliedReason(adjustment),
          value: ActivityAdjustmentTexts(adjustment).value ?? 'keiner',
        ),
        GainerListRow(
          key: const ValueKey('activity-adjustment-target'),
          title: isToday ? 'Tagesziel heute' : 'Tagesziel',
          value: _kcal(goal.kilocalories.round()),
        ),
        GainerListRow(
          key: const ValueKey('activity-adjustment-carbohydrates'),
          title: 'Kohlenhydrate',
          subtitle: carbs == 0
              ? null
              : '${ActivityAdjustmentTexts.signed(carbs)} g',
          value: '${formatGermanNumber(goal.carbohydrateGrams.round())} g',
        ),
      ],
    );
  }

  static String? _unappliedReason(ActivityAdjustment adjustment) =>
      adjustment.isApplied ? null : ActivityAdjustmentTexts(adjustment).reason;

  Widget _preview(int kcal) => GainerGroupedSection(
    header: 'Vorschau',
    children: [
      GainerListRow(
        key: const ValueKey('activity-adjustment-preview'),
        title: 'Heute bisher ${_kcal(kcal)} · zählt morgen',
      ),
    ],
  );

  Widget _settings(BuildContext context, VoidCallback open) =>
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('activity-adjustment-open-targets'),
            title: 'In den Zielen einstellen',
            isAction: true,
            leadingIcon: CupertinoIcons.slider_horizontal_3,
            onTap: () {
              Navigator.of(context).pop();
              open();
            },
          ),
        ],
      );

  static String _kcal(int value) => '${formatGermanNumber(value)} kcal';
}
