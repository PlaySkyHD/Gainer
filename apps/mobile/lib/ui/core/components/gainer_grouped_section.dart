import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_card.dart';
import 'gainer_clipboard.dart';
import 'gainer_date_row.dart';
import 'gainer_list_row.dart';
import 'gainer_pressable.dart';
import 'gainer_section_header.dart';

/// Zeilen in einem gemeinsamen Panel, getrennt durch Haarlinien in voller
/// Breite (Spec 6.2). `header` steht über dem Panel wie ein
/// [GainerSectionHeader] (Kennung oder Rückfall auf Geist), `footer` als
/// Fußnote in `footnote` darunter.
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
      if (i > 0) rows.add(Container(height: 0.5, color: colors.separator));
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header case final text?)
          Padding(
            // Mit dem Rand des Kopfs steht die Kennung auf der Flucht der
            // Zeilentitel (16 pt).
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m - GainerSpacing.xxs,
              0,
              GainerSpacing.m - GainerSpacing.xxs,
              GainerSpacing.xs,
            ),
            child: GainerSectionHeader(title: text),
          ),
        GainerCard(
          padding: EdgeInsets.zero,
          // Nur Panels mit tippbaren Zeilen brauchen den Zuschnitt.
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
              style: GainerTypography.footnote.copyWith(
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
