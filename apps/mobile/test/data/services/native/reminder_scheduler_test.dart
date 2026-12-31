import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/week_review_source.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/data/repositories/reminders/reminder_repository.dart';
import 'package:gainer_mobile/data/services/native/reminder_scheduler.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../../ui/calendar/calendar_test_support.dart';
import '../../../ui/year_review/year_review_ui_test_support.dart';
import 'reminder_test_support.dart';

const _today = 'check-in.2026-10-21';
const _tomorrow = 'check-in.2026-10-22';
const _collect = Duration(seconds: 3);

class _Fixture {
  _Fixture();

  final platform = FakeReminderPlatform();
  final repository = FakeReminderRepository();
  final workoutChanges = _Changes();
  String? workoutId;
  DateTime now = DateTime(2026, 10, 21, 7);
  bool sessionActive = true;

  late final ReminderScheduler scheduler = ReminderScheduler(
    platform: platform,
    repository: repository,
    isActive: () => sessionActive,
    workoutChanges: workoutChanges,
    activeWorkoutId: () => workoutId,
    clock: () => now,
  );

  /// „Check-in“ um 8 Uhr ist an.
  Future<void> start(WidgetTester tester, {bool enabled = true}) async {
    repository.preferences = remindersOff.change(
      ReminderKind.checkIn,
      enabled: enabled,
    );
    await scheduler.activate();
    await tester.pump();
  }
}

/// Ortszeit mit festem UTC-Versatz, unabhängig von der Zone des Rechners.
class _ZonedTime extends Fake implements DateTime {
  _ZonedTime(this._local, this.timeZoneOffset);

  final DateTime _local;

  @override
  final Duration timeZoneOffset;

  @override
  int get year => _local.year;

  @override
  int get month => _local.month;

  @override
  int get day => _local.day;

  @override
  int get microsecondsSinceEpoch => _local.microsecondsSinceEpoch;
}

/// Zählt, wie oft die Trainingstage gelesen werden.
class _CountingYearReview extends FakeYearReviewSource {
  _CountingYearReview() : super(smallYearInput());

  int days = 5;

  @override
  Future<int> readTrainingDays(int year) async {
    reads++;
    return days;
  }
}

