import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_toggle_button.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// WCAG 2.x Kontrastverhältnis wie in `gainer_contrast_test.dart`.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + .05) / (darker + .05);
}

/// Der Pausentimer liegt als Sheet eine Ebene über der Seite.
const _sheetPalettes = {
  'light': GainerColors.lightElevated,
  'lightHighContrast': GainerColors.lightElevatedHighContrast,
  'darkElevated': GainerColors.darkElevated,
  'darkElevatedHighContrast': GainerColors.darkElevatedHighContrast,
};

void main() {
  group('Fortschrittsring im Pausen-Sheet', () {
    for (final MapEntry(key: name, value: colors) in _sheetPalettes.entries) {
      test('Akzentbogen hebt sich von der Spur ab ($name)', () {
        final track = restTimerRingTrackColor(colors);
        // WCAG 1.4.11: der Bogen ist die Grafik, die den Fortschritt zeigt.
        expect(
          _contrast(colors.accent, track),
          greaterThanOrEqualTo(3),
          reason: 'Bogen gegen Spur',
        );
        // Die Spur selbst bleibt auf dem Sheet sichtbar.
        expect(track, isNot(colors.background));
      });
    }
  });

  group('Anhalten-Knopf', () {
    Future<void> pumpToggle(
      WidgetTester tester,
      RestTimerPhase phase, {
      Brightness brightness = Brightness.light,
    }) async {
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: Center(
            child: RestTimerToggleButton(phase: phase, onPressed: () {}),
          ),
        ),
      );
    }

    for (final brightness in Brightness.values) {
      testWidgets(
        'läuft: orange Fläche mit dunklem Symbol (${brightness.name})',
        (tester) async {
          await pumpToggle(
            tester,
            RestTimerPhase.running,
            brightness: brightness,
          );
          final colors = GainerColors.forBrightness(brightness);
          final button = tester.widget<CupertinoButton>(
            find.byType(CupertinoButton),
          );
          final icon = tester.widget<Icon>(
            find.byIcon(CupertinoIcons.pause_fill),
          );
          expect(button.color, colors.warningFill);
          expect(icon.color, colors.onWarningFill);
          expect(
            _contrast(icon.color!, button.color!),
            greaterThanOrEqualTo(3),
          );
        },
      );
    }
  });

  testWidgets('±15 s im Sheet: langes Halten zählt genau einen Schritt', (
    tester,
  ) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await controller.stop();
      final before = controller.remainingSeconds;
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('rest-timer-sheet-extend'))),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      await gesture.up();
      await tester.pump();
      expect(controller.remainingSeconds, before + 15);
    });
  });
}
