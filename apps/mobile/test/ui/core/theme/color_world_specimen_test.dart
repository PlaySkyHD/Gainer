import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';

/// Farbwelten im Einsatz (Spec 3.7, 8.3, 12.3 T2): `GainerDesign.preview`
/// zeigt eine fremde Welt in fester Helligkeit, etwa auf der Seite
/// „Darstellung“. Der Musterbogen zeigt jede Welt mit allen Bausteinen, die
/// Signal, Umkehrung oder Fenster tragen.
void main() {
  _specimenGoldens();

  group('GainerDesign.preview', () {
    late BuildContext inside;
    late BuildContext outside;

    Future<void> pumpPreview(
      WidgetTester tester, {
      GainerColorWorld world = GainerColorWorlds.mitternacht,
      Brightness brightness = Brightness.dark,
      bool highContrast = false,
      Widget Function(Widget child)? wrapInside,
    }) async {
      Widget probe() => Builder(
        builder: (context) {
          inside = context;
          return const SizedBox.square(dimension: 10);
        },
      );
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              platformBrightness: Brightness.light,
              highContrast: highContrast,
            ),
            child: GainerDesign(child: child!),
          ),
          home: Builder(
            builder: (context) {
              outside = context;
              return Center(
                child: GainerDesign.preview(
                  world: world,
                  brightness: brightness,
                  child: wrapInside?.call(probe()) ?? probe(),
                ),
              );
            },
          ),
        ),
      );
    }

    testWidgets('liefert die Seitenpalette der fremden Welt und Helligkeit', (
      tester,
    ) async {
      await pumpPreview(tester);

      final midnightDark = GainerColorWorlds.mitternacht.palettes(
        Brightness.dark,
      );
      expect(GainerDesign.colorsOf(inside), same(midnightDark.page));
      expect(GainerDesign.worldOf(inside), same(GainerColorWorlds.mitternacht));
      expect(GainerDesign.layerOf(inside), GainerLayer.page);
    });

    testWidgets('setzt Helligkeit für Cupertino, Statusfarben und Text', (
      tester,
    ) async {
      await pumpPreview(tester);

      expect(MediaQuery.platformBrightnessOf(inside), Brightness.dark);
      expect(CupertinoTheme.brightnessOf(inside), Brightness.dark);
      expect(
        GainerStatusColors.info(MediaQuery.platformBrightnessOf(inside)),
        GainerStatusColors.info(Brightness.dark),
      );
      expect(
        DefaultTextStyle.of(inside).style.color,
        GainerColorWorlds.mitternacht
            .palettes(Brightness.dark)
            .page
            .primaryText,
      );
    });

    testWidgets('folgt „Kontrast erhöhen“', (tester) async {
      await pumpPreview(tester, highContrast: true);

      final colors = GainerDesign.colorsOf(inside);
      expect(
        colors,
        same(
          GainerColorWorlds.mitternacht
              .palettes(Brightness.dark, highContrast: true)
              .page,
        ),
      );
      expect(colors.signalEdge, colors.primaryText);
    });

    testWidgets('helle Vorschau in einer dunklen App', (tester) async {
      await pumpPreview(
        tester,
        world: GainerColorWorlds.iris,
        brightness: Brightness.light,
      );

      final colors = GainerDesign.colorsOf(inside);
      expect(
        colors,
        same(GainerColorWorlds.iris.palettes(Brightness.light).page),
      );
      // Hell trägt das Signal eine Tintenkontur.
      expect(colors.signalEdge, colors.primaryText);
      expect(MediaQuery.platformBrightnessOf(inside), Brightness.light);
    });

    testWidgets('Sheet und Anzeigefenster in der Vorschau bleiben in der '
        'fremden Welt', (tester) async {
      late BuildContext sheet;
      late BuildContext window;
      await pumpPreview(
        tester,
        wrapInside: (child) => Builder(
          builder: (context) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              child,
              GainerDesign.elevated(
                context: context,
                child: Builder(
                  builder: (context) {
                    sheet = context;
                    return const SizedBox.square(dimension: 10);
                  },
                ),
              ),
              GainerDesign.window(
                context: context,
                child: Builder(
                  builder: (context) {
                    window = context;
                    return const SizedBox.square(dimension: 10);
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(
        GainerDesign.colorsOf(sheet),
        same(GainerColorWorlds.mitternacht.palettes(Brightness.dark).sheet),
      );
      expect(
        GainerDesign.colorsOf(window),
        same(GainerColorWorlds.mitternacht.window()),
      );
    });

    testWidgets('außerhalb der Vorschau gilt weiter die App', (tester) async {
      await pumpPreview(tester);

      expect(GainerDesign.colorsOf(outside), same(GainerColors.light));
      expect(GainerDesign.worldOf(outside), same(GainerColorWorlds.signal));
      expect(MediaQuery.platformBrightnessOf(outside), Brightness.light);
    });
  });
}

/// Ein Musterbogen je Welt (Spec 12.3 T2) unter
/// `goldens/specimen_<welt>_<variante>.png`: Graphit und Iris hell,
/// Mitternacht dunkel, weil nur dort der Stil „Tiefe“ Glow und Verlauf
/// zeichnet. Dunkel und „Kontrast erhöhen“ der übrigen Welten ändern nur
/// Farben; Kontraste prüft `gainer_contrast_test.dart`, Textgröße 2,0 die
/// Bausteine selbst.
const _variants =
    <
      ({
        GainerColorWorld world,
        String suffix,
        Brightness brightness,
        bool highContrast,
      })
    >[
      (
        world: GainerColorWorlds.signal,
        suffix: 'light',
        brightness: Brightness.light,
        highContrast: false,
      ),
      (
        world: GainerColorWorlds.iris,
        suffix: 'light',
        brightness: Brightness.light,
        highContrast: false,
      ),
      (
        world: GainerColorWorlds.mitternacht,
        suffix: 'dark',
        brightness: Brightness.dark,
        highContrast: false,
      ),
    ];

void _specimenGoldens() {
  group('Musterbogen', () {
    for (final variant in _variants) {
      final world = variant.world;
      testWidgets('${world.id} ${variant.suffix}', (tester) async {
        // Offene Satzzeilen mit Vorwert tragen „Vorschlag“ (#648) und sind höher.
        tester.view.physicalSize = const Size(1180, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final focus = [for (var i = 0; i < 9; i++) FocusNode()];
        addTearDown(() {
          for (final node in focus) {
            node.dispose();
          }
        });
        final boundary = GlobalKey();
        // Schatten wie in allen Goldens als harte Fläche (flutter_test),
        // damit der Vergleich auf jeder Maschine exakt bleibt.
        await _pumpAndMatch(tester, boundary, world, variant, focus);
      }, tags: ['golden']);
    }
  });
}

Future<void> _pumpAndMatch(
  WidgetTester tester,
  GlobalKey boundary,
  GainerColorWorld world,
  ({
    GainerColorWorld world,
    String suffix,
    Brightness brightness,
    bool highContrast,
  })
  variant,
  List<FocusNode> focus,
) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: _SpecimenApp(
        world: world,
        brightness: variant.brightness,
        highContrast: variant.highContrast,
        child: _Specimen(focus: focus),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // Der Bogen steht in dieser Welt und zeigt ihr Signal.
  final specimen = tester.element(find.byType(_Specimen));
  expect(GainerDesign.worldOf(specimen), same(world));
  expect(GainerDesign.colorsOf(specimen).signal, switch ((
    variant.brightness,
    variant.highContrast,
  )) {
    (Brightness.dark, false) => world.signals.dark,
    (Brightness.dark, true) => world.signals.darkHighContrast,
    (Brightness.light, false) => world.signals.light,
    (Brightness.light, true) => world.signals.lightHighContrast,
  });
  await expectLater(
    find.byKey(boundary),
    matchesGoldenFile('goldens/specimen_${world.id}_${variant.suffix}.png'),
  );
  expect(tester.takeException(), isNull);
  // Haltezeit und Ausblenden der Bestätigung laufen aus.
  await tester.pump(gainerConfirmationDuration);
  await tester.pumpAndSettle();
}

/// App mit Farbwelt, Helligkeit und „Kontrast erhöhen“ wie
/// `GainerMobileApp`: `GainerDesign` im `builder`, damit auch die
/// Bestätigung im Root-Overlay die Welt sieht.
class _SpecimenApp extends StatelessWidget {
  const _SpecimenApp({
    required this.world,
    required this.brightness,
    required this.highContrast,
    required this.child,
  });

  final GainerColorWorld world;
  final Brightness brightness;
  final bool highContrast;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: GainerTheme.forWorld(
        world,
        brightness,
        highContrast: highContrast,
      ),
      builder: (context, navigator) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(platformBrightness: brightness, highContrast: highContrast),
        child: GainerDesign(colorWorld: world, child: navigator!),
      ),
      home: Builder(
        builder: (context) => ColoredBox(
          color: GainerDesign.colorsOf(context).background,
          child: child,
        ),
      ),
    );
  }
}

