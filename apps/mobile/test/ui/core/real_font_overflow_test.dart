// Überlauf mit echten Schriften (Spec 4.5, 12.3 P0c): Geist Mono ist
// schmaler als die Testschrift, Geist proportional. Bei Textgröße 2,0 und
// 1,3 auf 320 pt (iPhone SE) darf im Trainingskopf mit Timer, in den
// Satzzeilen, in der Pausenleiste und in der Ernährungs-Zusammenfassung
// nichts überlaufen. Die App läuft dafür mit dem Vorschau-Konto wie in den
// Screenshots.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../../integration_test/ui_design_fixture.dart';
import '../../screenshots/screenshot_harness.dart';
import 'real_fonts.dart';

const _scales = [2.0, 1.3];

/// Startet die App mit dem Vorschau-Konto auf 320 × 568 pt bei [textScale]
/// und führt [body] aus.
Future<void> _run(
  WidgetTester tester,
  double textScale,
  Future<void> Function(ScreenshotDriver driver) body,
) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(640, 1136);
  tester.view.viewPadding = const FakeViewPadding(top: 40);
  tester.view.padding = const FakeViewPadding(top: 40);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final fixture = await tester.runAsync(
    () => createUiDesignFixture(richData: true),
  );
  if (fixture == null) throw StateError('Fixture fehlt.');
  try {
    await tester.pumpWidget(fixture.app(GainerTheme.light));
    final progress = fixture.account.progressViewModel;
    for (var i = 0; i < 40 && progress.dashboard == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final driver = ScreenshotDriver(tester, (_) async {});
    await driver.settle();
    _expectNoOverflow(tester, 'Start');
    await body(driver);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _dispose(tester, fixture);
  }
}

Future<void> _dispose(WidgetTester tester, UiDesignFixture fixture) async {
  var done = false;
  final disposal = fixture.dispose().then<void>(
    (_) => done = true,
    onError: (Object _, StackTrace _) => done = true,
  );
  for (var attempt = 0; attempt < 100 && !done; attempt++) {
    await tester.pump(const Duration(milliseconds: 10));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  if (done) await disposal;
}

/// Kein Layout-Fehler (etwa „A RenderFlex overflowed“) seit dem letzten
/// Aufruf.
void _expectNoOverflow(WidgetTester tester, String where) {
  final error = tester.takeException();
  expect(error, isNull, reason: '$where: $error');
}

/// Ob ein sichtbarer Text Geist Mono nutzt, auch in einem Teil-Span wie
/// beim Timer.
bool _usesMono(WidgetTester tester) {
  var found = false;
  for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
    text.text.visitChildren((span) {
      if (span.style?.fontFamily == GainerFonts.mono) found = true;
      return !found;
    });
  }
  return found;
}

Future<void> _startPlanWorkout(ScreenshotDriver d) async {
  await d.tab('Übersicht');
  await d.tapKey('training-today-start');
}

/// Scrollt den Trainings-Screen bis zum Ende und prüft jeden Schritt; die
/// Liste baut Zeilen erst, wenn sie ins Bild kommen.
Future<void> _scrollThrough(
  WidgetTester tester,
  ScreenshotDriver d,
  String where,
) async {
  for (var step = 1; step <= 14; step++) {
    await d.scrollBy(260);
    _expectNoOverflow(tester, '$where, Schritt $step');
  }
}

void main() {
  setUpAll(loadGainerFonts);

  for (final scale in _scales) {
    group('Textgröße $scale auf 320 pt', () {
      testWidgets('Trainingskopf mit Timer und Satzzeilen', (tester) async {
        await _run(tester, scale, (d) async {
          await _startPlanWorkout(d);
          _expectNoOverflow(tester, 'Trainingskopf');
          await _scrollThrough(tester, d, 'Satzzeilen');
        });
      });

      testWidgets('Pausenleiste', (tester) async {
        await _run(tester, scale, (d) async {
          await _startPlanWorkout(d);
          await d.tapSemantics('Timer');
          _expectNoOverflow(tester, 'Timer-Sheet');
          await d.tapSemantics('Timer auf 1:00');
          _expectNoOverflow(tester, 'Timer-Sheet mit Pause');
          // Der Pfeil im Sheet minimiert; die Pausenleiste bleibt.
          await d.tapSemantics('Minimieren');
          _expectNoOverflow(tester, 'Pausenleiste');
          // Die Restzeit steht in `timer` (Geist Mono); gemessen wird also
          // mit der echten Mono-Schrift.
          expect(_usesMono(tester), isTrue);
          await _scrollThrough(tester, d, 'Pausenleiste über Satzzeilen');
        });
      });

      testWidgets('Zusammenfassung', (tester) async {
        await _run(tester, scale, (d) async {
          // Übersicht: Ernährungskarte mit GainerNutritionSummary.
          await d.tab('Übersicht');
          await d.scrollTo(find.byType(GainerNutritionSummary));
          expect(find.byType(GainerNutritionSummary), findsOneWidget);
          _expectNoOverflow(tester, 'Zusammenfassung in der Übersicht');
          await d.scrollBy(260);
          _expectNoOverflow(tester, 'Makros in der Übersicht');

          // Essen: Tageskarte mit Ziel und Makros (C stellt sie auf die
          // Zusammenfassung um).
          await d.tab('Essen');
          _expectNoOverflow(tester, 'Essen');
          for (var step = 1; step <= 4; step++) {
            await d.scrollBy(260);
            _expectNoOverflow(tester, 'Essen, Schritt $step');
          }
        });
      });
    });
  }
}
