import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/shell/more_account_panel.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;
import '../kennung_finder.dart';
import '../real_fonts.dart';
import '../theme/color_math.dart';
import '../theme/palette_cases.dart';

/// Mehr in Graphit Signal (Spec 9.6, 12.1): Konto-Panel mit Initialen als
/// Umkehrung, Gruppenköpfe als Kennungen, Überlauf mit echten Schriften auf
/// 320 pt. Die Signal-Zählung steht in `signal_budget_test.dart`.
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
    testWidgets('Konto-Panel: Initialen als Umkehrung im Quadrat, Chevron '
        'in Steuerfarbe, VoiceOver liest die Adresse', (tester) async {
      final handle = tester.ensureSemantics();
      await openMore(tester);

      final tile = find.byKey(const ValueKey('more-account-initials'));
      expect(tile, findsOneWidget);
      final colors = GainerDesign.colorsOf(tester.element(tile));
      final box = tester.widget<Container>(tile).decoration! as BoxDecoration;
      expect(box.color, colors.accent);
      expect(box.shape, BoxShape.rectangle);
      expect(box.borderRadius, BorderRadius.circular(GainerRadii.panel));
      expect(tester.getSize(tile), const Size(48, 48));
      final initials = tester.widget<Text>(
        find.descendant(of: tile, matching: find.text('G')),
      );
      expect(initials.style?.color, colors.onAccent);

      final card = find.byKey(const ValueKey('more-account-card'));
      final chevron = tester.widget<Icon>(
        find.descendant(
          of: card,
          matching: find.byIcon(CupertinoIcons.chevron_forward),
        ),
      );
      expect(chevron.color, colors.control);
      expect(
        tester.widget<GainerPressable>(card).effect,
        GainerPressEffect.highlight,
      );

      // Die Initialen sind Schmuck; VoiceOver liest Adresse und Hinweis.
      expect(find.bySemanticsLabel('G'), findsNothing);
      final node = tester.getSemantics(card);
      expect(node.label, startsWith('gainer@example.test'));
      // Das Fixture-Konto ist offline.
      expect(node.label, contains('Lokales Profil'));
      expect(node.hint, 'Öffnet Persönliche Daten');
      handle.dispose();
    });

    testWidgets('Gruppenkopf „Cardio & Gesundheit“ als Kennung', (
      tester,
    ) async {
      await openMore(tester);
      final head = findKennung('Cardio & Gesundheit');
      await tester.scrollUntilVisible(head, 120, scrollable: verticalList());
      expect(head, findsOneWidget);
      expect(find.text('Training & Gesundheit'), findsNothing);
      for (final kennung in ['Über dich', 'Daten & Sync', 'Verbindungen']) {
        await tester.scrollUntilVisible(
          findKennung(kennung),
          -120,
          scrollable: verticalList(),
        );
        expect(findKennung(kennung), findsOneWidget, reason: kennung);
      }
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
          'account-data-export',
          'account-connected-apps',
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

  group('Kontrast', () {
    for (final world in GainerColorWorlds.all) {
      for (final palette in paletteCases(world)) {
        final colors = palette.colors;
        final name = '${world.id}/${palette.name}';

        test('$name: Initialen auf der Umkehrung ≥ 4,5:1', () {
          expect(
            contrast(colors.onAccent, colors.accent),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
          // Das Quadrat grenzt sich als Fläche vom Panel ab.
          expect(
            contrast(colors.accent, colors.surface),
            greaterThanOrEqualTo(3),
            reason: name,
          );
        });

        test('$name: Warnsymbol „Angaben fehlen“ ≥ 3:1 auf dem Panel', () {
          expect(
            contrast(colors.warning, colors.surface),
            greaterThanOrEqualTo(3),
            reason: name,
          );
        });
      }
    }
  });
}
