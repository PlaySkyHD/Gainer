import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';

/// Buchstabe einer Übung in ihrem Superset. Für VoiceOver nennt ihn die Zeile.
class SupersetBadge extends StatelessWidget {
  const SupersetBadge({required this.letter, super.key});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.accent,
        borderRadius: BorderRadius.circular(GainerRadii.setLabel),
      ),
      child: Text(
        letter,
        style: GainerTypography.label.copyWith(color: colors.onAccent),
      ),
    );
  }
}
