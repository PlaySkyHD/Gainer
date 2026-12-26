import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/licenses/font_license_screen.dart';
import 'package:gainer_mobile/ui/features/licenses/licenses_screen.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

void main() {
  setUpAll(loadGainerFonts);

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(home: const LicensesScreen(), textScale: textScale),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFonts(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('licenses-geist')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    // Der Sprung ans Listenende gilt erst mit dem nächsten Frame.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('licenses-geist')));
    await tester.pumpAndSettle();
  }

  testWidgets('names the BLS source, DOI and licence', (tester) async {
    await open(tester);

    expect(find.text('Bundeslebensmittelschlüssel 4.0'), findsOneWidget);
    expect(find.text('Max Rubner-Institut · CC BY 4.0'), findsOneWidget);
    expect(
      find.textContaining(
        'Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('10.25826/Data20251217-134202-0'),
      findsOneWidget,
    );
    expect(find.text('Open Food Facts'), findsOneWidget);
  });

  testWidgets('nennt die Quelle der Koffein-Richtwerte', (tester) async {
    await open(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('licenses-caffeine')),
      120,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('BfR-FAQ Koffein'), findsOneWidget);
    expect(
      find.textContaining('BfR-FAQ Koffein (Stand 05/2026, nach EFSA 2015)'),
      findsOneWidget,
    );
  });

  testWidgets('nennt Urheber, Lizenz und Weitergabe der Übungszeichnungen', (
    tester,
  ) async {
    await open(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('licenses-exercise-drawings')),
      120,
      scrollable: find.byType(Scrollable).first,
    );

    for (final required in [
      'github.com/everkinetic/data',
      'Bryl Lim (© 2026, github.com/bryllim/workout-guide)',
      'creativecommons.org/licenses/by-sa/4.0',
      'unter derselben Lizenz kopieren, ändern und weitergeben',
      'apps/mobile/assets/exercises',
    ]) {
      expect(find.textContaining(required), findsOneWidget, reason: required);
    }
  });

  testWidgets('Schriften: „Geist und Geist Mono“ öffnet den Text der OFL', (
    tester,
  ) async {
    await open(tester);
    await openFonts(tester);

    expect(find.byType(FontLicenseScreen), findsOneWidget);
    // Der Text kommt aus dem Bundle, nicht aus einer Kopie im Code.
    final asset = await rootBundle.loadString(geistLicenseAsset);
    expect(asset, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(
      find.text(
        'Copyright 2026 The Geist Project Authors '
        '(https://github.com/vercel/geist-font)',
      ),
      findsOneWidget,
    );
    expect(
      find.text('SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007'),
      findsOneWidget,
    );
    // Zeilenumbrüche des Originals fließen zu Absätzen zusammen.
    expect(
      find.textContaining(
        'The goals of the Open Font License (OFL) are to stimulate worldwide '
        'development of collaborative font projects',
      ),
      findsOneWidget,
    );
    final last = find.textContaining('OTHER DEALINGS IN THE FONT SOFTWARE.');
    await tester.scrollUntilVisible(
      last,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(last, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Überschriften der Lizenz sind für VoiceOver Überschriften', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await openFonts(tester);

    expect(
      tester.getSemantics(findKennung('PREAMBLE')),
      isSemantics(isHeader: true),
    );
    handle.dispose();
  });

  testWidgets('ohne Lizenztext erklärt die Seite den Fehler', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        home: FontLicenseScreen(
          loadText: () => Future<String>.error(StateError('fehlt')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('Der Lizenztext konnte nicht geladen werden.'),
      findsOneWidget,
    );
  });

  // Listenzeilen stapeln ab 1,5; 1,4 liegt knapp darunter.
  for (final scale in [1.4, 2.0]) {
    testWidgets('Lizenzen und OFL auf 320 pt bei Textgröße $scale', (
      tester,
    ) async {
      await open(tester, size: const Size(320, 568), textScale: scale);
      for (final key in ['licenses-bls', 'licenses-open-food-facts']) {
        final finder = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          finder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(finder, findsOneWidget, reason: key);
        expect(tester.takeException(), isNull, reason: key);
      }
      await openFonts(tester);
      expect(tester.takeException(), isNull);
      for (final text in [
        'PERMISSION & CONDITIONS',
        'OTHER DEALINGS IN THE FONT SOFTWARE.',
      ]) {
        final finder = find.textContaining(text);
        await tester.scrollUntilVisible(
          finder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(finder, findsOneWidget, reason: text);
        expect(tester.takeException(), isNull, reason: text);
      }
    });
  }

  group('parseLicenseText', () {
    test('Überschriften, Linien und Absätze', () {
      const text =
          'Copyright 2026 Someone\n'
          '\n'
          'This license is copied below, and is also available at:\n'
          'https://openfontlicense.org\n'
          '\n'
          '-------\n'
          'SIL OPEN FONT LICENSE Version 1.1\n'
          '-------\n'
          '\n'
          'PREAMBLE\n'
          'The goals of the license are \n'
          'to share fonts.\n'
          '\n'
          '1) Neither the Font Software\n'
          'may be sold by itself.\n'
          '\n'
          'DISCLAIMER\n'
          'THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,\n'
          'EXPRESS OR IMPLIED.\n';

      expect(parseLicenseText(text), [
        (text: 'Copyright 2026 Someone', heading: false),
        (
          text:
              'This license is copied below, and is also available at: '
              'https://openfontlicense.org',
          heading: false,
        ),
        (text: 'SIL OPEN FONT LICENSE Version 1.1', heading: true),
        (text: 'PREAMBLE', heading: true),
        (text: 'The goals of the license are to share fonts.', heading: false),
        (
          text: '1) Neither the Font Software may be sold by itself.',
          heading: false,
        ),
        (text: 'DISCLAIMER', heading: true),
        (
          text:
              'THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY '
              'KIND, EXPRESS OR IMPLIED.',
          heading: false,
        ),
      ]);
    });

    test('Windows-Zeilenenden und leerer Text', () {
      expect(parseLicenseText(''), isEmpty);
      expect(parseLicenseText('one\r\ntwo\r\n\r\nthree'), [
        (text: 'one two', heading: false),
        (text: 'three', heading: false),
      ]);
    });
  });
}
