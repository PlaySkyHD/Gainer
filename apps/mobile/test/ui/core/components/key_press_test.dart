// Druckeffekt der Tasten aus Paket b1 (Spec 6.1, 12.3 P0c): Werkzeugtaste,
// Werkzeuggruppe, Menüknopf, Schließen im Sheet-Kopf, Chip,
// Tagesnavigator und Kacheln im Aktions-Sheet gehen beim Drücken in 80 ms
// 8 % zum Druckschatten und rücken 1 pt nach unten; bei reduzierter
// Bewegung nur die Farbe.
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Eine Taste im Test: [build] baut sie mit einem Zähler für Taps,
/// [content] findet ihren Inhalt, [pressed] ist die erwartete Farbe einer
/// Fläche unter dem Inhalt bei vollem Druck.
typedef _KeyCase = ({
  String name,
  Widget Function(VoidCallback onTap) build,
  Finder Function() content,
  Color Function(GainerColors colors) pressed,
});

final _cases = <_KeyCase>[
  (
    name: 'Werkzeugtaste',
    build: (onTap) => GainerToolbarButton(
      icon: CupertinoIcons.xmark,
      semanticLabel: 'Schließen',
      onPressed: onTap,
    ),
    content: () => find.byIcon(CupertinoIcons.xmark),
    pressed: (colors) => GainerPressFeedback.pressedFill(
      colors.elevatedSurface,
      colors.pressShade,
      1,
    ),
  ),
  (
    name: 'kompakte Werkzeugtaste',
    build: (onTap) => GainerToolbarButton(
      icon: CupertinoIcons.ellipsis,
      semanticLabel: 'Optionen',
      compact: true,
      onPressed: onTap,
    ),
    content: () => find.byIcon(CupertinoIcons.ellipsis),
    pressed: (colors) => GainerPressFeedback.pressedFill(
      colors.elevatedSurface,
      colors.pressShade,
      1,
    ),
  ),
  (
    name: 'Taste in einer Werkzeuggruppe',
    build: (onTap) => GainerToolbarGroup(
      actions: [
        GainerToolbarAction(
          icon: CupertinoIcons.timer,
          semanticLabel: 'Timer',
          onPressed: () {},
        ),
        GainerToolbarAction(
          icon: CupertinoIcons.ellipsis,
          semanticLabel: 'Optionen',
          onPressed: onTap,
        ),
      ],
    ),
    content: () => find.byIcon(CupertinoIcons.ellipsis),
    pressed: (colors) =>
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
  ),
  (
    name: 'Chip frei',
    build: (onTap) =>
        GainerChoiceChip(label: 'Gestern', selected: false, onTap: onTap),
    content: () => find.text('Gestern'),
    pressed: (colors) =>
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
  ),
  (
    name: 'Chip gewählt',
    build: (onTap) => GainerChoiceChip(
      label: 'Heute',
      selected: true,
      expand: false,
      onTap: onTap,
    ),
    content: () => find.text('Heute'),
    pressed: (colors) =>
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
  ),
  (
    name: 'Pfeil im Tagesnavigator',
    build: (onTap) => GainerDayNavigator(
      label: 'Heute',
      onPrevious: onTap,
      onNext: () {},
      onPick: () {},
    ),
    content: () => find.byIcon(CupertinoIcons.chevron_left),
    pressed: (colors) =>
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
  ),
  (
    name: 'Datum im Tagesnavigator',
    build: (onTap) => GainerDayNavigator(
      label: 'Heute',
      pillKey: const ValueKey('calendar-date-pill'),
      onPrevious: () {},
      onNext: () {},
      onPick: onTap,
    ),
    content: () => find.text('Heute'),
    pressed: (colors) =>
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
  ),
];

/// Farben aller Flächen der Taste: `DecoratedBox` (auch aus `Container`)
/// und die Fläche eines `CupertinoButton`.
Set<Color?> _layerColors(WidgetTester tester, Finder key) => {
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(of: key, matching: find.byType(DecoratedBox)),
  ))
    if (box.decoration case final BoxDecoration decoration) decoration.color,
  for (final button in tester.widgetList<CupertinoButton>(
    find.descendant(of: key, matching: find.byType(CupertinoButton)),
  ))
    button.color,
};

Widget _reducedMotion(Widget child) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child,
  ),
);

