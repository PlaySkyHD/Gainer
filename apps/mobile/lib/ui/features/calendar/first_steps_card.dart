import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'first_steps_view_model.dart';

const _title = 'Erste Schritte';

/// Karte „Erste Schritte“ für neue Konten: vier feste Schritte mit Haken aus
/// den Daten, ohne Signaltaste. × oben rechts blendet sie endgültig aus.
///
/// VoiceOver liest erst Titel und Stand, dann die Schritte und zuletzt ×.
class FirstStepsCard extends StatelessWidget {
  const FirstStepsCard({
    required this.done,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  final Set<FirstStep> done;
  final ValueChanged<FirstStep> onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey('first-steps-card'),
      container: true,
      explicitChildNodes: true,
      child: Stack(
        children: [
          GainerCard(
            padding: EdgeInsets.zero,
            clip: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context),
                for (final step in FirstStep.values) _row(step),
                const SizedBox(height: GainerSpacing.xxs),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              container: true,
              sortKey: OrdinalSortKey(FirstStep.values.length + 1),
              child: GainerToolbarButton(
                key: const ValueKey('first-steps-dismiss'),
                icon: CupertinoIcons.xmark,
                semanticLabel: 'Erste Schritte ausblenden',
                compact: true,
                onPressed: onDismiss,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final count = '${done.length} von ${FirstStep.values.length}';
    final countText = Text(
      count,
      style: GainerTypography.footnote.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    );
    final title = gainerPanelKennung(context, _title);
    // Bei großer Schrift steht der Stand unter dem Titel statt daneben.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return Semantics(
      container: true,
      sortKey: const OrdinalSortKey(0),
      label: '$_title, $count erledigt',
      excludeSemantics: true,
      child: Padding(
        // Rechts bleibt Platz für ×, das über der Karte liegt.
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          14,
          GainerSizes.minHit + GainerSpacing.xxs,
          GainerSpacing.xs,
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, countText],
              )
            : Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: GainerSpacing.xs),
                  countText,
                ],
              ),
      ),
    );
  }

  Widget _row(FirstStep step) {
    final isDone = done.contains(step);
    final open = isDone ? null : () => onOpen(step);
    return Semantics(
      container: true,
      sortKey: OrdinalSortKey(step.index + 1),
      label: '${step.title}, ${isDone ? 'erledigt' : 'offen'}',
      button: !isDone,
      onTap: open,
      excludeSemantics: true,
      child: GainerListRow(
        key: ValueKey('first-steps-${step.name}'),
        title: step.title,
        leadingIcon: isDone
            ? CupertinoIcons.checkmark_square_fill
            : CupertinoIcons.square,
        showChevron: !isDone,
        onTap: open,
      ),
    );
  }
}
