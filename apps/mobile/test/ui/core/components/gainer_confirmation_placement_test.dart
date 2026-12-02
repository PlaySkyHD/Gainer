import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

/// Seite mit Knopf „Sheet“, der ein Sheet mit Kopf öffnet. Im Sheet melden
/// „Im Sheet“ (Sheet-Kontext) und „Von der Seite“ (Kontext der Seite, wie
/// ein Screen, der auf seinen Zustand hört) eine Bestätigung; „Schließen und
/// melden“ schließt erst und meldet dann über die Seite.
Future<void> _pumpPage(WidgetTester tester, {bool withHeader = true}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    componentHarness(
      child: Builder(
        builder: (page) => Column(
          children: [
            CupertinoButton(
              onPressed: () => showGainerConfirmation(page, 'Auf der Seite'),
              child: const Text('Seite melden'),
            ),
            CupertinoButton(
              onPressed: () => showGainerSheet<void>(
                context: page,
                builder: (sheet) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (withHeader)
                      GainerSheetHeader(
                        title: 'Mehrere hinzufügen',
                        trailing: GainerPillButton(
                          label: 'Fertig',
                          onPressed: () {},
                        ),
                      ),
                    CupertinoButton(
                      onPressed: () =>
                          showGainerConfirmation(sheet, 'Eintrag gesichert'),
                      child: const Text('Im Sheet'),
                    ),
                    CupertinoButton(
                      onPressed: () =>
                          showGainerConfirmation(page, 'Seite meldet'),
                      child: const Text('Von der Seite'),
                    ),
                    CupertinoButton(
                      onPressed: () {
                        Navigator.of(sheet).pop();
                        showGainerConfirmation(page, 'Geschlossen');
                      },
                      child: const Text('Schließen und melden'),
                    ),
                    const SizedBox(height: 200),
                  ],
                ),
              ),
              child: const Text('Sheet'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.text('Sheet'));
  await tester.pumpAndSettle();
}

/// Lässt die Pille einblenden und gibt ihr Rechteck zurück.
Future<Rect> _pill(WidgetTester tester, String message) async {
  await tester.pump(const Duration(milliseconds: 250));
  return tester.getRect(find.text(message));
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump(gainerConfirmationDuration);
  await tester.pumpAndSettle();
}

/// Ob das Anzeigefenster der Bestätigung oben schwebt, der Schatten also
/// nach unten fällt.
bool _shadowFallsDown(WidgetTester tester) =>
    tester.widget<GainerDisplayWindow>(find.byType(GainerDisplayWindow)).top;

void main() {
  testWidgets('auf einer Seite steht die Bestätigung oben', (tester) async {
    await _pumpPage(tester);
    await tester.tap(find.text('Seite melden'));
    final pill = await _pill(tester, 'Auf der Seite');
    expect(pill.top, lessThan(80));
    // Oben fällt der Schatten nach unten.
    expect(_shadowFallsDown(tester), isTrue);
    await _finish(tester);
  });

  testWidgets('im Sheet steht sie unter dem Kopf, nicht über X und Fertig', (
    tester,
  ) async {
    await _pumpPage(tester);
    await _openSheet(tester);
    final header = tester.getRect(find.byType(GainerSheetHeader));
    await tester.tap(find.text('Im Sheet'));
    final pill = await _pill(tester, 'Eintrag gesichert');
    expect(pill.top, greaterThanOrEqualTo(header.bottom));
    expect(_shadowFallsDown(tester), isTrue);
    await _finish(tester);
  });

  testWidgets(
    'meldet die Seite bei offenem Sheet, steht sie ebenfalls darunter',
    (tester) async {
      await _pumpPage(tester);
      await _openSheet(tester);
      final header = tester.getRect(find.byType(GainerSheetHeader));
      await tester.tap(find.text('Von der Seite'));
      final pill = await _pill(tester, 'Seite meldet');
      expect(pill.top, greaterThanOrEqualTo(header.bottom));
      await _finish(tester);
    },
  );

  testWidgets('nach dem Schließen des Sheets steht sie wieder oben', (
    tester,
  ) async {
    await _pumpPage(tester);
    await _openSheet(tester);
    await tester.tap(find.text('Schließen und melden'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.byType(GainerSheetHeader), findsNothing);
    final pill = tester.getRect(find.text('Geschlossen'));
    expect(pill.top, lessThan(80));
    await _finish(tester);
  });

  testWidgets('ein Sheet ohne Kopf zeigt sie am unteren Rand', (tester) async {
    await _pumpPage(tester, withHeader: false);
    await _openSheet(tester);
    await tester.tap(find.text('Im Sheet'));
    final pill = await _pill(tester, 'Eintrag gesichert');
    expect(pill.top, greaterThan(844 / 2));
    // Unten fällt der Schatten nach oben wie bei der Tableiste.
    expect(_shadowFallsDown(tester), isFalse);
    await _finish(tester);
  });

  testWidgets('eine Seite mit Sheet-Kopf behält die Bestätigung oben', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (page) => CupertinoPageScaffold(
                  child: SafeArea(
                    child: Column(
                      children: [
                        const SizedBox(height: 300),
                        const GainerSheetHeader(title: 'Seite'),
                        CupertinoButton(
                          onPressed: () =>
                              showGainerConfirmation(page, 'Gespeichert'),
                          child: const Text('Melden'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Melden'));
    final pill = await _pill(tester, 'Gespeichert');
    expect(pill.top, lessThan(80));
    await _finish(tester);
  });
}