/// Musterbogen in zwei Spalten. Oben bleibt Platz für die Bestätigung.
class _Specimen extends StatefulWidget {
  const _Specimen({required this.focus});

  /// Fokusknoten der drei Satzzeilen (Gewicht, Wdh., RIR).
  final List<FocusNode> focus;

  @override
  State<_Specimen> createState() => _SpecimenState();
}

class _SpecimenState extends State<_Specimen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showGainerConfirmation(context, 'Gespeichert');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        72,
        GainerSpacing.m,
        GainerSpacing.m,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _depthColumn()),
          const SizedBox(width: GainerSpacing.l),
          Expanded(child: _leftColumn()),
          const SizedBox(width: GainerSpacing.l),
          Expanded(child: _rightColumn()),
        ],
      ),
    );
  }

  /// R5: Jetzt-Panel mit Glow, Kalorienbogen und farbige Makros.
  Widget _depthColumn() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GainerNowPanel(
        kicker: 'Heute · Training',
        title: 'Ganzkörper A',
        meta: 'Kniebeuge · Bankdrücken · Rudern',
        action: GainerPillButton(
          label: 'Training starten',
          icon: CupertinoIcons.play_fill,
          expand: true,
          onPressed: () {},
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
      const GainerCard(
        header: GainerPanelHeader(kennung: 'Ernährung'),
        child: GainerNutritionSummary(
          eaten: '1.264',
          target: '2.400',
          remaining: '1.136',
          progress: 0.527,
          macros: [
            GainerMacroValue(
              name: 'Protein',
              value: '105 / 165 g',
              target: 105 / 165,
              remaining: 'noch 60 g',
            ),
            GainerMacroValue(
              name: 'Kohlenhydrate',
              value: '161 / 260 g',
              target: 161 / 260,
              remaining: 'noch 99 g',
            ),
            GainerMacroValue(
              name: 'Fett',
              value: '87 / 75 g',
              target: 87 / 75,
              exceeded: true,
              remaining: '12 g über Ziel',
            ),
          ],
        ),
      ),
    ],
  );

  Widget _leftColumn() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Panel mit Skalen: Leitskala, Nebenskala, über Ziel.
      const GainerCard(
        header: GainerPanelHeader(kennung: 'Ernährung'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerScale(
              progress: 0.527,
              endLabel: '2.400 Ziel',
              semanticsLabel: '1.264 von 2.400 Kilokalorien',
            ),
            SizedBox(height: GainerSpacing.s),
            GainerScale(
              progress: 0.64,
              emphasis: GainerScaleEmphasis.secondary,
              semanticsLabel: 'Protein',
            ),
            SizedBox(height: GainerSpacing.s),
            GainerScale(progress: 1.13, semanticsLabel: 'über Ziel'),
          ],
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
      // Tasten: gefüllt, tonal, deaktiviert.
      GainerPillButton(
        label: 'Training starten',
        icon: CupertinoIcons.play_fill,
        expand: true,
        onPressed: () {},
      ),
      const SizedBox(height: GainerSpacing.xs),
      GainerPillButton(
        label: 'Pause starten',
        icon: CupertinoIcons.timer,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: () {},
      ),
      const SizedBox(height: GainerSpacing.xs),
      const GainerPillButton(label: 'Sichern', expand: true, onPressed: null),
      const SizedBox(height: GainerSpacing.m),
      // Satzzeilen: erledigt, aktuell, offen.
      GainerCard(child: _setRows()),
      const SizedBox(height: GainerSpacing.m),
      // Chips und Schalter.
      Row(
        children: [
          GainerChoiceChip(
            label: 'Heute',
            selected: true,
            expand: false,
            onTap: () {},
          ),
          const SizedBox(width: GainerSpacing.xs),
          GainerChoiceChip(
            label: 'Nein',
            selected: false,
            expand: false,
            onTap: () {},
          ),
          const Spacer(),
          GainerSwitch(value: true, onChanged: (_) {}),
          const SizedBox(width: GainerSpacing.xs),
          GainerSwitch(value: false, onChanged: (_) {}),
        ],
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerSegmentedControl<int>(
        options: const {0: 'Tagebuch', 1: 'Pläne', 2: 'Statistik'},
        value: 1,
        onChanged: (_) {},
      ),
    ],
  );

  Widget _setRows() {
    final focus = widget.focus;
    SetRow row(
      int index, {
      required LoggedSet set,
      bool recorded = false,
      bool current = false,
    }) => SetRow(
      loggedSet: set,
      label: '${index + 1}',
      kind: ExerciseKind.strength,
      unit: WeightUnit.kg,
      showRir: false,
      previous: const LoggedSet(setId: 'v', weightKg: 95, repetitions: 8),
      weightFocus: focus[index * 3],
      repetitionsFocus: focus[index * 3 + 1],
      rirFocus: focus[index * 3 + 2],
      onWeightChanged: (_) {},
      onRepetitionsChanged: (_) {},
      onRirChanged: (_) {},
      onLabelTap: null,
      onNotesTap: () {},
      menuSections: const [],
      recorded: recorded,
      current: current,
      checkGroup: 'sets-specimen',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SetGridHeader(
          kind: ExerciseKind.strength,
          unit: WeightUnit.kg,
          showRir: false,
        ),
        // Die erledigte Zeile tönt sich selbst in `doneTint` (R5 D.6).
        row(
          0,
          set: const LoggedSet(setId: 'a', weightKg: 95, repetitions: 8),
          recorded: true,
        ),
        const SizedBox(height: GainerSpacing.xs),
        row(1, set: const LoggedSet(setId: 'b'), current: true),
        const SizedBox(height: GainerSpacing.xs),
        row(2, set: const LoggedSet(setId: 'c')),
      ],
    );
  }

  Widget _rightColumn() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Kalender mit heute (Umkehrung) und gewähltem Tag (Rahmen).
      GainerCalendar(
        value: DateTime(2026, 12, 9),
        today: DateTime(2026, 12, 2),
        onChanged: (_) {},
      ),
      const SizedBox(height: GainerSpacing.m),
      // Anzeigefenster mit Segmentskala, wie die Pausenleiste.
      GainerDisplayWindow(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(GainerSpacing.m),
        child: Builder(
          builder: (context) {
            final colors = GainerDesign.colorsOf(context);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const GainerScale(
                  progress: 0.53,
                  emphasis: GainerScaleEmphasis.segmented,
                  segments: 6,
                  semanticsLabel: '1:24 von 3:00',
                ),
                const SizedBox(height: GainerSpacing.s),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const GainerKennung('Pause · von 3:00', kicker: true),
                          const GainerReadout(
                            value: '1:24',
                            size: GainerReadoutSize.xl,
                            animate: false,
                            semanticsLabel: '1 Minute 24 Sekunden',
                          ),
                          Text(
                            'Kniebeuge · Satz 2',
                            style: GainerTypography.footnote.copyWith(
                              color: colors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GainerPillButton(
                      label: '+15 s',
                      variant: GainerPillVariant.tonal,
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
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
  );
}
