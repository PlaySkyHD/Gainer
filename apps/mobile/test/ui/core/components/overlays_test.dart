import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

const _sheetActions = [
  GainerSheetAction<String>(
    label: 'Verschieben',
    icon: CupertinoIcons.arrow_up_arrow_down,
    value: 'move',
  ),
  GainerSheetAction<String>(
    label: 'Löschen',
    icon: CupertinoIcons.trash,
    value: 'delete',
    destructive: true,
  ),
];

/// Öffnet ein Sheet über einen Button; jedes Ergebnis (auch null) landet in `results`.
Future<void> _openSheet(WidgetTester tester, List<Object?> results) async {
  await tester.pumpWidget(
    componentHarness(
      child: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () => showGainerActionSheet<String>(
            context: context,
            title: 'Bankdrücken',
            quickActions: _sheetActions,
          ).then(results.add),
          child: const Text('Öffnen'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
  expect(find.text('Bankdrücken'), findsOneWidget);
}

void main() {
  group('GainerActionSheet', () {
    testWidgets('schließt per X ohne Ergebnis', (tester) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.tap(find.bySemanticsLabel('Schließen'));
      await tester.pumpAndSettle();

      expect(results, [null]);
      expect(find.text('Bankdrücken'), findsNothing);
    });

    testWidgets('schließt per Wischen nach unten ohne Ergebnis', (
      tester,
    ) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.fling(find.text('Bankdrücken'), const Offset(0, 400), 1500);
      await tester.pumpAndSettle();

      expect(results, [null]);
      expect(find.text('Bankdrücken'), findsNothing);
    });

    testWidgets('liefert die gewählte Aktion', (tester) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.tap(find.text('Verschieben'));
      await tester.pumpAndSettle();

      expect(results, ['move']);
    });

    testWidgets('zeigt destruktive Aktion in Rolle destructive', (
      tester,
    ) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      final label = tester.widget<Text>(find.text('Löschen'));
      expect(label.style?.color, GainerColors.light.destructive);
    });
  });

  group('GainerStackedDialog', () {
    Future<void> openDialog(WidgetTester tester, List<Object?> results) async {
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showGainerStackedDialog<String>(
                context: context,
                title: 'Training löschen?',
                message: 'Dieser Vorgang kann nicht rückgängig gemacht werden.',
                actions: const [
                  GainerDialogAction(label: 'Abbrechen', value: 'cancel'),
                  GainerDialogAction(
                    label: 'Löschen',
                    value: 'delete',
                    destructive: true,
                  ),
                ],
              ).then(results.add),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      expect(find.text('Training löschen?'), findsOneWidget);
    }

    testWidgets('liefert die gewählte Aktion', (tester) async {
      final results = <Object?>[];
      await openDialog(tester, results);

      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();

      expect(results, ['delete']);
    });

    testWidgets('hat keine Standardaktion: Return bestätigt nichts', (
      tester,
    ) async {
      final results = <Object?>[];
      await openDialog(tester, results);

      await pressReturn(tester);
      await tester.pumpAndSettle();

      expect(results, isEmpty);
      expect(find.text('Training löschen?'), findsOneWidget);
    });

    testWidgets('destruktive Aktion ist rot beschriftet', (tester) async {
      final results = <Object?>[];
      await openDialog(tester, results);

      final label = tester.widget<Text>(find.text('Löschen'));
      expect(label.style?.color, GainerColors.light.destructive);
    });
  });

  group('Graphit', () {
    testWidgets('Schnellaktionen sind Kacheln auf dem Feld mit Radius 12, '
        'Symbol in Textfarbe, Beschriftung in footnote', (tester) async {
      await _openSheet(tester, []);
      const colors = GainerColors.light;
      // Die Kachel drückt wie eine Taste; ihre Fläche zeichnet die
      // Tastenfläche.
      final tile = tester.widget<GainerKeyFace>(
        find.descendant(
          of: find.byKey(const ValueKey('gainer-action-tile-Verschieben')),
          matching: find.byType(GainerKeyFace),
        ),
      );
      expect(tile.fill, colors.elevatedSurface);
      expect(tile.borderRadius, BorderRadius.circular(GainerRadii.panel));
      expect(
        tester
            .widget<Icon>(find.byIcon(CupertinoIcons.arrow_up_arrow_down))
            .color,
        colors.accent,
      );
      final label = tester.widget<Text>(find.text('Verschieben')).style!;
      expect(label.fontSize, GainerTypography.footnote.fontSize);
    });

    testWidgets('Gruppenzeilen wie Listenzeilen: Symbol vorn in Textfarbe, '
        'destruktiv am Ende in Rot', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerActionSheet<String>(
            title: 'Eintrag',
            groups: [
              [
                GainerSheetAction(
                  label: 'Kopieren',
                  icon: CupertinoIcons.doc_on_doc,
                  value: 'copy',
                ),
                GainerSheetAction(
                  label: 'Teilen',
                  icon: CupertinoIcons.share,
                  value: 'share',
                  enabled: false,
                  hint: 'Ohne Verbindung nicht möglich',
                ),
              ],
            ],
            quickActions: [
              GainerSheetAction(
                label: 'Löschen',
                icon: CupertinoIcons.trash,
                value: 'delete',
                destructive: true,
              ),
            ],
          ),
        ),
      );
      const colors = GainerColors.light;
      final icon = find.byIcon(CupertinoIcons.doc_on_doc);
      expect(tester.widget<Icon>(icon).color, colors.accent);
      expect(
        tester.getTopLeft(icon).dx,
        lessThan(tester.getTopLeft(find.text('Kopieren')).dx),
      );
      expect(
        tester
            .getSize(
              find.ancestor(
                of: find.text('Kopieren'),
                matching: find.byType(GainerPressable),
              ),
            )
            .height,
        greaterThanOrEqualTo(52),
      );
      // Deaktiviert blass statt durchsichtig.
      expect(
        tester.widget<Text>(find.text('Teilen')).style?.color,
        colors.disabledText,
      );
      expect(
        find.ancestor(of: find.text('Teilen'), matching: find.byType(Opacity)),
        findsNothing,
      );
      // Destruktiv steht als rote Zeile ganz unten.
      expect(
        tester.getTopLeft(find.text('Löschen')).dy,
        greaterThan(tester.getTopLeft(find.text('Teilen')).dy),
      );
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.trash)).color,
        colors.destructive,
      );
    });

    testWidgets('Dialog mit Radius 14', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerStackedDialog<String>(
            title: 'Training löschen?',
            message: 'Dieser Vorgang kann nicht rückgängig gemacht werden.',
            actions: [GainerDialogAction(label: 'Abbrechen', value: 'cancel')],
          ),
        ),
      );
      final box = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Training löschen?'),
              matching: find.byType(Container),
            )
            .last,
      );
      expect(
        (box.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(14),
      );
    });
  });
}
