import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/muscle_roles.dart';
import '../../../domain/models/training/muscles.dart';
import '../../core/theme.dart';

const _primaryLabel = 'Primär';
const _secondaryLabel = 'Sekundär';

/// Kurze Beschriftung der Rolle; null ohne Rolle.
String? muscleRoleLabel(MuscleRole role) => switch (role) {
  MuscleRole.primary => _primaryLabel,
  MuscleRole.secondary => _secondaryLabel,
  MuscleRole.none => null,
};

/// Hinweis, wenn ein Tipp an einer Höchstzahl gescheitert ist.
String muscleLimitHint(
  MuscleLimitHit limit,
  Muscle muscle,
  MuscleSelection selection,
) => switch (limit) {
  MuscleLimitHit.primaryFull =>
    'Höchstens ${selection.primaryLimit} primäre Muskeln. '
        '${muscle.label} ist jetzt sekundär.',
  MuscleLimitHit.secondaryFull =>
    'Höchstens ${selection.secondaryLimit} sekundäre Muskeln. '
        '${muscle.label} ist jetzt entfernt.',
  MuscleLimitHit.bothFull =>
    '$_primaryLabel und $_secondaryLabel sind voll. '
        'Entferne zuerst einen Muskel.',
};

/// Alle Muskeln als Chips nach Gruppen. Ein Tipp schaltet keiner → primär →
/// sekundär → keiner. Primär ist gefüllt, sekundär umrandet, beide tragen
/// zusätzlich ihre Rolle als Text.
class MuscleRoleEditor extends StatelessWidget {
  const MuscleRoleEditor({
    required this.selection,
    required this.onTap,
    this.hint,
    super.key,
  });

  final MuscleSelection selection;
  final ValueChanged<Muscle> onTap;

  /// Hinweis zur Höchstzahl nach dem letzten Tipp.
  final String? hint;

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
        if (hint case final text?)
          Padding(
            padding: const EdgeInsets.only(
              top: GainerSpacing.s,
              left: GainerSpacing.xxs,
            ),
            child: Text(
              text,
              key: const ValueKey('muscle-limit-hint'),
              style: GainerTypography.caption.copyWith(color: colors.warning),
            ),
          ),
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
    final (background, border, foreground) = switch (role) {
      MuscleRole.primary => (colors.accent, colors.accent, colors.onAccent),
      MuscleRole.secondary => (
        colors.accent.withValues(alpha: 0.12),
        colors.accent,
        colors.accent,
      ),
      MuscleRole.none => (
        colors.elevatedSurface,
        colors.separator,
        colors.primaryText,
      ),
    };
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: role != MuscleRole.none,
      label: roleLabel == null ? muscle.label : '${muscle.label}, $roleLabel',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('muscle-option-${muscle.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: animate ? const Duration(milliseconds: 150) : Duration.zero,
          curve: Curves.easeOut,
          // 10 + Zeile + 10 + Rand ergibt etwa 44 pt Tippfläche.
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.s,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: background,
            border: Border.all(color: border, width: 1.5),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text.rich(
            TextSpan(
              text: muscle.label,
              children: [
                if (roleLabel != null)
                  TextSpan(
                    text: ' · $roleLabel',
                    style: GainerTypography.caption.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            style: GainerTypography.body.copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
