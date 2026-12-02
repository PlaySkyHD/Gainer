import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'component_harness.dart';

// Die Testschrift zeichnet jedes Zeichen 1 em breit, also fast doppelt so
// breit wie SF Pro. Kurze Titel auf 430 pt entsprechen deshalb in etwa
// „Ernährungsziele als Tagesvorlage“ auf einem iPhone.
const _title = 'Vorlage aus Tag';
const _longTitle = 'Ernährungsziele als Tagesvorlage';

Future<void> _pumpHeader(
  WidgetTester tester, {
  required String title,
  double textScale = 1,
  double width = 430,
  Widget? trailing,
  Widget Function(Widget header)? wrap,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final header = GainerSheetHeader(
    title: title,
    trailing:
        trailing ??
        GainerPillButton(
          key: const ValueKey('header-save'),
          label: 'Sichern',
          onPressed: () {},
        ),
  );
  await tester.pumpWidget(
    componentHarness(
      textScale: textScale,
      child: Align(
        alignment: Alignment.topCenter,
        child: wrap?.call(header) ?? header,
      ),
    ),
  );
}

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );

/// Zahl der Zeilen, gezählt an den Oberkanten der Textboxen.
int _lineCount(RenderParagraph paragraph, String text) => {
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  ))
    box.top.round(),
}.length;

/// Prüft, dass X und Kapsel ganz sichtbar bleiben, der Titel dazwischen und
/// im Kopf liegt und kein Wort mitten umbricht.
void _expectReadable(WidgetTester tester, String text) {
  final title = tester.getRect(find.text(text));
  final close = tester.getRect(find.bySemanticsLabel('Schließen'));
  final save = tester.getRect(find.byKey(const ValueKey('header-save')));
  expect(title.left, greaterThanOrEqualTo(close.right));
  expect(title.right, lessThanOrEqualTo(save.left));
  final header = tester.getRect(find.byType(GainerSheetHeader));
  expect(title.top, greaterThanOrEqualTo(header.top));
  expect(title.bottom, lessThanOrEqualTo(header.bottom));

  final paragraph = _paragraph(tester, text);
  expect(paragraph.didExceedMaxLines, isFalse, reason: 'abgeschnitten');
  for (final word in text.split(' ')) {
    final start = text.indexOf(word);
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    );
    final tops = {for (final box in boxes) box.top.round()};
    expect(tops, hasLength(1), reason: '„$word“ bricht um');
  }
}

