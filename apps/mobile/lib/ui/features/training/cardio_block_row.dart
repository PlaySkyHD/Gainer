import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Taste einer Cardio-Zeile. VoiceOver liest [semanticLabel], weil mehrere
/// Zeilen dieselbe Beschriftung tragen.
typedef CardioBlockAction = ({
  String label,
  String semanticLabel,
  IconData? icon,
  VoidCallback? onPressed,
});

/// „Starten“ eines Blocks; ohne [onPressed] blass.
CardioBlockAction cardioBlockStartAction({
  required CardioActivityType activityType,
  required int minutes,
  required VoidCallback? onPressed,
}) => (
  label: 'Starten',
  semanticLabel:
      '${activityType.label}, $minutes '
      '${minutes == 1 ? 'Minute' : 'Minuten'} starten',
  icon: CupertinoIcons.play_fill,
  onPressed: onPressed,
);

/// Zeile eines Cardio-Blocks im Plan und im Training: Text, daneben die Taste
/// [action] und rechts [trailing]. Ab Textgröße 1,5 steht die Taste unter dem
/// Text.
class CardioBlockRow extends StatelessWidget {
  const CardioBlockRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.action,
    this.trailing,
    this.showChevron = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final CardioBlockAction? action;
  final Widget? trailing;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final button = switch (action) {
      final action? => _button(action, expand: stacked),
      null => null,
    };
    final row = GainerListRow(
      title: title,
      subtitle: subtitle,
      showChevron: showChevron,
      onTap: onTap,
      trailing: stacked || button == null
          ? trailing
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                button,
                if (trailing case final widget?) ...[
                  const SizedBox(width: GainerSpacing.s),
                  widget,
                ],
              ],
            ),
    );
    if (!stacked || button == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            0,
            GainerSpacing.m,
            GainerSpacing.s,
          ),
          child: button,
        ),
      ],
    );
  }

  static Widget _button(CardioBlockAction action, {required bool expand}) =>
      Semantics(
        container: true,
        button: true,
        enabled: action.onPressed != null,
        label: action.semanticLabel,
        onTap: action.onPressed,
        excludeSemantics: true,
        child: GainerPillButton(
          label: action.label,
          icon: action.icon,
          variant: GainerPillVariant.tonal,
          compact: !expand,
          expand: expand,
          onPressed: action.onPressed,
        ),
      );
}
