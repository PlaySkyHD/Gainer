import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_scope.dart';

/// Ein Zustand der App, der als Screenshot festgehalten wird. [run] startet
/// in der Tab-Ansicht „Übersicht“ und navigiert zum Ziel; danach nimmt der
/// Harness das Bild auf. Weitere Bilder desselben Ablaufs mit
/// `driver.capture('<suffix>')`.
class ScreenshotScenario {
  const ScreenshotScenario(this.id, this.description, this.run);

  /// Dateiname ohne Endung, z. B. `nutrition-add-sheet`.
  final String id;

  /// Was auf dem Bild zu sehen sein soll; landet im Index für Reviewer.
  final String description;
  final Future<void> Function(ScreenshotDriver driver) run;
}

/// Kleine Navigationshilfen für Szenarien. Jede Aktion wartet, bis die
/// Oberfläche ruhig ist, ohne an Dauer-Animationen (Timer) zu hängen.
class ScreenshotDriver {
  ScreenshotDriver(this.tester, this._capture);

  final WidgetTester tester;
  final Future<void> Function(String? suffix) _capture;

  /// Nimmt zusätzlich zum Endzustand ein Zwischenbild auf.
  Future<void> capture(String suffix) => _capture(suffix);

  Future<void> settle() async {
    try {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 8),
      );
    } on FlutterError {
      // Laufende Uhren (Training, Timer) kommen nie zur Ruhe.
      await tester.pump(const Duration(milliseconds: 600));
    }
  }

  Future<void> tab(String label) async {
    await tester.tap(find.text(label).last);
    await settle();
  }

  Future<void> tapKey(String key) => tap(find.byKey(ValueKey(key)));

  Future<void> tapText(String text) => tap(find.text(text));

  Future<void> tapIcon(IconData icon) => tap(find.byIcon(icon));

  Future<void> longPressKey(String key) async {
    final finder = find.byKey(ValueKey(key));
    await ensureVisible(finder);
    await tester.longPress(finder.last, warnIfMissed: false);
    await settle();
  }

  Future<void> tapSemantics(String label) => tap(
    find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == label,
    ),
  );

  /// Tippt das letzte (oberste) Vorkommen an; scrollt es vorher ins Bild.
  Future<void> tap(Finder finder) async {
    final target = finder.hitTestable().evaluate().isEmpty
        ? finder.last
        : finder.hitTestable().last;
    await ensureVisible(target);
    await tester.tap(target, warnIfMissed: false);
    await settle();
  }

  Future<void> ensureVisible(Finder finder) async {
    final candidates = finder.evaluate();
    if (candidates.isEmpty) {
      throw StateError('Nicht gefunden: $finder');
    }
    await tester.ensureVisible(finder.last);
    await settle();
  }

  Future<void> scrollToKey(String key) =>
      scrollTo(find.byKey(ValueKey(key), skipOffstage: false));

  Future<void> scrollToText(String text) =>
      scrollTo(find.text(text, skipOffstage: false));

  /// Scrollt den obersten vertikalen Bereich, bis [finder] sichtbar ist.
  Future<void> scrollTo(Finder finder) async {
    if (finder.evaluate().isNotEmpty) {
      await ensureVisible(finder);
      return;
    }
    await tester.scrollUntilVisible(
      finder,
      240,
      scrollable: _topVerticalScrollable(),
      maxScrolls: 30,
    );
    await settle();
  }

  /// Scrollt um [pixels] im obersten vertikalen Bereich, etwa für ein
  /// zweites Bild weiter unten.
  Future<void> scrollBy(double pixels) async {
    await tester.drag(_topVerticalScrollable(), Offset(0, -pixels));
    await settle();
  }

  Future<void> enterText(Finder field, String text) async {
    await tester.enterText(field.last, text);
    await settle();
  }

  Finder _topVerticalScrollable() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable &&
            axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
      )
      .hitTestable()
      .last;
}

