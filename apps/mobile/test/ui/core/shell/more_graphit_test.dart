import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/shell/more_account_panel.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;
import '../kennung_finder.dart';
import '../real_fonts.dart';

/// Mehr in Graphit Signal (Spec 9.6, 12.1): Initialen und VoiceOver des
/// Konto-Panels, Überlauf mit echten Schriften auf 320 pt. Die Kontraste
/// stehen in `theme/gainer_contrast_test.dart`.
void main() {
  setUpAll(loadGainerFonts);

  Future<UiDesignFixture> openMore(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fixture = await tester.runAsync(createUiDesignFixture);
    if (fixture == null) throw StateError('Fixture fehlt.');
    addTearDown(() => tester.runAsync(fixture.dispose));
    await tester.pumpWidget(fixture.app(GainerTheme.forBrightness(brightness)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();
    return fixture;
  }

  Finder verticalList() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;

  group('Initialen', () {
    test('aus dem Teil vor dem @, höchstens zwei Buchstaben', () {
      expect(accountInitials('gainer@example.test'), 'G');
      expect(accountInitials('max.mustermann@example.test'), 'MM');
      expect(accountInitials('anna-lena_berg@example.test'), 'AL');
      expect(accountInitials('ölaf+gym@example.test'), 'ÖG');
      expect(accountInitials('2fast@example.test'), 'F');
    });

    test('ohne Buchstaben gibt es keine Initialen', () {
      expect(accountInitials('1234@example.test'), isNull);
      expect(accountInitials(''), isNull);
    });
  });

  group('Mehr', () {
    testWidgets('Konto-Panel: VoiceOver liest Adresse und Hinweis, nicht die '
        'Initialen', (tester) async {
      final handle = tester.ensureSemantics();
      await openMore(tester);

      final card = find.byKey(const ValueKey('more-account-card'));
      // Die Initialen sind Schmuck; VoiceOver liest Adresse und Hinweis.
      expect(find.bySemanticsLabel('G'), findsNothing);
      final node = tester.getSemantics(card);
      expect(node.label, startsWith('gainer@example.test'));
      // Das Fixture-Konto ist offline.
      expect(node.label, contains('Lokales Profil'));
      expect(node.hint, 'Öffnet Persönliche Daten');
      handle.dispose();
    });

    // Listenzeilen stapeln den Wert ab 1,5; 1,4 liegt knapp darunter.
    for (final scale in [1.4, 2.0]) {
      testWidgets('läuft auf 320 pt bei Textgröße $scale nicht über', (
        tester,
      ) async {
        await openMore(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final key in [
          'more-account-card',
          'more-personal-data',
          'account-connected-apps',
          'more-bring-trainings',
          'account-data-export',
          'more-widget-values',
          'account-licenses',
          'account-logout',
          'account-logout-everywhere',
        ]) {
          final finder = find.byKey(ValueKey(key));
          await tester.scrollUntilVisible(
            finder,
            120,
            scrollable: verticalList(),
          );
          await tester.pumpAndSettle();
          expect(finder, findsOneWidget, reason: key);
          expect(tester.takeException(), isNull, reason: key);
        }
        final head = findKennung('Cardio & Gesundheit');
        await tester.scrollUntilVisible(head, -120, scrollable: verticalList());
        expect(head, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