Future<void> _pump(
  WidgetTester tester,
  _KeyCase key, {
  required VoidCallback onTap,
  bool reduced = false,
}) async {
  final child = Align(
    alignment: Alignment.topLeft,
    child: KeyedSubtree(key: const ValueKey('key'), child: key.build(onTap)),
  );
  await tester.pumpWidget(
    componentHarness(child: reduced ? _reducedMotion(child) : child),
  );
}

void main() {
  final colors = GainerColors.light;
  const keyFinder = ValueKey('key');

  for (final key in _cases) {
    group(key.name, () {
      testWidgets('drückt 80 ms zum Druckschatten und 1 pt nach unten', (
        tester,
      ) async {
        var taps = 0;
        await _pump(tester, key, onTap: () => taps++);
        final rest = tester.getRect(key.content()).top;
        expect(
          _layerColors(tester, find.byKey(keyFinder)),
          isNot(contains(key.pressed(colors))),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(key.content()),
        );
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressIn);
        expect(tester.getRect(key.content()).top, closeTo(rest + 1, 0.01));
        expect(
          _layerColors(tester, find.byKey(keyFinder)),
          contains(key.pressed(colors)),
        );

        await gesture.up();
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressOut);
        expect(tester.getRect(key.content()).top, closeTo(rest, 0.01));
        expect(taps, 1);
      });

      testWidgets('bei reduzierter Bewegung nur die Farbe', (tester) async {
        await _pump(tester, key, onTap: () {}, reduced: true);
        final rest = tester.getRect(key.content()).top;
        final gesture = await tester.startGesture(
          tester.getCenter(key.content()),
        );
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressIn);
        expect(tester.getRect(key.content()).top, rest);
        expect(
          _layerColors(tester, find.byKey(keyFinder)),
          contains(key.pressed(colors)),
        );
        await gesture.up();
        await tester.pumpAndSettle();
      });

      testWidgets('deaktiviert ohne Druck', (tester) async {
        // Nur Tasten, die sich deaktivieren lassen.
        if (key.name.contains('Tagesnavigator') ||
            key.name.contains('gruppe')) {
          return;
        }
        final disabled = (
          name: key.name,
          build: (VoidCallback _) => switch (key.build(() {})) {
            final GainerToolbarButton button => GainerToolbarButton(
              icon: button.icon,
              semanticLabel: button.semanticLabel,
              compact: button.compact,
              onPressed: null,
            ),
            final GainerChoiceChip chip => GainerChoiceChip(
              label: chip.label,
              selected: chip.selected,
              expand: chip.expand,
              onTap: null,
            ),
            final Widget other => other,
          },
          content: key.content,
          pressed: key.pressed,
        );
        await _pump(tester, disabled, onTap: () {});
        final rest = tester.getRect(key.content()).top;
        final gesture = await tester.startGesture(
          tester.getCenter(key.content()),
        );
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressIn);
        expect(tester.getRect(key.content()).top, rest);
        expect(
          _layerColors(tester, find.byKey(keyFinder)),
          isNot(contains(key.pressed(colors))),
        );
        await gesture.up();
        await tester.pumpAndSettle();
      });
    });
  }

  testWidgets('Scrollen beendet den Druck ohne Tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: ListView(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: GainerToolbarButton(
                icon: CupertinoIcons.xmark,
                semanticLabel: 'Schließen',
                onPressed: () => taps++,
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final icon = find.byIcon(CupertinoIcons.xmark);
    final rest = tester.getRect(icon).top;
    final gesture = await tester.startGesture(tester.getCenter(icon));
    await tester.pump();
    await tester.pump(GainerPressFeedback.pressIn);
    expect(tester.getRect(icon).top, closeTo(rest + 1, 0.01));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -10));
    await tester.pump(GainerPressFeedback.pressOut);
    // Die Taste ist noch im Bild, aber nicht mehr gedrückt.
    final face = tester.widget<Container>(
      find.byKey(const ValueKey('gainer-tool-key-face')),
    );
    expect((face.decoration! as BoxDecoration).color, colors.elevatedSurface);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('Schließen im Sheet-Kopf drückt wie eine Werkzeugtaste', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(child: const GainerSheetHeader(title: 'Eintrag')),
    );
    final close = find.bySemanticsLabel('Schließen');
    expect(close, findsOneWidget);
    final icon = find.byIcon(CupertinoIcons.xmark);
    final rest = tester.getRect(icon).top;
    final gesture = await tester.startGesture(tester.getCenter(icon));
    await tester.pump();
    await tester.pump(GainerPressFeedback.pressIn);
    expect(tester.getRect(icon).top, closeTo(rest + 1, 0.01));
    final face = tester.widget<Container>(
      find.byKey(const ValueKey('gainer-tool-key-face')),
    );
    expect(
      (face.decoration! as BoxDecoration).color,
      GainerPressFeedback.pressedFill(
        colors.elevatedSurface,
        colors.pressShade,
        1,
      ),
    );
    // Loslassen außerhalb: kein Schließen, der Druck endet.
    await gesture.moveTo(const Offset(380, 800));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(icon).top, rest);
  });

  testWidgets('Kachel im Aktions-Sheet drückt wie eine Taste', (tester) async {
    final results = <Object?>[];
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => showGainerActionSheet<String>(
              context: context,
              title: 'Bankdrücken',
              quickActions: const [
                GainerSheetAction(
                  label: 'Verschieben',
                  icon: CupertinoIcons.arrow_up_arrow_down,
                  value: 'move',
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
    final tile = find.byKey(const ValueKey('gainer-action-tile-Verschieben'));
    final label = find.text('Verschieben');
    final rest = tester.getRect(label).top;
    final gesture = await tester.startGesture(tester.getCenter(label));
    // Im Sheet entscheidet sich die Geste erst nach der Druckfrist.
    await tester.pump(kPressTimeout);
    await tester.pump(GainerPressFeedback.pressIn);
    expect(tester.getRect(label).top, closeTo(rest + 1, 0.01));
    expect(
      _layerColors(tester, tile),
      contains(
        GainerPressFeedback.pressedFill(
          colors.elevatedSurface,
          colors.pressShade,
          1,
        ),
      ),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(results, ['move']);
  });

  testWidgets('Zelle der Zeitwahl drückt wie eine Taste', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      componentHarness(
        child: SingleChildScrollView(
          child: GainerTimeOfDayPicker(
            minuteOfDay: 23 * 60,
            minuteStep: 5,
            onChanged: changes.add,
          ),
        ),
      ),
    );
    if (find.text('35').evaluate().isEmpty) {
      await tester.tap(find.text('Minute'));
      await tester.pumpAndSettle();
    }
    final label = find.text('35');
    final cell = find.ancestor(
      of: label,
      matching: find.byType(CupertinoButton),
    );
    final rest = tester.getRect(label).top;
    final gesture = await tester.startGesture(tester.getCenter(label));
    await tester.pump();
    await tester.pump(GainerPressFeedback.pressIn);
    expect(tester.getRect(label).top, closeTo(rest + 1, 0.01));
    expect(
      _layerColors(tester, cell.first),
      contains(GainerPressFeedback.pressedOverlay(colors.pressShade, 1)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, [23 * 60 + 35]);
  });

  testWidgets('Jahreszelle im Kalender drückt wie eine Taste, frei und '
      'gewählt', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: SingleChildScrollView(
          child: GainerCalendar(
            value: DateTime(2026, 12, 2),
            today: DateTime(2026, 12, 2),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('gainer-calendar-title')));
    await tester.pumpAndSettle();

    Future<void> press(String year, Color expected) async {
      final cell = find.byKey(ValueKey('gainer-calendar-year-$year'));
      final label = find.descendant(of: cell, matching: find.text(year));
      final rest = tester.getRect(label).top;
      final gesture = await tester.startGesture(tester.getCenter(label));
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressIn);
      expect(tester.getRect(label).top, closeTo(rest + 1, 0.01));
      expect(_choiceFill(tester, cell), expected);
      // Wegziehen bricht ab: keine Wahl, der Druck endet.
      await gesture.moveBy(const Offset(0, 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(label).top, rest);
      expect(
        _choiceFill(tester, cell),
        year == '2026' ? colors.selectionFill : isNull,
      );
    }

    // Frei: der Druckschatten wird zur Fläche; gewählt: die Auswahlfläche
    // geht zum Druckschatten (R5 D.7).
    await press(
      '2025',
      GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
    );
    await press(
      '2026',
      GainerPressFeedback.pressedFill(
        colors.selectionFill,
        colors.pressShade,
        1,
      ),
    );
  });
}

/// Fläche einer Monats- oder Jahreszelle: der Container um die Taste.
Color? _choiceFill(WidgetTester tester, Finder cell) {
  final container = tester.widget<Container>(
    find
        .ancestor(
          of: find.descendant(of: cell, matching: find.byType(CupertinoButton)),
          matching: find.byType(Container),
        )
        .first,
  );
  return (container.decoration! as BoxDecoration).color;
}
