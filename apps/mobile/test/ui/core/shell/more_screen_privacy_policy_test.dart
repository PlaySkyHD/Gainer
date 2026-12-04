import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;

void main() {
  Future<_FakeExternalUrls> openPrivacyRow(
    WidgetTester tester, {
    Object? failure,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) {
      throw StateError('Could not create the design fixture.');
    }
    addTearDown(() => tester.runAsync(fixture.dispose));
    final urls = _FakeExternalUrls(failure);
    final controller = MobileAuthController(
      configuration: fixture.controller.configuration,
      externalUrls: urls,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(fixture, controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('account-privacy-policy'));
    await tester.scrollUntilVisible(row, 200);
    // Mittig scrollen, damit die schwebende Tab-Leiste die Zeile nicht verdeckt.
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(find.text('Rechtliches'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    // „Datenschutz“ öffnet die Unterseite; dort öffnet die erste Zeile die
    // Erklärung (#634).
    expect(find.text('KI-Auswertung'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('privacy-policy-link')));
    await tester.pump();
    return urls;
  }

  testWidgets(
    '„Mehr → Datenschutz → Datenschutzerklärung“ öffnet die Erklärung',
    (tester) async {
      final urls = await openPrivacyRow(tester);

      expect(urls.opened, [
        Uri.parse('https://api.gainer.example/datenschutz'),
      ]);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(
        find.text('Datenschutz konnte nicht geöffnet werden.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('abgelehnte URL zeigt einen Fehlerhinweis statt abzustürzen', (
    tester,
  ) async {
    final urls = await openPrivacyRow(
      tester,
      failure: PlatformException(code: 'invalid_url'),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(urls.opened, hasLength(1));
    expect(
      find.text('Datenschutz konnte nicht geöffnet werden.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(gainerConfirmationDuration * 2);
    expect(tester.takeException(), isNull);
  });
}

CupertinoApp _app(UiDesignFixture fixture, MobileAuthController controller) {
  final template = fixture.app(GainerTheme.forBrightness(Brightness.light));
  return CupertinoApp(
    debugShowCheckedModeBanner: false,
    theme: template.theme,
    supportedLocales: template.supportedLocales,
    localizationsDelegates: template.localizationsDelegates,
    home: MobileShell(controller: controller, account: fixture.account),
  );
}

class _FakeExternalUrls implements ExternalUrlPlatform {
  _FakeExternalUrls(this.failure);

  final Object? failure;
  final opened = <Uri>[];

  @override
  Future<void> openExternalUrl(Uri url) async {
    opened.add(url);
    final error = failure;
    if (error != null) throw error;
  }
}
