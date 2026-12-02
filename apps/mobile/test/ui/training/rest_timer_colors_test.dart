import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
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

/// Pausentimer und Pausenleiste liegen im Anzeigefenster (Spec 9.3): in
/// Hell und Dunkel die Fensterpalette, mit „Kontrast erhöhen“ ihre
/// HC-Fassung.
const _windowPalettes = {
  'window': GainerColors.window,
  'windowHighContrast': GainerColors.windowHighContrast,
};

void main() {
  group('Segmentskala im Anzeigefenster', () {
    for (final MapEntry(key: name, value: colors) in _windowPalettes.entries) {
      test('Zeiger und Füllung heben sich ab ($name)', () {
        // WCAG 1.4.11: Der Zeiger trägt den Grafikkontrast, auch gegen die
        // Spur und die Fensterfläche.
        expect(
          _contrast(colors.needle, colors.track),
          greaterThanOrEqualTo(3),
          reason: 'Zeiger gegen Spur',
        );
        expect(
          _contrast(colors.needle, colors.background),
          greaterThanOrEqualTo(3),
          reason: 'Zeiger gegen Fenster',
        );
        expect(
          _contrast(colors.signal, colors.background),
          greaterThanOrEqualTo(3),
          reason: 'Füllung gegen Fenster',
        );
        // Die Spur selbst bleibt im Fenster sichtbar.
        expect(colors.track, isNot(colors.background));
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
            child: Builder(
              builder: (context) => GainerDesign.window(
                context: context,
                child: RestTimerToggleButton(phase: phase, onPressed: () {}),
              ),
            ),
          ),
        ),
      );
    }

    BoxDecoration face(WidgetTester tester) {
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(RestTimerToggleButton),
          matching: find.byWidgetPredicate(
            (widget) => widget is Container && widget.decoration != null,
          ),
        ),
      );
      return container.decoration! as BoxDecoration;
    }

    for (final brightness in Brightness.values) {
      testWidgets('läuft: neutrale Fenstertaste mit ⏸ (${brightness.name})', (
        tester,
      ) async {
        await pumpToggle(
          tester,
          RestTimerPhase.running,
          brightness: brightness,
        );
        const colors = GainerColors.window;
        final icon = tester.widget<Icon>(
          find.byIcon(CupertinoIcons.pause_fill),
        );
        expect(face(tester).color, colors.elevatedSurface);
        expect(icon.color, colors.primaryText);
        expect(
          _contrast(icon.color!, colors.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        // Kein Signal: Anhalten ist keine Hauptaktion.
        expect(find.byType(GainerSignalSurface), findsNothing);
      });

      testWidgets('bereit: Signaltaste mit ▶ (${brightness.name})', (
        tester,
      ) async {
        await pumpToggle(tester, RestTimerPhase.ready, brightness: brightness);
        const colors = GainerColors.window;
        final icon = tester.widget<Icon>(find.byIcon(CupertinoIcons.play_fill));
        expect(face(tester).color, colors.signal);
        expect(icon.color, colors.onSignal);
        expect(
          _contrast(icon.color!, colors.signal),
          greaterThanOrEqualTo(4.5),
        );
        expect(find.byType(GainerSignalSurface), findsOneWidget);
      });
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
