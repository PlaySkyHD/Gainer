import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_template_repository.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_settings_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_template_screens.dart';

import '../../support/cardio_templates.dart';
import '../../support/legacy_preferences.dart';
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

  Future<void> writePrefs(WidgetTester tester, CardioPreferenceValues v) async {
    await tester.runAsync(
      () => seedCardioPreferences(harness.repository.preferences, v),
    );
  }

  Future<CardioPreferenceValues> stored(WidgetTester tester) async =>
      (await tester.runAsync(harness.repository.preferences.read))!;

  Future<List<CardioTemplate>> ownTemplates(WidgetTester tester) async =>
      (await tester.runAsync(harness.repository.preferences.templates.load))!;

  Future<void> seedTemplates(
    WidgetTester tester,
    List<CardioTemplate> templates,
  ) async {
    await tester.runAsync(
      () => seedCardioTemplates(harness.repository.preferences, templates),
    );
  }

  Future<void> openFrom(
    WidgetTester tester,
    void Function(BuildContext context) open, {
    double height = 844,
  }) async {
    phoneSize(tester, height: height);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => open(context),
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

  GainerPillButton button(WidgetTester tester, String key) =>
      tester.widget<GainerPillButton>(find.byKey(ValueKey(key)));

  group('Start-Sheet', () {
    Future<void> openSheet(WidgetTester tester) => openFrom(
      tester,
      (context) => showCardioStartSheet(context, harness.feature),
    );

    Future<void> pickTemplate(WidgetTester tester, String name) async {
      await tester.tap(find.byKey(const ValueKey('cardio-start-template')));
      await pumpUi(tester);
      await tester.tap(find.text(name));
      await pumpUi(tester);
    }

    testWidgets('Vorlage ersetzt den Zielbereich durch die Phasenliste', (
      tester,
    ) async {
      await writePrefs(tester, const CardioPreferenceValues(maxHeartRate: 190));
      await openSheet(tester);
      expect(find.text('Freie Einheit'), findsOneWidget);
      expect(find.byKey(const ValueKey('cardio-zone-low')), findsOneWidget);

      await pickTemplate(tester, '4×4 (Norwegisch)');

      expect(find.byKey(const ValueKey('cardio-zone-low')), findsNothing);
      expect(find.text('Aufwärmen 10:00 · Zone 2 · 114–133'), findsOneWidget);
      expect(find.text('Belastung 4:00 · Zone 4 · 152–171'), findsNWidgets(4));
      expect(find.text('Ausfahren 5:00 · Zone 1 · 95–114'), findsOneWidget);
      expect(find.textContaining('9 Phasen · 40 min'), findsOneWidget);
      expect(button(tester, 'cardio-start').onPressed, isNotNull);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(const ValueKey('cardio-start')));
      await tester.tap(find.byKey(const ValueKey('cardio-start')));
      await pumpUi(tester);
      expect(harness.controller.active!.templateName, '4×4 (Norwegisch)');
      expect(harness.platform.started.single.phases, hasLength(9));
    });

    testWidgets(
      'Zonenvorlage ohne Zonen sperrt Starten und erklärt den Grund',
      (tester) async {
        await openSheet(tester);
        await pickTemplate(tester, 'Zone 2 – 30 min');

        expect(button(tester, 'cardio-start').onPressed, isNull);
        expect(find.text('Zonen fehlen'), findsOneWidget);
        expect(
          find.textContaining('Trage unter „Persönliche Daten“'),
          findsOneWidget,
        );
        // Zurück zur freien Einheit: Starten geht wieder.
        await pickTemplate(tester, 'Freie Einheit');
        expect(button(tester, 'cardio-start').onPressed, isNotNull);
        expect(find.byKey(const ValueKey('cardio-zone-low')), findsOneWidget);
      },
    );

    testWidgets('merkt die zuletzt genutzte Vorlage', (tester) async {
      await writePrefs(
        tester,
        const CardioPreferenceValues(
          maxHeartRate: 190,
          lastTemplateId: CardioTemplate.zone2Id,
        ),
      );
      await openSheet(tester);
      expect(find.text('Zone 2 – 30 min'), findsOneWidget);
      expect(find.text('Zone 2 30:00 · Zone 2 · 114–133'), findsOneWidget);
    });
  });

  group('Live-Ansicht', () {
    Future<void> startTemplate(
      WidgetTester tester, {
      Duration after = Duration.zero,
    }) async {
      await tester.runAsync(() async {
        await seedCardioPreferences(
          harness.repository.preferences,
          const CardioPreferenceValues(maxHeartRate: 190),
        );
        await harness.controller.start(template: CardioTemplate.norwegian);
        harness.now = t0.add(after);
        harness.platform
          ..latestBpm = 120
          ..latestAt = harness.now;
        await harness.controller.poll();
      });
    }

    Future<void> openLive(WidgetTester tester) =>
        openFrom(tester, (context) => openCardioLive(context, harness.feature));

    testWidgets('Zielbereich lässt sich bei einer Vorlage nicht ändern', (
      tester,
    ) async {
      await startTemplate(tester);
      await openLive(tester);
      await tester.tap(find.byKey(const ValueKey('cardio-live-zone')));
      await pumpUi(tester);
      expect(find.text('Zielbereich ändern'), findsNothing);
    });

    testWidgets('nach der letzten Phase läuft die Einheit ohne Ziel weiter', (
      tester,
    ) async {
      await startTemplate(tester, after: const Duration(minutes: 60));
      await openLive(tester);

      expect(find.byKey(const ValueKey('cardio-phase-finished')), findsOne);
      expect(
        find.text('Vorlage beendet – du kannst beenden oder weitermachen.'),
        findsOneWidget,
      );
      expect(find.text('Kein Zielbereich'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cardio-phase-countdown')),
        findsNothing,
      );
    });
  });

  group('Editor', () {
    testWidgets('Sichern ist erst mit Name und gültiger Phase aktiv', (
      tester,
    ) async {
      CardioTemplate? result;
      await openFrom(tester, (context) async {
        result = await showCardioTemplateEditor(context);
      });

      expect(find.text('Neue Vorlage'), findsOneWidget);
      expect(button(tester, 'cardio-template-save').onPressed, isNull);
      // Kein roter Pflichthinweis, bevor der Name bearbeitet wurde.
      expect(find.text('Der Name fehlt.'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        'I',
      );
      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        '',
      );
      await tester.pump();
      expect(find.text('Der Name fehlt.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        'Intervalle',
      );
      await tester.pump();
      expect(button(tester, 'cardio-template-save').onPressed, isNotNull);
      expect(find.byKey(const ValueKey('cardio-template-error')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('cardio-template-save')));
      await pumpUi(tester);
      expect(result!.name, 'Intervalle');
      expect(result!.phases, hasLength(1));
      expect(result!.validate(), isNull);
    });

    testWidgets('Phase hinzufügen, ändern und Bereichsfehler', (tester) async {
      CardioTemplate? result;
      await openFrom(tester, (context) async {
        result = await showCardioTemplateEditor(
          context,
          template: CardioTemplate.zone2.copyWith(id: 'x', name: 'Kopie'),
        );
      }, height: 1200);

      // Zurück verwirft die neue Phase, ohne das Sheet zu schließen.
      await tester.tap(find.byKey(const ValueKey('cardio-template-add-phase')));
      await pumpUi(tester);
      await tester.tap(find.bySemanticsLabel('Zurück'));
      await pumpUi(tester);
      await pumpUi(tester);
      expect(find.text('Neue Phase'), findsNothing);
      expect(find.text('Kopie'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('cardio-template-add-phase')));
      await pumpUi(tester);
      expect(find.text('Neue Phase'), findsOneWidget);
      // Die Phase ist eine Seite im selben Sheet, kein zweites Sheet.
      expect(find.byType(GainerSheetFrame), findsOneWidget);

      // bpm-Ziel mit ungültigem Bereich.
      await tester.tap(find.text('bpm'));
      await pumpUi(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cardio-phase-low')),
        '150',
      );
      await tester.enterText(
        find.byKey(const ValueKey('cardio-phase-high')),
        '140',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('cardio-phase-error')), findsOneWidget);
      expect(button(tester, 'cardio-phase-save').onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-phase-high')),
        '160',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('cardio-phase-error')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('cardio-phase-save')));
      // Die Phase gleitet als Seite im selben Sheet zurück zur Vorlage.
      await pumpUi(tester);
      await pumpUi(tester);

      expect(find.text('Neue Phase'), findsNothing);
      expect(find.text('Erholung'), findsOneWidget);
      expect(find.text('5:00 · 150–160 bpm'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cardio-template-save')));
      await pumpUi(tester);
      expect(result!.phases, hasLength(2));
      expect(result!.phases.last.target, const CardioBpmTarget(150, 160));
    });

    // Zwei schnelle Tipps öffnen die Phase nur einmal: Der innere Navigator
    // schluckt weitere Zeiger im selben Frame, danach deckt die neue Route ab.
    // Beide Ziele öffnen über denselben Weg; je Fall ein Ziel.
    for (final (label, key, gap) in [
      ('Phase', 'cardio-template-phase-0', Duration.zero),
      (
        'Phase hinzufügen',
        'cardio-template-add-phase',
        const Duration(milliseconds: 30),
      ),
    ]) {
      testWidgets('Doppeltipp auf „$label“ (${gap.inMilliseconds} ms) '
          'öffnet eine Seite', (tester) async {
        await openFrom(
          tester,
          (context) => showCardioTemplateEditor(
            context,
            template: CardioTemplate.zone2.copyWith(id: 'x', name: 'Kopie'),
          ),
          height: 1200,
        );
        final editors = find.byType(CardioPhaseEditor, skipOffstage: false);
        final target = find.byKey(ValueKey(key));

        await tester.tap(target);
        if (gap > Duration.zero) await tester.pump(gap);
        await tester.tap(target, warnIfMissed: false);
        await pumpUi(tester);
        expect(editors, findsOneWidget);

        // Ein Zurück führt direkt zur Vorlage.
        await tester.tap(find.bySemanticsLabel('Zurück'));
        await pumpUi(tester);
        await pumpUi(tester);
        expect(editors, findsNothing);
        expect(find.text('Kopie'), findsOneWidget);
      });
    }

    testWidgets('mehr als 30 Phasen sind nicht möglich', (tester) async {
      final template = CardioTemplate(
        id: 'x',
        name: 'Viele',
        phases: [
          for (var i = 0; i < 30; i++)
            CardioTemplatePhase(name: 'P$i', durationSeconds: 60),
        ],
      );
      await openFrom(
        tester,
        (context) => showCardioTemplateEditor(context, template: template),
        height: 3000,
      );
      // Zeilenaktion mit Aktionssymbol, am Limit gesperrt.
      expect(
        tester
            .widget<GainerTextAction>(
              find.byKey(const ValueKey('cardio-template-add-phase')),
            )
            .onPressed,
        isNull,
      );
      expect(find.textContaining('Mehr als 30 Phasen'), findsOneWidget);
    });
  });

  group('Vorlagenliste', () {
    Future<void> openList(WidgetTester tester) async {
      phoneSize(tester, height: 1200);
      await tester.pumpWidget(
        trainingTestApp(
          home: CardioTemplatesScreen(
            preferences: harness.repository.preferences,
          ),
        ),
      );
      await pumpUi(tester);
    }

    testWidgets(
      'zeigt mitgelieferte Vorlagen, Duplizieren legt eine Kopie an',
      (tester) async {
        await openList(tester);
        expect(find.text('Zone 2 – 30 min'), findsOneWidget);
        expect(find.text('4×4 (Norwegisch)'), findsOneWidget);
        expect(find.text('9 Phasen · 40 min'), findsOneWidget);
        expect(find.textContaining('Noch keine eigenen'), findsOneWidget);

        await tester.longPress(find.text('4×4 (Norwegisch)'));
        await pumpUi(tester);
        expect(find.text('Löschen'), findsNothing);
        expect(find.text('Bearbeiten'), findsNothing);
        await tester.tap(find.text('Duplizieren'));
        await pumpUi(tester);

        final own = await ownTemplates(tester);
        expect(own, hasLength(1));
        expect(own.single.name, '4×4 (Norwegisch) Kopie');
        expect(own.single.builtIn, isFalse);
        expect(own.single.phases, hasLength(9));
        expect(find.text('4×4 (Norwegisch) Kopie'), findsOneWidget);
        // Die Bestätigung nennt die neue Kopie.
        expect(find.text('„4×4 (Norwegisch) Kopie“ angelegt'), findsOneWidget);
      },
    );

    testWidgets('Wischen löscht eine eigene Vorlage nach Bestätigung', (
      tester,
    ) async {
      final custom = CardioTemplate.zone2.copyWith(
        id: templateUuid(1),
        name: 'Meine Vorlage',
      );
      await seedTemplates(tester, [custom]);
      await openList(tester);
      expect(find.text('Meine Vorlage'), findsOneWidget);

      await tester.drag(find.text('Meine Vorlage'), const Offset(-500, 0));
      await pumpUi(tester);
      await tester.tap(inDialog('Löschen'));
      await pumpUi(tester);

      expect(find.text('Meine Vorlage'), findsNothing);
      expect(await ownTemplates(tester), isEmpty);
    });

    testWidgets('lädt beim Öffnen und nach jedem Sync neu', (tester) async {
      // Ein anderer Zugang zum selben Konto, wie ein gezogener Stand.
      final elsewhere = CardioPreferences(store: harness.store).templates;
      await seedTemplates(tester, const []);
      await tester.runAsync(
        () => elsewhere.save(
          CardioTemplate.zone2.copyWith(id: templateUuid(1), name: 'Gezogen'),
        ),
      );
      await openList(tester);
      expect(find.text('Gezogen'), findsOneWidget);

      await tester.runAsync(
        () => elsewhere.save(
          CardioTemplate.zone2.copyWith(id: templateUuid(2), name: 'Später'),
        ),
      );
      await tester.runAsync(
        () => harness.repository.preferences.templates.onSyncFinished(
          pullCompleted: false,
        ),
      );
      await pumpUi(tester);
      expect(find.text('Später'), findsOneWidget);
    });

    testWidgets('mitgelieferte Vorlagen lassen sich nicht wegwischen', (
      tester,
    ) async {
      await openList(tester);
      await tester.drag(find.text('Zone 2 – 30 min'), const Offset(-500, 0));
      await pumpUi(tester);
      expect(find.text('Zone 2 – 30 min'), findsOneWidget);
    });

    testWidgets('Tippen bearbeitet, + legt neu an', (tester) async {
      final custom = CardioTemplate.zone2.copyWith(
        id: templateUuid(1),
        name: 'Meine Vorlage',
      );
      await seedTemplates(tester, [custom]);
      await openList(tester);

      await tester.tap(find.text('Meine Vorlage'));
      await pumpUi(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        'Umbenannt',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cardio-template-save')));
      await pumpUi(tester);
      var own = await ownTemplates(tester);
      expect(own.single.name, 'Umbenannt');
      expect(own.single.id, templateUuid(1));

      await tester.tap(find.bySemanticsLabel('Neue Vorlage'));
      await pumpUi(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        'Neu',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cardio-template-save')));
      await pumpUi(tester);
      own = await ownTemplates(tester);
      expect(own.map((t) => t.name), ['Umbenannt', 'Neu']);
      // Neue Vorlagen tragen eine UUID wie jede synchronisierte Ressource.
      expect(own.last.id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4')));
    });

    testWidgets('Limit beim Sichern erreicht: Hinweis, Editor bleibt offen; '
        'danach sind Neu und Duplizieren gesperrt', (tester) async {
      final almost = [
        for (var i = 0; i < CardioTemplateRepository.maxTemplates - 1; i++)
          CardioTemplate.zone2.copyWith(
            id: templateUuid(i),
            name: 'Vorlage $i',
          ),
      ];
      await seedTemplates(tester, almost);
      await openList(tester);
      await tester.tap(find.bySemanticsLabel('Neue Vorlage'));
      await pumpUi(tester);

      // Während der Editor offen ist, kommt die 50. Vorlage hinzu (etwa per
      // Sync).
      // Über einen anderen Zugang zum Konto, wie ein gezogener Stand.
      await tester.runAsync(
        () => CardioPreferences(store: harness.store).templates.save(
          CardioTemplate.zone2.copyWith(id: templateUuid(99), name: 'Letzte'),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('cardio-template-name')),
        'Neu',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cardio-template-save')));
      await pumpUi(tester);

      expect(
        find.byKey(const ValueKey('cardio-template-save')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<GainerErrorText>(
              find.byKey(const ValueKey('cardio-template-error')),
            )
            .message,
        contains('Höchstens 50 eigene'),
      );
      final own = await ownTemplates(tester);
      expect(own, hasLength(CardioTemplateRepository.maxTemplates));
      expect(own.map((t) => t.name), isNot(contains('Neu')));

      // Am Limit erklärt die Liste den Grund; Neu und Duplizieren legen
      // nichts mehr an.
      await tester.tap(find.bySemanticsLabel('Schließen'));
      await pumpUi(tester);
      final add = tester.widget<GainerToolbarButton>(
        find.byKey(const ValueKey('cardio-template-add')),
      );
      expect(add.onPressed, isNull);
      await scrollIntoView(tester, find.textContaining('Höchstens 50 eigene'));
      expect(find.textContaining('Höchstens 50 eigene'), findsOneWidget);

      await scrollIntoView(tester, find.text('4×4 (Norwegisch)'));
      await tester.longPress(find.text('4×4 (Norwegisch)'));
      await pumpUi(tester);
      await tester.tap(find.text('Duplizieren'));
      await pumpUi(tester);
      expect(
        await ownTemplates(tester),
        hasLength(CardioTemplateRepository.maxTemplates),
      );
    });
  });

  group('Einstellungen', () {
    Future<void> openSettings(WidgetTester tester) async {
      phoneSize(tester, height: 2400);
      await tester.pumpWidget(
        trainingTestApp(
          home: CardioSettingsScreen(
            preferences: harness.repository.preferences,
          ),
        ),
      );
      await pumpUi(tester);
    }

    testWidgets('Schalter speichern, Intervall nur mit Sprachansagen, '
        'Vorlagen-Zeile öffnet die Liste', (tester) async {
      await openSettings(tester);

      GainerSwitch toggle(String key) =>
          tester.widget<GainerSwitch>(find.byKey(ValueKey(key)));
      bool intervalLocked() => tester
          .widget<IgnorePointer>(
            find.byKey(const ValueKey('cardio-settings-voice-interval')),
          )
          .ignoring;
      expect(toggle('cardio-settings-offer').value, isTrue);
      expect(toggle('cardio-settings-voice').value, isFalse);
      expect(intervalLocked(), isTrue);

      await tester.tap(find.byKey(const ValueKey('cardio-settings-offer')));
      await pumpUi(tester);
      expect((await stored(tester)).offerAfterStrength, isFalse);

      await tester.tap(find.byKey(const ValueKey('cardio-settings-voice')));
      await pumpUi(tester);
      expect((await stored(tester)).voiceEnabled, isTrue);
      expect(intervalLocked(), isFalse);

      Finder inInterval(String label) => find.descendant(
        of: find.byKey(const ValueKey('cardio-settings-voice-interval')),
        matching: find.text(label),
      );
      await tester.tap(inInterval('5'));
      await pumpUi(tester);
      expect((await stored(tester)).voiceIntervalMinutes, 5);

      await tester.tap(inInterval('Aus'));
      await pumpUi(tester);
      expect((await stored(tester)).voiceIntervalMinutes, 0);

      await tester.tap(find.byKey(const ValueKey('cardio-settings-templates')));
      await pumpUi(tester);
      expect(findKennung('Mitgeliefert'), findsOneWidget);
      expect(find.text('4×4 (Norwegisch)'), findsOneWidget);
    });
  });
}