class _Changes extends ChangeNotifier {
  void notify() => notifyListeners();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('plant beim Öffnen und nach einer lokalen Änderung einmal für '
      'mehrere Auslöser', (tester) async {
    final f = _Fixture();
    await f.start(tester);
    expect(f.platform.pending, contains(_today));
    expect(f.platform.pending, hasLength(14));
    expect(f.platform.replaceCalls, 1);

    // Der Check-in von heute ist gesichert; eine zugestellte verschwindet.
    f.platform.delivered = {_today};
    f.repository.facts = const ReminderFacts(checkInDays: {'2026-10-21'});
    f.repository
      ..announceChange()
      ..announceChange();
    await tester.pump(_collect);
    expect(f.platform.pending, isNot(contains(_today)));
    expect(f.platform.pending, contains(_tomorrow));
    expect(f.platform.delivered, isEmpty);
    expect(f.platform.replaceCalls, 2);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('ist alles aus, liest die App keine Anlässe und startet keine '
      'Timer', (tester) async {
    final f = _Fixture();
    f.platform.pending = {_today};
    await f.start(tester, enabled: false);
    expect(f.platform.pending, isEmpty);
    f.repository.announceChange();
    await tester.pump(const Duration(minutes: 5));
    expect(f.platform.replaceCalls, 1);
    expect(f.repository.factReads, 0);
    // Ohne `dispose` meldet der Test offene Timer; hier darf keiner offen sein.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('nur ein anderes laufendes Training plant neu', (tester) async {
    final f = _Fixture();
    await f.start(tester);
    f.workoutChanges.notify();
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 1);
    f.workoutId = 'w';
    f.workoutChanges.notify();
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 2);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('vor dem Hintergrund plant die App sofort', (tester) async {
    final f = _Fixture();
    await f.start(tester);
    f.repository.announceChange();
    await tester.pump();
    expect(f.platform.replaceCalls, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(f.platform.replaceCalls, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 3);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('ein neuer Tag plant neu, ohne dass sich Daten ändern', (
    tester,
  ) async {
    final f = _Fixture();
    await f.start(tester);
    await tester.pump(const Duration(minutes: 3));
    expect(f.platform.replaceCalls, 1);
    f.now = DateTime(2026, 10, 22, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 2);
    expect(f.platform.pending, contains('check-in.2026-11-04'));
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('ein anderer UTC-Versatz am selben Tag plant einmal neu, die '
      'Ortszeit bleibt', (tester) async {
    final f = _Fixture();
    f.now = _ZonedTime(DateTime(2026, 10, 21, 7), const Duration(hours: 2));
    await f.start(tester);
    final before = f.platform.pending;
    f.now = _ZonedTime(DateTime(2026, 10, 21, 7), const Duration(hours: 1));
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 2);
    expect(f.platform.pending, before);
    await tester.pump(const Duration(minutes: 3));
    expect(f.platform.replaceCalls, 2);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('las die Seite vor dem Aktivieren, erkennt die App den neuen '
      'Tag trotzdem', (tester) async {
    final f = _Fixture();
    f.repository.preferences = ReminderPreferences.defaults.change(
      ReminderKind.checkIn,
      enabled: true,
    );
    await f.scheduler.refreshState();
    await f.scheduler.activate();
    f.now = DateTime(2026, 10, 22, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(_collect);
    expect(f.platform.replaceCalls, 2);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('ein Fehler beim Planen lässt die Einstellung stehen; der '
      'nächste Auslöser holt es ohne Dopplung nach', (tester) async {
    final f = _Fixture();
    await f.start(tester, enabled: false);
    f.platform.replaceError = StateError('nativ');
    await f.scheduler.change(ReminderKind.checkIn, enabled: true);
    await tester.pump(_collect);
    expect(f.platform.pending, isEmpty);
    expect(f.scheduler.state.value.isActive(ReminderKind.checkIn), isTrue);
    f.platform.replaceError = null;
    f.repository.announceChange();
    await tester.pump(_collect);
    expect(f.platform.pending, hasLength(14));
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('scheitert das Speichern, bleibt der alte Stand', (tester) async {
    final f = _Fixture();
    await f.start(tester);
    f.repository.saveError = StateError('voll');
    await expectLater(
      f.scheduler.change(ReminderKind.checkIn, enabled: false),
      throwsStateError,
    );
    expect(f.scheduler.state.value.isActive(ReminderKind.checkIn), isTrue);
    f.repository.saveError = null;
    await f.scheduler.change(ReminderKind.checkIn, enabled: false);
    await tester.pump(_collect);
    expect(f.platform.pending, isEmpty);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('zwei schnelle Änderungen gehen beide ein', (tester) async {
    final f = _Fixture();
    await f.start(tester, enabled: false);
    await Future.wait([
      f.scheduler.change(ReminderKind.checkIn, enabled: true),
      f.scheduler.change(ReminderKind.training, enabled: true),
    ]);
    expect(f.repository.preferences[ReminderKind.checkIn].enabled, isTrue);
    expect(f.repository.preferences[ReminderKind.training].enabled, isTrue);
    await tester.pump(_collect);
    await disposeScheduler(tester, f.scheduler);
  });

  testWidgets('ohne Erlaubnis ist nichts geplant, die Wahl bleibt', (
    tester,
  ) async {
    final f = _Fixture();
    f.platform.status = NotificationPermission.denied;
    f.platform.pending = {_today};
    await f.start(tester);
    expect(f.platform.pending, isEmpty);
    expect(f.scheduler.state.value.activeCount, 1);
    f.platform.status = NotificationPermission.authorized;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(_collect);
    expect(f.platform.pending, contains(_today));
    await disposeScheduler(tester, f.scheduler);
  });

  test(
    'das Ende der Sitzung während des Planens entfernt alles; ein '
    'verspäteter Lauf ändert die Erinnerungen des nächsten Kontos nicht',
    () async {
      final a = _Fixture();
      a.platform.replaceGate = Completer();
      a.repository.preferences = ReminderPreferences.defaults.change(
        ReminderKind.checkIn,
        enabled: true,
      );
      unawaited(a.scheduler.activate());
      await pumpEventQueue();
      expect(a.platform.replaceCalls, 1);

      a.sessionActive = false;
      final disposed = a.scheduler.dispose();
      await pumpEventQueue();
      expect(a.platform.clearCalls, 1);

      // Konto B plant, während der Lauf von A noch hängt.
      final second = await a.platform.beginSession();
      a.platform.pending = {'week-review.2026-10-26'};
      a.platform.replaceGate!.complete();
      await pumpEventQueue();
      await disposed;
      expect(a.platform.pending, {'week-review.2026-10-26'});
      expect(a.platform.generation, second);
    },
  );

  group('Jahresrückblick', () {
    _Fixture atNewYear() => _Fixture()
      ..now = DateTime(2027, 1, 1, 9)
      ..repository.preferences = ReminderPreferences.defaults
      ..repository.facts = const ReminderFacts(
        openYearReview: OpenYearReview(year: 2026),
      );
    const id = 'year-review.2027-01-01';

    testWidgets('kommt einmal: Nach dem Termin plant die App keine zweite, '
        'auch nicht nach Aus und An', (tester) async {
      final f = atNewYear();
      await f.scheduler.activate();
      await tester.pump();
      expect(f.platform.pending, {id});
      expect(f.repository.yearReviewTime, DateTime(2027, 1, 1, 11));

      f
        ..now = DateTime(2027, 1, 1, 12)
        ..platform.pending = {}
        ..platform.delivered = {id};
      f.scheduler.requestRefresh();
      await tester.pump(_collect);
      expect(f.platform.pending, isEmpty);
      expect(f.platform.delivered, {id});

      for (final enabled in [false, true]) {
        await f.scheduler.change(
          ReminderKind.yearReview,
          enabled: enabled,
          minuteOfDay: 20 * 60,
        );
        await tester.pump(_collect);
        expect(f.platform.pending, isEmpty);
      }
      await disposeScheduler(tester, f.scheduler);
    });

    testWidgets('ausgeschaltet oder ohne Erlaubnis verfällt der Termin und '
        'wird danach nachgeholt', (tester) async {
      final f = atNewYear();
      await f.scheduler.activate();
      await tester.pump();
      f.platform.status = NotificationPermission.denied;
      f.scheduler.requestRefresh();
      await tester.pump(_collect);
      expect(f.platform.pending, isEmpty);
      expect(f.repository.yearReviewTime, isNull);
      expect(f.platform.requests, 0);

      f
        ..now = DateTime(2027, 1, 5, 12)
        ..platform.status = NotificationPermission.authorized;
      f.scheduler.requestRefresh();
      await tester.pump(_collect);
      expect(f.platform.pending, {'year-review.2027-01-06'});

      await f.scheduler.change(ReminderKind.yearReview, enabled: false);
      await tester.pump(_collect);
      expect(f.platform.pending, isEmpty);
      expect(f.repository.yearReviewTime, isNull);
      await disposeScheduler(tester, f.scheduler);
    });

    testWidgets('Abmelden vor dem Termin lässt ihn nachholen, danach nicht', (
      tester,
    ) async {
      final before = atNewYear();
      await before.scheduler.activate();
      await disposeScheduler(tester, before.scheduler);
      expect(before.platform.pending, isEmpty);
      expect(before.repository.yearReviewTime, isNull);

      final after = atNewYear();
      await after.scheduler.activate();
      after.now = DateTime(2027, 1, 1, 11);
      await disposeScheduler(tester, after.scheduler);
      expect(after.repository.yearReviewTime, DateTime(2027));
    });

    testWidgets('scheitert das Planen, holt ein späterer Lauf sie nach', (
      tester,
    ) async {
      final f = atNewYear()..now = DateTime(2027, 1, 5, 9);
      f.platform.replaceError = StateError('voll');
      await f.scheduler.activate();
      await tester.pump();
      expect(f.repository.yearReviewTime, isNull);

      f
        ..platform.replaceError = null
        ..now = DateTime(2027, 1, 5, 12);
      f.scheduler.requestRefresh();
      await tester.pump(_collect);
      expect(f.platform.pending, {'year-review.2027-01-06'});
      await disposeScheduler(tester, f.scheduler);
    });

    testWidgets('springt die Ortszeit nach dem Termin zurück, kommt keine '
        'zweite', (tester) async {
      final f = atNewYear();
      await f.scheduler.activate();
      await tester.pump();
      f
        ..now = DateTime(2027, 1, 1, 12)
        ..platform.pending = {}
        ..platform.delivered = {id};
      f.scheduler.requestRefresh();
      await tester.pump(_collect);

      f.now = DateTime(2027, 1, 1, 6);
      f.scheduler.requestRefresh();
      await tester.pump(_collect);
      expect(f.platform.pending, isEmpty);
      expect(f.platform.delivered, {id});
      await disposeScheduler(tester, f.scheduler);
    });
  });

  testWidgets('ein Start ohne Konto räumt auf', (tester) async {
    final platform = FakeReminderPlatform()
      ..pending = {_today}
      ..delivered = {_tomorrow};
    await ReminderScheduler.clearWithoutAccount(platform);
    expect(platform.pending, isEmpty);
    expect(platform.delivered, isEmpty);
  });

  group('Anlässe aus dem lokalen Speicher', () {
    final monday = LocalDay(2026, 10, 19);

    test('Einstellungen bleiben gespeichert; gelesen wird nur, was an ist; '
        'gesehene und leere Wochen entfallen', () async {
      final harness = await CalendarHarness.create();
      addTearDown(harness.dispose);
      final repository = ReminderRepository(
        training: harness.repository,
        weekReview: harness.weekReview(),
        yearReview: LocalYearReviewSource(training: harness.repository),
      );
      expect(await repository.readPreferences(), ReminderPreferences.defaults);
      expect(
        await repository.readTrainingAvailability(),
        ReminderTrainingAvailability.noSchedule,
      );
      final all = ReminderKind.values.fold(
        ReminderPreferences.defaults,
        (preferences, kind) => preferences.change(kind, enabled: true),
      );
      await repository.savePreferences(all);
      expect(await repository.readPreferences(), all);

      final plan = await harness.plan('Beine');
      await harness.cycle([plan.planId, null]);
      expect(
        await repository.readTrainingAvailability(),
        ReminderTrainingAvailability.available,
      );
      await harness.checkIn(calendarToday);
      Future<ReminderFacts> read(ReminderPreferences preferences) => repository
          .readFacts(preferences, today: calendarToday, workoutRunning: false);
      var facts = await read(all);
      expect(facts.checkInDays, {'2026-10-22'});
      expect(facts.projection!.day(calendarToday).trainings, hasLength(1));
      expect(facts.openReviewWeeks, {monday});

      await harness.weekReview().markSeen(monday);
      expect((await read(all)).openReviewWeeks, isEmpty);

      facts = await read(ReminderPreferences.defaults);
      expect(facts.projection, isNull);
      expect(facts.checkInDays, isEmpty);
    });

    test('ein Jahresrückblick ist nur um Neujahr offen, bis er geöffnet oder '
        'ausgeblendet ist; der Termin bleibt gespeichert', () async {
      final harness = await CalendarHarness.create();
      addTearDown(harness.dispose);
      final source = _CountingYearReview();
      final repository = ReminderRepository(
        training: harness.repository,
        weekReview: harness.weekReview(),
        yearReview: source,
      );
      Future<OpenYearReview?> open(LocalDay today) async =>
          (await repository.readFacts(
            ReminderPreferences.defaults,
            today: today,
            workoutRunning: false,
          )).openYearReview;

      expect(await open(LocalDay(2026, 12, 18)), isNull);
      expect(await open(LocalDay(2027, 2, 1)), isNull);
      expect(source.reads, 0);

      final january = LocalDay(2027, 1, 5);
      expect((await open(LocalDay(2026, 12, 19)))?.year, 2026);
      expect((await open(january))?.year, 2026);
      source.days = 4;
      expect(await open(january), isNull);
      source.days = 5;

      final planned = DateTime(2027, 1, 5, 11);
      final before = DateTime(2027, 1, 5, 9);
      await repository.saveYearReviewTime(planned, now: before);
      expect((await open(january))?.plannedFor, planned);
      await repository.saveYearReviewTime(null, now: before);
      expect((await open(january))?.plannedFor, isNull);
      await repository.saveYearReviewTime(planned, now: before);
      await repository.saveYearReviewTime(null, now: planned);
      expect((await open(january))?.plannedFor, DateTime(2027, 1, 5));

      source.seenYear = 2026;
      expect(await open(january), isNull);
      source
        ..seenYear = null
        ..dismissedYear = 2026;
      expect(await open(january), isNull);
    });

    test('das Ansehen der Rückschau meldet sich nach dem Speichern', () async {
      final harness = await CalendarHarness.create();
      addTearDown(harness.dispose);
      var seen = 0;
      final source = LocalWeekReviewSource(
        training: harness.repository,
        onSeen: () => seen++,
      );
      await source.markSeen(monday);
      expect(seen, 1);
      expect((await source.read()).seenWeek, monday);
    });
  });
}
