import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_status.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/feedback/feedback_screen.dart';
import 'package:gainer_mobile/ui/features/sharing/share_links_screen.dart';
import 'package:gainer_mobile/ui/features/sync/data_export_screen.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;

/// Wege aus „Mehr“ in einer App-Instanz: Daten exportieren, Feedback,
/// geteilte Links und Datenschutzerklärung (#634), auch wenn iOS die URL
/// ablehnt. Das Konto der Vorlage ist ohne Verbindung.
void main() {
  testWidgets('Mehr öffnet Export, Feedback, geteilte Links und '
      'Datenschutzerklärung; eine abgelehnte URL zeigt einen Hinweis statt '
      'abzustürzen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) {
      throw StateError('Could not create the design fixture.');
    }
    addTearDown(() => tester.runAsync(fixture.dispose));
    final urls = _FakeExternalUrls();
    final controller = MobileAuthController(
      configuration: fixture.controller.configuration,
      externalUrls: urls,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(fixture, controller));
    await tester.pumpAndSettle();
    (fixture.account.syncStatus as ValueNotifier<SyncStatus>).value =
        const SyncStatus(pendingCount: 2);
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();

    Future<Finder> showRow(String key) async {
      final row = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(row, 200);
      // Mittig scrollen, damit die schwebende Tab-Leiste die Zeile nicht
      // verdeckt.
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      return row;
    }

    Future<void> openRow(String key) async {
      await tester.tap(await showRow(key));
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.tap(find.bySemanticsLabel('Zurück').last);
      await tester.pumpAndSettle();
    }

    // Der Export kennt die noch nicht gesendeten Änderungen.
    await openRow('account-data-export');
    expect(find.byType(DataExportScreen), findsOneWidget);
    expect(
      find.textContaining('2 Änderungen sind noch nicht gesendet'),
      findsOneWidget,
    );
    await back();

    // Die Zahl aktiver Links ist erst nach dem Laden der Liste bekannt.
    final shareLinks = await showRow('account-share-links');
    expect(tester.widget<GainerListRow>(shareLinks).value, isNull);
    await openRow('account-share-links');
    expect(find.byType(ShareLinksScreen), findsOneWidget);
    expect(find.text(ShareLinksTexts.offline), findsOneWidget);
    await back();

    await openRow('account-feedback');
    expect(find.byType(FeedbackScreen), findsOneWidget);
    await back();

    // „Datenschutz“ öffnet die Unterseite; dort öffnet die erste Zeile die
    // Erklärung (#634).
    await openRow('account-privacy-policy');
    final link = find.byKey(const ValueKey('privacy-policy-link'));
    await tester.tap(link);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(urls.opened, [Uri.parse('https://api.gainer.example/datenschutz')]);
    expect(
      find.text('Datenschutz konnte nicht geöffnet werden.'),
      findsNothing,
    );

    urls.failure = PlatformException(code: 'invalid_url');
    await tester.tap(link);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(urls.opened, hasLength(2));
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
  Object? failure;
  final opened = <Uri>[];

  @override
  Future<void> openExternalUrl(Uri url) async {
    opened.add(url);
    final error = failure;
    if (error != null) throw error;
  }
}
