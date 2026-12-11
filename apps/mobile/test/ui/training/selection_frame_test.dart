import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_format.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Auswahl in der Pausen-Schnellwahl (R5 D.7): Die gewählte Dauer ist auch
/// für VoiceOver als gewählt erkennbar. Form und Farben zeigen die Goldens.
void main() {
  testWidgets('Pausen-Schnellwahl: gewählte Dauer ist als gewählt markiert', (
    tester,
  ) {
    return runRestTimerTest((timers) async {
      final controller = timers.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      final selectedText = formatRestTimerCountdown(
        controller.state.baseDurationSeconds,
      );
      final chosen = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Timer auf $selectedText',
      );
      expect(
        tester.getSemantics(chosen),
        matchesSemantics(
          label: 'Timer auf $selectedText',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
    });
  });
}
