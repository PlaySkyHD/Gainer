import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/feedback/feedback_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;

void main() {
  testWidgets('„Mehr → Info → Feedback senden“ steht über „Lizenzen“', (
    tester,
  ) async {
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

    final row = find.byKey(const ValueKey('account-feedback'));
    await tester.scrollUntilVisible(row, 200);
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(find.text('Feedback senden'), findsOneWidget);
    final licenses = find.byKey(const ValueKey('account-licenses'));
    expect(tester.getTopLeft(row).dy, lessThan(tester.getTopLeft(licenses).dy));

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(FeedbackScreen), findsOneWidget);
    expect(find.text(feedbackFootnote), findsOneWidget);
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
