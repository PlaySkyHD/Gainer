import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Auswahl heißt Fläche + Rahmen (R5 D.7): Fläche `selectionFill`, Rahmen
/// 1,5 pt `selectionFrame` innen, Inhalt in Textfarbe. Keine weiße
/// Umkehrfläche mehr für Tab, Chip, Segment, Kalendertag, Zeit- und
/// Dauerwahl.
void main() {
  for (final (label, world, brightness) in [
    ('Graphit hell', GainerColorWorlds.signal, Brightness.light),
    ('Graphit dunkel', GainerColorWorlds.signal, Brightness.dark),
    ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
    ('Mitternacht hell', GainerColorWorlds.mitternacht, Brightness.light),
  ]) {
    final colors = world.palettes(brightness).page;
    Widget harness(Widget child) =>
        componentHarness(world: world, brightness: brightness, child: child);

    group(label, () {
      testWidgets('Tableiste: gewählter Tab als Auswahlform', (tester) async {
        await tester.pumpWidget(
          harness(
            Align(
              alignment: Alignment.bottomCenter,
              child: GainerFloatingTabBar(
                items: const [
                  GainerTabItem(
                    label: 'Übersicht',
                    icon: CupertinoIcons.square_grid_2x2,
                  ),
                  GainerTabItem(label: 'Training', icon: CupertinoIcons.flame),
                ],
                currentIndex: 1,
                onTap: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chosen = _formOf(tester, find.text('Training'));
        expect(chosen.fill, colors.selectionFill);
        expect(chosen.frame, colors.selectionFrame);
        expect(chosen.width, 1.5);
        expect(_formOf(tester, find.text('Übersicht')).frame?.a, 0);
        final icon = tester.widget<Icon>(find.byIcon(CupertinoIcons.flame));
        expect(icon.color, colors.accentText);
        final text = tester.widget<Text>(find.text('Training'));
        expect(text.style?.color, colors.primaryText);
        expect(text.style?.fontWeight, FontWeight.w600);
        expect(
          tester
              .widget<Icon>(find.byIcon(CupertinoIcons.square_grid_2x2))
              .color,
          colors.secondaryText,
        );
        expect(
          tester.widget<Text>(find.text('Übersicht')).style?.color,
          colors.secondaryText,
        );
        expect(
          tester.getSize(_formFinder(find.text('Training'))),
          GainerSizes.tabSelection,
        );
      });

      testWidgets('Chip: Auswahlform mit Häkchen in Textfarbe', (tester) async {
        await tester.pumpWidget(
          harness(
            Row(
              children: [
                GainerChoiceChip(
                  label: 'Heute',
                  selected: true,
                  expand: false,
                  onTap: () {},
                ),
                GainerChoiceChip(
                  label: 'Gestern',
                  selected: false,
                  expand: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chosen = _formOf(tester, find.text('Heute'));
        expect(chosen.fill, colors.selectionFill);
        expect(chosen.frame, colors.selectionFrame);
        expect(chosen.width, 1.5);
        expect(
          tester.widget<Text>(find.text('Heute')).style?.color,
          colors.primaryText,
        );
        expect(
          tester.widget<Icon>(find.byIcon(CupertinoIcons.checkmark_alt)).color,
          colors.primaryText,
        );
        final free = _formOf(tester, find.text('Gestern'));
        expect(free.fill, colors.surface);
        expect(free.frame?.a ?? 0, 0);
        // Die Form behält ihre Größe: 36 pt hoch.
        expect(
          tester.getSize(_formFinder(find.text('Heute'))).height,
          GainerSizes.chip,
        );
      });

      testWidgets('Segment: Daumen mit Rahmen', (tester) async {
        await tester.pumpWidget(
          harness(
            GainerSegmentedControl<int>(
              options: const {0: 'Tagebuch', 1: 'Pläne'},
              value: 1,
              onChanged: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final thumb = _formOf(tester, find.text('Pläne'));
        expect(
          thumb.fill,
          colors.style.selectionTint
              ? colors.selectionFill
              : colors.segmentThumb,
        );
        expect(thumb.frame, colors.selectionFrame);
        expect(thumb.width, 1.5);
        final free = _formOf(tester, find.text('Tagebuch'));
        expect(free.frame?.a ?? 0, 0);
      });

      testWidgets('Kalender: gewählter Tag als Auswahlform, heute mit Strich', (
        tester,
      ) async {
        await tester.pumpWidget(
          harness(
            SingleChildScrollView(
              child: GainerCalendar(
                value: DateTime(2026, 12, 9),
                today: DateTime(2026, 12, 2),
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chosen = _formOf(tester, find.text('9'));
        expect(chosen.fill, colors.selectionFill);
        expect(chosen.frame, colors.selectionFrame);
        expect(chosen.width, 1.5);
        expect(
          tester.widget<Text>(find.text('9')).style?.color,
          colors.primaryText,
        );
        // Heute ohne Auswahl: keine Umkehrung, Zahl 600 und Strich.
        final today = _formOf(tester, find.text('2'));
        expect(today.fill?.a ?? 0, 0);
        final number = tester.widget<Text>(find.text('2'));
        expect(number.style?.color, colors.primaryText);
        expect(number.style?.fontWeight, FontWeight.w600);
        final mark = find.byKey(const ValueKey('gainer-calendar-today-mark'));
        expect(mark, findsOneWidget);
        expect(tester.getSize(mark), const Size(12, 2));
        // Der Strich steht unter der Zahl, 5 pt über dem Zellenrand.
        expect(
          tester.getRect(mark).top,
          greaterThanOrEqualTo(tester.getRect(find.text('2')).bottom),
        );
        expect(
          (tester.widget<Container>(mark).decoration as BoxDecoration?)
                  ?.color ??
              tester.widget<Container>(mark).color,
          colors.primaryText,
        );
        expect(
          find.byKey(const ValueKey('gainer-calendar-today-fill')),
          findsNothing,
        );
      });

      testWidgets('Kalender: heute und gewählt zeigt Form und Strich', (
        tester,
      ) async {
        await tester.pumpWidget(
          harness(
            SingleChildScrollView(
              child: GainerCalendar(
                value: DateTime(2026, 12, 2),
                today: DateTime(2026, 12, 2),
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chosen = _formOf(tester, find.text('2'));
        expect(chosen.fill, colors.selectionFill);
        expect(chosen.frame, colors.selectionFrame);
        expect(
          find.byKey(const ValueKey('gainer-calendar-today-mark')),
          findsOneWidget,
        );
      });

      testWidgets('Uhrzeit: gewählte Stunde in Anzeige und Raster', (
        tester,
      ) async {
        await tester.pumpWidget(
          harness(
            SingleChildScrollView(
              child: GainerTimeOfDayPicker(
                minuteOfDay: 23 * 60,
                minuteStep: 5,
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final hour = find.byKey(const ValueKey('gainer-time-hour'));
        final big = _formOf(
          tester,
          find.descendant(of: hour, matching: find.text('23')),
        );
        expect(big.fill, colors.selectionFill);
        expect(big.frame, colors.selectionFrame);
        expect(
          tester
              .widget<Text>(
                find.descendant(of: hour, matching: find.text('23')),
              )
              .style
              ?.color,
          colors.primaryText,
        );
        final cell = find.byKey(const ValueKey('gainer-time-hour-23'));
        final grid = _formOf(
          tester,
          find.descendant(of: cell, matching: find.text('23')),
        );
        expect(grid.fill, colors.selectionFill);
        expect(grid.frame, colors.selectionFrame);
        expect(
          tester
              .widget<Text>(
                find.descendant(of: cell, matching: find.text('23')),
              )
              .style
              ?.color,
          colors.primaryText,
        );
      });
    });
  }

  expectR5GoldenVariants(
    'gainer_selection',
    () => SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: GainerSpacing.xs,
            children: [
              GainerChoiceChip(
                label: 'Heute',
                selected: true,
                expand: false,
                onTap: () {},
              ),
              GainerChoiceChip(
                label: 'Gestern',
                selected: false,
                expand: false,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerSegmentedControl<int>(
            options: const {0: 'Tagebuch', 1: 'Pläne', 2: 'Statistik'},
            value: 1,
            onChanged: (_) {},
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerCalendar(
            value: DateTime(2026, 12, 9),
            today: DateTime(2026, 12, 2),
            onChanged: (_) {},
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerFloatingTabBar(
            items: const [
              GainerTabItem(
                label: 'Übersicht',
                icon: CupertinoIcons.square_grid_2x2,
              ),
              GainerTabItem(label: 'Check-in', icon: CupertinoIcons.gauge),
              GainerTabItem(label: 'Essen', icon: CupertinoIcons.cart),
              GainerTabItem(label: 'Training', icon: CupertinoIcons.flame),
              GainerTabItem(label: 'Mehr', icon: CupertinoIcons.ellipsis),
            ],
            currentIndex: 3,
            onTap: (_) {},
          ),
        ],
      ),
    ),
    size: const Size(390, 760),
  );

  testWidgets('Mitternacht dunkel: Tönung und Mint-Rahmen', (tester) async {
    final colors = GainerColorWorlds.mitternacht.palettes(Brightness.dark).page;
    expect(colors.selectionFill, const Color(0xFF142F31));
    expect(colors.selectionFrame, const Color(0xFF3DF2A0));
    final light = GainerColorWorlds.mitternacht.palettes(Brightness.light).page;
    expect(light.selectionFill, light.elevatedSurface);
    expect(light.selectionFrame, const Color(0xFF08705D));
  });
}

/// Fläche und Rahmen der nächsten Form über [content].
({Color? fill, Color? frame, double? width}) _formOf(
  WidgetTester tester,
  Finder content,
) {
  final element = tester.element(_formFinder(content));
  final widget = element.widget;
  final (Decoration? decoration, Decoration? foreground) = switch (widget) {
    AnimatedContainer() => (widget.decoration, widget.foregroundDecoration),
    Container() => (widget.decoration, widget.foregroundDecoration),
    _ => (null, null),
  };
  final fill = decoration is BoxDecoration ? decoration.color : null;
  final frame = _frameOf(foreground) ?? _frameOf(decoration);
  return (fill: fill, frame: frame?.color, width: frame?.width);
}

BorderSide? _frameOf(Decoration? decoration) {
  if (decoration is! BoxDecoration) return null;
  final border = decoration.border;
  if (border is! Border) return null;
  if (border.top.width != 1.5) return null;
  return border.top;
}

/// Nächster Vorfahr mit Fläche bzw. Rahmen (AnimatedContainer oder
/// Container mit `BoxDecoration`).
Finder _formFinder(Finder content) => find
    .ancestor(
      of: content,
      matching: find.byWidgetPredicate(
        (widget) => switch (widget) {
          AnimatedContainer(:final decoration) => decoration is BoxDecoration,
          Container(:final decoration) => decoration is BoxDecoration,
          _ => false,
        },
      ),
    )
    .first;
