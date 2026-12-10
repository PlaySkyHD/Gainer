import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/sharing/share_links_screen.dart';

import '../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;

/// „Mehr“ › „Daten & Sync“ › „Geteilte Links“ öffnet die Verwaltung. Das
/// Konto der Vorlage ist ohne Verbindung.
void main() {
  testWidgets('„Geteilte Links“ steht unter „Daten & Sync“ und öffnet die '
      'Verwaltung', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) {
      throw StateError('Could not create the design fixture.');
    }
    addTearDown(() => tester.runAsync(fixture.dispose));
    final controller = MobileAuthController(
      configuration: fixture.controller.configuration,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(fixture, controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('account-share-links'));
    await tester.scrollUntilVisible(row, 200);
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(find.text('Daten & Sync'), findsOneWidget);
    // Die Zahl aktiver Links ist erst nach dem Laden der Liste bekannt.
    expect(tester.widget<GainerListRow>(row).value, isNull);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(ShareLinksScreen), findsOneWidget);
    expect(find.text(ShareLinksTexts.offline), findsOneWidget);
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
