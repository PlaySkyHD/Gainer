import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/muscle_roles.dart';
import '../../../domain/models/training/muscles.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

const _primaryLabel = 'Primär';
const _secondaryLabel = 'Sekundär';

/// Kurze Beschriftung der Rolle; null ohne Rolle.
String? muscleRoleLabel(MuscleRole role) => switch (role) {
  MuscleRole.primary => _primaryLabel,
  MuscleRole.secondary => _secondaryLabel,
  MuscleRole.none => null,
};

/// „, davon 1 belegt durch …“, wenn unbekannte Schlüssel Plätze belegen.
String _occupied(int unknown) => unknown <= 0
    ? ''
    : ', davon $unknown belegt durch unbekannte Muskeln aus neuerer '
          'App-Version';

/// Hinweis, wenn ein Tipp an einer Höchstzahl gescheitert ist. Nennt immer
/// die echten Höchstzahlen und, falls vorhanden, die Plätze unbekannter
/// Schlüssel.
String muscleLimitHint(
  MuscleLimitHit limit,
  Muscle muscle,
  MuscleSelection selection,
) {
  final primary =
      'höchstens $maxPrimaryMuscles${_occupied(selection.unknownPrimary)}';
  final secondary =
      'höchstens $maxSecondaryMuscles'
      '${_occupied(selection.unknownSecondary)}';
  return switch (limit) {
    MuscleLimitHit.primaryFull =>
      '$_primaryLabel voll ($primary): ${muscle.label} ist jetzt sekundär.',
    MuscleLimitHit.secondaryFull =>
      '$_secondaryLabel voll ($secondary): ${muscle.label} ist entfernt. '
          'Erst einen sekundären Muskel entfernen.',
    MuscleLimitHit.bothFull =>
      '$_primaryLabel ($primary) und $_secondaryLabel ($secondary) sind '
          'voll. Erst einen Muskel entfernen.',
  };
}

/// Hinweis zur Höchstzahl, für VoiceOver als Live-Region angesagt.
class MuscleLimitHintText extends StatelessWidget {
  const MuscleLimitHintText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(
          top: GainerSpacing.xs,
          left: GainerSpacing.xxs,
        ),
        child: Text(
          text,
          key: const ValueKey('muscle-limit-hint'),
          style: GainerTypography.caption.copyWith(
            color: GainerDesign.colorsOf(context).warning,
          ),
        ),
      ),
    );
  }
}

/// Alle Muskeln als Chips nach Gruppen. Ein Tipp schaltet keiner → primär →
/// sekundär → keiner. Primär ist gefüllt, sekundär umrandet, beide tragen
/// zusätzlich ihre Rolle als Text.
class MuscleRoleEditor extends StatelessWidget {
  const MuscleRoleEditor({
    required this.selection,
    required this.onTap,
    super.key,
  });

  final MuscleSelection selection;
  final ValueChanged<Muscle> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (group, muscles) in muscleGroups) ...[
          Padding(
            padding: const EdgeInsets.only(
              left: GainerSpacing.xxs,
              top: GainerSpacing.xs,
              bottom: GainerSpacing.xxs,
            ),
            child: Text(
              group,
              style: GainerTypography.caption.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
          Wrap(
            spacing: GainerSpacing.xs,
            runSpacing: GainerSpacing.xs,
            children: [
              for (final muscle in muscles)
                _MuscleChip(
                  muscle: muscle,
                  role: selection.roleOf(muscle),
                  onTap: () => onTap(muscle),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({
    required this.muscle,
    required this.role,
    required this.onTap,
  });

  final Muscle muscle;
  final MuscleRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final roleLabel = muscleRoleLabel(role);
    final primary = role == MuscleRole.primary;
    // Primär: Auswahlform (R5 D.7) mit Haken; sekundär: Rahmen-Chip, Fläche
    // wie das Panel, Rahmen und Text in Textfarbe; keiner: Feld.
    final (background, border) = switch (role) {
      MuscleRole.primary => (colors.selectionFill, colors.selectionFill),
      MuscleRole.secondary => (colors.surface, colors.primaryText),
      MuscleRole.none => (colors.elevatedSurface, colors.separator),
    };
    final radius = BorderRadius.circular(GainerRadii.chip);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    return GainerPressable(
      key: ValueKey('muscle-option-${muscle.name}'),
      selected: role != MuscleRole.none,
      semanticLabel: roleLabel == null
          ? muscle.label
          : '${muscle.label}, $roleLabel',
      effect: GainerPressEffect.highlight,
      borderRadius: BorderRadius.circular(GainerRadii.chip),
      minSize: 0,
      onTap: () {
        GainerHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOut,
        // 10 + Zeile + 10 + Rand ergibt etwa 44 pt Tippfläche.
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.s,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border, width: 1.5),
          borderRadius: radius,
        ),
        foregroundDecoration: GainerSelection.frame(
          colors,
          selected: primary,
          radius: radius,
        ),
        child: _label(context, colors, primary: primary, roleLabel: roleLabel),
      ),
    );
  }

  /// Name und Rolle; primär mit Haken davor und in 600, damit die Rolle
  /// auch ohne Farbe erkennbar ist.
  Widget _label(
    BuildContext context,
    GainerColors colors, {
    required bool primary,
    required String? roleLabel,
  }) {
    final text = AnimatedDefaultTextStyle(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      style: GainerTypography.body.copyWith(
        color: colors.primaryText,
        fontWeight: primary ? FontWeight.w600 : FontWeight.w400,
      ),
      child: Text.rich(
        TextSpan(
          text: muscle.label,
          children: [
            if (roleLabel != null)
              TextSpan(
                text: ' · $roleLabel',
                // Erbt die animierte Farbe, nur Größe und Gewicht ändern.
                style: TextStyle(
                  fontSize: GainerTypography.caption.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
    if (!primary) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          CupertinoIcons.checkmark_alt,
          size: GainerDesign.glyph(context, 16),
          color: colors.primaryText,
        ),
        const SizedBox(width: GainerSpacing.xxs),
        Flexible(child: text),
      ],
    );
  }
}
