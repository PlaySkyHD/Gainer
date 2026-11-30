import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/logout_everywhere.dart';

import '../core/components/component_harness.dart';

void main() {
  Future<void> open(WidgetTester tester, Future<void> Function() action) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => confirmLogoutEverywhere(context, action),
            child: const Text('Start'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
  }

  testWidgets('signs every device out after confirming', (tester) async {
    var calls = 0;
    await open(tester, () async => calls++);

    expect(find.text('Auf allen Geräten abmelden?'), findsOneWidget);
    await tester.tap(find.text('Abmelden'));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('Abmelden nicht möglich'), findsNothing);
  });

  testWidgets('cancelling does nothing', (tester) async {
    var calls = 0;
    await open(tester, () async => calls++);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(calls, 0);
  });

  testWidgets('explains a failure and keeps the device signed in', (
    tester,
  ) async {
    await open(tester, () async => throw StateError('offline'));

    await tester.tap(find.text('Abmelden'));
    await tester.pumpAndSettle();

    expect(find.text('Abmelden nicht möglich'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Abmelden nicht möglich'), findsNothing);
  });

  group('Abschnitt Abmelden unter Mehr', () {
    Future<List<String>> pump(
      WidgetTester tester, {
      required bool online,
      double textScale = 1,
    }) async {
      final calls = <String>[];
      await tester.pumpWidget(
        componentHarness(
          textScale: textScale,
          child: SingleChildScrollView(
            child: LogoutSection(
              online: online,
              logout: () async => calls.add('logout'),
              logoutEverywhere: () async => calls.add('everywhere'),
            ),
          ),
        ),
      );
      return calls;
    }

    testWidgets('Abmelden fragt rot nach, Abbrechen meldet nicht ab', (
      tester,
    ) async {
      final calls = await pump(tester, online: true);
      final title = tester.widget<Text>(find.text('Abmelden'));
      expect(title.style?.color, GainerColors.light.destructive);

      await tester.tap(find.byKey(const ValueKey('account-logout')));
      await tester.pumpAndSettle();
      expect(find.text('Abmelden?'), findsOneWidget);
      expect(calls, isEmpty);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);

      await tester.tap(find.byKey(const ValueKey('account-logout')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abmelden').last);
      await tester.pumpAndSettle();
      expect(calls, ['logout']);
    });

    testWidgets('offline ist „Auf allen Geräten abmelden“ deaktiviert', (
      tester,
    ) async {
      final calls = await pump(tester, online: false);

      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('account-logout-everywhere')),
        ),
        isSemantics(
          label: 'Auf allen Geräten abmelden',
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      expect(
        find.text('Auf allen Geräten abmelden geht nur mit Verbindung.'),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('account-logout-everywhere')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Auf allen Geräten abmelden?'), findsNothing);
      expect(calls, isEmpty);
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('Zeilen haben 44 pt und laufen bei Textgröße $scale nicht '
          'über', (tester) async {
        await pump(tester, online: false, textScale: scale);
        for (final key in ['account-logout', 'account-logout-everywhere']) {
          expect(
            tester.getSize(find.byKey(ValueKey(key))).height,
            greaterThanOrEqualTo(44),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
