import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../progress/weight_age.dart';
import '../training/training_today_card.dart' show TrainingDoneMark;

/// Erstes Element des Check-in-Tabs ohne Eintrag von heute (R5 E #9):
/// „Heute noch nicht gewogen“ als Titel, darunter „zuletzt 82,5 kg ·
/// gestern“ und die Signaltaste „Check-in eintragen“ in voller Breite, die
/// Hauptaktion des Morgens.
///
/// Mit Eintrag gibt es kein eigenes Panel mehr: [CheckInRecordedHeader]
/// steht als Kopfzeile im Gewichtspanel, damit das Gewicht nur einmal
/// erscheint (Council R4 N4).
class CheckInTodayPanel extends StatelessWidget {
  const CheckInTodayPanel({
    required this.latest,
    required this.now,
    required this.unit,
    required this.onOpen,
    super.key,
  });

  /// Jüngster frühere Check-in für „zuletzt …“; null ohne.
  final ({String date, double weightKg})? latest;

  final DateTime now;

  /// Kontoeinheit; gespeichert wird in kg.
  final WeightUnit unit;

  /// Öffnet den Check-in von heute; null deaktiviert die Taste (beim
  /// Sichern).
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => GainerCard(
    key: const ValueKey('body-today-panel'),
    child: _Empty(latest: _latestText(), onOpen: onOpen),
  );

  /// „zuletzt 82,5 kg · gestern“; null ohne früheres Gewicht.
  String? _latestText() {
    final entry = latest;
    if (entry == null) return null;
    final age = WeightAge.fromDate(entry.date, now);
    final when = age.days == 1 ? 'gestern' : age.label;
    return 'zuletzt ${formatBodyWeight(entry.weightKg, unit)} · $when';
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.latest, required this.onOpen});

  final String? latest;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final meta = latest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Heute noch nicht gewogen',
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        if (meta != null) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            meta,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
        ],
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('body-today-empty'),
          label: 'Check-in eintragen',
          expand: true,
          onPressed: onOpen,
        ),
      ],
    );
  }
}

/// Kopfzeile des Gewichtspanels im Check-in-Tab, wenn heute gewogen ist
/// (R5 E #9, Council R4 N4): Haken-Quadrat in Textfarbe vor „Heute
/// erfasst“ und rechts die tonale Taste „Bearbeiten“; kein Signal. Ab
/// Textgröße [stackFrom] steht „Bearbeiten“ darunter.
///
/// Die Anzeige darunter zeigt das Gewicht; VoiceOver hört es hier, „Heute
/// erfasst, 82,4 Kilogramm“, und danach „Bearbeiten“. Das Panel liest die
/// Anzeige deshalb nicht noch einmal vor.
class CheckInRecordedHeader extends StatelessWidget {
  const CheckInRecordedHeader({
    required this.weightKg,
    required this.unit,
    required this.onEdit,
    super.key,
  });

  /// Gewicht des heutigen Check-ins in kg.
  final double weightKg;

  /// Kontoeinheit; gespeichert wird in kg.
  final WeightUnit unit;

  /// Öffnet den Check-in von heute; null deaktiviert die Taste (beim
  /// Sichern).
  final VoidCallback? onEdit;

  /// Zustand und Gewicht als ein Element für VoiceOver.
  static const summaryKey = ValueKey('body-today-summary');

  /// Haken-Quadrat vor „Heute erfasst“.
  static const doneMarkKey = ValueKey('body-today-done');

  /// Die Taste „Bearbeiten“.
  static const editKey = ValueKey('body-today-edit');

  /// Ab dieser Textgröße steht „Bearbeiten“ unter „Heute erfasst“.
  static const stackFrom = 1.3;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final value = formatGermanNumber(unit.fromKg(weightKg));
    final spokenUnit = unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';
    final summary = Semantics(
      key: summaryKey,
      container: true,
      excludeSemantics: true,
      label: 'Heute erfasst, $value $spokenUnit',
      child: Row(
        children: [
          const KeyedSubtree(key: doneMarkKey, child: TrainingDoneMark()),
          const SizedBox(width: GainerSpacing.xs),
          Flexible(
            child: Text(
              'Heute erfasst',
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
    // Eigener Knoten, damit VoiceOver die Taste direkt nach dem Zustand
    // liest und sie nicht mit dem Panelinhalt verschmilzt.
    final edit = Semantics(
      container: true,
      child: GainerPillButton(
        key: editKey,
        label: 'Bearbeiten',
        variant: GainerPillVariant.tonal,
        compact: true,
        onPressed: onEdit,
      ),
    );
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= stackFrom;
    return Semantics(
      container: true,
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summary,
                const SizedBox(height: GainerSpacing.s),
                edit,
              ],
            )
          : Row(
              children: [
                Expanded(child: summary),
                const SizedBox(width: GainerSpacing.s),
                edit,
              ],
            ),
    );
  }
}
