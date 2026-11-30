import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_card.dart';
import 'gainer_clipboard.dart';
import 'gainer_date_row.dart';
import 'gainer_list_row.dart';
import 'gainer_pressable.dart';

/// Zeilen in einer gemeinsamen Karte, getrennt durch feine Trenner.
/// `header` steht über der Karte, `footer` als Fußnote darunter.
class GainerGroupedSection extends StatelessWidget {
  const GainerGroupedSection({
    required this.children,
    this.header,
    this.footer,
    super.key,
  });

  final String? header;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Container(
            height: 0.5,
            margin: const EdgeInsets.only(left: GainerSpacing.m),
            color: colors.separator,
          ),
        );
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header case final text?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              0,
              GainerSpacing.m,
              GainerSpacing.xs,
            ),
            child: Text(
              text,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        GainerCard(
          padding: EdgeInsets.zero,
          // Nur Karten mit tippbaren Zeilen brauchen den Zuschnitt.
          clip: children.any(_isPressable),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        ),
        if (footer case final text?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
            child: Text(
              text,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
      ],
    );
  }
}

/// Zeilen, die beim Drücken eine Hervorhebung zeigen.
bool _isPressable(Widget child) => switch (child) {
  GainerListRow(:final onTap, :final enabled) => onTap != null && enabled,
  GainerCopyRow() || GainerPressable() || GainerDateRow() => true,
  _ => false,
};
