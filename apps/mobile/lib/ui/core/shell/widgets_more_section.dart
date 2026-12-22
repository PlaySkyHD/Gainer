import 'package:flutter/cupertino.dart';

import '../../../data/services/native/today_widget_publisher.dart';
import '../components/components.dart';
import '../theme.dart';

/// Gruppe „Widgets“ in „Mehr“: Schalter für die Werte im Widget „Heute“.
/// Er wirkt sofort; scheitert das Schreiben, springt er zurück und darunter
/// steht der Fehler.
class WidgetsMoreSection extends StatefulWidget {
  const WidgetsMoreSection({required this.publisher, super.key});

  final TodayWidgetPublisher publisher;

  @override
  State<WidgetsMoreSection> createState() => _WidgetsMoreSectionState();
}

class _WidgetsMoreSectionState extends State<WidgetsMoreSection> {
  bool _failed = false;

  /// Zählt die Versuche, damit derselbe Fehler erneut angesagt wird.
  int _attempt = 0;

  Future<void> _change(bool visible) async {
    final attempt = ++_attempt;
    var failed = false;
    try {
      await widget.publisher.setValuesVisible(visible);
    } on Object {
      failed = true;
    }
    if (mounted && attempt == _attempt) setState(() => _failed = failed);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GainerGroupedSection(
        header: 'Widgets',
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: widget.publisher.valuesVisible,
            builder: (context, visible, _) => GainerListRow(
              key: const ValueKey('more-widget-values'),
              title: 'Werte im Widget zeigen',
              subtitle:
                  'Plan, Kalorien und Protein, auch auf dem Sperrbildschirm',
              leadingIcon: CupertinoIcons.rectangle_on_rectangle,
              trailing: GainerSwitch(value: visible, onChanged: _change),
            ),
          ),
        ],
      ),
      if (_failed)
        GainerErrorText(
          'Das Widget konnte nicht geändert werden. Versuche es erneut.',
          occurrence: _attempt,
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            0,
          ),
        ),
    ],
  );
}
