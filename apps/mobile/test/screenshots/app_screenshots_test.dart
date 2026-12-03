// Screenshot-Werkzeug für Design-Reviews. Läuft nur über
// tool/screenshots.sh (setzt GAINER_SCREENSHOT_OUT); in der normalen
// Testsuite wird es übersprungen.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../integration_test/ui_design_fixture.dart';
import 'screenshot_harness.dart';
import 'screenshot_scenarios.dart';

void main() {
  final env = Platform.environment;
  final out = env['GAINER_SCREENSHOT_OUT'];
  final fonts = env['GAINER_SCREENSHOT_FONTS'] ?? '';
  final filter = RegExp(env['GAINER_SCREENSHOT_FILTER'] ?? '.*');
  final themes = (env['GAINER_SCREENSHOT_THEMES'] ?? 'light,dark').split(',');
  final scale = double.tryParse(env['GAINER_SCREENSHOT_SCALE'] ?? '') ?? 2;
  final textScale =
      double.tryParse(env['GAINER_SCREENSHOT_TEXT_SCALE'] ?? '') ?? 1;
  // „Kontrast erhöhen“ aus den iOS-Bedienungshilfen.
  final highContrast = env['GAINER_SCREENSHOT_HIGH_CONTRAST'] == '1';
  // Farbwelt (`--world`), Standard Signal.
  final world = screenshotWorld(env['GAINER_SCREENSHOT_WORLD']);

  testWidgets(
    'captures app screenshots for design review',
    (tester) async {
      await tester.runAsync(() => loadScreenshotFonts(fonts));
      // iPhone 15 Pro: 393 × 852 pt, sichere Bereiche 59/34 pt.
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
      tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (highContrast) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }

      // Weiche Schatten wie auf dem Gerät (Tableiste, Anzeigefenster,
      // Bestätigung).
      await withDeviceShadows(() async {
        final output = Directory(out!);
        final selected = [
          for (final scenario in screenshotScenarios)
            if (filter.hasMatch(scenario.id)) scenario,
        ];
        final index = StringBuffer(
          '# Gainer Screenshots (Farbwelt ${world.name})\n\n',
        );
        final failures = <String>[];
        final sheets = <String, List<(String, ui.Image)>>{};

        for (final themeName in themes) {
          final dark = themeName == 'dark';
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          final theme = GainerTheme.forWorld(
            world,
            dark ? Brightness.dark : Brightness.light,
            highContrast: highContrast,
          );
          for (final scenario in selected) {
            final fixture = await tester.runAsync(
              () => createUiDesignFixture(richData: true),
            );
            if (fixture == null) throw StateError('Fixture fehlt.');
            final boundary = GlobalKey();
            var shot = 0;
            Future<void> capture(String? suffix) async {
              final name = suffix == null
                  ? scenario.id
                  : '${scenario.id}-$suffix';
              await tester.runAsync(() async {
                final image = await captureBoundary(boundary, scale);
                await writePng(
                  image,
                  File('${output.path}/$themeName/$name.png'),
                );
                (sheets[themeName] ??= []).add((name, image));
              });
              shot++;
            }

            try {
              await tester.pumpWidget(
                RepaintBoundary(
                  key: boundary,
                  child: ScreenshotDeviceChrome(
                    dark: dark,
                    child: ScreenshotAppearance(
                      world: world,
                      child: fixture.app(theme),
                    ),
                  ),
                ),
              );
              final driver = ScreenshotDriver(tester, capture);
              await _waitForDashboard(tester, fixture);
              await driver.settle();
              await scenario.run(driver);
              await driver.settle();
              await capture(null);
              if (themeName == themes.first) {
                index.writeln('- `${scenario.id}`: ${scenario.description}');
              }
            } on Object catch (error) {
              failures.add('[$themeName] ${scenario.id}: $error');
              if (shot == 0) {
                // Teilbild für die Fehlersuche.
                await capture('FAILED');
              }
            } finally {
              // Ausnahmen aus dem Framework nicht in den nächsten Ablauf tragen.
              tester.takeException();
              await tester.pumpWidget(const SizedBox.shrink());
              await tester.pump();
              await _dispose(tester, fixture);
            }
          }
        }
        tester.platformDispatcher.clearPlatformBrightnessTestValue();

        await tester.runAsync(() async {
          for (final entry in sheets.entries) {
            final dark = entry.key == 'dark';
            final shots = entry.value;
            for (var start = 0, page = 1; start < shots.length; start += 6) {
              final chunk = shots.sublist(
                start,
                start + 6 > shots.length ? shots.length : start + 6,
              );
              final sheet = await composeContactSheet(chunk, dark: dark);
              await writePng(
                sheet,
                File(
                  '${output.path}/contact-${entry.key}-'
                  '${(page++).toString().padLeft(2, '0')}.png',
                ),
              );
            }
          }
          if (failures.isNotEmpty) {
            index
              ..writeln('\n## Fehlgeschlagen\n')
              ..writeAll(failures.map((f) => '- $f\n'));
          }
          await File('${output.path}/index.md').writeAsString(index.toString());
        });
        if (failures.isNotEmpty) {
          // ignore: avoid_print
          print('Screenshot-Fehler:\n${failures.join('\n')}');
        }
      });
    },
    skip: out == null,
    timeout: const Timeout(Duration(minutes: 40)),
  );
}

Future<void> _waitForDashboard(
  WidgetTester tester,
  UiDesignFixture fixture,
) async {
  final viewModel = fixture.account.progressViewModel;
  for (var i = 0; i < 40 && viewModel.dashboard == null; i++) {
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
