import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/components/gainer_signal_surface.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'component_harness.dart';
import 'display_harness.dart';

Future<void> _pumpKey(
  WidgetTester tester,
  Widget key, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  bool disableAnimations = false,
  double textScale = 1,
  double width = 358,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    displayHarness(
      brightness: brightness,
      highContrast: highContrast,
      disableAnimations: disableAnimations,
      textScale: textScale,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: width, child: key),
      ),
    ),
  );
  await tester.pump();
}

CupertinoButton _button(WidgetTester tester) => tester.widget<CupertinoButton>(
  find
      .descendant(
        of: find.byType(GainerPillButton),
        matching: find.byType(CupertinoButton),
      )
      .first,
);

/// Kontur der Taste: der Vordergrund-Rahmen um die Fläche.
Border? _contour(WidgetTester tester) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(GainerPillButton),
      matching: find.byType(DecoratedBox),
    ),
  );
  for (final box in boxes) {
    if (box.position != DecorationPosition.foreground) continue;
    final border = (box.decoration as BoxDecoration).border as Border?;
    if (border != null) return border;
  }
  return null;
}

Offset _offset(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find
        .descendant(
          of: find.byType(GainerPillButton),
          matching: find.byType(Transform),
        )
        .first,
  );
  final translation = transform.transform.getTranslation();
  return Offset(translation.x, translation.y);
}

RichText _labelOf(WidgetTester tester, String label) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.byType(GainerPillButton),
        matching: find.byType(RichText),
      ),
    )
    .firstWhere((text) => text.text.toPlainText().contains(label));

