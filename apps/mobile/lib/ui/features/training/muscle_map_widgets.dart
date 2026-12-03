import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/muscle_volume.dart';
import '../../../domain/models/training/muscles.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'body_map.dart';
import 'contrast_tones.dart';

/// Farbe einer Satzstufe (Design D4); `null` = Grundfarbe der Karte.
/// Wenig, mittel und viel bilden eine Akzentskala über dem Körper: „wenig“
/// hebt sich mit 3:1 vom Körper und den Fugen ab (mit „Kontrast erhöhen“
/// 4,5:1), die Stufen steigen gleichmäßig im Kontrast; „über 20“ ist die
/// Warnfarbe.
Color? muscleLevelColor(
  MuscleLevel level,
  GainerColors colors, {
  bool highContrast = false,
}) => switch (level) {
  MuscleLevel.none => null,
  MuscleLevel.low => _muscleScale(colors, highContrast)[0],
  MuscleLevel.medium => _muscleScale(colors, highContrast)[1],
  MuscleLevel.high => _muscleScale(colors, highContrast)[2],
  MuscleLevel.veryHigh => colors.warning,
};

List<Color> _muscleScale(GainerColors colors, bool highContrast) =>
    _muscleScales.putIfAbsent(
      (colors, highContrast),
      () => contrastRamp(
        [bodyMapSilhouetteColor(colors), colors.accent, deepAccent(colors)],
        first: graphicContrast(highContrast: highContrast),
        count: 3,
      ),
    );

final _muscleScales = <(GainerColors, bool), List<Color>>{};

Map<Muscle, Color> volumeFills(
  MuscleVolume volume,
  GainerColors colors, {
  bool highContrast = false,
}) => {
  for (final muscle in Muscle.values)
    muscle: ?muscleLevelColor(
      volume.levelFor(muscle),
      colors,
      highContrast: highContrast,
    ),
};

/// Hauptmuskeln im Akzent, Hilfsmuskeln in der ersten Stufe der Skala:
/// beide heben sich vom Körper ab, Hauptmuskeln deutlich stärker.
Map<Muscle, Color> roleFills(
  List<Muscle> primary,
  List<Muscle> secondary,
  GainerColors colors, {
  bool highContrast = false,
}) => {
  for (final muscle in secondary) muscle: _muscleScale(colors, highContrast)[0],
  for (final muscle in primary) muscle: colors.accent,
};

/// „1 Satz“, „7,5 Sätze“; Ø-Werte mit höchstens einer Nachkommastelle.
String formatMuscleSets(double sets) {
  final rounded = (sets * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toStringAsFixed(1).replaceAll('.', ',');
  return rounded == 1 ? '1 Satz' : '$text Sätze';
}

/// Körperkarte mit Legende der Satzstufen in einer Karte.
class MuscleVolumeCard extends StatelessWidget {
  const MuscleVolumeCard({
    required this.volume,
    this.onMuscleTap,
    this.mapHeight,
    super.key,
  });

  final MuscleVolume volume;
  final ValueChanged<Muscle>? onMuscleTap;

  /// Feste Höhe der Karte; ohne Wert füllt sie die Breite.
  final double? mapHeight;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final trained = [
      for (final muscle in volume.ranked)
        if (volume.setsFor(muscle) > 0) muscle,
    ];
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sized(
            BodyMap(
              fills: volumeFills(
                volume,
                colors,
                highContrast: MediaQuery.highContrastOf(context),
              ),
              onMuscleTap: onMuscleTap,
              semanticLabel: trained.isEmpty
                  ? 'Körperkarte: keine Muskeln trainiert'
                  : 'Körperkarte: ${[for (final m in trained) '${m.label} ${formatMuscleSets(volume.setsFor(m))}'].join(', ')}',
            ),
          ),
          const SizedBox(height: GainerSpacing.s),
          const MuscleLevelLegend(),
        ],
      ),
    );
  }

  Widget _sized(Widget map) => switch (mapHeight) {
    final height? => Center(
      child: SizedBox(height: height, child: map),
    ),
    null => map,
  };
}

/// Farbfelder mit den Satzgrenzen der Stufen.
class MuscleLevelLegend extends StatelessWidget {
  const MuscleLevelLegend({super.key});

  static const _labels = {
    MuscleLevel.none: '0',
    MuscleLevel.low: 'unter 4',
    MuscleLevel.medium: '4–9',
    MuscleLevel.high: '10–20',
    MuscleLevel.veryHigh: 'über 20',
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return Semantics(
      label: 'Legende Arbeitssätze: ${_labels.values.join(', ')}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            'Arbeitssätze pro Muskel',
            textAlign: TextAlign.center,
            style: GainerTypography.caption.copyWith(
              color: colors.primaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: GainerSpacing.s,
            runSpacing: GainerSpacing.xxs,
            children: [
              for (final MapEntry(key: level, value: label) in _labels.entries)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color:
                            muscleLevelColor(
                              level,
                              colors,
                              highContrast: highContrast,
                            ) ??
                            muscleIdleColor(colors, highContrast: highContrast),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: GainerSpacing.xxs),
                    Text(
                      label,
                      style: GainerTypography.caption.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sheet mit den Übungen, die zu [muscle] beitragen.
Future<void> showMuscleDetailSheet(
  BuildContext context, {
  required Muscle muscle,
  required MuscleVolume volume,
}) {
  return showGainerSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colors = GainerDesign.colorsOf(sheetContext);
      final contributions = volume.contributionsFor(muscle);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(title: muscle.label),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: contributions.isEmpty
                  ? Text(
                      'Keine Übung trainiert diesen Muskel.',
                      textAlign: TextAlign.center,
                      style: GainerTypography.body.copyWith(
                        color: colors.secondaryText,
                      ),
                    )
                  : GainerGroupedSection(
                      footer: 'Hilfsmuskeln zählen einen halben Satz.',
                      children: [
                        for (final contribution in contributions)
                          GainerListRow(
                            title: contribution.exerciseName,
                            subtitle: _roleLabel(contribution.role),
                            value: formatMuscleSets(contribution.sets),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      );
    },
  );
}

/// Rolle des Muskels in einer Übung.
String _roleLabel(MuscleRole role) =>
    role == MuscleRole.primary ? 'Hauptmuskel' : 'Hilfsmuskel';
