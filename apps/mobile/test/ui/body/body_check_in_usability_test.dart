import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_status.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_summary.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';

import '../../support/fake_health_platform.dart';
import '../../support/legacy_preferences.dart';
import '../core/kennung_finder.dart';
import '../feedback_test_support.dart';
import '../training/contrast_test_support.dart';

const _account = '00000000-0000-4000-8000-000000000003';

/// Feste Uhr (morgens, fern von Mitternacht und Zeitumstellung).
final _now = DateTime(2026, 10, 14, 7, 30);

String _day(int back) {
  final date = DateTime(_now.year, _now.month, _now.day - back);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _Setup {
  _Setup(this.model, this.repository);

  final BodyViewModel model;
  final BodyRepository repository;
}

/// Check-in-Tab mit festen Daten; [health] hängt Apple Health an.
Future<_Setup> _pump(
  WidgetTester tester, {
  Map<int, double> checkIns = const {},
  FakeHealthPlatform? health,
  BodyGoalKind? goal,
  double goalStartKg = 84,
  double goalTargetKg = 78,
  WeightUnit? unit,
}) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 900;
  final store = LocalSyncStore(database: database, accountId: _account);
  final repository = BodyRepository(
    store: store,
    clock: () => _now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  );
  for (final MapEntry(key: back, value: kg) in checkIns.entries) {
    await repository.saveCheckIn(
      DailyCheckInInput(localDate: _day(back), weightKg: kg),
    );
  }
  if (goal != null) {
    await repository.activateGoal(
      kind: goal,
      startWeightKg: goalStartKg,
      targetWeightKg: goalTargetKg,
      startDate: '2026-09-01',
      targetDate: '2026-10-12',
    );
  }
  TrainingPreferences? preferences;
  if (unit != null) {
    preferences = TrainingPreferences(store: store);
    await seedTrainingPreferences(
      preferences,
      TrainingPreferenceValues(weightUnit: unit),
    );
  }
  final model = BodyViewModel(
    repository,
    trainingPreferences: preferences,
    health: switch (health) {
      final platform? => CheckInHealthCoordinator(
        platform: platform,
        authorization: HealthAuthorization(platform: platform),
        accountId: _account,
        clock: () => _now,
        onError: (_) {},
      ),
      null => null,
    },
  );
  addTearDown(model.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.forBrightness(Brightness.light),
      home: BodyScreen(viewModel: model, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
  return _Setup(model, repository);
}

Finder get _weightField => find.byKey(const ValueKey('body-checkin-weight'));

bool _weightFocused(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: _weightField, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

Future<void> _openNew(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
  await tester.pumpAndSettle();
}

void main() {
  group('Gewichtsfeld beim Öffnen', () {
    testWidgets('neuer Check-in ohne Health-Gewicht: Feld hat den Fokus', (
      tester,
    ) async {
      await _pump(tester);
      await _openNew(tester);

      expect(_weightFocused(tester), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('neuer Check-in aus der Übersicht (Kalender) fokussiert auch', (
      tester,
    ) async {
      final setup = await _pump(tester);
      setup.model.requestCheckIn(_day(0));
      await tester.pumpAndSettle();

      expect(_weightFocused(tester), isTrue);
    });

    testWidgets('mit Gewicht aus Apple Health bleibt die Tastatur zu', (
      tester,
    ) async {
      await _pump(
        tester,
        health: FakeHealthPlatform()
          ..bodyMass = [
            BodyMassSample(
              uuid: 'w1',
              measuredAtUtc: DateTime(2026, 10, 14, 7).toUtc(),
              weightKilograms: 81.4,
              sourceName: 'Waage',
            ),
          ],
      );
      await _openNew(tester);

      expect(find.text('81,4'), findsOneWidget);
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('ohne Health-Gewicht fokussiert das Feld nach der Antwort', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      // Health antwortet noch nicht: kein Fokus.
      expect(_weightFocused(tester), isFalse);

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isTrue);
    });

    testWidgets('ein Tipp ins Sheet vor der Health-Antwort bricht ab', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      await tester.tap(find.byKey(const ValueKey('body-checkin-steps')));
      await tester.pump();

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('Datumswechsel im Sheet fokussiert nicht', (tester) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      await tester.tap(find.byKey(const ValueKey('body-checkin-date')));
      await tester.pumpAndSettle();
      // Im aufgeklappten Kalender gestern wählen.
      await tester.tap(find.text('13').last);
      await tester.pumpAndSettle();

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('Verlaufszeile und „Check-in bearbeiten“ fokussieren nicht', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4, 2: 82.9});
      await tester.tap(find.byKey(ValueKey('body-history-${_day(2)}')));
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('body-today-edit')));
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('mit VoiceOver springt der Fokus nicht von selbst', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester);
      await _openNew(tester);

      expect(_weightFocused(tester), isFalse);
    });
  });

  group('Vorwert und Ausreißer', () {
    const warning = 'Deutlich anders als zuletzt (82,5 kg)';
    final suggestion = find.byKey(const ValueKey('body-checkin-outlier-fix'));
    final confirm = find.byKey(const ValueKey('body-checkin-outlier-confirm'));

    /// Platzhalter im leeren Anzeigefeld: der Vorwert in 400 oder
    /// „Eintragen“; das Feld selbst hat keinen eigenen Platzhalter.
    String? placeholder(WidgetTester tester) {
      final shown = find.byKey(
        const ValueKey('body-checkin-weight-placeholder'),
      );
      if (shown.evaluate().isEmpty) return null;
      return tester.widget<Text>(shown).textSpan?.toPlainText() ??
          tester.widget<Text>(shown).data;
    }

    Future<void> enterWeightAndSave(WidgetTester tester, String text) async {
      await tester.enterText(_weightField, text);
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pump();
    }

    Future<double?> savedToday(_Setup setup) async {
      final snapshot = await setup.repository.read();
      return snapshot.checkIns
          .where((item) => item.value.localDate == _day(0))
          .firstOrNull
          ?.value
          .weightKg;
    }

    /// Schließt das Sheet samt Bestätigung ab.
    Future<void> settle(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    testWidgets('das letzte Gewicht steht als Platzhalter im leeren Feld', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.5, 3: 83.1});
      await _openNew(tester);

      expect(placeholder(tester), '82,5');
      expect(
        tester.widget<CupertinoTextField>(_weightField).controller!.text,
        '',
      );
      // Die Kopfzeile des Gewichts nennt Wert und Tag.
      expect(find.text('zuletzt 82,5\u00A0kg · gestern'), findsOneWidget);
      // VoiceOver: Feld mit Namen und dem Vorwert als Hinweis.
      final semantics = tester.getSemantics(_weightField);
      expect(semantics.label, contains('Gewicht in Kilogramm'));
      expect(semantics.hint, 'zuletzt 82,5');
      // Eine Eingabe ersetzt den Platzhalter.
      await tester.enterText(_weightField, '82,1');
      await tester.pump();
      expect(placeholder(tester), isNull);
    });

    testWidgets('ohne Vorwert der letzten 30 Tage bleibt „Eintragen“', (
      tester,
    ) async {
      await _pump(tester, checkIns: {31: 82.5});
      await _openNew(tester);

      expect(placeholder(tester), 'Eintragen');
      expect(
        find.byKey(const ValueKey('body-checkin-reference')),
        findsNothing,
      );
    });

    testWidgets('ein Ausreißer wird nicht gesichert, das Sheet bleibt offen', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      expect(find.text(warning), findsOneWidget);
      // Ein Hinweis in Warnfarbe, kein Fehlerrot.
      expect(
        tester.widget<Text>(find.text(warning)).style?.color,
        GainerColors.light.warning,
      );
      expect(find.text('Check-in gesichert'), findsNothing);
      expect(haptics, contains(hapticWarning));
      expect(await tester.runAsync(() => savedToday(setup)), isNull);
      // Zwei klare Wege: korrigieren oder ausdrücklich bestätigen.
      expect(
        find.descendant(
          of: suggestion,
          matching: find.text('82,4\u00A0kg meinen?'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: confirm,
          matching: find.text('824\u00A0kg ist richtig'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ein weiteres „Sichern“ übernimmt den Ausreißer nicht', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();
      haptics.clear();
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pumpAndSettle();

      // Der Hinweis kommt erneut mit Warn-Haptik; nichts ist gesichert.
      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      expect(find.text(warning), findsOneWidget);
      expect(haptics, contains(hapticWarning));
      expect(find.text('Check-in gesichert'), findsNothing);
      expect(await tester.runAsync(() => savedToday(setup)), isNull);
    });

    testWidgets('„824 kg ist richtig“ sichert ausdrücklich', (tester) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('body-save-checkin')), findsNothing);
      expect(find.text('Check-in gesichert'), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), 824);
      await settle(tester);
    });

    testWidgets('„82,4 kg meinen?“ übernimmt den Wert ins Feld', (
      tester,
    ) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();
      await tester.tap(suggestion);
      await tester.pumpAndSettle();

      expect(
        tester.widget<CupertinoTextField>(_weightField).controller!.text,
        '82,4',
      );
      expect(find.text(warning), findsNothing);
      // Nur ins Feld übernommen; gesichert wird wie immer mit „Sichern“.
      expect(await tester.runAsync(() => savedToday(setup)), isNull);
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Check-in gesichert'), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), 82.4);
      await settle(tester);
    });

    testWidgets('ohne passende Kommaverschiebung nur die Bestätigung', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '95');
      await tester.pumpAndSettle();

      expect(find.text(warning), findsOneWidget);
      expect(suggestion, findsNothing);
      expect(
        find.descendant(
          of: confirm,
          matching: find.text('95\u00A0kg ist richtig'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Vorschlag und Bestätigung in der Kontoeinheit lbs', (
      tester,
    ) async {
      // 82,5 kg = 181,9 lbs; 1819 ist dieselbe Zahl ohne Komma.
      await _pump(tester, checkIns: {1: 82.5}, unit: WeightUnit.lbs);
      await _openNew(tester);
      await enterWeightAndSave(tester, '1819');
      await tester.pumpAndSettle();

      expect(
        find.text('Deutlich anders als zuletzt (181,9 lbs)'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: suggestion,
          matching: find.text('181,9\u00A0lbs meinen?'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: confirm,
          matching: find.text('1.819\u00A0lbs ist richtig'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ein schneller Doppeltipp bestätigt nicht', (tester) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      expect(find.text(warning), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), isNull);
    });

    testWidgets('eine Änderung im Feld hebt den Hinweis auf', (tester) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();

      await tester.enterText(_weightField, '825');
      await tester.pump();
      expect(find.text(warning), findsNothing);
      // Der neue Wert ist wieder ein Ausreißer: erneut nur ein Hinweis.
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text(warning), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), isNull);

      await enterWeightAndSave(tester, '82,4');
      await tester.pumpAndSettle();
      expect(find.text('Check-in gesichert'), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), 82.4);
      await settle(tester);
    });

    testWidgets('ohne Vorwert gibt es keine Prüfung', (tester) async {
      final setup = await _pump(tester, checkIns: {31: 82.5});
      await _openNew(tester);
      await enterWeightAndSave(tester, '824');
      await tester.pumpAndSettle();

      expect(find.text('Check-in gesichert'), findsOneWidget);
      expect(await tester.runAsync(() => savedToday(setup)), 824);
      await settle(tester);
    });

    testWidgets('ein unveränderter gespeicherter Wert warnt nicht erneut', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 95, 1: 82.5});
      await tester.tap(find.byKey(const ValueKey('body-today-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.textContaining('Deutlich anders'), findsNothing);
      expect(find.text('Check-in gesichert'), findsOneWidget);
      await settle(tester);
    });
  });

  group('Körperziel mit Vorwerten', () {
    final startToday = find.byKey(const ValueKey('body-goal-start-today'));

    String startWeight(WidgetTester tester) => tester
        .widget<CupertinoTextField>(
          find.byKey(const ValueKey('body-start-weight')),
        )
        .controller!
        .text;

    Future<void> openGoal(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('body-open-goal')));
      await tester.pumpAndSettle();
    }

    Future<void> chooseKind(WidgetTester tester, String label) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('body-goal-kind')),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    String targetWeight(WidgetTester tester) => tester
        .widget<CupertinoTextField>(
          find.byKey(const ValueKey('body-target-weight')),
        )
        .controller!
        .text;

    testWidgets('ohne Ziel übernimmt das Gewicht den jüngsten Check-in', (
      tester,
    ) async {
      await _pump(tester, checkIns: {2: 82.4, 9: 83.6});
      await openGoal(tester);

      // Das erste Ziel steht auf „Halten“: das gehaltene Gewicht mit Herkunft.
      expect(targetWeight(tester), '82,4');
      expect(find.text('Gewicht vom 12. Okt. übernommen'), findsOneWidget);
      expect(startToday, findsNothing);

      // Für Abnehmen wird es zum Start, das Ziel bleibt leer.
      await chooseKind(tester, 'Abnehmen');
      expect(startWeight(tester), '82,4');
      expect(targetWeight(tester), '');
    });

    testWidgets('ein Check-in ab 7 Tagen füllt das Startgewicht nicht', (
      tester,
    ) async {
      await _pump(tester, checkIns: {7: 82.4});
      await openGoal(tester);

      expect(targetWeight(tester), '');
      await chooseKind(tester, 'Abnehmen');
      expect(startWeight(tester), '');
    });

    testWidgets(
      '„Ab heute … starten“ erscheint erst nach einem Wechsel der Art',
      (tester) async {
        await _pump(tester, checkIns: {1: 78.2}, goal: BodyGoalKind.cut);
        await openGoal(tester);
        expect(startWeight(tester), '84,0');
        expect(startToday, findsNothing);

        await chooseKind(tester, 'Halten');
        expect(startToday, findsOneWidget);
        expect(
          find.descendant(
            of: startToday,
            matching: find.text('Ab heute mit 78,2\u00A0kg starten'),
          ),
          findsOneWidget,
        );
        // Zurück zur bisherigen Art: keine Zeile mehr.
        await chooseKind(tester, 'Abnehmen');
        expect(startToday, findsNothing);
      },
    );

    testWidgets('der Tipp setzt Start auf heute und entfernt ein zu frühes '
        'Zieldatum', (tester) async {
      final setup = await _pump(
        tester,
        checkIns: {1: 78.2},
        goal: BodyGoalKind.cut,
      );
      await openGoal(tester);
      expect(
        find.byKey(const ValueKey('body-target-date-remove')),
        findsOneWidget,
      );
      await chooseKind(tester, 'Aufbau');
      await tester.tap(startToday);
      await tester.pumpAndSettle();

      expect(startWeight(tester), '78,2');
      expect(startToday, findsNothing);
      expect(
        find.byKey(const ValueKey('body-target-date-remove')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey('body-target-weight')),
        '81',
      );
      await tester.tap(find.byKey(const ValueKey('body-save-goal')));
      await tester.pumpAndSettle();
      final goal = (await tester.runAsync(setup.repository.read))!
          .activeGoal!
          .value;
      expect(goal.kind, BodyGoalKind.bulk);
      expect(goal.startDate, _day(0));
      expect(goal.startWeightKg, 78.2);
      expect(goal.targetWeightKg, 81);
      expect(goal.targetDate, isNull);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });

    testWidgets('ohne frischen Check-in gibt es die Zeile nicht', (
      tester,
    ) async {
      await _pump(tester, checkIns: {8: 78.2}, goal: BodyGoalKind.cut);
      await openGoal(tester);
      await chooseKind(tester, 'Halten');

      expect(startToday, findsNothing);
    });
  });

  group('Einstieg ins Wiegen', () {
    final mainAction = find.byKey(const ValueKey('body-today-empty'));
    final plus = find.byKey(const ValueKey('body-open-checkin'));

    testWidgets('ohne Check-in von heute: gefüllte Hauptaktion ganz oben', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.5});

      final button = tester.widget<GainerPillButton>(mainAction);
      expect(button.label, 'Check-in eintragen');
      expect(button.variant, GainerPillVariant.filled);
      expect(button.expand, isTrue);
      // Sie steht im Panel „Heute noch nicht gewogen“, vor dem Körperziel.
      expect(
        tester.getTopLeft(mainAction).dy,
        greaterThan(
          tester.getTopLeft(find.text('Heute noch nicht gewogen')).dy,
        ),
      );
      expect(
        tester.getTopLeft(mainAction).dy,
        lessThan(tester.getTopLeft(findKennung('Körperziel')).dy),
      );
      expect(plus, findsOneWidget);

      await tester.tap(mainAction);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      expect(_weightFocused(tester), isTrue);
    });

    testWidgets('mit Check-in von heute verschwindet sie, das „+“ bleibt', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4, 1: 82.5});

      expect(mainAction, findsNothing);
      // Statt ihrer nur die tonale Taste „Bearbeiten“ im Panel.
      final buttons = tester.widgetList<GainerPillButton>(
        find.byType(GainerPillButton),
      );
      expect(buttons.map((button) => button.label), ['Bearbeiten']);
      expect(buttons.single.variant, GainerPillVariant.tonal);
      expect(plus, findsOneWidget);
    });
  });

  group('Körperziel: Art und Vorschau', () {
    final summary = find.byKey(const ValueKey('body-goal-summary'));
    final startField = find.byKey(const ValueKey('body-start-weight'));
    final targetField = find.byKey(const ValueKey('body-target-weight'));
    final startToday = find.byKey(const ValueKey('body-goal-start-today'));
    final saveGoal = find.byKey(const ValueKey('body-save-goal'));

    String fieldText(WidgetTester tester, Finder field) =>
        tester.widget<CupertinoTextField>(field).controller!.text;

    String summaryText(WidgetTester tester) =>
        tester.widget<Text>(summary).textSpan!.toPlainText();

    Future<void> openGoal(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('body-open-goal')));
      await tester.pumpAndSettle();
    }

    Future<void> chooseKind(WidgetTester tester, String label) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('body-goal-kind')),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Sichert das Ziel und liefert das gespeicherte aktive Ziel.
    Future<BodyGoal> save(WidgetTester tester, _Setup setup) async {
      await tester.tap(saveGoal);
      await tester.pumpAndSettle();
      final goal = (await tester.runAsync(setup.repository.read))!
          .activeGoal!
          .value;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      return goal;
    }

    group('Rest und nötige Rate des Entwurfs (R5 F.2)', () {
      final capsules = find.descendant(
        of: find.byType(BodyGoalSummary),
        matching: find.byType(Text),
      );

      List<String> shown(WidgetTester tester) => [
        for (final text in tester.widgetList<Text>(capsules)) ?text.data,
      ];

      testWidgets('gegen das aktuelle Gewicht, mit Zieldatum auch die Rate', (
        tester,
      ) async {
        await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
        await openGoal(tester);

        // Zieldatum 12. Oktober liegt zwei Tage zurück: auf einen Tag
        // gerechnet (F.1 Punkt 7).
        expect(
          shown(tester),
          containsAll(['−6 kg', 'noch 4,4 kg', 'nötig −30,8 kg/Woche']),
        );
        expect(
          tester.getSemantics(find.byType(BodyGoalSummary)).label,
          contains('noch 4,4 kg, nötig −30,8 kg/Woche'),
        );

        // Der Entwurf zählt, nicht das gespeicherte Ziel.
        await tester.enterText(targetField, '80');
        await tester.pump();
        expect(shown(tester), contains('noch 2,4 kg'));
      });

      testWidgets('ohne Gewicht in 30 Tagen keine Kapseln dazu', (
        tester,
      ) async {
        await _pump(tester, checkIns: {40: 82.4}, goal: BodyGoalKind.cut);
        await openGoal(tester);

        expect(shown(tester).where((text) => text.startsWith('noch')), isEmpty);
        expect(
          shown(tester).where((text) => text.startsWith('nötig')),
          isEmpty,
        );
      });

      testWidgets('falsche Richtung zum Start: nur der Hinweis', (
        tester,
      ) async {
        await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
        await openGoal(tester);
        await tester.enterText(targetField, '86');
        await tester.pump();

        expect(shown(tester).where((text) => text.startsWith('noch')), isEmpty);
        expect(
          shown(tester).where((text) => text.startsWith('nötig')),
          isEmpty,
        );
      });

      testWidgets('Halten zeigt weder Rest noch Rate', (tester) async {
        await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
        await openGoal(tester);
        await chooseKind(tester, 'Halten');

        expect(shown(tester).where((text) => text.startsWith('noch')), isEmpty);
        expect(
          shown(tester).where((text) => text.startsWith('nötig')),
          isEmpty,
        );
      });

      testWidgets('in der Einheit des Editors (lbs)', (tester) async {
        await _pump(
          tester,
          checkIns: {1: 82.4},
          goal: BodyGoalKind.cut,
          unit: WeightUnit.lbs,
        );
        await openGoal(tester);

        expect(
          shown(tester),
          containsAll(['noch 9,7 lbs', 'nötig −67,9 lbs/Woche']),
        );
      });
    });

    testWidgets('Halten zeigt ein Gewicht ohne Pfeil und Differenz', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
      await openGoal(tester);
      expect(summaryText(tester), contains('→'));
      expect(find.text('−6 kg'), findsOneWidget);

      await chooseKind(tester, 'Halten');

      expect(summaryText(tester), 'Halten bei 82,4 kg');
      expect(find.text('−6 kg'), findsNothing);
      // Nur das eine Gewicht, das gehalten wird, vorbelegt mit Herkunft.
      expect(startField, findsNothing);
      expect(find.text('Halten bei'), findsOneWidget);
      expect(fieldText(tester, targetField), '82,4');
      expect(find.text('Gewicht von gestern übernommen'), findsOneWidget);
    });

    testWidgets('zurück zur vorigen Art kommt das alte Ziel wieder', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
      await openGoal(tester);
      await chooseKind(tester, 'Halten');
      await chooseKind(tester, 'Abnehmen');

      expect(fieldText(tester, startField), '84,0');
      expect(fieldText(tester, targetField), '78,0');
      expect(find.text('−6 kg'), findsOneWidget);

      // Ein selbst geändertes Haltegewicht bleibt beim Wechsel stehen.
      await chooseKind(tester, 'Halten');
      await tester.enterText(targetField, '83');
      await tester.pump();
      expect(find.text('Gewicht von gestern übernommen'), findsNothing);
      await chooseKind(tester, 'Abnehmen');
      expect(fieldText(tester, targetField), '83');
    });

    testWidgets('Halten sichert das eine Gewicht als Start und Ziel', (
      tester,
    ) async {
      final setup = await _pump(
        tester,
        checkIns: {1: 82.4},
        goal: BodyGoalKind.cut,
      );
      await openGoal(tester);
      await chooseKind(tester, 'Halten');
      final goal = await save(tester, setup);

      expect(goal.kind, BodyGoalKind.maintain);
      expect(goal.startWeightKg, 82.4);
      expect(goal.targetWeightKg, 82.4);
      // Das Startdatum ändert sich nur über „Ab heute … starten“.
      expect(goal.startDate, '2026-09-01');
    });

    testWidgets('ein gespeichertes Halten-Ziel mit eigenem Start bleibt so', (
      tester,
    ) async {
      final setup = await _pump(
        tester,
        checkIns: {1: 82.4},
        goal: BodyGoalKind.maintain,
        goalTargetKg: 82,
      );
      // Die Zeile im Tab nennt nur das gehaltene Gewicht.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('body-open-goal')),
          matching: find.text('82 kg'),
        ),
        findsOneWidget,
      );
      expect(find.text('84 → 82 kg'), findsNothing);

      await openGoal(tester);
      expect(summaryText(tester), 'Halten bei 82 kg');
      expect(fieldText(tester, targetField), '82,0');
      final goal = await save(tester, setup);

      expect(goal.startWeightKg, 84);
      expect(goal.targetWeightKg, 82);
    });

    testWidgets(
      'weg von Halten und zurück lässt das gespeicherte Ziel stehen',
      (tester) async {
        final setup = await _pump(
          tester,
          checkIns: {1: 82.4},
          goal: BodyGoalKind.maintain,
          goalTargetKg: 82,
        );
        await openGoal(tester);
        await chooseKind(tester, 'Abnehmen');
        await chooseKind(tester, 'Halten');

        // Das gespeicherte Haltegewicht, nicht der Check-in von gestern.
        expect(fieldText(tester, targetField), '82,0');
        expect(find.text('Gewicht von gestern übernommen'), findsNothing);
        final goal = await save(tester, setup);
        expect(goal.startWeightKg, 84);
        expect(goal.targetWeightKg, 82);
      },
    );

    testWidgets('unpassende Richtung: ruhiger Hinweis statt Differenz', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
      await openGoal(tester);
      await chooseKind(tester, 'Aufbau');

      final hint = find.byKey(const ValueKey('body-goal-direction-hint'));
      String hintText() =>
          tester.widget<Text>(hint).textSpan!.toPlainText().trim();

      expect(hintText(), endsWith('Aufbau braucht ein Ziel über dem Start'));
      // Warnfarbe, kein Fehlerrot.
      expect(
        tester.widget<Text>(hint).style?.color,
        GainerColors.light.warning,
      );
      expect(find.text('−6 kg'), findsNothing);
      // Der Server nimmt das Ziel an; Sichern bleibt möglich.
      expect(tester.widget<GainerPillButton>(saveGoal).onPressed, isNotNull);

      await chooseKind(tester, 'Abnehmen');
      await tester.enterText(targetField, '86');
      await tester.pump();
      expect(hintText(), endsWith('Abnehmen braucht ein Ziel unter dem Start'));
      await tester.enterText(targetField, '84');
      await tester.pump();
      expect(hintText(), endsWith('Ziel gleich Start: dafür „Halten“ wählen'));
      await tester.enterText(targetField, '80');
      await tester.pump();
      expect(hint, findsNothing);
      expect(find.text('−4 kg'), findsOneWidget);
    });

    testWidgets('„Ab heute mit … starten“ steht in der Gewichtsgruppe', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
      await openGoal(tester);
      await chooseKind(tester, 'Aufbau');

      expect(startToday, findsOneWidget);
      expect(
        find.descendant(
          of: startToday,
          matching: find.text('Ab heute mit 82,4\u00A0kg starten'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<GainerListRow>(startToday).isAction, isTrue);
      final rowTop = tester.getTopLeft(startToday).dy;
      expect(rowTop, greaterThan(tester.getTopLeft(targetField).dy));
      expect(rowTop, lessThan(tester.getTopLeft(findKennung('Zeitraum')).dy));

      await tester.tap(startToday);
      await tester.pumpAndSettle();
      expect(fieldText(tester, startField), '82,4');
      expect(startToday, findsNothing);
    });

    testWidgets('mit Halten startet „Ab heute“ das Haltegewicht heute', (
      tester,
    ) async {
      final setup = await _pump(
        tester,
        checkIns: {1: 82.4},
        goal: BodyGoalKind.cut,
      );
      await openGoal(tester);
      await chooseKind(tester, 'Halten');
      await tester.enterText(targetField, '83');
      await tester.pump();
      await tester.tap(startToday);
      await tester.pumpAndSettle();

      expect(fieldText(tester, targetField), '82,4');
      final goal = await save(tester, setup);
      expect(goal.kind, BodyGoalKind.maintain);
      expect(goal.startDate, _day(0));
      expect(goal.startWeightKg, 82.4);
      expect(goal.targetWeightKg, 82.4);
    });

    // Unter und über der Stapel-Schwelle der Formularzeilen (> 1,5).
    for (final scale in [1.3, 2.0]) {
      testWidgets('Hinweise und Aktionen laufen bei Textgröße $scale nicht '
          'über', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(tester, checkIns: {1: 82.4}, goal: BodyGoalKind.cut);
        final sheet = find.byType(Scrollable).last;

        await openGoal(tester);
        await chooseKind(tester, 'Aufbau');
        expect(
          find.byKey(const ValueKey('body-goal-direction-hint')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(startToday, 80, scrollable: sheet);
        expect(startToday, findsOneWidget);
        await chooseKind(tester, 'Halten');
        expect(summaryText(tester), 'Halten bei 82,4 kg');
        var error = tester.takeException();
        expect(error, isNull, reason: error?.toString());
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();

        // Ohne Check-in von heute: die Hauptaktion bricht nur an Leerzeichen.
        expect(find.byKey(const ValueKey('body-today-empty')), findsOneWidget);
        await _openNew(tester);
        await tester.enterText(_weightField, '824');
        await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
        await tester.pumpAndSettle();
        final confirm = find.byKey(
          const ValueKey('body-checkin-outlier-confirm'),
        );
        await tester.scrollUntilVisible(
          confirm,
          80,
          scrollable: find.byType(Scrollable).last,
        );
        expect(confirm, findsOneWidget);
        error = tester.takeException();
        expect(error, isNull, reason: error?.toString());
      });
    }
  });

  group('Heute-Einstieg aus Widget und Kurzbefehl', () {
    final saveCheckIn = find.byKey(const ValueKey('body-save-checkin'));

    testWidgets('Kaltstart: die Anfrage wartet auf das erste Laden', (
      tester,
    ) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final gate = Completer<void>();
      final model = BodyViewModel(
        _GatedBodyRepository(
          store: LocalSyncStore(database: database, accountId: _account),
          clock: () => _now,
          gate: gate.future,
        ),
      )..requestTodayCheckIn();
      addTearDown(model.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: BodyScreen(viewModel: model, clock: () => _now),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(saveCheckIn, findsNothing);
      expect(model.todayCheckInRequested, isTrue);

      gate.complete();
      await tester.pumpAndSettle();
      expect(saveCheckIn, findsOneWidget);
      expect(_weightFocused(tester), isTrue);
      expect(model.todayCheckInRequested, isFalse);
    });

    testWidgets('ein Ladefehler verwirft die Anfrage', (tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _GatedBodyRepository(
        store: LocalSyncStore(database: database, accountId: _account),
        clock: () => _now,
      )..failing = true;
      final model = BodyViewModel(repository)..requestTodayCheckIn();
      addTearDown(model.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: BodyScreen(viewModel: model, clock: () => _now),
        ),
      );
      await tester.pumpAndSettle();
      expect(model.errorMessage, isNotNull);
      expect(model.todayCheckInRequested, isFalse);

      // Ein späteres Laden öffnet kein Sheet mehr.
      repository.failing = false;
      await tester.runAsync(model.load);
      await tester.pumpAndSettle();
      expect(saveCheckIn, findsNothing);
    });

    testWidgets('der Fehlerhinweis ist auf der Seite lesbar (4,5:1)', (
      tester,
    ) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _GatedBodyRepository(
        store: LocalSyncStore(database: database, accountId: _account),
        clock: () => _now,
      )..failing = true;
      final model = BodyViewModel(repository);
      addTearDown(model.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: BodyScreen(viewModel: model, clock: () => _now),
        ),
      );
      await tester.pumpAndSettle();
      final message = find.descendant(
        of: find.byKey(const ValueKey('body-error')),
        matching: find.byType(Text),
      );
      final element = tester.element(message);
      expectReadableOnTint(
        tester.widget<Text>(message).style!.color!,
        fillAround(tester, message),
        GainerDesign.colorsOf(element),
        reason: 'Fehlerhinweis',
      );
    });

    testWidgets('mit heutigem Check-in bleibt es beim Tab', (tester) async {
      final setup = await _pump(tester, checkIns: {0: 82.4});
      setup.model.requestTodayCheckIn();
      await tester.pumpAndSettle();

      expect(saveCheckIn, findsNothing);
      expect(setup.model.todayCheckInRequested, isFalse);
    });

    testWidgets('ohne heutigen Check-in öffnet das Formular von heute', (
      tester,
    ) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      setup.model.requestTodayCheckIn();
      await tester.pumpAndSettle();

      expect(saveCheckIn, findsOneWidget);
      expect(
        tester
            .widget<GainerChoiceChip>(
              find.byKey(const ValueKey('body-checkin-date-today')),
            )
            .selected,
        isTrue,
      );
      // Öffnen speichert nichts.
      expect(
        (await tester.runAsync(setup.repository.read))!.checkIns,
        hasLength(1),
      );
    });

    testWidgets('ein offener Ziel-Editor bekommt kein Sheet darüber', (
      tester,
    ) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await tester.tap(find.byKey(const ValueKey('body-open-goal')));
      await tester.pumpAndSettle();
      setup.model.requestTodayCheckIn();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('body-save-goal')), findsOneWidget);
      expect(saveCheckIn, findsNothing);
      expect(setup.model.todayCheckInRequested, isFalse);

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(saveCheckIn, findsNothing);
    });

    testWidgets('ein offener Check-in-Editor verwirft die Anfrage', (
      tester,
    ) async {
      final setup = await _pump(tester, checkIns: {1: 82.5});
      await tester.tap(find.byKey(ValueKey('body-history-${_day(1)}')));
      await tester.pumpAndSettle();
      setup.model.requestTodayCheckIn();
      await tester.pumpAndSettle();
      expect(saveCheckIn, findsOneWidget);
      expect(setup.model.todayCheckInRequested, isFalse);

      // Nach dem Schließen taucht kein Sheet nachträglich auf.
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      setup.model.requestCheckIn(_day(5));
      setup.model.takeCheckInRequest();
      await tester.pumpAndSettle();
      expect(saveCheckIn, findsNothing);
    });
  });

  group('Gewichtsverlauf nach dem Sync', () {
    late ValueNotifier<SyncStatus> sync;
    late ValueNotifier<bool> visible;
    late _CountingProgress overview;

    Future<void> pumpTab(WidgetTester tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final model = BodyViewModel(
        BodyRepository(
          store: LocalSyncStore(database: database, accountId: _account),
          clock: () => _now,
        ),
      );
      addTearDown(model.dispose);
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      addTearDown(api.close);
      overview = _CountingProgress(InsightsRepository(api));
      addTearDown(overview.dispose);
      sync = ValueNotifier(const SyncStatus());
      addTearDown(sync.dispose);
      visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: BodyScreen(
            viewModel: model,
            overview: overview,
            clock: () => _now,
            visibility: visible,
            isVisible: () => visible.value,
            syncStatus: sync,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Erstes Laden beim Öffnen des Tabs.
      expect(overview.loads, 1);
    }

    testWidgets('nur ein neuer Sync mit dem Server lädt den Verlauf', (
      tester,
    ) async {
      await pumpTab(tester);

      // Ein lokal gesicherter Check-in ändert nur die wartenden Änderungen.
      sync.value = const SyncStatus(pendingCount: 1);
      await tester.pump();
      expect(overview.loads, 1);

      sync.value = SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 10, 14, 6));
      await tester.pump();
      expect(overview.loads, 2);

      // Derselbe Stand noch einmal: nichts.
      sync.value = SyncStatus(
        lastSyncedAtUtc: DateTime.utc(2026, 10, 14, 6),
        pendingCount: 0,
        conflictCount: 1,
      );
      await tester.pump();
      expect(overview.loads, 2);
    });

    testWidgets('verdeckt lädt der Tab erst beim nächsten Anzeigen', (
      tester,
    ) async {
      await pumpTab(tester);
      visible.value = false;
      sync.value = SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 10, 14, 6));
      await tester.pump();
      expect(overview.loads, 1);

      visible.value = true;
      await tester.pump();
      expect(overview.loads, 2);

      // Erneutes Anzeigen ohne neuen Sync lädt nicht.
      visible.value = false;
      visible.value = true;
      await tester.pump();
      expect(overview.loads, 2);
    });
  });
}

/// Zählt Ladeaufrufe des Dashboards, ohne den Server zu fragen.
class _CountingProgress extends ProgressViewModel {
  _CountingProgress(super.repository);

  int loads = 0;

  @override
  Future<void> load() async => loads++;
}

/// Liest erst, wenn [gate] erfüllt ist; ein fehlgeschlagenes Tor wirft.
class _GatedBodyRepository extends BodyRepository {
  _GatedBodyRepository({required super.store, super.clock, this.gate});

  final Future<void>? gate;

  /// Lesen scheitert, solange gesetzt.
  bool failing = false;

  @override
  Future<BodyTrackingSnapshot> read() async {
    await gate;
    if (failing) throw StateError('offline');
    return super.read();
  }
}
