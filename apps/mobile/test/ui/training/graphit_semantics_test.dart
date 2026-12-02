import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import '../core/kennung_finder.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Semantik der Anzeigen und Kennungen im Training (Spec 4.3, 12.1 Punkt 3):
/// Restzeit als eine Zahl mit Bezeichnung, Kennungen in normaler
/// Schreibung, Ablauf als Wort.
void main() {
  Future<void> pumpBar(WidgetTester tester, RestTimerController controller) =>
      tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );

  testWidgets('Pausenleiste: Restzeit als Button, Kennung normal', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.startShortcut(60);
      await pumpBar(tester, controller);
      await tester.pump();

      expect(
        find.bySemanticsLabel('Pausentimer 1:00, Timer öffnen'),
        findsOneWidget,
      );
      expect(findKennung('Pause · von 1:00'), findsOneWidget);
      // Keine Versalien für VoiceOver.
      expect(find.bySemanticsLabel(RegExp('PAUSE')), findsNothing);
      // Die Segmentskala wiederholt nur die Restzeit und schweigt.
      expect(find.bySemanticsLabel('Restpause'), findsNothing);
      semantics.dispose();
    });
  });

  testWidgets('Pausenleiste abgelaufen: „Pause vorbei“ als Wort', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.startShortcut(60);
      await advanceRestTimer(tester, fixture.clock, 70);
      await pumpBar(tester, controller);
      await tester.pump();

      expect(
        find.bySemanticsLabel('Pause vorbei, Timer öffnen'),
        findsOneWidget,
      );
      expect(findKennung('Pause vorbei'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('Timer-Sheet: Countdown liest eine Zahl', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Pausenzeit 3:00'), findsOneWidget);
      expect(find.bySemanticsLabel('Pause starten'), findsOneWidget);
      semantics.dispose();
    });
  });
}
