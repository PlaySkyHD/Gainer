// Große Schrift in der Pausenleiste (Council R4, Sol und Opus): „−15 s“,
// „+15 s“ und „Als Nächstes …“ wachsen mit der Textgröße bis zum 1,5-fachen;
// die Bedienzeile teilt sich auf zwei Reihen auf, wenn sie nicht mehr in
// eine passt. Gemessen mit den echten Schriften.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

const _next = RestTimerNextSet(
  name: 'Kniebeuge · Satz 2',
  values: '95 kg × 8',
  spokenValues: '95 Kilogramm mal 8',
);

final _shorten = find.byKey(const ValueKey('rest-timer-bar-shorten'));
final _extend = find.byKey(const ValueKey('rest-timer-bar-extend'));
final _close = find.bySemanticsLabel('Pause beenden');
final _pause = find.bySemanticsLabel('Anhalten');

/// Zeilenhöhe eines Textes mit [style] bei [scale].
double _lineHeight(TextStyle style, double scale) =>
    style.fontSize! * style.height! * scale;

void main() {
  setUpAll(loadGainerFonts);

  Future<RestTimerController> pumpBar(
    WidgetTester tester,
    RestTimerFixture fixture, {
    required double textScale,
    double width = 320,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = fixture.controllerFor();
    await controller.load();
    await controller.start();
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: Align(
          alignment: Alignment.bottomCenter,
          child: RestTimerBar(controller: controller, next: _next),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  for (final (scale, factor) in [(1.3, 1.3), (2.0, 1.5)]) {
    testWidgets('„−15 s“ und „+15 s“ wachsen bei $scale mit (bis 1,5)', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        await pumpBar(tester, fixture, textScale: scale);

        final line = _lineHeight(GainerTypography.button, factor);
        for (final label in ['−15 s', '+15 s']) {
          // Die gezeichnete Höhe: Eine Taste, die ihren Text in eine feste
          // Breite schrumpft, fiele hier auf.
          expect(
            tester.getRect(find.text(label)).height,
            closeTo(line, 0.5),
            reason: label,
          );
        }
        expect(tester.getSize(_shorten), tester.getSize(_extend));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('„Als Nächstes …“ wächst bei 2,0 bis zum 1,5-fachen', (tester) {
    return runRestTimerTest((fixture) async {
      await pumpBar(tester, fixture, textScale: 2);

      // Ab 1,3 steht „Als Nächstes · Kniebeuge · Satz 2“ als Zeile unter
      // der Restzeit.
      expect(
        tester.getRect(find.text('Kniebeuge · Satz 2')).height,
        closeTo(_lineHeight(GainerTypography.meta, 1.5), 0.5),
      );
      final kennung = find.descendant(
        of: findKennung('Als Nächstes'),
        matching: find.byType(RichText),
      );
      final base = tester.widget<RichText>(kennung).text.style!.fontSize!;
      expect(tester.getRect(kennung).height, greaterThanOrEqualTo(base * 1.5));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('bei Textgröße 1 steht die Bedienzeile in einer Reihe', (tester) {
    return runRestTimerTest((fixture) async {
      await pumpBar(tester, fixture, textScale: 1, width: 393);

      final row = tester.getCenter(_pause).dy;
      for (final key in [_shorten, _extend, _close]) {
        expect(tester.getCenter(key).dy, closeTo(row, 0.5));
      }
    });
  });

  // 1,29 knapp unter `RestTimerBar.valuesTextScaleLimit`, 2,0 über der
  // Kappung bei 1,5.
  for (final scale in [1.29, 2.0]) {
    testWidgets('auf 320 pt bei $scale ohne Überlauf, die Bedienzeile '
        'teilt sich bei Bedarf auf', (tester) {
      return runRestTimerTest((fixture) async {
        await pumpBar(tester, fixture, textScale: scale);

        expect(tester.takeException(), isNull);
        for (final key in [_pause, _shorten, _extend, _close]) {
          final rect = tester.getRect(key);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
          expect(key.hitTestable(), findsOneWidget);
        }
        // „−15 s“ links von „+15 s“, gleiche Größe, nebeneinander.
        expect(
          tester.getRect(_shorten).right,
          lessThanOrEqualTo(tester.getRect(_extend).left),
        );
        expect(tester.getSize(_shorten), tester.getSize(_extend));
        expect(tester.getCenter(_shorten).dy, tester.getCenter(_extend).dy);
        // Passt nicht alles in eine Reihe, stehen „−15 s“ und „+15 s“ in
        // einer eigenen Reihe unter Anhalten und ✕.
        final pause = tester.getRect(_pause);
        final shorten = tester.getRect(_shorten);
        final oneRow = (tester.getCenter(_shorten).dy - pause.center.dy).abs();
        expect(
          oneRow < 0.5 || shorten.top >= pause.bottom,
          isTrue,
          reason: 'Tasten überlappen: $pause / $shorten',
        );
        if (scale == 2.0) {
          // Bei 2,0 passt die Zeile auf 320 pt nicht mehr: zwei Reihen,
          // „−15 s“ und „+15 s“ halbe-halbe.
          expect(shorten.top, greaterThanOrEqualTo(pause.bottom));
          expect(
            tester.getSize(_shorten).width,
            greaterThan(tester.getSize(_pause).width),
          );
        }
        // Die Restzeit bleibt lesbar.
        expect(
          tester.getRect(find.text('3:00')).height,
          greaterThanOrEqualTo(GainerTypography.readoutXL.fontSize!),
        );
      });
    });
  }
}