/// Lädt die gebündelten Schriften der App (Geist, Geist Mono, Cupertino-Icons)
/// aus dem `FontManifest.json`, wie `golden_toolkit.loadAppFonts`, und Inter
/// als Ersatz für SF Pro in Systemoberflächen (Dialoge, Statusleiste im
/// Rahmen). [fontDirectory] enthält Inter-*.ttf und InterDisplay-*.ttf.
Future<void> loadScreenshotFonts(String fontDirectory) async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final path = '$fontDirectory/$file';
      if (!File(path).existsSync()) continue;
      loader.addFont(
        Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  const text = [
    'Inter-Regular.ttf',
    'Inter-Medium.ttf',
    'Inter-SemiBold.ttf',
    'Inter-Bold.ttf',
  ];
  const display = [
    'InterDisplay-Regular.ttf',
    'InterDisplay-Medium.ttf',
    'InterDisplay-SemiBold.ttf',
    'InterDisplay-Bold.ttf',
  ];
  for (final family in [
    'CupertinoSystemText',
    '.SF Pro Text',
    '.SF UI Text',
    'Roboto',
  ]) {
    await load(family, text);
  }
  for (final family in ['CupertinoSystemDisplay', '.SF Pro Display']) {
    await load(family, display);
  }
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font
        in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Statusleiste und Home-Indikator wie auf einem iPhone, damit Bilder den
/// sicheren Bereich realistisch zeigen. Liegt über der App und fängt keine
/// Taps ab.
/// Farbwelt der Screenshots (`tool/screenshots.sh --world <id>`), wie in
/// `GainerMobileApp`: `GainerDesign` mit der Welt aus der Darstellungswahl
/// und `AppearanceScope` für Mehr › Darstellung. Ein Tipp auf eine Welt in
/// einem Szenario färbt die App sofort um.
///
/// Liegt um die `CupertinoApp` der Fixture; Helligkeit und „Kontrast
/// erhöhen“ kommen aus der Testansicht (`MediaQuery.fromView`).
class ScreenshotAppearance extends StatefulWidget {
  const ScreenshotAppearance({
    required this.world,
    required this.child,
    super.key,
  });

  final GainerColorWorld world;
  final Widget child;

  @override
  State<ScreenshotAppearance> createState() => _ScreenshotAppearanceState();
}

class _ScreenshotAppearanceState extends State<ScreenshotAppearance> {
  late final AppearanceController _controller = AppearanceController.inMemory(
    AppearanceSettings(colorWorldId: widget.world.id),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.fromView(
      view: View.of(context),
      child: AppearanceScope(
        controller: _controller,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, child) => GainerDesign(
            colorWorld: GainerColorWorlds.byId(_controller.value.colorWorldId),
            child: child!,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Welt zur Id aus `--world`; eine unbekannte Id ist ein Bedienfehler.
GainerColorWorld screenshotWorld(String? id) {
  if (id == null || id.isEmpty) return GainerColorWorlds.standard;
  for (final world in GainerColorWorlds.all) {
    if (world.id == id) return world;
  }
  final known = GainerColorWorlds.all.map((world) => world.id).join(', ');
  throw ArgumentError.value(
    id,
    'world',
    'Unbekannte Farbwelt (bekannt: $known)',
  );
}

class ScreenshotDeviceChrome extends StatelessWidget {
  const ScreenshotDeviceChrome({
    required this.child,
    required this.dark,
    super.key,
  });

  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final style = TextStyle(
      fontFamily: 'CupertinoSystemText',
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: color,
      decoration: TextDecoration.none,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 54,
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(52, 18, 34, 0),
                child: Row(
                  children: [
                    Text('9:41', style: style),
                    const Spacer(),
                    Icon(CupertinoIcons.wifi, size: 17, color: color),
                    const SizedBox(width: 6),
                    Container(
                      width: 25,
                      height: 12,
                      padding: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        border: Border.all(color: color.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 134,
                  height: 5,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Führt [body] mit weichen Schatten wie auf dem Gerät aus.
///
/// flutter_test setzt `debugDisableShadows` und zeichnet `BoxShadow` dann
/// als harten Block; Tableiste, Anzeigefenster und Bestätigung sähen in
/// Screenshots anders aus als auf dem Gerät. Der Testwert gilt nach [body]
/// wieder, weil flutter_test ihn direkt nach dem Testkörper prüft (vor
/// `addTearDown`).
Future<T> withDeviceShadows<T>(Future<T> Function() body) async {
  final previous = debugDisableShadows;
  debugDisableShadows = false;
  try {
    return await body();
  } finally {
    debugDisableShadows = previous;
  }
}

/// Schreibt den Inhalt der RepaintBoundary als PNG.
Future<ui.Image> captureBoundary(GlobalKey key, double pixelRatio) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return boundary.toImage(pixelRatio: pixelRatio);
}

Future<void> writePng(ui.Image image, File file) async {
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  if (png == null) throw StateError('PNG-Kodierung fehlgeschlagen: $file');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(png.buffer.asUint8List());
}

/// Setzt bis zu [perSheet] Bilder mit Beschriftung zu einem Übersichtsbild
/// zusammen, damit Reviewer viele Zustände auf einen Blick sehen.
Future<ui.Image> composeContactSheet(
  List<(String, ui.Image)> shots, {
  required bool dark,
  int columns = 3,
  double cellWidth = 393,
}) async {
  const gap = 28.0;
  const labelHeight = 44.0;
  final first = shots.first.$2;
  final cellHeight = cellWidth * first.height / first.width;
  final rows = (shots.length / columns).ceil();
  final width = gap + columns * (cellWidth + gap);
  final height = gap + rows * (cellHeight + labelHeight + gap);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final background = dark ? const Color(0xFF111114) : const Color(0xFFE4E4EA);
  final ink = dark ? const Color(0xFFF2F2F7) : const Color(0xFF1C1C1E);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = background,
  );
  for (final (index, (label, image)) in shots.indexed) {
    final column = index % columns;
    final row = index ~/ columns;
    final left = gap + column * (cellWidth + gap);
    final top = gap + row * (cellHeight + labelHeight + gap);
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: 'CupertinoSystemText',
              fontSize: 20,
              fontWeight: FontWeight.w600,
              maxLines: 1,
              ellipsis: '…',
            ),
          )
          ..pushStyle(ui.TextStyle(color: ink))
          ..addText(label);
    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: cellWidth));
    canvas.drawParagraph(paragraph, Offset(left, top + 6));
    final destination = Rect.fromLTWH(
      left,
      top + labelHeight,
      cellWidth,
      cellHeight,
    );
    final clip = RRect.fromRectAndRadius(
      destination,
      const Radius.circular(36),
    );
    canvas
      ..save()
      ..clipRRect(clip)
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        destination,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }
  final picture = recorder.endRecording();
  return picture.toImage(width.round(), height.round());
}
