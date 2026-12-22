import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/onboarding/first_steps.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../ui/calendar/calendar_test_support.dart';

void main() {
  late CalendarHarness harness;

  setUp(() async => harness = await CalendarHarness.create());
  tearDown(() => harness.dispose());

  /// Entscheidet wie nach einem vollständigen Pull in einer neuen Sitzung.
  Future<FirstStepsPhase> decide() async {
    final steps = harness.firstSteps();
    await steps.onSyncFinished(pulled: true);
    return steps.phase.value;
  }

  test('ohne vollständigen Pull bleibt die Entscheidung offen', () async {
    final steps = harness.firstSteps();
    await steps.onSyncFinished(pulled: false);
    await steps.ensureLoaded();
    expect(steps.phase.value, FirstStepsPhase.undecided);

    await steps.onSyncFinished(pulled: true);
    expect(steps.phase.value, FirstStepsPhase.active);
  });

  test(
    'ein laufendes Training macht das Konto nicht zum bestehenden',
    () async {
      await harness.repository.startEmpty();
      expect(await decide(), FirstStepsPhase.active);
    },
  );

  final existing = <String, Future<void> Function()>{
    'archivierter Plan': () async {
      final plan = await harness.plan('Push');
      await harness.repository.archivePlan(plan.planId);
    },
    'beendetes Training': () =>
        harness.finishedEmpty('Frei', LocalDay(2026, 10, 20)),
    'Check-in': () => harness.checkIn(calendarToday),
    'Ernährungsziel': () => harness.target(from: '2026-10-01'),
  };
  for (final MapEntry(:key, :value) in existing.entries) {
    test('bestehendes Konto ($key) sieht die Karte nie', () async {
      await value();
      expect(await decide(), FirstStepsPhase.done);
    });
  }

  test(
    'die Entscheidung gilt nach Neustart und mit neuen Daten weiter',
    () async {
      expect(await decide(), FirstStepsPhase.active);
      await harness.checkIn(calendarToday);
      expect(await decide(), FirstStepsPhase.active);

      final steps = harness.firstSteps();
      await steps.ensureLoaded();
      await steps.finish();
      expect(await decide(), FirstStepsPhase.done);
    },
  );

  test('ein unbekannter Merker blendet die Karte aus', () async {
    await harness.training.store.writeSyncMetadata(firstStepsStateKey, 'v2');
    expect(await decide(), FirstStepsPhase.done);
  });

  test('× gilt in dieser Sitzung auch ohne Speichern', () async {
    final steps = harness.firstSteps();
    await steps.onSyncFinished(pulled: true);
    await harness.training.database.customStatement('''
      CREATE TRIGGER fail_update BEFORE UPDATE ON local_sync_metadata
      BEGIN SELECT RAISE(ABORT, 'kaputt'); END''');

    await steps.finish();
    await steps.onSyncFinished(pulled: true);
    expect(steps.phase.value, FirstStepsPhase.done);

    // Nach dem Neustart gilt wieder der gespeicherte Stand.
    final restarted = harness.firstSteps();
    await restarted.ensureLoaded();
    expect(restarted.phase.value, FirstStepsPhase.active);
  });

  test('Haken folgen den Daten; ein archivierter Plan zählt nicht', () async {
    final steps = harness.firstSteps();
    final plan = await harness.plan('Push');
    await harness.checkIn(calendarToday);
    expect(await steps.readProgress(), (
      hasPlan: true,
      hasWeight: true,
      hasTarget: false,
    ));
    await harness.repository.archivePlan(plan.planId);
    await harness.target(from: '2026-10-01');
    expect(await steps.readProgress(), (
      hasPlan: false,
      hasWeight: true,
      hasTarget: true,
    ));
  });
}
