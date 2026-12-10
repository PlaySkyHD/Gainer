import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000001';
const _ledgerKey = 'health-ledger:body-mass';

/// Zählt, wie oft alle Check-ins gelesen werden.
class _CountingStore extends LocalSyncStore {
  _CountingStore({required super.database, required super.accountId});

  int checkInScans = 0;

  @override
  Future<List<LocalAggregateEnvelope<Object?>>> readAggregates(
    String aggregateType,
  ) {
    if (aggregateType == 'daily-check-in') checkInScans++;
    return super.readAggregates(aggregateType);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase database;
  late _CountingStore store;
  late BodyRepository body;
  late FakeHealthPlatform platform;
  late MemoryHealthImportAuthorizationFlag flag;
  late InstallationHealthWeightAutoImportSetting setting;
  late HealthWeightSync sync;
  // Mittwoch, 9. Dezember 2026, mittags (lokale Zeit).
  final now = DateTime(2026, 12, 9, 12);
  var id = 10;

  setUp(() async {
    database = LocalDatabase(NativeDatabase.memory());
    store = _CountingStore(database: database, accountId: _account);
    body = BodyRepository(
      store: store,
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now.toUtc(),
    );
    platform = FakeHealthPlatform();
    flag = MemoryHealthImportAuthorizationFlag()..requested = true;
    setting = InstallationHealthWeightAutoImportSetting(database);
    sync = HealthWeightSync(
      platform: platform,
      authorization: HealthAuthorization(
        platform: platform,
        weightReadRequested: flag,
      ),
      body: body,
      setting: setting,
      clock: () => now,
    );
    // Wie in der App: Die Übernahme läuft erst nach einem vollständigen Pull.
    expect(await sync.onPullCompleted(sync.foregroundPhase), 0);
    platform.bodyMassReads.clear();
  });

  tearDown(() async {
    await sync.dispose();
    await database.close();
  });

  BodyMassSample scale(
    String uuid,
    DateTime localTime,
    double kilograms, {
    String source = 'Waage',
    String? syncIdentifier,
  }) => BodyMassSample(
    uuid: uuid,
    measuredAtUtc: localTime.toUtc(),
    weightKilograms: kilograms,
    sourceName: source,
    syncIdentifier: syncIdentifier,
  );

  DateTime today(int hour) => DateTime(2026, 12, 9, hour);

  Future<Map<String, double>> weights() async => {
    for (final item in (await body.read()).checkIns)
      item.value.localDate: item.value.weightKg,
  };

  Future<int> outboxCount() async =>
      (await store.readOutbox(aggregateType: 'daily-check-in')).length;

  Future<void> saveManual(String date, double weightKg) => body.saveCheckIn(
    DailyCheckInInput(
      localDate: date,
      weightKg: weightKg,
      caloriesKcal: null,
      proteinGrams: null,
      carbohydrateGrams: null,
      fatGrams: null,
      steps: null,
      sleepMinutes: null,
    ),
  );

  group('Kriterium 1: Tag ohne Check-in', () {
    test(
      'fremde Messung von heute legt einen Check-in nur mit Gewicht an',
      () async {
        platform.bodyMass = [scale('scale-1', today(7), 80.4)];

        expect(await sync.run(), 1);

        final checkIn = (await body.read()).checkIns.single.value;
        expect(checkIn.localDate, '2026-12-09');
        expect(checkIn.weightKg, 80.4);
        expect(checkIn.caloriesKcal, isNull);
        expect(checkIn.steps, isNull);
        expect(checkIn.bodyFatPercent, isNull);
        // Über die Outbox, also mit dem Gainer-Server synchronisiert.
        final outbox = await store.readOutbox(aggregateType: 'daily-check-in');
        expect(outbox, hasLength(1));
        expect(outbox.single.body, isNot(contains('scale-1')));
        final ledger = await store.readSyncMetadata(_ledgerKey) as Map;
        expect((ledger['probes'] as Map).keys, ['scale-1']);
      },
    );

    test('meldet die Änderung an Zuhörer (Kalender, Körper-Tab)', () async {
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];
      var notified = 0;
      sync.changes.addListener(() => notified++);

      await sync.run();
      await sync.run();

      expect(notified, 1);
    });
  });