void main() {
  testWidgets('ein kurzer Titel steht mittig, der Kopf bleibt 52 pt hoch', (
    tester,
  ) async {
    await _pumpHeader(tester, title: 'Phase');
    final header = tester.getRect(find.byType(GainerSheetHeader));
    final title = tester.getRect(find.text('Phase'));
    expect(title.center.dx, moreOrLessEquals(header.center.dx, epsilon: 0.5));
    // 52 pt Inhalt und je 4 pt Rand oben und unten.
    expect(header.height, 60);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('langer Titel neben der Kapsel, Textgröße $scale', (
      tester,
    ) async {
      await _pumpHeader(tester, title: _title, textScale: scale);
      expect(tester.takeException(), isNull);
      _expectReadable(tester, _title);
      // Höchstens zwei Zeilen statt „…“.
      expect(
        _lineCount(_paragraph(tester, _title), _title),
        lessThanOrEqualTo(2),
      );
    });

    testWidgets('sehr langer Titel bleibt ganz lesbar, Textgröße $scale', (
      tester,
    ) async {
      await _pumpHeader(
        tester,
        title: _longTitle,
        textScale: scale,
        width: 390,
      );
      expect(tester.takeException(), isNull);
      _expectReadable(tester, _longTitle);
    });
  }

  testWidgets('drei Zeilen? Dann lieber etwas kleiner in zwei Zeilen', (
    tester,
  ) async {
    // Bei voller Größe bräche „aus dem Tag“ in eine dritte Zeile.
    const title = 'Vorlage aus dem Tag';
    await _pumpHeader(tester, title: title);
    _expectReadable(tester, title);
    final paragraph = _paragraph(tester, title);
    expect(_lineCount(paragraph, title), 2);
    // Verkleinert, aber nicht unter 13 pt (17 pt × 0,76).
    final scale =
        tester.getRect(find.text(title)).height / paragraph.size.height;
    expect(scale, lessThan(1));
    expect(scale, greaterThanOrEqualTo(13 / 17 - 0.01));
  });

  testWidgets('bei großer Schrift wird der Kopf höher statt abzuschneiden', (
    tester,
  ) async {
    // Ohne Kapsel bricht der Titel in voller Größe in zwei Zeilen um.
    await _pumpHeader(
      tester,
      title: _title,
      textScale: 2,
      trailing: const SizedBox.shrink(),
    );
    final paragraph = _paragraph(tester, _title);
    expect(_lineCount(paragraph, _title), 2);
    final title = tester.getRect(find.text(_title));
    expect(title.height, moreOrLessEquals(paragraph.size.height));
    final header = tester.getRect(find.byType(GainerSheetHeader));
    // Der Kopf wächst mit: zwei Zeilen und je 4 pt Luft passen hinein
    // (außen kommen je 4 pt Rand dazu).
    expect(header.height - 8, greaterThanOrEqualTo(title.height + 8 - 0.01));
    expect(title.top, greaterThanOrEqualTo(header.top));
    expect(title.bottom, lessThanOrEqualTo(header.bottom));
  });

  testWidgets('ohne Kapsel steht der Titel mittig', (tester) async {
    await _pumpHeader(
      tester,
      title: 'Neuer Timer',
      textScale: 2,
      trailing: const SizedBox.shrink(),
    );
    final header = tester.getRect(find.byType(GainerSheetHeader));
    final title = tester.getRect(find.text('Neuer Timer'));
    expect(title.center.dx, moreOrLessEquals(header.center.dx, epsilon: 0.5));
  });

  testWidgets('lässt sich in IntrinsicHeight messen', (tester) async {
    await _pumpHeader(
      tester,
      title: _title,
      textScale: 1.3,
      wrap: (header) => IntrinsicHeight(child: header),
    );
    expect(tester.takeException(), isNull);
    _expectReadable(tester, _title);
  });

  testWidgets('X und Kapsel bleiben antippbar', (tester) async {
    var saved = 0;
    await _pumpHeader(
      tester,
      title: _longTitle,
      textScale: 2,
      trailing: GainerPillButton(
        key: const ValueKey('header-save'),
        label: 'Sichern',
        onPressed: () => saved++,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('header-save')));
    expect(saved, 1);
  });

  group('Sheet-Fläche', () {
    Future<void> openSheet(
      WidgetTester tester, {
      required Brightness brightness,
      GainerSheetSurface? surface,
    }) async {
      await tester.pumpWidget(
        componentHarness(
          brightness: brightness,
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => surface == null
                  ? showGainerSheet<void>(
                      context: context,
                      builder: (_) => const GainerSheetHeader(title: 'Pause'),
                    )
                  : showGainerSheet<void>(
                      context: context,
                      surface: surface,
                      builder: (_) => const GainerSheetHeader(title: 'Pause'),
                    ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
    }

    GainerColors colorsInSheet(WidgetTester tester) =>
        GainerDesign.colorsOf(tester.element(find.text('Pause')));

    BoxDecoration frameOf(WidgetTester tester) {
      final frame = find.byType(GainerSheetFrame);
      final box = tester.widget<Container>(
        find.descendant(of: frame, matching: find.byType(Container)).first,
      );
      return box.decoration! as BoxDecoration;
    }

    testWidgets('Standard ist das Sheet eine Ebene über der Seite', (
      tester,
    ) async {
      await openSheet(tester, brightness: Brightness.dark);
      expect(colorsInSheet(tester), GainerColors.darkElevated);
      expect(
        GainerDesign.layerOf(tester.element(find.text('Pause'))),
        GainerLayer.sheet,
      );
      final frame = frameOf(tester);
      expect(frame.color, GainerColors.darkElevated.background);
      expect(frame.borderRadius, BorderRadius.circular(GainerRadii.sheet));
    });

    testWidgets('Plattform hell, surface: window ergibt die Fensterpalette', (
      tester,
    ) async {
      await openSheet(
        tester,
        brightness: Brightness.light,
        surface: GainerSheetSurface.window,
      );
      final context = tester.element(find.text('Pause'));
      expect(GainerDesign.colorsOf(context), GainerColors.window);
      expect(GainerDesign.layerOf(context), GainerLayer.window);
      expect(MediaQuery.platformBrightnessOf(context), Brightness.dark);
      final frame = frameOf(tester);
      expect(frame.color, GainerColors.window.background);
      expect(frame.borderRadius, BorderRadius.circular(GainerRadii.sheet));
      final grabber = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(GainerSheetGrabber),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (grabber.decoration! as BoxDecoration).color,
        GainerColors.window.separator,
      );
      // Der Titel steht in Fenstertext, nicht in Tinte der hellen Seite.
      expect(
        tester.widget<Text>(find.text('Pause')).style?.color,
        GainerColors.window.primaryText,
      );
    });

    testWidgets('Fenster-Sheet mit „Kontrast erhöhen“ nimmt die HC-Fassung', (
      tester,
    ) async {
      // Wie in der App gilt „Kontrast erhöhen“ über dem Navigator, also auch
      // für Sheets.
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.forBrightness(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              platformBrightness: Brightness.light,
              highContrast: true,
            ),
            child: GainerDesign(child: child!),
          ),
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showGainerSheet<void>(
                context: context,
                surface: GainerSheetSurface.window,
                builder: (_) => const GainerSheetHeader(title: 'Pause'),
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      expect(colorsInSheet(tester), GainerColors.windowHighContrast);
    });

    testWidgets('Fenster-Sheet behält Griff, Wischen und X', (tester) async {
      await openSheet(
        tester,
        brightness: Brightness.dark,
        surface: GainerSheetSurface.window,
      );
      expect(find.byType(GainerSheetGrabber), findsOneWidget);
      expect(find.byType(GainerSwipeToDismiss), findsOneWidget);
      expect(find.byType(GainerKeyboardInset), findsOneWidget);
      await tester.fling(find.text('Pause'), const Offset(0, 400), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsNothing);
    });
  });

  group('Kopf im Graphit-Design', () {
    testWidgets('X ist eine Werkzeugtaste, der Titel steht in headline', (
      tester,
    ) async {
      await _pumpHeader(tester, title: _title);
      final close = find.bySemanticsLabel('Schließen');
      expect(tester.getSize(close), const Size.square(GainerSizes.toolKey));
      expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
      final style = tester.widget<Text>(find.text(_title)).style!;
      expect(style.fontSize, GainerTypography.headline.fontSize);
      expect(style.fontWeight, GainerTypography.headline.fontWeight);
    });
  });

  group('Überlauf auf 320 pt', () {
    setUpAll(loadGainerFonts);
    for (final scale in [1.2, 2.0]) {
      testWidgets('langer Titel mit Kopftaste, Textgröße $scale', (
        tester,
      ) async {
        await _pumpHeader(
          tester,
          title: 'Ernährungsziele als Tagesvorlage',
          textScale: scale,
          width: 320,
        );
        expect(tester.takeException(), isNull);
        _expectReadable(tester, 'Ernährungsziele als Tagesvorlage');
      });
    }
  });
}
