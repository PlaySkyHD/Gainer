import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_template_repository.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_zones.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_heart_rate_chart.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_running_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_statistics_area.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_template_screens.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_fields.dart';

import '../../support/cardio_templates.dart';
import '../feedback_test_support.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Rückmeldung eigener Tippflächen im Cardio-Bereich: Druckzustand und
/// Button-Semantik über `GainerPressable`, Haptik, Fehler statt Stille.
void main() {
  late CardioHarness harness;

  setUp(() async {
    harness = await CardioHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  testWidgets('laufende Karte ist ein Button mit Label und 44 pt', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.runAsync(
      () => harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      ),
    );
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
    final card = find.byKey(const ValueKey('cardio-running-card'));
    expect(card, findsOneWidget);
    expect(tester.getSize(card).height, greaterThanOrEqualTo(44));
    final node = tester.getSemantics(card);
    expect(node.label, startsWith('Cardio läuft'));
    expect(node.flagsCollection.isButton, isTrue);
    await tester.tap(card);
    expect(opened, 1);
    semantics.dispose();
  });

  group('Zonenfelder', () {
    Future<void> pumpFields(
      WidgetTester tester, {
      List<CardioZone> zones = const [],
      VoidCallback? onOpenSettings,
    }) async {
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: CupertinoPageScaffold(
            child: SafeArea(
              child: CardioZoneFields(
                initial: const CardioTargetZone(lowBpm: 120, highBpm: 140),
                zones: zones,
                onOpenSettings: onOpenSettings,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('Zonen-Chip wählt mit Auswahl-Haptik und Semantik', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final semantics = tester.ensureSemantics();
      await pumpFields(
        tester,
        zones: const [
          CardioZone(number: 1, lowBpm: 100, highBpm: 115),
          CardioZone(number: 2, lowBpm: 115, highBpm: 130),
        ],
      );
      final chip = find.byKey(const ValueKey('cardio-zone-chip-2'));
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
      await tester.tap(chip);
      await tester.pump();
      expect(haptics, [hapticSelection]);
      final node = tester.getSemantics(chip);
      expect(node.label, 'Zone 2, 115 bis 130 bpm');
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      semantics.dispose();
    });

    testWidgets('Hinweis ohne Zonen ist ein Button zu den Einstellungen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var opened = 0;
      await pumpFields(tester, onOpenSettings: () => opened++);
      final hint = find.byKey(const ValueKey('cardio-zone-hint-button'));
      expect(tester.getSize(hint).height, greaterThanOrEqualTo(44));
      expect(tester.getSemantics(hint).flagsCollection.isButton, isTrue);
      await tester.tap(hint);
      expect(opened, 1);
      semantics.dispose();
    });
  });

  testWidgets('Statistik zeigt Ladefehler mit „Erneut versuchen“', (
    tester,
  ) async {
    final repository = _FailingSessionsRepository(store: harness.store);
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SingleChildScrollView(
            child: CardioStatisticsArea(repository: repository),
          ),
        ),
      ),
    );
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('cardio-stats-error')), findsOneWidget);
    expect(
      find.text('Die Cardio-Statistik konnte nicht geladen werden.'),
      findsOneWidget,
    );

    repository.fail = false;
    await tester.tap(find.text('Erneut versuchen'));
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('cardio-stats-error')), findsNothing);
    expect(find.text('Noch kein Cardio'), findsOneWidget);
  });

  testWidgets('„Erneut versuchen“ lädt sichtbar, einmal und meldet sich', (
    tester,
  ) async {
    final repository = _FailingSessionsRepository(store: harness.store);
    final haptics = recordHaptics(tester);
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SingleChildScrollView(
            child: CardioStatisticsArea(repository: repository),
          ),
        ),
      ),
    );
    await pumpUi(tester);
    // Der Fehler beim Öffnen kommt ohne eigene Aktion: keine Haptik.
    expect(haptics, isNot(contains(hapticError)));

    repository.gate = Completer<void>();
    final retry = find.byKey(const ValueKey('cardio-stats-retry'));
    await tester.tap(retry);
    await tester.pump();
    expect(tester.widget<GainerPillButton>(retry).isLoading, isTrue);
    await tester.tap(retry, warnIfMissed: false);
    await tester.pump();
    expect(repository.reads, 2);

    repository.gate!.complete();
    repository.gate = null;
    await pumpUi(tester);
    // Wieder derselbe Fehler: diesmal nach eigener Aktion, also Haptik.
    expect(find.byKey(const ValueKey('cardio-stats-error')), findsOneWidget);
    expect(tester.widget<GainerPillButton>(retry).isLoading, isFalse);
    expect(haptics.where((h) => h == hapticError), hasLength(1));
  });

  test('Pulskurve hat eine Textalternative mit Werten', () {
    expect(
      cardioHeartRateChartLabel(
        const [0, 120, 140, 160],
        const Duration(minutes: 30),
        const CardioTargetZone(lowBpm: 130, highBpm: 150),
      ),
      'Pulskurve über 30:00, Puls zwischen 120 und 160 bpm, '
      'Durchschnitt 140 bpm, Zielbereich 130–150 bpm.',
    );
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

    testWidgets('langes Drücken gibt Haptik und ist eine VoiceOver-Aktion', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final semantics = tester.ensureSemantics();
      await openList(tester);
      final row = find
          .ancestor(
            of: find.text('4×4 (Norwegisch)'),
            matching: find.byType(GainerPressable),
          )
          .first;
      final actions = tester
          .getSemantics(row)
          .getSemanticsData()
          .customSemanticsActionIds;
      expect(actions, isNotEmpty);
      expect(
        CustomSemanticsAction.getAction(actions!.single)!.label,
        'Optionen',
      );
      await tester.longPress(find.text('4×4 (Norwegisch)'));
      await pumpUi(tester);
      expect(haptics, contains(hapticConfirm));
      expect(find.text('Duplizieren'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Duplizieren bestätigt die neue Kopie', (tester) async {
      final haptics = recordHaptics(tester);
      await openList(tester);
      await tester.longPress(find.text('4×4 (Norwegisch)'));
      await pumpUi(tester);
      haptics.clear();
      await tester.tap(find.text('Duplizieren'));
      await pumpUi(tester);
      expect(find.text('„4×4 (Norwegisch) Kopie“ angelegt'), findsOneWidget);
      expect(haptics, [hapticConfirm]);
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
    });

    testWidgets('scheitert das Löschen per Wischen, kommt die Zeile zurück', (
      tester,
    ) async {
      final preferences = _FailingPreferences(store: harness.store);
      final custom = CardioTemplate.zone2.copyWith(
        id: templateUuid(1),
        name: 'Meine Vorlage',
      );
      await tester.runAsync(() => seedCardioTemplates(preferences, [custom]));
      preferences.failWrites = true;
      final haptics = recordHaptics(tester);
      phoneSize(tester, height: 1200);
      await tester.pumpWidget(
        trainingTestApp(home: CardioTemplatesScreen(preferences: preferences)),
      );
      await pumpUi(tester);

      await tester.drag(find.text('Meine Vorlage'), const Offset(-500, 0));
      await pumpUi(tester);
      await tester.tap(inDialog('Löschen'));
      await pumpUi(tester);

      // Die Zeile gleitet zurück und bleibt bedienbar; der Fehler wird gemeldet.
      expect(
        find.text('Die Vorlage konnte nicht gelöscht werden.'),
        findsOneWidget,
      );
      expect(haptics, isNot(contains(hapticDelete)));
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
      expect(find.text('Meine Vorlage'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Ein zweiter Versuch gelingt und entfernt die Zeile.
      preferences.failWrites = false;
      await tester.drag(find.text('Meine Vorlage'), const Offset(-500, 0));
      await pumpUi(tester);
      await tester.tap(inDialog('Löschen'));
      await pumpUi(tester);
      expect(find.text('Meine Vorlage'), findsNothing);
      expect(preferences.templates.own.value, isEmpty);
    });
  });
}

class _FailingPreferences extends CardioPreferences {
  _FailingPreferences({required super.store});

  var failWrites = false;

  late final _FailingTemplates _templates = _FailingTemplates(this);

  @override
  CardioTemplateRepository get templates => _templates;

  @override
  Future<void> write(CardioPreferenceValues next) async {
    if (failWrites) throw StateError('Speicher nicht verfügbar.');
    return super.write(next);
  }
}

/// Löschen scheitert, solange [_FailingPreferences.failWrites] gilt.
class _FailingTemplates extends CardioTemplateRepository {
  _FailingTemplates(this._preferences)
    : super(store: _preferences.store, legacy: _NoLegacyTemplates());

  final _FailingPreferences _preferences;

  @override
  Future<void> delete(String id) async {
    if (_preferences.failWrites) throw StateError('Speicher nicht verfügbar.');
    return super.delete(id);
  }
}

final class _NoLegacyTemplates implements LegacyCardioTemplates {
  @override
  Future<List<CardioTemplate>?> read() async => null;

  @override
  Future<void> change(
    List<CardioTemplate> Function(List<CardioTemplate> current) change,
  ) async => throw StateError('Kein alter Speicher.');

  @override
  Future<void> retire({
    required Map<String, String> renamed,
    required String marker,
  }) async {}
}

class _FailingSessionsRepository extends CardioRepository {
  _FailingSessionsRepository({required super.store});

  var fail = true;
  var reads = 0;

  /// Hält das Lesen an, bis der Test es freigibt.
  Completer<void>? gate;

  @override
  Future<List<CardioSession>> readSessions() async {
    reads++;
    await gate?.future;
    if (fail) throw StateError('Speicher nicht verfügbar.');
    return super.readSessions();
  }
}
