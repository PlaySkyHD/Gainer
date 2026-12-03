import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_zones.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_progress_charts.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_fields.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../core/kennung_finder.dart';
import '../core/theme/palette_cases.dart';
import '../training/contrast_test_support.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Cardio in Graphit Signal (Spec 3.4, 11 Zeile 47, 12.3 Paket E):
/// Zonenstatus ohne Farbe allein, Zonenauswahl als Umkehrung, Diagrammlinien
/// mit Quadrat am letzten Punkt und gestrichelter zweiter Reihe, Anzeigen und
/// Kennungen der Live-Ansicht.
void main() {
  group('Zonenstatus ohne Farbe allein', () {
    Future<void> pumpStatus(
      WidgetTester tester,
      HeartRateZoneState state, {
      Brightness brightness = Brightness.light,
      bool hasSensor = true,
    }) async {
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: CupertinoPageScaffold(
            child: Center(
              child: CardioZoneStatus(
                state: state,
                hasSensor: hasSensor,
                textKey: const ValueKey('status'),
              ),
            ),
          ),
        ),
      );
    }

    final cases = {
      HeartRateZoneState.inZone: (
        'Im Zielbereich',
        CupertinoIcons.checkmark_alt,
      ),
      HeartRateZoneState.above: ('Zu hoch', CupertinoIcons.arrow_up),
      HeartRateZoneState.below: ('Zu niedrig', CupertinoIcons.arrow_down),
    };

    for (final MapEntry(key: state, value: (label, symbol)) in cases.entries) {
      testWidgets('${state.name}: Symbol und Wort in derselben Farbe', (
        tester,
      ) async {
        await pumpStatus(tester, state);
        final icon = tester.widget<Icon>(
          find.byKey(const ValueKey('cardio-zone-symbol')),
        );
        final text = tester.widget<Text>(find.byKey(const ValueKey('status')));
        expect(icon.icon, symbol);
        expect(cardioZoneSymbol(state), symbol);
        expect(text.data, label);
        expect(icon.color, text.style!.color);
      });
    }

    testWidgets('Normal ist neutral: „Im Zielbereich“ in Textfarbe', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await pumpStatus(
          tester,
          HeartRateZoneState.inZone,
          brightness: brightness,
        );
        final colors = brightness == Brightness.light
            ? GainerColors.light
            : GainerColors.dark;
        final text = tester.widget<Text>(find.byKey(const ValueKey('status')));
        // Grün gibt es nicht mehr; der Normalzustand hat die Textfarbe.
        expect(text.style!.color, colors.primaryText, reason: '$brightness');
      }
    });

    testWidgets('ohne Signal nur das Wort, in Sekundärtext', (tester) async {
      await pumpStatus(tester, HeartRateZoneState.noSignal);
      expect(find.byKey(const ValueKey('cardio-zone-symbol')), findsNothing);
      final text = tester.widget<Text>(find.byKey(const ValueKey('status')));
      expect(text.data, 'Kein Signal');
      expect(text.style!.color, GainerColors.light.secondaryText);

      await pumpStatus(tester, HeartRateZoneState.none, hasSensor: false);
      expect(find.byKey(const ValueKey('cardio-zone-symbol')), findsNothing);
      expect(find.text('Kein Gurt'), findsOneWidget);
    });

    testWidgets('VoiceOver liest das Wort, nicht das Symbol', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpStatus(tester, HeartRateZoneState.above);
      expect(find.bySemanticsLabel('Zu hoch'), findsOneWidget);
      final icon = find.byKey(const ValueKey('cardio-zone-symbol'));
      expect(
        find.ancestor(of: icon, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
      semantics.dispose();
    });

    test('Statusfarben halten Textkontrast auf dem Panel', () {
      for (final MapEntry(key: name, value: (brightness, highContrast))
          in pagePalettes.entries) {
        final colors = switch ((brightness, highContrast)) {
          (Brightness.light, false) => GainerColors.light,
          (Brightness.dark, false) => GainerColors.dark,
          (Brightness.light, true) => GainerColors.lightHighContrast,
          (Brightness.dark, true) => GainerColors.darkHighContrast,
        };
        // Statusfarben 4,5:1 (mit „Kontrast erhöhen“ 7:1), Rot 4,5:1
        // (Spec 3.5).
        final status = highContrast ? 7.0 : 4.5;
        for (final color in [
          GainerStatusColors.success(brightness, highContrast: highContrast),
          GainerStatusColors.info(brightness, highContrast: highContrast),
        ]) {
          expect(
            contrastRatio(color, colors.surface),
            greaterThanOrEqualTo(status),
            reason: '$name $color',
          );
        }
        expect(
          contrastRatio(colors.destructive, colors.surface),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      }
    });

    // R5 B.5: Erfolg ist die Textfarbe, „Zu niedrig“ die Infofarbe der
    // Palette im Kontext, also auch die der gewählten Welt (Mitternacht hat
    // eigene Textfarben).
    for (final world in GainerColorWorlds.all) {
      for (final MapEntry(key: name, value: (brightness, highContrast))
          in pagePalettes.entries) {
        testWidgets('Statusfarben aus der Palette: ${world.id} $name', (
          tester,
        ) async {
          late GainerColors colors;
          final shown = <HeartRateZoneState, Color>{};
          await tester.pumpWidget(
            inPalette(
              Builder(
                builder: (context) {
                  colors = GainerDesign.colorsOf(context);
                  for (final state in HeartRateZoneState.values) {
                    shown[state] = cardioZoneColor(context, colors, state);
                  }
                  return const SizedBox.shrink();
                },
              ),
              brightness: brightness,
              highContrast: highContrast,
              world: world,
            ),
          );

          expect(shown[HeartRateZoneState.inZone], colors.primaryText);
          expect(shown[HeartRateZoneState.below], colors.info);
          expect(shown[HeartRateZoneState.above], colors.destructive);
          expect(shown[HeartRateZoneState.noSignal], colors.secondaryText);
        });
      }
    }

    testWidgets('Mitternacht dunkel: „Im Zielbereich“ in ihrer Textfarbe', (
      tester,
    ) async {
      late Color inZone;
      await tester.pumpWidget(
        inPalette(
          Builder(
            builder: (context) {
              inZone = cardioZoneColor(
                context,
                GainerDesign.colorsOf(context),
                HeartRateZoneState.inZone,
              );
              return const SizedBox.shrink();
            },
          ),
          brightness: Brightness.dark,
          highContrast: false,
          world: GainerColorWorlds.mitternacht,
        ),
      );

      // Nicht Graphit #F2F0EA.
      expect(inZone, const Color(0xFFF2F5FA));
    });
  });

  group('Live-Ansicht', () {
    late CardioHarness harness;
    final t0 = DateTime.utc(2026, 10, 18, 10);

    setUp(() async {
      harness = await CardioHarness.create(now: t0);
    });

    tearDown(() async => harness.dispose());

    Future<void> openRunning(WidgetTester tester, {required int bpm}) async {
      await tester.runAsync(() async {
        await harness.controller.start(
          zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
        );
        harness.now = t0.add(const Duration(seconds: 90));
        harness.platform.latestBpm = bpm;
        harness.platform.latestAt = harness.now;
        await harness.controller.poll();
      });
      phoneSize(tester, height: 1400);
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  onPressed: () => openCardioLive(context, harness.feature),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await pumpUi(tester);
    }

    testWidgets('„Zu hoch“ mit ↑ und Wort, VoiceOver ohne Symbol', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openRunning(tester, bpm: 150);
      final icon = tester.widget<Icon>(
        find.byKey(const ValueKey('cardio-zone-symbol')),
      );
      expect(icon.icon, CupertinoIcons.arrow_up);
      expect(icon.color, GainerColors.light.destructive);
      // Das Panel liest Kennung, Puls und Wort: „Puls, 150 bpm, Zu hoch“.
      expect(
        tester.getSemantics(find.byKey(const ValueKey('cardio-live-bpm'))),
        matchesSemantics(label: 'Puls\n150 bpm, Zu hoch'),
      );
      semantics.dispose();
    });

    testWidgets('Puls in Geist Mono 600 statt 700, Einheit klein daneben', (
      tester,
    ) async {
      await openRunning(tester, bpm: 132);
      final readout = find.byKey(const ValueKey('cardio-live-bpm'));
      // Eine Anzeige in eigener Größe (96 pt), ohne Überblendung je Wert.
      final widget = tester.widget<GainerReadout>(readout);
      expect(widget.value, '132');
      expect(widget.fontSize, 96);
      expect(widget.animate, isFalse);
      final number = tester
          .widgetList<RichText>(
            find.descendant(of: readout, matching: find.byType(RichText)),
          )
          .firstWhere((text) => text.text.toPlainText() == '132');
      expect(number.text.style!.fontFamily, GainerFonts.mono);
      expect(number.text.style!.fontWeight, FontWeight.w600);
      final unit = tester.widget<Text>(find.text('bpm').first);
      expect(unit.style!.fontFamily, GainerFonts.mono);
      expect(unit.style!.color, GainerColors.light.secondaryText);
    });

    testWidgets('laufende Werte: Kennung, Anzeige und eine Ansage je Wert', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openRunning(tester, bpm: 132);
      final stats = find.byKey(const ValueKey('cardio-live-stats'));
      await scrollIntoView(tester, stats);
      for (final label in ['Dauer', 'Ø-Puls', 'Max-Puls']) {
        expect(
          find.descendant(of: stats, matching: findKennung(label)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: stats, matching: find.byType(GainerReadout)),
        findsNWidgets(3),
      );
      // VoiceOver liest je Wert Beschriftung und Zahl mit Einheit, in
      // normaler Schreibung statt Versalien.
      for (final spoken in ['Dauer 1:30', 'Ø-Puls –', 'Max-Puls –']) {
        expect(find.bySemanticsLabel(RegExp(spoken)), findsWidgets);
      }
      expect(find.bySemanticsLabel(RegExp('MAX-PULS|DAUER')), findsNothing);
      expect(findKennung('Puls'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('Zonen-Chips', () {
    const zones = [
      CardioZone(number: 1, lowBpm: 100, highBpm: 115),
      CardioZone(number: 2, lowBpm: 115, highBpm: 130),
    ];

    Future<void> pumpChips(
      WidgetTester tester,
      Brightness brightness, {
      GainerColorWorld world = GainerColorWorlds.standard,
    }) async {
      phoneSize(tester);
      await tester.pumpWidget(
        cardioWorldApp(
          world: world,
          brightness: brightness,
          home: CupertinoPageScaffold(
            child: SafeArea(
              child: CardioZoneFields(
                initial: const CardioTargetZone(lowBpm: 115, highBpm: 130),
                zones: zones,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
    }

    /// Fläche und Kante der Taste eines Chips.
    ({BoxDecoration fill, BoxDecoration edge}) faceOf(
      WidgetTester tester,
      int number,
    ) {
      final chip = find.byKey(ValueKey('cardio-zone-chip-$number'));
      final decorations = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: chip, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .toList();
      return (
        fill: decorations.firstWhere((d) => d.color != null),
        edge: decorations.firstWhere((d) => d.border != null),
      );
    }

    // R5 D.7: Auswahl heißt Fläche + Rahmen, nicht mehr Umkehrung.
    for (final (world, brightness) in [
      (GainerColorWorlds.signal, Brightness.light),
      (GainerColorWorlds.signal, Brightness.dark),
      (GainerColorWorlds.mitternacht, Brightness.dark),
    ]) {
      testWidgets('gewählt mit Auswahlfläche, Rahmen und Häkchen '
          '(${world.name} ${brightness.name})', (tester) async {
        await pumpChips(tester, brightness, world: world);
        final colors = GainerDesign.colorsOf(
          tester.element(find.byKey(const ValueKey('cardio-zone-chip-2'))),
        );
        final chosen = faceOf(tester, 2);
        final free = faceOf(tester, 1);
        expect(chosen.fill.color, colors.selectionFill);
        final frame = chosen.edge.border! as Border;
        expect(frame.top.color, colors.selectionFrame);
        expect(frame.top.width, GainerSelection.frameWidth);
        expect(free.fill.color, colors.surface);
        // Frei mit 1-px-Kante, Radius des Chips statt einer Pille.
        expect((free.edge.border! as Border).top.color, colors.edge);
        expect((free.edge.border! as Border).top.width, 1);
        expect(free.fill.borderRadius, BorderRadius.circular(GainerRadii.chip));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('cardio-zone-chip-2')),
            matching: find.byKey(const ValueKey('cardio-zone-chip-check')),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('cardio-zone-chip-check')),
          findsOneWidget,
        );
        final check = tester.widget<Icon>(
          find.byKey(const ValueKey('cardio-zone-chip-check')),
        );
        expect(check.color, colors.primaryText);
        final label = tester.widget<Text>(find.text('Zone 2'));
        expect(label.style!.color, colors.primaryText);
        expect(label.style!.fontWeight, FontWeight.w600);
        expect(
          tester.widget<Text>(find.text('115–130')).style!.color,
          colors.secondaryText,
        );
        if (world == GainerColorWorlds.mitternacht) {
          expect(colors.selectionFrame, const Color(0xFF3DF2A0));
        }
        // Keine Signalfläche: Auswahl ist keine Aktion.
        expect(find.byType(GainerSignalSurface), findsNothing);
      });
    }

    testWidgets('VoiceOver: ausgewählt in einer exklusiven Gruppe', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpChips(tester, Brightness.light);
      final node = tester.getSemantics(
        find.byKey(const ValueKey('cardio-zone-chip-2')),
      );
      expect(node.label, 'Zone 2, 115 bis 130 bpm');
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      semantics.dispose();
    });

    test('Inhalt auf der Auswahl bleibt lesbar, der Rahmen hält 3:1', () {
      for (final (world, palette) in allPaletteCases()) {
        final colors = palette.colors;
        final hc = palette.highContrast;
        final reason = '${world.id} $palette';
        expect(
          contrastRatio(colors.primaryText, colors.selectionFill),
          greaterThanOrEqualTo(7),
          reason: reason,
        );
        expect(
          contrastRatio(colors.secondaryText, colors.selectionFill),
          greaterThanOrEqualTo(hc ? 7 : 4.5),
          reason: reason,
        );
        for (final under in [colors.selectionFill, colors.surface]) {
          expect(
            contrastRatio(colors.selectionFrame, under),
            greaterThanOrEqualTo(3),
            reason: reason,
          );
        }
        // Bereich unter der Zone auf dem freien Chip.
        expect(
          contrastRatio(colors.secondaryText, colors.surface),
          greaterThanOrEqualTo(hc ? 7 : 4.5),
          reason: reason,
        );
        // Kante des freien Chips: dekorativ, der Text trägt die Grenze.
        expect(colors.edge, isNot(colors.surface), reason: reason);
      }
    });
  });

  group('Diagrammlinien (Spec 3.4)', () {
    const width = 200.0;
    const height = 100.0;

    Future<Pixels> paintSeries(WidgetTester tester, ChartSeries series) async {
      final colors = GainerColors.light;
      await tester.pumpWidget(
        trainingTestApp(
          home: Center(
            child: RepaintBoundary(
              child: ColoredBox(
                color: colors.surface,
                child: SizedBox(
                  key: const ValueKey('chart'),
                  width: width,
                  child: CardioLineChart(
                    height: height,
                    series: [series],
                    gridColor: colors.surface,
                    labelStyle: GainerTypography.caption,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return pixelsOf(tester, find.byKey(const ValueKey('chart')));
    }

    /// Mitte der Zeichenfläche: links 6, rechts 6, oben und unten 8 pt.
    double xAt(double x) => 6 + (width - 12) * x;

    testWidgets('2 pt Linie, letzter Punkt als 6 × 6-Quadrat', (tester) async {
      final line = GainerColors.light.primaryText;
      final pixels = await paintSeries(
        tester,
        ChartSeries(
          points: const [ChartPoint(0, 5), ChartPoint(1, 5)],
          color: line,
        ),
      );
      const y = height / 2;
      // Die Linie ist 2 pt dick: 2,5 pt neben der Mitte ist Fläche.
      expect(pixels.at(xAt(0.5), y), line);
      expect(pixels.at(xAt(0.5), y + 2.5), GainerColors.light.surface);
      // Am letzten Punkt reicht das Quadrat 3 pt nach oben und unten.
      expect(pixels.at(xAt(1) - 2.5, y + 2.5), line);
      expect(pixels.at(xAt(1) - 2.5, y - 2.5), line);
      // Am ersten Punkt sitzt kein Quadrat mehr (früher Kreise an jedem).
      expect(pixels.at(xAt(0) + 2.5, y + 2.5), GainerColors.light.surface);
      expect(CardioLinePainter.strokeWidth, 2);
      expect(CardioLinePainter.lastPointSide, 6);
    });

    testWidgets('zweite Reihe gestrichelt: Striche mit Lücken', (tester) async {
      final info = GainerStatusColors.info(Brightness.light);
      final pixels = await paintSeries(
        tester,
        ChartSeries(
          points: const [ChartPoint(0, 5), ChartPoint(1, 5)],
          color: info,
          dashed: true,
        ),
      );
      const y = height / 2;
      var ink = 0;
      var gaps = 0;
      // Abseits des Quadrats am Ende.
      for (var x = xAt(0) + 0.5; x < xAt(1) - 6; x += 0.5) {
        if (pixels.at(x, y) == info) {
          ink++;
        } else if (pixels.at(x, y) == GainerColors.light.surface) {
          gaps++;
        }
      }
      expect(ink, greaterThan(0));
      expect(gaps, greaterThan(ink ~/ 3));
    });

    testWidgets('einzelner Punkt zwischen Lücken bleibt sichtbar', (
      tester,
    ) async {
      final line = GainerColors.light.primaryText;
      final pixels = await paintSeries(
        tester,
        ChartSeries(
          points: const [
            ChartPoint(0, 5),
            ChartPoint(0.5, 5),
            ChartPoint(1, 5),
          ],
          color: line,
          maxGap: 0.2,
        ),
      );
      const y = height / 2;
      expect(pixels.at(xAt(0), y), line);
      expect(pixels.at(xAt(0.5), y), line);
      // Zwischen den Punkten ist die Linie offen.
      expect(pixels.at(xAt(0.25), y), GainerColors.light.surface);
    });

    test('gestrichelt ist abwärtskompatibel aus', () {
      final series = ChartSeries(
        points: const [],
        color: GainerColors.light.primaryText,
      );
      expect(series.dashed, isFalse);
    });
  });
}
