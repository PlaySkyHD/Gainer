import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_running_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
  });

  tearDown(() async => harness.dispose());

  /// Startet eine Einheit mit Zielbereich 125–140 und liest den Puls [bpm].
  Future<void> startRunning(
    WidgetTester tester, {
    int? bpm,
    Duration after = const Duration(seconds: 90),
  }) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      );
      harness.now = t0.add(after);
      harness.platform.latestBpm = bpm;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
  }

  Future<void> openLive(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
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

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('laufende Werte passen bei 320 pt und Textgröße $scale', (
      tester,
    ) async {
      await startRunning(tester, bpm: 130);
      await openLive(tester, textScale: scale);
      tester.view.physicalSize = const Size(320, 844);
      await pumpUi(tester);

      final stats = find.byKey(const ValueKey('cardio-live-stats'));
      await scrollIntoView(tester, stats);
      for (final label in ['Dauer', 'Ø-Puls', 'Max-Puls']) {
        expect(
          find.descendant(of: stats, matching: findKennung(label)),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  String stateLabel(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('cardio-live-state')))
      .data!;

  Color? stateColor(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('cardio-live-state')))
      .style
      ?.color;

  testWidgets('im Zielbereich: Puls, grüner Status, Kennzahlen', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130);
    await openLive(tester);

    expect(find.text('Rad-Ergometer'), findsWidgets);
    expect(find.text('130'), findsOneWidget);
    expect(stateLabel(tester), 'Im Zielbereich');
    expect(stateColor(tester), GainerStatusColors.success(Brightness.light));
    expect(find.text('Ziel'), findsOneWidget);
    expect(find.text('125–140 bpm'), findsOneWidget);
    // Laufende Dauer als Uhr ohne Einheit, wie der Pausentimer.
    expect(find.text('1:30'), findsOneWidget);
    expect(find.text('Polar H10'), findsOneWidget);
    expect(find.text('Verbunden · Akku 80\u00A0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zu hoch ist rot, zu niedrig blau', (tester) async {
    await startRunning(tester, bpm: 150);
    await openLive(tester);
    expect(stateLabel(tester), 'Zu hoch');
    expect(stateColor(tester), GainerColors.light.destructive);

    harness.platform.latestBpm = 100;
    harness.platform.latestAt = harness.now;
    await tester.runAsync(harness.controller.poll);
    await tester.pump();
    expect(stateLabel(tester), 'Zu niedrig');
    expect(find.text('100'), findsOneWidget);
    expect(stateColor(tester), GainerStatusColors.info(Brightness.light));
  });

  group('Zonenbalken (R5 E #10)', () {
    Finder bar() => find.byType(CardioZoneBar);

    testWidgets('steht unter dem Puls und über dem Status', (tester) async {
      await startRunning(tester, bpm: 150);
      await openLive(tester);

      final widget = tester.widget<CardioZoneBar>(bar());
      expect(widget.zone, const CardioTargetZone(lowBpm: 125, highBpm: 140));
      expect(widget.bpm, 150);
      final bpm = tester.getRect(find.byKey(const ValueKey('cardio-live-bpm')));
      final state = tester.getRect(
        find.byKey(const ValueKey('cardio-live-state')),
      );
      final rect = tester.getRect(bar());
      expect(rect.top, greaterThanOrEqualTo(bpm.bottom));
      expect(state.top, greaterThanOrEqualTo(rect.bottom));
      // So breit wie das Panel innen, mittig.
      final card = tester.getRect(
        find.byKey(const ValueKey('cardio-live-panel')),
      );
      expect(rect.width, greaterThan(card.width * 0.8));
      expect(rect.left - card.left, closeTo(card.right - rect.right, 0.5));
      expect(
        tester.widget<Text>(find.byKey(CardioZoneBar.lowLabelKey)).data,
        '125',
      );
      expect(
        tester.widget<Text>(find.byKey(CardioZoneBar.highLabelKey)).data,
        '140',
      );
    });

    testWidgets('ohne Puls Band ohne Zeiger', (tester) async {
      await startRunning(tester);
      await openLive(tester);

      expect(tester.widget<CardioZoneBar>(bar()).bpm, isNull);
    });

    testWidgets('ohne Zielbereich kein Balken', (tester) async {
      await tester.runAsync(() async {
        await harness.controller.start();
        harness.now = t0.add(const Duration(seconds: 90));
        harness.platform.latestBpm = 130;
        harness.platform.latestAt = harness.now;
        await harness.controller.poll();
      });
      await openLive(tester);

      expect(find.text('Kein Zielbereich'), findsOneWidget);
      expect(bar(), findsNothing);
    });

    testWidgets('Zielbereich ändern verschiebt das Band sofort', (
      tester,
    ) async {
      await startRunning(tester, bpm: 130);
      await openLive(tester);
      await tester.runAsync(
        () => harness.controller.updateZone(
          const CardioTargetZone(lowBpm: 140, highBpm: 160),
        ),
      );
      await tester.pump();

      expect(
        tester.widget<CardioZoneBar>(bar()).zone,
        const CardioTargetZone(lowBpm: 140, highBpm: 160),
      );
    });
  });

  // Council R4 N3/S6: Die Live-Ansicht war die am wenigsten lebendige. Das
  // Zielband steht in Signalfarbe; außerhalb der Zone tragen Pulszahl und
  // Panelkante die Warnfarbe, Symbol und Wort bleiben wie bisher.
  group('Live-Panel', () {
    Finder panel() => find.byKey(const ValueKey('cardio-live-panel'));

    Color? bpmColor(WidgetTester tester) => tester
        .widget<GainerReadout>(find.byKey(const ValueKey('cardio-live-bpm')))
        .color;

    Border edge(WidgetTester tester) {
      final container = tester.widget<Container>(panel());
      final decoration = container.foregroundDecoration! as BoxDecoration;
      return decoration.border! as Border;
    }

    testWidgets('im Zielbereich: Zahl in Textfarbe, ruhige Kante', (
      tester,
    ) async {
      await startRunning(tester, bpm: 130);
      await openLive(tester);
      final colors = GainerDesign.colorsOf(tester.element(panel()));

      expect(bpmColor(tester), isNull);
      expect(edge(tester).top.color, colors.edge);
      expect(edge(tester).top.width, 1);
      expect(
        find.descendant(of: panel(), matching: find.byType(CardioZoneBar)),
        findsOneWidget,
      );
    });

    for (final (bpm, word, symbol) in [
      (150, 'Zu hoch', CupertinoIcons.arrow_up),
      (100, 'Zu niedrig', CupertinoIcons.arrow_down),
    ]) {
      testWidgets('$bpm bpm: Zahl und Kante in Warnfarbe, „$word“ mit '
          'Symbol wie bisher', (tester) async {
        await startRunning(tester, bpm: bpm);
        await openLive(tester);
        final colors = GainerDesign.colorsOf(tester.element(panel()));

        expect(bpmColor(tester), colors.warning);
        expect(edge(tester).top.color, colors.warning);
        expect(edge(tester).top.width, 2);
        expect(stateLabel(tester), word);
        expect(
          find.descendant(of: panel(), matching: find.byIcon(symbol)),
          findsOneWidget,
        );
        // Die Kante liegt innen: Das Panel wird nicht größer.
        expect(
          tester.widget<Container>(panel()).foregroundDecoration,
          isA<BoxDecoration>(),
        );
      });
    }

    testWidgets('ohne Puls keine Warnfarbe', (tester) async {
      await startRunning(tester);
      await openLive(tester);
      final colors = GainerDesign.colorsOf(tester.element(panel()));

      expect(bpmColor(tester), isNull);
      expect(edge(tester).top.color, colors.edge);
    });

    testWidgets('der Kopf „PULS“ ist der Kicker der Jetzt-Karte', (
      tester,
    ) async {
      await startRunning(tester, bpm: 130);
      await openLive(tester);

      final kennung = tester.widget<GainerKennung>(
        find.descendant(of: panel(), matching: find.byType(GainerKennung)),
      );
      expect(kennung.text, 'Puls');
      expect(kennung.kicker, isTrue);
    });
  });

  testWidgets('ohne Signal steht ein Strich und „Kein Signal“', (tester) async {
    await startRunning(tester);
    await openLive(tester);

    expect(find.text('–'), findsWidgets);
    expect(stateLabel(tester), 'Kein Signal');
    expect(stateColor(tester), GainerColors.light.secondaryText);
  });

  testWidgets('ohne Gurt steht „Kein Gurt“ und der Hinweis', (tester) async {
    harness.platform
      ..hasSensor = false
      ..connection = HeartRateConnectionState.idle;
    await startRunning(tester);
    await openLive(tester);

    expect(stateLabel(tester), 'Kein Gurt');
    expect(find.text('Kein Gurt'), findsWidgets);
    expect(find.text('Es wird kein Puls erfasst.'), findsOneWidget);
  });

  testWidgets('die Dauer läuft jede Sekunde weiter', (tester) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 10));
    await openLive(tester);
    expect(find.text('0:10'), findsOneWidget);

    harness.now = t0.add(const Duration(seconds: 12));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:12'), findsOneWidget);
  });

  testWidgets('Zielbereich ändern gilt sofort', (tester) async {
    await startRunning(tester, bpm: 130);
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-live-zone')));
    await pumpUi(tester);
    expect(find.text('Zielbereich ändern'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-zone-high')),
      '150',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cardio-zone-save')));
    await pumpUi(tester);

    expect(harness.controller.active!.targetZone!.highBpm, 150);
    expect(find.text('125–150 bpm'), findsOneWidget);
    expect(harness.platform.updated.single.zoneHighBpm, 150);
  });

  testWidgets('unter 60 s fragt Beenden nach Verwerfen oder Speichern', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 40));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    expect(find.text('Sehr kurze Einheit'), findsOneWidget);
    expect(inDialog('Speichern'), findsOneWidget);
    expect(inDialog('Verwerfen'), findsOneWidget);
    expect(inDialog('Abbrechen'), findsOneWidget);

    await tester.tap(inDialog('Abbrechen'));
    await pumpUi(tester);
    expect(harness.controller.isRunning, isTrue);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await pumpUi(tester);
    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
  });

  testWidgets('kurze Einheit lässt sich speichern und öffnet das Detail', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 40));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Speichern'));
    await pumpUi(tester);

    expect(find.byType(CardioDetailScreen), findsOneWidget);
    final saved = await tester.runAsync(harness.repository.readSessions);
    expect(saved, hasLength(1));
  });

  testWidgets('ab 60 s bestätigt Beenden und öffnet das Detail', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    expect(find.text('Einheit beenden?'), findsOneWidget);
    expect(inDialog('Verwerfen'), findsOneWidget);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    expect(findKennung('Kennzahlen'), findsOneWidget);
  });

  testWidgets('ab 60 s verwirft erst eine zweite Bestätigung', (tester) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await openLive(tester);

    // Abbrechen in der Rückfrage lässt die Einheit laufen.
    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    expect(find.text('Einheit verwerfen?'), findsOneWidget);
    expect(find.text('Die Daten gehen verloren.'), findsOneWidget);
    await tester.tap(inDialog('Abbrechen'));
    await pumpUi(tester);
    expect(harness.controller.isRunning, isTrue);
    expect(find.byType(CardioLiveScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await pumpUi(tester);

    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
  });

  testWidgets('eine schon gespeicherte Einheit lässt sich beenden', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    // Ein früherer Versuch hat gespeichert, aber den Entwurf nicht gelöscht.
    await tester.runAsync(() async {
      final draft = harness.controller.active!;
      await harness.repository.saveFinished(
        CardioSession(
          sessionId: draft.sessionId,
          startedAtUtc: draft.startedAtUtc,
          endedAtUtc: harness.now,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          createdAtUtc: harness.now,
          updatedAtUtc: harness.now,
        ),
      );
    });
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(
      find.text('Die Einheit konnte nicht gespeichert werden.'),
      findsNothing,
    );
    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
  });

  testWidgets('eine inzwischen gelöschte Einheit erklärt und schließt', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await tester.runAsync(() async {
      final draft = harness.controller.active!;
      await saveSyncedThenDelete(
        harness.repository,
        CardioSession(
          sessionId: draft.sessionId,
          startedAtUtc: draft.startedAtUtc,
          endedAtUtc: harness.now,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          createdAtUtc: harness.now,
          updatedAtUtc: harness.now,
        ),
      );
    });
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(find.text('Einheit gelöscht'), findsOneWidget);
    expect(find.byType(CardioLiveScreen), findsOneWidget);
    await tester.tap(inDialog('OK'));
    await pumpUi(tester);
    await pumpUi(tester);

    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(find.byType(CardioDetailScreen), findsNothing);
    expect(harness.controller.isRunning, isFalse);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
  });

  testWidgets('Live-Aktivitäten aus: Hinweis mit Weg in die Einstellungen', (
    tester,
  ) async {
    var opened = 0;
    harness.controller.openSettings = () async => opened++;
    harness.platform.liveActivity = CardioLiveActivityState.disabled;
    await startRunning(tester, bpm: 130);
    await openLive(tester);

    expect(find.text('Live-Aktivitäten sind aus'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('cardio-live-activities-settings')),
    );
    await pumpUi(tester);
    expect(opened, 1);

    harness.platform.liveActivity = CardioLiveActivityState.running;
    await tester.runAsync(harness.controller.poll);
    await tester.pump();
    expect(find.text('Live-Aktivitäten sind aus'), findsNothing);
  });

  testWidgets('Live-Aktivitäten-Hinweis bei Textgröße 2 läuft nicht über', (
    tester,
  ) async {
    harness.controller.openSettings = () async {};
    harness.platform.liveActivity = CardioLiveActivityState.disabled;
    await startRunning(tester, bpm: 130);
    await openLive(tester, textScale: 2);

    expect(find.text('Einstellungen öffnen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Farbwelt (R5 D.4)', () {
    Future<void> openIn(
      WidgetTester tester,
      GainerColorWorld world, {
      Brightness brightness = Brightness.dark,
    }) async {
      await startRunning(tester, bpm: 130);
      phoneSize(tester);
      await tester.pumpWidget(
        cardioWorldApp(
          world: world,
          brightness: brightness,
          home: CardioLiveScreen(feature: harness.feature),
        ),
      );
      await pumpUi(tester);
    }

    GainerReadout readout(WidgetTester tester, String value) =>
        tester.widget<GainerReadout>(
          find.byWidgetPredicate((w) => w is GainerReadout && w.value == value),
        );

    GainerColors colorsOf(WidgetTester tester) => GainerDesign.colorsOf(
      tester.element(find.byKey(const ValueKey('cardio-live-bpm'))),
    );

    testWidgets('Mitternacht dunkel: die Laufzeit steht in Akzenttext, Puls '
        'und Mittelwerte in Textfarbe', (tester) async {
      await openIn(tester, GainerColorWorlds.mitternacht);
      final colors = colorsOf(tester);

      expect(colors.accentText, const Color(0xFF3DF2A0));
      expect(readout(tester, '1:30').color, colors.accentText);
      expect(readout(tester, '130').color, isNull);
      // Ø- und Max-Puls ohne Messreihe.
      final averages = tester.widgetList<GainerReadout>(
        find.byWidgetPredicate((w) => w is GainerReadout && w.value == '–'),
      );
      expect(averages, hasLength(2));
      expect(averages.map((r) => r.color), everyElement(isNull));
      expect(stateColor(tester), colors.primaryText);
    });

    testWidgets('Graphit dunkel: die Laufzeit steht in Limette, Puls in '
        'Textfarbe', (tester) async {
      await openIn(tester, GainerColorWorlds.signal);
      final colors = colorsOf(tester);

      expect(colors.accentText, const Color(0xFFCCF82F));
      expect(readout(tester, '1:30').color, colors.accentText);
      expect(readout(tester, '130').color, isNull);
    });

    testWidgets('Graphit hell: Akzenttext gleich Textfarbe, nichts ändert '
        'sich', (tester) async {
      await openIn(
        tester,
        GainerColorWorlds.signal,
        brightness: Brightness.light,
      );
      final colors = colorsOf(tester);

      expect(readout(tester, '1:30').color, colors.primaryText);
      expect(colors.accentText, colors.primaryText);
    });
  });

  group('Phasenkarte', () {
    const template = CardioTemplate(
      id: 'tpl-long',
      name: 'Schwellenintervalle lang',
      phases: [
        CardioTemplatePhase(
          name: 'Einrollen locker',
          durationSeconds: 600,
          target: CardioBpmTarget(110, 125),
        ),
        CardioTemplatePhase(
          name: 'Schwelle',
          durationSeconds: 600,
          target: CardioBpmTarget(150, 165),
        ),
      ],
    );

    // Die Karte stapelt Titel und Restzeit erst über 1,5.
    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale läuft nicht über', (tester) async {
        await tester.runAsync(() async {
          await harness.controller.start(template: template);
          harness.now = t0.add(const Duration(seconds: 90));
          await harness.controller.poll();
        });
        await openLive(tester, textScale: scale);

        expect(
          find.byKey(const ValueKey('cardio-phase-title')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('cardio-phase-countdown')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Erholung', () {
    final end = t0.add(const Duration(minutes: 5));

    /// Läuft 5 min mit Puls 152 und beendet die Einheit über die Oberfläche.
    Future<void> finishWithSignal(WidgetTester tester) async {
      await startRunning(tester, bpm: 152, after: const Duration(minutes: 5));
      await tester.runAsync(() async {
        harness.platform.samples.add(
          CardioSample(
            sequence: 1,
            atUtc: end.subtract(const Duration(seconds: 3)),
            bpm: 152,
          ),
        );
        await harness.controller.poll();
      });
      await openLive(tester);
      await tester.tap(find.byKey(const ValueKey('cardio-finish')));
      await pumpUi(tester);
      await tester.tap(inDialog('Beenden'));
      await pumpUi(tester);
    }

    testWidgets('nach dem Beenden zählt die Erholung 60 s herunter', (
      tester,
    ) async {
      await finishWithSignal(tester);

      expect(harness.controller.isRecovering, isTrue);
      expect(find.byType(CardioDetailScreen), findsNothing);
      expect(findKennung('Erholung'), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
      expect(find.text('152'), findsOneWidget);
      expect(find.text('Überspringen'), findsOneWidget);

      harness.now = end.add(const Duration(seconds: 18));
      harness.platform.latestBpm = 140;
      harness.platform.latestAt = harness.now;
      await tester.runAsync(harness.controller.poll);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:42'), findsOneWidget);
      expect(find.text('140'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Überspringen öffnet die Einheit ohne Erholungswerte', (
      tester,
    ) async {
      await finishWithSignal(tester);
      await tester.tap(find.byKey(const ValueKey('cardio-recovery-skip')));
      await pumpUi(tester);
      await pumpUi(tester);

      expect(harness.controller.isRecovering, isFalse);
      expect(find.byType(CardioDetailScreen), findsOneWidget);
      expect(find.text('Erholung'), findsNothing);
      final saved = await tester.runAsync(harness.repository.readSessions);
      expect(saved!.single.recoveryDropBpm, isNull);
    });

    testWidgets('nach 65 s öffnet sich die Einheit mit dem Pulsabfall', (
      tester,
    ) async {
      await finishWithSignal(tester);
      harness.platform.samples.add(
        CardioSample(
          sequence: 2,
          atUtc: end.add(const Duration(seconds: 58)),
          bpm: 124,
        ),
      );
      harness.now = end.add(const Duration(seconds: 66));
      await tester.runAsync(harness.controller.poll);
      await tester.pump(const Duration(seconds: 1));
      await pumpUi(tester);
      await pumpUi(tester);

      expect(find.byType(CardioDetailScreen), findsOneWidget);
      expect(find.text('Erholung'), findsOneWidget);
      expect(find.text('−28 bpm in 1 min'), findsOneWidget);
    });

    testWidgets('Textgröße 2 läuft nicht über', (tester) async {
      await startRunning(tester, bpm: 152, after: const Duration(minutes: 5));
      await tester.runAsync(() async {
        harness.platform.samples.add(
          CardioSample(
            sequence: 1,
            atUtc: end.subtract(const Duration(seconds: 3)),
            bpm: 152,
          ),
        );
        await harness.controller.poll();
        await harness.controller.finish();
      });
      await openLive(tester, textScale: 2);
      expect(find.text('Überspringen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('laufende Karte zeigt Zeit und Puls', (tester) async {
    await startRunning(tester, bpm: 131, after: const Duration(seconds: 754));
    phoneSize(tester);
    var opened = 0;
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: CardioRunningCard(
            session: harness.controller,
            onOpen: () => opened++,
          ),
        ),
      ),
    );

    expect(find.text('Cardio läuft · 12:34 · 131 bpm'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cardio-running-card')));
    expect(opened, 1);
  });

  testWidgets('Live-Ansicht bei Textgröße 2 läuft nicht über', (tester) async {
    await startRunning(tester, bpm: 188, after: const Duration(hours: 1));
    await openLive(tester, textScale: 2);

    expect(tester.takeException(), isNull);
  });
}
