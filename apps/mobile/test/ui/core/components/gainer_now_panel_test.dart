import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../signal_budget.dart';
import 'component_harness.dart';

/// Jetzt-Panel mit Glow (R5 D.5, C.5): Kicker, großer Titel, eine Taste;
/// Glow nur in Mitternacht dunkel, Sheet und Fenster.
void main() {
  Widget panel() => GainerNowPanel(
    kicker: 'Heute · Training',
    title: 'Ganzkörper A',
    meta: 'Kniebeuge · Bankdrücken · Rudern',
    trailing: const GainerMenuButton(
      icon: CupertinoIcons.ellipsis,
      semanticLabel: 'Mehr',
      plain: true,
    ),
    action: GainerPillButton(
      label: 'Training starten',
      icon: CupertinoIcons.play_fill,
      expand: true,
      onPressed: () {},
    ),
  );

  Finder glowPaint() => find.descendant(
    of: find.byType(GainerGlow),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter != null,
    ),
  );

  for (final (label, world, brightness, highContrast, lit) in [
    ('Graphit dunkel', GainerColorWorlds.signal, Brightness.dark, false, false),
    ('Iris dunkel', GainerColorWorlds.iris, Brightness.dark, false, false),
    (
      'Mitternacht dunkel',
      GainerColorWorlds.mitternacht,
      Brightness.dark,
      false,
      true,
    ),
    (
      'Mitternacht hell',
      GainerColorWorlds.mitternacht,
      Brightness.light,
      false,
      false,
    ),
    (
      'Mitternacht dunkel HC',
      GainerColorWorlds.mitternacht,
      Brightness.dark,
      true,
      false,
    ),
  ]) {
    testWidgets('$label: Glow ${lit ? 'an' : 'aus'}', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: panel(),
          world: world,
          brightness: brightness,
          highContrast: highContrast,
        ),
      );
      expect(find.byType(GainerGlow), findsOneWidget);
      expect(glowPaint(), lit ? findsOneWidget : findsNothing);
      expect(countGlows(tester), 1);
    });
  }

  testWidgets('Glow im Anzeigefenster der Welt Mitternacht', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        world: GainerColorWorlds.mitternacht,
        child: Builder(
          builder: (context) => GainerDesign.window(
            context: context,
            child: const GainerGlow(child: SizedBox(width: 200, height: 80)),
          ),
        ),
      ),
    );
    expect(glowPaint(), findsOneWidget);
  });

  testWidgets('Kicker in Akzentfarbe, Titel groß und als Überschrift', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: panel(),
        world: GainerColorWorlds.mitternacht,
        brightness: Brightness.dark,
      ),
    );
    final colors = GainerDesign.colorsOf(
      tester.element(find.byType(GainerNowPanel)),
    );
    final kicker = tester.widget<Text>(find.text('HEUTE · TRAINING'));
    expect(kicker.style?.color, colors.kicker);
    expect(colors.kicker, const Color(0xFF3DF2A0));
    final title = tester.widget<Text>(find.text('Ganzkörper A'));
    expect(title.style?.fontSize, GainerTypography.titleLarge.fontSize);
    expect(title.style?.fontWeight, FontWeight.w600);
    expect(title.style?.color, colors.primaryText);
    expect(
      tester.getSemantics(find.text('Ganzkörper A')),
      matchesSemantics(label: 'Ganzkörper A', isHeader: true),
    );
    final meta = tester.widget<Text>(
      find.text('Kniebeuge · Bankdrücken · Rudern'),
    );
    expect(meta.style?.color, colors.secondaryText);
    semantics.dispose();
  });

  testWidgets('Graphit: Kicker in Sekundärtext, eine Signaltaste', (
    tester,
  ) async {
    await tester.pumpWidget(componentHarness(child: panel()));
    final kicker = tester.widget<Text>(find.text('HEUTE · TRAINING'));
    expect(kicker.style?.color, GainerColors.light.secondaryText);
    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1);
    expect(countGlows(tester), 1);
  });

  testWidgets('countGlows zählt nur sichtbare Glow-Flächen', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: const SingleChildScrollView(
          child: Column(
            children: [
              GainerGlow(child: SizedBox(width: 200, height: 40)),
              SizedBox(height: 2000),
              GainerGlow(child: SizedBox(width: 200, height: 40)),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(GainerGlow), findsNWidgets(2));
    expect(countGlows(tester), 1);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('kein Überlauf auf 320 pt bei Textgröße $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        componentHarness(
          textScale: scale,
          child: SingleChildScrollView(child: panel()),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Training starten'), findsOneWidget);
    });
  }

  expectR5GoldenVariants(
    'gainer_now_panel',
    () => Align(alignment: Alignment.topCenter, child: panel()),
    size: const Size(390, 320),
  );
}