  group('Erst nach vollständigem Pull', () {
    late HealthWeightSync fresh;

    setUp(() {
      fresh = HealthWeightSync(
        platform: platform,
        authorization: HealthAuthorization(
          platform: platform,
          weightReadRequested: flag,
        ),
        body: body,
        setting: setting,
        clock: () => now,
      );
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];
    });

    tearDown(() => fresh.dispose());

    test('ohne Pull liest und übernimmt kein Auslöser etwas', () async {
      fresh.activate();

      expect(await fresh.run(), 0);
      expect(await fresh.setEnabled(true), 0);

      expect(platform.bodyMassReads, isEmpty);
      expect((await body.read()).checkIns, isEmpty);
    });

    test('der erste Pull beim Öffnen übernimmt, weitere Pulls lesen nicht '
        'erneut', () async {
      fresh.activate();

      expect(await fresh.onPullCompleted(fresh.foregroundPhase), 1);
      expect(await fresh.onPullCompleted(fresh.foregroundPhase), 0);

      expect(await weights(), {'2026-12-09': 80.4});
      expect(platform.bodyMassReads, hasLength(1));
      // Laden von Kalender oder Körper-Tab nach jedem Sync liest nicht erneut.
      expect(await fresh.runIfDue(), 0);
      expect(platform.bodyMassReads, hasLength(1));
    });

    test('ein Lauf ohne Freigabe zählt nicht: das nächste Laden holt ihn '
        'nach', () async {
      flag.requested = false;
      expect(await fresh.onPullCompleted(fresh.foregroundPhase), 0);
      expect(platform.bodyMassReads, isEmpty);

      // Der Check-in fragt nach dem Gewicht; danach lädt der Körper-Tab.
      flag.requested = true;
      expect(await fresh.runIfDue(), 1);
      expect(await fresh.runIfDue(), 0);

      expect(await weights(), {'2026-12-09': 80.4});
      expect(platform.bodyMassReads, hasLength(1));
    });

    void leaveAndReturn() {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
          state,
        );
      }
    }

    test('ein Lauf, der vor dem Verlassen der App begann, schreibt nach der '
        'Rückkehr nichts', () async {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      fresh.activate();
      final gate = Completer<void>();
      platform.bodyMassGate = gate.future;
      final early = fresh.onPullCompleted(fresh.foregroundPhase);
      await pumpEventQueue();
      expect(platform.bodyMassReads, hasLength(1));

      leaveAndReturn();
      gate.complete();

      expect(await early, 0);
      expect((await body.read()).checkIns, isEmpty);
      expect(await outboxCount(), 0);
    });

    test('der Pull der neuen Phase bekommt nach einem alten Lauf einen '
        'eigenen', () async {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      fresh.activate();
      final gate = Completer<void>();
      platform.bodyMassGate = gate.future;
      final early = fresh.onPullCompleted(fresh.foregroundPhase);
      await pumpEventQueue();

      leaveAndReturn();
      final own = fresh.onPullCompleted(fresh.foregroundPhase);
      gate.complete();

      expect(await early, 0);
      expect(await own, 1);
      expect(await weights(), {'2026-12-09': 80.4});
      expect(platform.bodyMassReads, hasLength(2));
    });

    test('ein Pull, der vor dem Verlassen der App begann, zählt nach der '
        'Rückkehr nicht', () async {
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      fresh.activate();

      // Ein Sync beginnt, dann verlässt der Nutzer die App.
      final startedIn = fresh.foregroundPhase;
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      // Sein Pull endet erst im Hintergrund.
      expect(await fresh.onPullCompleted(startedIn), 0);
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      // Kalender und Körper-Tab laden vor dem neuen Pull: keine Übernahme.
      expect(await fresh.run(), 0);
      expect(platform.bodyMassReads, isEmpty);
      expect((await body.read()).checkIns, isEmpty);

      // Der Pull der neuen Phase übernimmt.
      expect(await fresh.onPullCompleted(fresh.foregroundPhase), 1);
      expect(await weights(), {'2026-12-09': 80.4});
    });

    test('nach der Rückkehr in die App wartet die Übernahme wieder auf den '
        'Pull', () async {
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      fresh.activate();
      await fresh.onPullCompleted(fresh.foregroundPhase);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      platform.bodyMass = [
        scale('scale-1', today(7), 80.4),
        scale('scale-2', today(9), 80.1),
      ];

      expect(await fresh.run(), 0);
      expect(await weights(), {'2026-12-09': 80.4});

      expect(await fresh.onPullCompleted(fresh.foregroundPhase), 1);
      expect(await weights(), {'2026-12-09': 80.1});
    });
  });

  group('Kriterium 2: eigene Proben', () {
    test('eine Gainer-Probe wird nie übernommen', () async {
      platform.bodyMass = [
        scale(
          'own-1',
          today(7),
          82,
          source: 'Gainer',
          syncIdentifier: '${checkInSyncPrefix}2026-12-09',
        ),
        scale(
          'own-2',
          today(8),
          81.9,
          syncIdentifier: '${checkInSyncPrefix}2026-12-08',
        ),
      ];

      expect(await sync.run(), 0);

      expect((await body.read()).checkIns, isEmpty);
      expect(await outboxCount(), 0);
    });

    test(
      'eine neuere eigene Probe verdrängt die fremde Messung nicht',
      () async {
        platform.bodyMass = [
          scale('scale-1', today(7), 80.4),
          scale('own-1', today(9), 82, source: 'Gainer'),
        ];

        await sync.run();

        expect(await weights(), {'2026-12-09': 80.4});
      },
    );
  });

  group('Kriterium 3 und 4: Konfliktregel „Eingabe behalten“', () {
    test('ein von Hand eingegebenes Gewicht bleibt', () async {
      await saveManual('2026-12-09', 82);
      // Gainer schreibt die Eingabe selbst nach Health; das ändert nichts.
      platform.bodyMass = [
        scale('scale-1', today(7), 80.4),
        scale('own-1', today(8), 82, source: 'Gainer'),
      ];

      expect(await sync.run(), 0);
      expect(await sync.run(), 0);

      expect(await weights(), {'2026-12-09': 82});
      expect(await outboxCount(), 1);
    });

    test('ein früher übernommenes Gewicht ersetzt eine neuere Messung desselben Tages', () async {
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];
      await sync.run();

      platform.bodyMass = [
        scale('scale-1', today(7), 80.4),
        scale('scale-2', today(9), 80.1),
      ];
      expect(await sync.run(), 1);

      expect(await weights(), {'2026-12-09': 80.1});
    });

    test(
      'das Ledger erkennt die frühere Übernahme auch ohne die alte Probe',
      () async {
        platform.bodyMass = [scale('scale-1', today(7), 80.4)];
        await sync.run();

        // Die erste Messung wurde in Health gelöscht.
        platform.bodyMass = [scale('scale-2', today(9), 80.1)];
        expect(await sync.run(), 1);

        expect(await weights(), {'2026-12-09': 80.1});
      },
    );

    test('ein aus Health vorbelegtes und gespeichertes Gewicht gilt als Health-Wert', () async {
      await saveManual('2026-12-09', 80.4);
      platform.bodyMass = [
        scale('scale-1', today(7), 80.4),
        scale('scale-2', today(9), 80.1),
      ];

      expect(await sync.run(), 1);

      expect(await weights(), {'2026-12-09': 80.1});
    });

    test('gleiches Gewicht schreibt nichts', () async {
      await saveManual('2026-12-09', 80.4);
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];

      expect(await sync.run(), 0);

      expect(await outboxCount(), 1);
    });

    test(
      'übrige Felder des Check-ins bleiben beim Ersetzen erhalten',
      () async {
        await body.saveCheckIn(
          const DailyCheckInInput(
            localDate: '2026-12-09',
            weightKg: 80.4,
            caloriesKcal: 2500,
            proteinGrams: null,
            carbohydrateGrams: null,
            fatGrams: null,
            steps: 9000,
            sleepMinutes: 420,
          ),
        );
        platform.bodyMass = [
          scale('scale-1', today(7), 80.4),
          scale('scale-2', today(9), 80.1),
        ];

        await sync.run();

        final checkIn = (await body.read()).checkIns.single.value;
        expect(checkIn.weightKg, 80.1);
        expect(checkIn.caloriesKcal, 2500);
        expect(checkIn.steps, 9000);
        expect(checkIn.sleepMinutes, 420);
      },
    );
  });

  group('Kriterium 5: jüngste Messung und Zeitraum', () {
    test('je Tag gewinnt die jüngste Messung', () async {
      platform.bodyMass = [
        scale('scale-2', today(8), 80.2),
        scale('scale-1', today(7), 80.6),
      ];

      await sync.run();

      expect(await weights(), {'2026-12-09': 80.2});
    });

    test(
      'liest 90 Tage einschließlich heute und ignoriert ältere Messungen',
      () async {
        final first = DateTime(2026, 9, 11, 7); // heute − 89 Tage
        final tooOld = DateTime(2026, 9, 10, 23, 30); // heute − 90 Tage
        platform.bodyMass = [
          scale('old', tooOld, 83),
          scale('first', first, 82.5),
          scale('scale-1', today(7), 80.4),
        ];

        expect(await sync.run(), 2);

        expect(await weights(), {'2026-09-11': 82.5, '2026-12-09': 80.4});
        final read = platform.bodyMassReads.single;
        expect(read.from, DateTime(2026, 9, 11).toUtc());
        expect(read.to, now.toUtc());
      },
    );
  });

  group('Kriterium 6: Schalter', () {
    test('standardmäßig an', () async {
      expect(await setting.isEnabled(), isTrue);
      expect(await sync.enabled, isTrue);
    });

    test('aus: kein automatischer Import und kein Lesen', () async {
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];
      await setting.setEnabled(false);

      expect(await sync.run(), 0);

      expect(platform.bodyMassReads, isEmpty);
      expect((await body.read()).checkIns, isEmpty);
      expect(await setting.isEnabled(), isFalse);
    });

    test(
      'Einschalten fragt den Gewicht-Lesezugriff an und übernimmt',
      () async {
        flag.requested = false;
        await setting.setEnabled(false);
        platform.bodyMass = [scale('scale-1', today(7), 80.4)];

        expect(await sync.setEnabled(true), 1);

        expect(platform.healthAuthorizationRequests, 1);
        expect(flag.requested, isTrue);
        expect(await weights(), {'2026-12-09': 80.4});
      },
    );

    test(
      'Ausschalten während eines Laufs schreibt keinen weiteren Tag',
      () async {
        platform.bodyMass = [
          scale('day-1', DateTime(2026, 12, 7, 7), 81),
          scale('day-2', DateTime(2026, 12, 8, 7), 80.7),
          scale('day-3', today(7), 80.4),
        ];
        var commits = 0;
        body.beforeCheckInCommitForTesting = () async {
          // Der Nutzer schaltet aus, während der zweite Tag gespeichert wird.
          if (++commits == 2) await sync.setEnabled(false);
        };

        expect(await sync.run(), 1);

        expect(await weights(), {'2026-12-07': 81});
        expect(await outboxCount(), 1);
        expect(await setting.isEnabled(), isFalse);
      },
    );

    test('Ausschalten fragt nichts an', () async {
      flag.requested = false;

      expect(await sync.setEnabled(false), 0);

      expect(platform.healthAuthorizationRequests, 0);
      expect(flag.requested, isFalse);
    });

    test('scheitert das Speichern beim Ausschalten, bleibt die Übernahme '
        'an', () async {
      final failing = MemoryHealthWeightAutoImportSetting()
        ..saveError = StateError('Speichern gescheitert');
      final withFailingSetting = HealthWeightSync(
        platform: platform,
        authorization: HealthAuthorization(
          platform: platform,
          weightReadRequested: flag,
        ),
        body: body,
        setting: failing,
        clock: () => now,
      );
      addTearDown(withFailingSetting.dispose);
      await withFailingSetting.onPullCompleted(
        withFailingSetting.foregroundPhase,
      );

      await expectLater(
        withFailingSetting.setEnabled(false),
        throwsA(isA<StateError>()),
      );
      expect(await withFailingSetting.enabled, isTrue);

      platform.bodyMass = [scale('scale-1', today(7), 80.4)];
      expect(await withFailingSetting.run(), 1);
      expect(await weights(), {'2026-12-09': 80.4});
    });
  });

  group('Kriterium 7: Berechtigung nur nach früherer Nutzeraktion', () {
    test(
      'ohne frühere Anfrage: keine Anfrage, kein Lesen, kein Import',
      () async {
        flag.requested = false;
        platform.bodyMass = [scale('scale-1', today(7), 80.4)];

        sync.activate();
        expect(await sync.run(), 0);

        expect(platform.healthAuthorizationRequests, 0);
        expect(platform.healthAuthorizationRequests, 0);
        expect(platform.bodyMassReads, isEmpty);
        expect((await body.read()).checkIns, isEmpty);
      },
    );

    test('der Health-Dialog im Check-in setzt den Merker', () async {
      final requested = MemoryHealthImportAuthorizationFlag();
      final coordinator = CheckInHealthCoordinator(
        platform: platform,
        authorization: HealthAuthorization(
          platform: platform,
          weightReadRequested: requested,
        ),
        accountId: _account,
        clock: () => now,
      );

      await coordinator.readSteps('2026-12-09');
      expect(requested.requested, isFalse);

      await coordinator.load('2026-12-09');
      expect(requested.requested, isTrue);
    });

    test('der manuelle Gewichtsimport setzt den Merker', () async {
      final requested = MemoryHealthImportAuthorizationFlag();
      final coordinator = HealthReviewCoordinator(
        store: store,
        bodyRepository: body,
        platform: platform,
        accountId: _account,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: _account, generation: 1),
        authorization: HealthAuthorization(
          platform: platform,
          weightReadRequested: requested,
        ),
        clock: () => now,
      );

      await coordinator.prepareWeightReview(
        fromLocalDate: '2026-12-09',
        toLocalDate: '2026-12-09',
      );

      expect(requested.requested, isTrue);
    });

    test(
      'Fehler und fehlendes Apple Health werden still übersprungen',
      () async {
        platform
          ..bodyMass = [scale('scale-1', today(7), 80.4)]
          ..readError = StateError('kein Zugriff');
        expect(await sync.run(), 0);

        platform
          ..readError = null
          ..available = false;
        expect(await sync.run(), 0);
        expect((await body.read()).checkIns, isEmpty);
      },
    );
  });

  group('Aufwand je Lauf', () {
    test('beibehaltene Tage lesen die Check-ins einmal je Lauf', () async {
      final samples = <BodyMassSample>[];
      for (var offset = 0; offset < 30; offset++) {
        final day = DateTime(2026, 12, 9 - offset, 7);
        await saveManual(
          '${day.year}-${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
          82,
        );
        samples.add(scale('scale-$offset', day, 80.4));
      }
      platform.bodyMass = samples;
      final outbox = await outboxCount();
      store.checkInScans = 0;

      expect(await sync.run(), 0);
      expect(store.checkInScans, 1);
      expect(await sync.run(), 0);
      expect(store.checkInScans, 2);

      expect(await outboxCount(), outbox);
      // Nichts als übernommen vermerkt: Ändert sich ein Check-in später,
      // bleibt die Probe übernehmbar.
      expect(await store.readSyncMetadata(_ledgerKey), isNull);
    });

    test('nur geänderte Tage lesen zusätzlich', () async {
      await saveManual('2026-12-08', 82);
      platform.bodyMass = [
        scale('kept', DateTime(2026, 12, 8, 7), 80.4),
        scale('new', today(7), 80.2),
      ];
      store.checkInScans = 0;

      expect(await sync.run(), 1);

      expect(store.checkInScans, 2);
      expect(await weights(), {'2026-12-08': 82, '2026-12-09': 80.2});
    });

    test('ein beibehaltener Tag wird übernommen, sobald sein Gewicht ein '
        'Health-Wert ist', () async {
      await saveManual('2026-12-09', 82);
      platform.bodyMass = [
        scale('scale-1', today(7), 80.6),
        scale('scale-2', today(8), 80.2),
      ];
      expect(await sync.run(), 0);

      // Der Nutzer übernimmt im Check-in den Wert der ersten Messung.
      await saveManual('2026-12-09', 80.6);

      expect(await sync.run(), 1);
      expect(await weights(), {'2026-12-09': 80.2});
    });
  });

  group('Kriterium 8: Ledger und gleichzeitige Auslöser', () {
    test('ein zweiter Lauf übernimmt dieselbe Probe nicht doppelt', () async {
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];

      expect(await sync.run(), 1);
      expect(await sync.run(), 0);

      expect(await outboxCount(), 1);
      expect((await body.read()).checkIns, hasLength(1));
    });

    test('eine schon manuell importierte Probe ist bekannt', () async {
      await body.importHealthWeight(
        probeId: 'scale-1',
        localDate: '2026-12-09',
        weightKg: 80.4,
        replaceExistingCheckIn: false,
        sessionGuard: () => true,
      );
      platform.bodyMass = [scale('scale-1', today(7), 80.4)];

      expect(await sync.run(), 0);

      expect(await outboxCount(), 1);
    });

    test('gleichzeitige Auslöser laufen nur einmal', () async {
      final gate = Completer<void>();
      platform
        ..bodyMass = [scale('scale-1', today(7), 80.4)]
        ..bodyMassGate = gate.future;

      final first = sync.run();
      final second = sync.run();
      sync.activate();
      await Future<void>.delayed(Duration.zero);
      gate.complete();

      expect(await first, 1);
      expect(await second, 1);
      expect(platform.bodyMassReads, hasLength(1));
      expect(await outboxCount(), 1);
    });

    test('nach Kontowechsel wird nichts geschrieben', () async {
      var active = true;
      final guarded = HealthWeightSync(
        platform: platform,
        authorization: HealthAuthorization(
          platform: platform,
          weightReadRequested: flag,
        ),
        body: body,
        setting: setting,
        clock: () => now,
        isActive: () => active,
      );
      final gate = Completer<void>();
      platform
        ..bodyMass = [scale('scale-1', today(7), 80.4)]
        ..bodyMassGate = gate.future;

      final run = guarded.onPullCompleted(guarded.foregroundPhase);
      await Future<void>.delayed(Duration.zero);
      active = false;
      gate.complete();

      expect(await run, 0);
      expect((await body.read()).checkIns, isEmpty);
      await guarded.dispose();
    });
  });
}
