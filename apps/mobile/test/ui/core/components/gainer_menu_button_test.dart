import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../theme/color_math.dart';
import 'component_harness.dart';
import 'display_harness.dart';

Widget _harness(List<String> taps) => CupertinoApp(
  home: CupertinoPageScaffold(
    child: Center(
      child: GainerMenuButton(
        icon: CupertinoIcons.ellipsis,
        semanticLabel: 'Mehr',
        items: [
          GainerMenuItem(label: 'Teilen', onPressed: () => taps.add('Teilen')),
          GainerMenuItem(
            label: 'Löschen',
            destructive: true,
            onPressed: () => taps.add('Löschen'),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('öffnet am Knopf ein Menü und löst den Eintrag aus', (
    tester,
  ) async {
    final taps = <String>[];
    await tester.pumpWidget(_harness(taps));
    await tester.tap(find.bySemanticsLabel('Mehr'));
    await tester.pumpAndSettle();
    expect(find.text('Teilen'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
    await tester.tap(find.text('Teilen'));
    await tester.pumpAndSettle();
    expect(taps, ['Teilen']);
    expect(find.text('Löschen'), findsNothing);
  });

  testWidgets('übersteht eine Größenänderung des Fensters', (tester) async {
    await tester.pumpWidget(_harness([]));
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1179, 2556);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('Mehr'));
    await tester.pumpAndSettle();
    expect(find.text('Teilen'), findsOneWidget);
  });

  group('Abschnitte', () {
    Widget sections(List<String> taps, {bool plain = false}) => CupertinoApp(
      home: CupertinoPageScaffold(
        child: Center(
          child: GainerMenuButton(
            icon: CupertinoIcons.ellipsis,
            semanticLabel: 'Tagesaktionen',
            plain: plain,
            sections: [
              GainerMenuSection(
                title: 'Pull',
                items: [
                  GainerMenuItem(
                    label: 'Überspringen',
                    onPressed: () => taps.add('Pull'),
                  ),
                ],
              ),
              GainerMenuSection(
                title: 'Push',
                items: [
                  GainerMenuItem(
                    label: 'Überspringen',
                    onPressed: () => taps.add('Push'),
                  ),
                  GainerMenuItem(label: 'Aufheben', onPressed: () {}),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    testWidgets('zeigen ihre Überschrift statt eines Präfixes', (tester) async {
      final semantics = tester.ensureSemantics();
      final taps = <String>[];
      await tester.pumpWidget(sections(taps));
      await tester.tap(find.bySemanticsLabel('Tagesaktionen'));
      await tester.pumpAndSettle();

      expect(find.text('Pull'), findsOneWidget);
      expect(find.text('Push'), findsOneWidget);
      // Überschriften sind keine Einträge.
      expect(find.byType(CupertinoMenuItem), findsNWidgets(3));
      expect(find.text('Überspringen'), findsNWidgets(2));
      expect(
        tester.getSemantics(find.text('Push')),
        isSemantics(isHeader: true, label: 'Push'),
      );
      // Die Überschrift steht über ihren Einträgen.
      final push = tester.getRect(find.text('Push'));
      final pushSkip = tester.getRect(find.text('Überspringen').last);
      expect(push.bottom, lessThanOrEqualTo(pushSkip.top));

      await tester.tap(find.text('Überspringen').last);
      await tester.pumpAndSettle();
      expect(taps, ['Push']);
      semantics.dispose();
    });

    testWidgets('kompakte Werkzeugtaste für Panel-Köpfe: 36 pt Feld in '
        '44 pt Trefferfläche', (tester) async {
      await tester.pumpWidget(sections([], plain: true));
      final buttonFinder = find.descendant(
        of: find.byType(GainerMenuButton),
        matching: find.byType(CupertinoButton),
      );
      // Die Trefferfläche bleibt 44 pt.
      final size = tester.getSize(buttonFinder);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      final face = find.descendant(
        of: buttonFinder,
        matching: find.byKey(const ValueKey('gainer-tool-key-face')),
      );
      expect(tester.getSize(face), const Size.square(GainerSizes.headerKey));
      final decoration =
          tester.widget<Container>(face).decoration! as BoxDecoration;
      expect(decoration.color, GainerColors.light.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.headerKey),
      );
      await tester.tap(find.bySemanticsLabel('Tagesaktionen'));
      await tester.pumpAndSettle();
      expect(find.text('Pull'), findsOneWidget);
    });
  });

  group('Werkzeugtasten', () {
    BoxDecoration face(WidgetTester tester, Finder of) =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: of,
                    matching: find.byKey(
                      const ValueKey('gainer-tool-key-face'),
                    ),
                  ),
                )
                .decoration!
            as BoxDecoration;

    testWidgets('44 × 44, Radius 12, Feld, Symbol in Textfarbe', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: () {},
            ),
          ),
        ),
      );
      const colors = GainerColors.light;
      final button = find.byType(GainerToolbarButton);
      expect(tester.getSize(button), const Size.square(GainerSizes.toolKey));
      final decoration = face(tester, button);
      expect(decoration.color, colors.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.toolKey),
      );
      expect(decoration.shape, BoxShape.rectangle);
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.xmark)).color,
        colors.accent,
      );
    });

    testWidgets('mit „Kontrast erhöhen“ trägt das Feld seine Kontur', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          highContrast: true,
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: () {},
            ),
          ),
        ),
      );
      final container = tester.widget<Container>(
        find.byKey(const ValueKey('gainer-tool-key-face')),
      );
      final border =
          (container.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(border.top.color, GainerColors.lightHighContrast.fieldBorder);
    });

    testWidgets('Gruppe: ein Feld mit Radius 12 und Haarlinie dazwischen', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarGroup(
              actions: [
                GainerToolbarAction(
                  icon: CupertinoIcons.timer,
                  semanticLabel: 'Pausentimer',
                  onPressed: () {},
                ),
                GainerToolbarAction(
                  icon: CupertinoIcons.ellipsis,
                  semanticLabel: 'Mehr',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );
      const colors = GainerColors.light;
      final group = find.byType(GainerToolbarGroup);
      final decoration = face(tester, group);
      expect(decoration.color, colors.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.toolKey),
      );
      expect(tester.getSize(group).height, GainerSizes.toolKey);
      expect(
        find.descendant(
          of: group,
          matching: find.byWidgetPredicate(
            (widget) => widget is Container && widget.color == colors.separator,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group('Material deckt farbige Flächen ab (Council R4 Nit 7)', () {
    /// Menü unter einer Limette-Fläche: Ohne deckendes Material schiene sie
    /// durch die Unschärfe des Menüs.
    Widget overSignal(Brightness brightness, {bool highContrast = false}) =>
        displayHarness(
          brightness: brightness,
          highContrast: highContrast,
          child: Builder(
            builder: (context) => ColoredBox(
              color: GainerDesign.colorsOf(context).signal,
              child: Align(
                alignment: Alignment.topRight,
                child: GainerMenuButton(
                  icon: CupertinoIcons.ellipsis,
                  semanticLabel: 'Mehr',
                  sections: [
                    GainerMenuSection(
                      title: 'Vorlagen',
                      items: [
                        GainerMenuItem(
                          label: 'Tag als Vorlage speichern',
                          onPressed: () {},
                        ),
                        const GainerMenuItem(
                          label: 'Aus Vorlage befüllen',
                          subtitle: 'Noch keine Vorlage gespeichert.',
                          onPressed: null,
                        ),
                      ],
                    ),
                  ],
                  items: [
                    GainerMenuItem(
                      label: 'Einstellungen',
                      subtitle: 'Wasser erfassen',
                      onPressed: () {},
                    ),
                    GainerMenuItem(
                      label: 'Tag leeren',
                      destructive: true,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    /// Nächste Fläche unter [finder] innerhalb des Menüs.
    Color fillBehind(WidgetTester tester, Finder finder) {
      final box = tester
          .widgetList<ColoredBox>(
            find.ancestor(of: finder, matching: find.byType(ColoredBox)),
          )
          .first;
      return box.color;
    }

    Color subtitleColor(WidgetTester tester, String text) {
      final style = tester
          .renderObject<RenderParagraph>(find.text(text))
          .text
          .style!;
      expect(
        style.foreground?.blendMode ?? BlendMode.srcOver,
        BlendMode.srcOver,
      );
      return style.foreground?.color ?? style.color!;
    }

    for (final (name, brightness, highContrast) in [
      ('hell', Brightness.light, false),
      ('dunkel', Brightness.dark, false),
      ('hell HC', Brightness.light, true),
      ('dunkel HC', Brightness.dark, true),
    ]) {
      testWidgets('$name: jeder Eintrag liegt auf deckendem Material, '
          'Untertitel ≥ 4,5:1', (tester) async {
        await tester.pumpWidget(
          overSignal(brightness, highContrast: highContrast),
        );
        await tester.tap(find.bySemanticsLabel('Mehr'));
        await tester.pumpAndSettle();
        final colors = GainerDesign.colorsOf(
          tester.element(find.text('Einstellungen')),
        );
        final material = colors.elevatedSurface;
        for (final text in [
          'Vorlagen',
          'Tag als Vorlage speichern',
          'Aus Vorlage befüllen',
          'Einstellungen',
          'Tag leeren',
        ]) {
          final fill = fillBehind(tester, find.text(text));
          expect(fill.a, 1, reason: '$text liegt auf durchscheinender Fläche');
          expect(fill, material, reason: text);
        }
        // Keine durchscheinenden Trenner von Cupertino zwischen Einträgen.
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget.runtimeType.toString() ==
                '_CupertinoMenuImplicitDivider',
          ),
          findsNothing,
        );
        expect(find.byType(CupertinoMenuDivider), findsNothing);
        // Die deckenden Teile füllen die Menüfläche lückenlos.
        final surface = tester.getRect(find.byType(CupertinoPopupSurface));
        final parts = find.byWidgetPredicate(
          (widget) => const {
            '_GainerMenuMaterial',
            '_GainerMenuGroupGap',
            '_GainerMenuSectionTitle',
          }.contains(widget.runtimeType.toString()),
        );
        final rects = [
          for (final element in parts.evaluate())
            if (element.renderObject case final RenderBox box)
              box.localToGlobal(Offset.zero) & box.size,
        ]..sort((a, b) => a.top.compareTo(b.top));
        expect(rects, hasLength(7));
        expect(rects.first.top, moreOrLessEquals(surface.top, epsilon: 0.5));
        expect(
          rects.last.bottom,
          moreOrLessEquals(surface.bottom, epsilon: 0.5),
        );
        for (final (index, rect) in rects.indexed) {
          expect(rect.width, moreOrLessEquals(surface.width, epsilon: 0.5));
          if (index > 0) {
            expect(
              rect.top,
              moreOrLessEquals(rects[index - 1].bottom, epsilon: 0.01),
              reason: 'Lücke über Teil $index',
            );
          }
        }
        // Untertitel, auch der Grund eines deaktivierten Eintrags.
        for (final text in [
          'Noch keine Vorlage gespeichert.',
          'Wasser erfassen',
        ]) {
          final color = subtitleColor(tester, text);
          expect(
            color.toARGB32(),
            colors.secondaryText.toARGB32(),
            reason: text,
          );
          expect(
            contrast(color, material),
            greaterThanOrEqualTo(highContrast ? 7 : 4.5),
            reason: text,
          );
        }
        // Rot aus der Palette, nicht systemRed (hell nur 2,8:1).
        final red = tester
            .renderObject<RenderParagraph>(find.text('Tag leeren'))
            .text
            .style!
            .color!;
        expect(red, colors.destructive);
        expect(contrast(red, material), greaterThanOrEqualTo(4.5));
        expect(
          contrast(
            tester
                .renderObject<RenderParagraph>(find.text('Einstellungen'))
                .text
                .style!
                .color!,
            material,
          ),
          greaterThanOrEqualTo(7),
        );
      });
    }
    for (final scale in [1.3, 2.0]) {
      testWidgets('Textgröße $scale auf 320 pt: nichts läuft über', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          displayHarness(
            textScale: scale,
            child: Align(
              alignment: Alignment.topRight,
              child: GainerMenuButton(
                icon: CupertinoIcons.ellipsis,
                semanticLabel: 'Mehr',
                items: [
                  GainerMenuItem(
                    label: 'Einstellungen',
                    subtitle: 'Wasser erfassen',
                    onPressed: () {},
                  ),
                  const GainerMenuItem(
                    label: 'Aus Vorlage befüllen',
                    subtitle: 'Noch keine Vorlage gespeichert.',
                    onPressed: null,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.bySemanticsLabel('Mehr'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final text in [
          'Einstellungen',
          'Wasser erfassen',
          'Aus Vorlage befüllen',
          'Noch keine Vorlage gespeichert.',
        ]) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(text),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: text);
        }
      });
    }
  });
}