void _graphitKeys() {
  group('Taste (Graphit)', () {
    testWidgets('filled: 56 hoch, Radius 12, Signal mit Tinte und Kontur', (
      tester,
    ) async {
      final colors = GainerColors.light;
      await _pumpKey(
        tester,
        GainerPillButton(label: 'Sichern', expand: true, onPressed: () {}),
      );
      expect(tester.getSize(find.byType(CupertinoButton)).height, 56);
      final button = _button(tester);
      expect(button.color, colors.signal);
      expect(button.borderRadius, BorderRadius.circular(GainerRadii.key));
      expect(button.pressedOpacity, isNull);
      final style = _labelOf(tester, 'Sichern').text.style!;
      expect(style.color, colors.onSignal);
      expect(style.fontSize, GainerTypography.button.fontSize);
      expect(style.fontWeight, FontWeight.w600);
      expect(_contour(tester), Border.all(color: colors.signalEdge));
      final signal = tester.widget<GainerSignalSurface>(
        find.byType(GainerSignalSurface),
      );
      expect(signal.kind, GainerSignalKind.key);
    });

    testWidgets('filled dunkel ohne Kontur, dunkel HC mit weißer Kontur', (
      tester,
    ) async {
      await _pumpKey(
        tester,
        GainerPillButton(label: 'Sichern', onPressed: () {}),
        brightness: Brightness.dark,
      );
      expect(_button(tester).color, GainerColors.dark.signal);
      expect(_contour(tester), isNull);
      await _pumpKey(
        tester,
        GainerPillButton(label: 'Sichern', onPressed: () {}),
        brightness: Brightness.dark,
        highContrast: true,
      );
      expect(
        _contour(tester),
        Border.all(color: GainerColors.darkHighContrast.signalEdge),
      );
    });

    for (final variant in [
      GainerPillVariant.tonal,
      GainerPillVariant.destructive,
    ]) {
      testWidgets('${variant.name}: Feld mit Schrift 600, HC mit Feldkontur', (
        tester,
      ) async {
        for (final highContrast in [false, true]) {
          final colors = highContrast
              ? GainerColors.lightHighContrast
              : GainerColors.light;
          await _pumpKey(
            tester,
            GainerPillButton(
              label: 'Pause',
              variant: variant,
              onPressed: () {},
            ),
            highContrast: highContrast,
          );
          expect(_button(tester).color, colors.elevatedSurface);
          final style = _labelOf(tester, 'Pause').text.style!;
          expect(style.fontWeight, FontWeight.w600);
          expect(
            style.color,
            variant == GainerPillVariant.tonal
                ? colors.primaryText
                : colors.destructive,
          );
          if (highContrast) {
            expect(_contour(tester), Border.all(color: colors.fieldBorder));
          } else {
            expect(_contour(tester), isNull);
          }
          expect(find.byType(GainerSignalSurface), findsNothing);
        }
      });
    }

    testWidgets('deaktiviert filled: Feld mit Platzhalterschrift, ohne Signal '
        'und ohne Kontur', (tester) async {
      final colors = GainerColors.light;
      await _pumpKey(
        tester,
        const GainerPillButton(label: 'Hinzufügen', onPressed: null),
      );
      expect(_button(tester).color, colors.elevatedSurface);
      expect(
        _labelOf(tester, 'Hinzufügen').text.style?.color,
        colors.placeholderText,
      );
      expect(_contour(tester), isNull);
      expect(find.byType(GainerSignalSurface), findsNothing);
    });

    testWidgets('deaktiviert tonal: disabledText', (tester) async {
      await _pumpKey(
        tester,
        const GainerPillButton(
          label: 'Pause',
          variant: GainerPillVariant.tonal,
          onPressed: null,
        ),
      );
      expect(
        _labelOf(tester, 'Pause').text.style?.color,
        GainerColors.light.disabledText,
      );
    });

    testWidgets('lädt: Signalfläche bleibt, Spinner in Inhaltsfarbe', (
      tester,
    ) async {
      await _pumpKey(
        tester,
        GainerPillButton(label: 'Sichern', isLoading: true, onPressed: () {}),
      );
      expect(_button(tester).color, GainerColors.light.signal);
      expect(find.byType(GainerSignalSurface), findsOneWidget);
      expect(
        tester
            .widget<CupertinoActivityIndicator>(
              find.byType(CupertinoActivityIndicator),
            )
            .color,
        GainerColors.light.onSignal,
      );
    });

    testWidgets('Kopftaste: 36 hoch, Radius 8, Trefferfläche 44, '
        'buttonCompact', (tester) async {
      await _pumpKey(
        tester,
        Align(
          alignment: Alignment.centerRight,
          child: GainerHeaderActionScope(
            child: GainerPillButton(label: 'Sichern', onPressed: () {}),
          ),
        ),
      );
      final face = find
          .ancestor(
            of: find.text('Sichern'),
            matching: find.byType(DecoratedBox),
          )
          .evaluate()
          .map((element) => element.widget as DecoratedBox)
          .firstWhere((box) => (box.decoration as BoxDecoration).color != null);
      final decoration = face.decoration as BoxDecoration;
      expect(decoration.color, GainerColors.light.signal);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.headerKey),
      );
      expect(tester.getSize(find.byWidget(face)).height, GainerSizes.headerKey);
      expect(
        tester.getSize(find.byType(CupertinoButton)).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.widget<Text>(find.text('Sichern')).style?.fontSize,
        GainerTypography.buttonCompact.fontSize,
      );
      expect(find.byType(GainerSignalSurface), findsOneWidget);
    });

    testWidgets('compact: Innenabstand 12 statt 20', (tester) async {
      await _pumpKey(
        tester,
        Row(
          children: [
            GainerPillButton(label: 'A', onPressed: () {}),
            GainerPillButton(label: 'B', compact: true, onPressed: () {}),
          ],
        ),
      );
      final buttons = tester
          .widgetList<CupertinoButton>(find.byType(CupertinoButton))
          .toList();
      expect(buttons.first.padding, const EdgeInsets.symmetric(horizontal: 20));
      expect(buttons.last.padding, const EdgeInsets.symmetric(horizontal: 12));
    });
  });

  group('Druck', () {
    testWidgets('8 % zum Druckschatten und 1 pt nach unten, ohne Abblenden', (
      tester,
    ) async {
      final colors = GainerColors.light;
      await _pumpKey(tester, GainerPillButton(label: 'Los', onPressed: () {}));
      expect(_offset(tester), Offset.zero);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Los')),
      );
      // Die Animation startet im nächsten Bild.
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressIn);
      expect(
        _button(tester).color,
        Color.lerp(colors.signal, colors.pressShade, 0.08),
      );
      expect(_offset(tester).dy, moreOrLessEquals(1));
      // Kein Abblenden wie bei CupertinoButton.
      final fade = tester.widget<FadeTransition>(
        find
            .descendant(
              of: find.byType(CupertinoButton),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, 1);
      await gesture.up();
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressOut);
      expect(_button(tester).color, colors.signal);
      expect(_offset(tester), Offset.zero);
    });

    testWidgets('bei reduzierter Bewegung nur Farbe, kein Versatz', (
      tester,
    ) async {
      final colors = GainerColors.light;
      await _pumpKey(
        tester,
        GainerPillButton(
          label: 'Los',
          variant: GainerPillVariant.tonal,
          onPressed: () {},
        ),
        disableAnimations: true,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Los')),
      );
      // Die Animation startet im nächsten Bild.
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressIn);
      expect(
        _button(tester).color,
        Color.lerp(colors.elevatedSurface, colors.pressShade, 0.08),
      );
      expect(_offset(tester), Offset.zero);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('ein Tipp löst genau einmal aus', (tester) async {
      var taps = 0;
      await _pumpKey(
        tester,
        GainerPillButton(label: 'Los', onPressed: () => taps++),
      );
      await tester.tap(find.text('Los'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('Ziehen in einer Liste nimmt den Druck zurück, ohne Aktion', (
      tester,
    ) async {
      var taps = 0;
      await _pumpKey(
        tester,
        SizedBox(
          height: 400,
          child: ListView(
            children: [
              GainerPillButton(label: 'Los', onPressed: () => taps++),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      final colors = GainerColors.light;
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Los')),
      );
      // Die Animation startet im nächsten Bild.
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressIn);
      expect(_button(tester).color, isNot(colors.signal));
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await tester.pump(GainerPressFeedback.pressOut);
      expect(_button(tester).color, colors.signal);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 0);
    });

    testWidgets('Taste in einer tippbaren Fläche löst nur sich selbst aus', (
      tester,
    ) async {
      var key = 0;
      var parent = 0;
      await _pumpKey(
        tester,
        GestureDetector(
          onTap: () => parent++,
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: GainerPillButton(label: 'Los', onPressed: () => key++),
          ),
        ),
      );
      await tester.tap(find.text('Los'));
      await tester.pumpAndSettle();
      expect(key, 1);
      expect(parent, 0);
    });

    for (final (name, button) in [
      ('deaktiviert', const GainerPillButton(label: 'Los', onPressed: null)),
      (
        'lädt',
        GainerPillButton(label: 'Los', isLoading: true, onPressed: () {}),
      ),
    ]) {
      testWidgets('$name: kein Druck', (tester) async {
        await _pumpKey(tester, button);
        final before = _button(tester).color;
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(CupertinoButton)),
        );
        // Die Animation startet im nächsten Bild.
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressIn);
        expect(_button(tester).color, before);
        expect(_offset(tester), Offset.zero);
        // Kein Beobachter: nur die Erkenner des CupertinoButton.
        final recognizers = {
          for (final detector in tester.widgetList<RawGestureDetector>(
            find.descendant(
              of: find.byType(GainerPillButton),
              matching: find.byType(RawGestureDetector),
            ),
          ))
            ...detector.gestures.keys,
        };
        expect(recognizers, {TapGestureRecognizer});
        await gesture.up();
        await tester.pump();
      });
    }
  });

  group('Überblendung', () {
    Widget pause({required bool suggested}) => GainerPillButton(
      label: 'Pause starten',
      variant: suggested ? GainerPillVariant.filled : GainerPillVariant.tonal,
      onPressed: () {},
    );

    testWidgets('„Pause starten“ tonal → Signal blendet in 160 ms über', (
      tester,
    ) async {
      final colors = GainerColors.light;
      await _pumpKey(tester, pause(suggested: false));
      expect(_button(tester).color, colors.elevatedSurface);
      await _pumpKey(tester, pause(suggested: true));
      await tester.pump(const Duration(milliseconds: 60));
      final between = _button(tester).color!;
      expect(between, isNot(colors.elevatedSurface));
      expect(between, isNot(colors.signal));
      await tester.pump(GainerPillButton.fade);
      expect(_button(tester).color, colors.signal);
    });

    testWidgets('Hell → Dunkel wechselt sofort, ohne Überblendung', (
      tester,
    ) async {
      await _pumpKey(tester, pause(suggested: false));
      await _pumpKey(
        tester,
        pause(suggested: false),
        brightness: Brightness.dark,
      );
      expect(_button(tester).color, GainerColors.dark.elevatedSurface);
    });

    testWidgets('bei reduzierter Bewegung sofort', (tester) async {
      await _pumpKey(tester, pause(suggested: false), disableAnimations: true);
      await _pumpKey(tester, pause(suggested: true), disableAnimations: true);
      expect(_button(tester).color, GainerColors.light.signal);
    });
  });

  testWidgets('Zahlenleiste bei Textgröße 2,0 auf 320 pt ohne Überlauf', (
    tester,
  ) async {
    await _pumpKey(
      tester,
      GainerNumericAccessoryBar(
        onPrevious: () {},
        onNext: () {},
        onDone: () {},
        onHideKeyboard: () {},
      ),
      textScale: 2,
      width: 320,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Fertig'), findsOneWidget);
  });

  group('Überlauf mit echter Schrift', () {
    setUpAll(loadGainerFonts);

    for (final scale in [1.3, 2.0]) {
      testWidgets('„Zum Mittagessen hinzufügen“ auf 320 pt bei $scale', (
        tester,
      ) async {
        await _pumpKey(
          tester,
          GainerPillButton(
            label: 'Zum Mittagessen hinzufügen',
            icon: CupertinoIcons.add,
            expand: true,
            onPressed: () {},
          ),
          textScale: scale,
          width: 288,
        );
        expect(tester.takeException(), isNull);
        final text = find.text('Zum Mittagessen hinzufügen');
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isFalse,
        );
        final key = tester.getRect(find.byType(CupertinoButton));
        final label = tester.getRect(text);
        expect(label.left, greaterThanOrEqualTo(key.left));
        expect(label.right, lessThanOrEqualTo(key.right));
        expect(label.bottom, lessThanOrEqualTo(key.bottom));
      });
    }
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required String label,
  required double width,
  double textScale = 1,
  bool expand = true,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    componentHarness(
      textScale: textScale,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: GainerPillButton(
            label: label,
            icon: CupertinoIcons.timer,
            expand: expand,
            onPressed: () {},
          ),
        ),
      ),
    ),
  );
}

