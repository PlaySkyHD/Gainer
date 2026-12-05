import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/shell/sync_status_banner.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/access/account_operator_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show createUiDesignFixture;

void main() {
  const banner = ValueKey('deletion-requests-banner');

  Future<void> pumpBanner(WidgetTester tester, int count) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: DeletionRequestsBanner(
          count: ValueNotifier(count),
          onOpen: () {},
          child: const CupertinoPageScaffold(child: Text('Tabs')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('one waiting account', (tester) async {
    await pumpBanner(tester, 1);
    expect(find.byKey(banner), findsOneWidget);
    expect(find.text('1 Konto wartet auf Löschung'), findsOneWidget);
    expect(find.text('Tabs'), findsOneWidget);
  });

  testWidgets('several waiting accounts', (tester) async {
    await pumpBanner(tester, 3);
    expect(find.text('3 Konten warten auf Löschung'), findsOneWidget);
  });

  testWidgets('no banner without waiting accounts', (tester) async {
    await pumpBanner(tester, 0);
    expect(find.byKey(banner), findsNothing);
    expect(find.text('Tabs'), findsOneWidget);
  });

  testWidgets('does not overflow at text size 2', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2),
          ),
          child: DeletionRequestsBanner(
            count: ValueNotifier(12),
            onOpen: () {},
            child: const CupertinoPageScaffold(child: Text('Tabs')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('12 Konten warten auf Löschung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('„Ansehen“ opens Mehr → Kontoverwaltung', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) {
      throw StateError('Could not create the design fixture.');
    }
    addTearDown(() => tester.runAsync(fixture.dispose));
    await tester.pumpWidget(
      fixture.app(GainerTheme.forBrightness(Brightness.light)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(banner), findsNothing);

    fixture.account.pendingDeletionRequests.value = 2;
    await tester.pumpAndSettle();
    expect(find.text('2 Konten warten auf Löschung'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('deletion-requests-open')));
    await tester.pumpAndSettle();

    expect(find.byType(AccountOperatorScreen), findsOneWidget);
    expect(fixture.controller.shell.selectedArea, MobileArea.more);
  });
}
