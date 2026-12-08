import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../../integration_test/ui_design_fixture.dart';
import '../../screenshots/screenshot_harness.dart';
import '../core/real_fonts.dart';

/// Council R4 (Sol/Opus N5): Im Szenario `overview` (iPhone 15 Pro,
/// 393 × 852 pt, Textgröße 1,0) muss der Protein-Rest „noch 60 g“ im ersten
/// Bildschirm vollständig lesbar sein, also über dem 28-pt-Auslauf, mit dem
/// die Inhalte unter der Tableiste verblassen.
void main() {
  setUpAll(loadGainerFonts);

  for (final brightness in Brightness.values) {
    testWidgets('Übersicht ${brightness.name}: „noch 60 g“ steht über dem '
        'Auslauf der Tableiste', (tester) async {
      _useIphone15Pro(tester);
      final fixture = await tester.runAsync(
        () => createUiDesignFixture(richData: true),
      );
      if (fixture == null) throw StateError('Fixture fehlt.');
      try {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        const world = GainerColorWorlds.standard;
        await tester.pumpWidget(
          ScreenshotAppearance(
            world: world,
            child: fixture.app(GainerTheme.forWorld(world, brightness)),
          ),
        );
        await _waitForDashboard(tester, fixture);

        final card = find.byKey(const ValueKey('calendar-nutrition-card'));
        expect(card, findsOneWidget);
        final rest = find.descendant(
          of: card,
          matching: find.text('noch 60 g'),
        );
        expect(rest, findsOneWidget);
        final restRect = tester.getRect(rest);
        final fadeTop = _fadeTop(tester);
        expect(
          restRect.bottom,
          lessThanOrEqualTo(fadeTop),
          reason:
              '„noch 60 g“ endet bei ${restRect.bottom}, der Auslauf der '
              'Tableiste beginnt bei $fadeTop',
        );
        // Und vollständig über der Tableiste selbst.
        final tabBar = tester.getRect(find.byType(GainerFloatingTabBar));
        expect(restRect.bottom, lessThan(tabBar.top));
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await _dispose(tester, fixture);
      }
    });
  }
}

void _useIphone15Pro(WidgetTester tester) {
  // iPhone 15 Pro wie im Screenshot-Werkzeug: 393 × 852 pt, sichere
  // Bereiche 59/34 pt, Textgröße 1,0.
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
  tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
  tester.platformDispatcher.textScaleFactorTestValue = 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Oberkante des Auslaufs über der Tableiste: der Verlauf von durchsichtig
/// zur Seitenfarbe am unteren Rand des Inhalts.
double _fadeTop(WidgetTester tester) {
  final fades = find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).gradient is LinearGradient &&
        ((widget.decoration as BoxDecoration).gradient! as LinearGradient)
                .colors
                .first
                .a ==
            0,
  );
  final tabTop = tester.getRect(find.byType(GainerFloatingTabBar)).top;
  // Der Auslauf endet dort, wo der Bereich der Tableiste beginnt.
  final candidates = [
    for (final element in fades.evaluate())
      tester.getRect(find.byWidget(element.widget)),
  ].where((rect) => rect.bottom <= tabTop + 0.5 && rect.height >= 20);
  expect(candidates, isNotEmpty, reason: 'Auslauf der Tableiste fehlt');
  return candidates.map((rect) => rect.top).reduce((a, b) => a > b ? a : b);
}

Future<void> _waitForDashboard(
  WidgetTester tester,
  UiDesignFixture fixture,
) async {
  final viewModel = fixture.account.progressViewModel;
  for (var i = 0; i < 40 && viewModel.dashboard == null; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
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