/// Der Absatz der Beschriftung; das Symbol selbst zeichnet ebenfalls einen
/// RichText, daher nach dem Wort suchen.
Finder _labelText() => find.descendant(
  of: find.byType(GainerPillButton),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        RegExp('Pause|Weiter').hasMatch(widget.text.toPlainText()),
  ),
);

void main() {
  testWidgets('einzeilig: Symbol im Text vor dem ersten Wort, mittig', (
    tester,
  ) async {
    // Die Testschrift zeichnet jedes Zeichen 1 em breit; „Pause starten“
    // passt so gerade in eine Zeile.
    await _pump(tester, label: 'Pause starten', width: 358);
    expect(tester.takeException(), isNull);
    // Die Beschriftung bleibt als Text auffindbar.
    expect(find.text('Pause starten'), findsOneWidget);
    expect(
      find.descendant(
        of: _labelText().first,
        matching: find.byIcon(CupertinoIcons.timer),
      ),
      findsOneWidget,
    );
    final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
    final text = tester.getRect(_labelText().first);
    expect(icon.left, moreOrLessEquals(text.left, epsilon: 0.5));
    expect(icon.center.dy, moreOrLessEquals(text.center.dy, epsilon: 2));
    final button = tester.getRect(find.byType(GainerPillButton));
    expect(text.center.dx, moreOrLessEquals(button.center.dx, epsilon: 1));
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets(
      'umbrochene Beschriftung: Symbol am ersten Wort, Textgröße $scale',
      (tester) async {
        await _pump(
          tester,
          label: 'Pause starten · 3:00',
          width: 220,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        // Mehrzeilig: das Symbol steht im Text (WidgetSpan) in der ersten
        // Zeile, nicht allein und nicht links neben dem ganzen Block.
        expect(
          find.descendant(
            of: _labelText().first,
            matching: find.byIcon(CupertinoIcons.timer),
          ),
          findsOneWidget,
        );
        final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
        final text = tester.getRect(_labelText().first);
        expect(text.height, greaterThan(icon.height * 1.5));
        expect(icon.left, greaterThanOrEqualTo(text.left - 0.5));
        expect(icon.center.dy, lessThan(text.top + text.height / 2));
      },
    );
  }

  for (final (scale, size) in [(1.0, 18.0), (2.0, 31.5)]) {
    testWidgets('das Symbol wächst gedeckelt mit der Schrift ($scale)', (
      tester,
    ) async {
      await _pump(
        tester,
        label: 'Los',
        width: 358,
        textScale: scale,
        expand: false,
      );
      // Wie SF Symbols höchstens 1,75-fach, nicht doppelt skaliert.
      // getRect enthält die Skalierung des WidgetSpans, getSize nicht.
      final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
      expect(icon.height, moreOrLessEquals(size, epsilon: 0.5));
    });
  }

  testWidgets('ein langes Wort schrumpft samt Symbol in eine Zeile', (
    tester,
  ) async {
    await _pump(tester, label: 'Weitertrainieren', width: 150, textScale: 2);
    expect(tester.takeException(), isNull);
    final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
    final text = tester.getRect(_labelText().first);
    // Eine Zeile: Symbol und Wort auf einer Höhe, nichts bricht mitten im
    // Wort um.
    expect(icon.center.dy, moreOrLessEquals(text.center.dy, epsilon: 2));
    expect(text.height, lessThan(icon.height * 2));
    final button = tester.getRect(find.byType(GainerPillButton));
    expect(text.right, lessThanOrEqualTo(button.right));
  });

  // Zuletzt: Die Überlaufgruppe lädt die echten Schriften, die danach für
  // alle Tests dieser Datei gelten.
  _graphitKeys();
}
