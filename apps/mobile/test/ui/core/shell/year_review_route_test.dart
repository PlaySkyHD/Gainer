import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show createUiDesignFixture;

/// Lässt Datenbank (echte Zeit) und Bilder (Fake-Uhr) abwechselnd laufen.
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

/// Antippen der Mitteilung „Dein 2026 ist fertig“ (#1366): Der Rückblick
/// öffnet über der Übersicht, auch wenn die Anfrage beim Start schon wartet.
void main() {
  for (final waiting in [true, false]) {
    testWidgets('öffnet den Rückblick einmal und merkt ihn als geöffnet, '
        '${waiting ? 'nach einem Kaltstart' : 'bei geöffneter App'}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fixture = (await tester.runAsync(createUiDesignFixture))!;
      addTearDown(() => tester.runAsync(fixture.dispose));
      final shell = fixture.controller.shell;
      final template = fixture.app(GainerTheme.forBrightness(Brightness.light));
      final app = CupertinoApp(
        theme: template.theme,
        supportedLocales: template.supportedLocales,
        localizationsDelegates: template.localizationsDelegates,
        home: MobileShell(
          controller: fixture.controller,
          account: fixture.account,
        ),
      );

      if (waiting) shell.requestOpenYearReview();
      await tester.pumpWidget(app);
      final screen = find.byType(YearReviewScreen, skipOffstage: false);
      if (!waiting) {
        await tester.pump();
        expect(find.byType(YearReviewScreen), findsNothing);
        shell
          ..requestOpenYearReview()
          ..requestOpenYearReview();
      }
      await _pumpUntil(tester, () => screen.evaluate().isNotEmpty);
      expect(screen, findsOneWidget);
      final year = tester.widget<YearReviewScreen>(screen).year;
      bool? seen;
      unawaited(
        fixture.account.yearReview.isSeen(year).then((value) => seen = value),
      );
      await _pumpUntil(tester, () => seen != null);
      expect(seen, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
