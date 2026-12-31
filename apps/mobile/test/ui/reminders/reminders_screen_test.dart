import 'dart:async' show Completer;
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/reminder_scheduler.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/reminders/reminders_more_section.dart';
import 'package:gainer_mobile/ui/features/reminders/reminders_screen.dart';

import '../../data/services/native/reminder_test_support.dart';
import '../training/training_test_support.dart';

const _deniedHint = 'Mitteilungen sind für Gainer ausgeschaltet.';
const _saveError = 'Die Einstellung konnte nicht gespeichert werden.';

void main() {
  late FakeReminderPlatform platform;
  late FakeReminderRepository repository;

  setUp(() {
    platform = FakeReminderPlatform();
    repository = FakeReminderRepository();
  });

  ReminderScheduler createScheduler() => ReminderScheduler(
    platform: platform,
    repository: repository,
    isActive: () => true,
    workoutChanges: ValueNotifier(0),
    activeWorkoutId: () => null,
    clock: () => DateTime(2026, 10, 21, 12),
  );

  Future<ReminderScheduler> open(
    WidgetTester tester, {
    double textScale = 1,
    Widget Function(ReminderScheduler)? home,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scheduler = createScheduler();
    await scheduler.activate();
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: home?.call(scheduler) ?? RemindersScreen(scheduler: scheduler),
      ),
    );
    await tester.pumpAndSettle();
    return scheduler;
  }

  /// Beendet die Timer des Planers vor dem Testende.
  Future<void> close(WidgetTester tester, ReminderScheduler scheduler) async {
    await tester.pumpWidget(const SizedBox());
    await disposeScheduler(tester, scheduler);
  }

  Finder toggle(ReminderKind kind) => find.descendant(
    of: find.byKey(ValueKey('reminder-${kind.id}')),
    matching: find.byType(GainerSwitch),
  );
  bool isOn(WidgetTester tester, ReminderKind kind) =>
      tester.widget<GainerSwitch>(toggle(kind)).value;
  Finder time(ReminderKind kind) =>
      find.byKey(ValueKey('reminder-time-${kind.id}'));

  void enable(ReminderKind kind) => repository.preferences = repository
      .preferences
      .change(kind, enabled: true);

  testWidgets('beim ersten Einschalten fragt iOS einmal; danach stehen '
      'Uhrzeit und Zahl in „Mehr“', (tester) async {
    platform.status = NotificationPermission.notDetermined;
    final scheduler = await open(
      tester,
      home: (scheduler) => CupertinoPageScaffold(
        child: SafeArea(child: RemindersMoreSection(scheduler: scheduler)),
      ),
    );
    expect(find.text('Aus'), findsOneWidget);
    await tester.tap(find.text('Erinnerungen'));
    await tester.pumpAndSettle();
    expect(platform.requests, 0);
    expect(find.text('Uhrzeit'), findsNothing);

    await tester.tap(toggle(ReminderKind.checkIn));
    await tester.pumpAndSettle();
    expect(platform.requests, 1);
    expect(isOn(tester, ReminderKind.checkIn), isTrue);
    expect(repository.preferences[ReminderKind.checkIn].enabled, isTrue);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text(_deniedHint), findsNothing);

    await tester.tap(find.bySemanticsLabel('Zurück').last);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await close(tester, scheduler);
  });

  testWidgets('„Jahresrückblick“ ist anfangs an, aber erst nach der '
      'iOS-Frage aktiv', (tester) async {
    repository.preferences = ReminderPreferences.defaults;
    platform.status = NotificationPermission.notDetermined;
    final scheduler = await open(
      tester,
      home: (scheduler) => CupertinoPageScaffold(
        child: SafeArea(child: RemindersMoreSection(scheduler: scheduler)),
      ),
    );
    expect(find.text('Aus'), findsOneWidget);
    await tester.tap(find.text('Erinnerungen'));
    await tester.pumpAndSettle();
    expect(find.text('Einmal im Januar'), findsOneWidget);
    expect(isOn(tester, ReminderKind.yearReview), isFalse);
    expect(platform.requests, 0);

    await tester.tap(toggle(ReminderKind.checkIn));
    await tester.pumpAndSettle();
    expect(isOn(tester, ReminderKind.yearReview), isTrue);
    expect(find.text('11:00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Zurück').last);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    await close(tester, scheduler);
  });

  testWidgets('„Mehr“ zeigt „Aus“, bis die Erlaubnis gelesen ist', (
    tester,
  ) async {
    repository.preferences = ReminderPreferences.defaults;
    final scheduler = createScheduler();
    await tester.pumpWidget(
      trainingTestApp(home: RemindersMoreSection(scheduler: scheduler)),
    );
    expect(find.text('Aus'), findsOneWidget);
    await scheduler.readPermission();
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('abgelehnt bleibt der Schalter aus und der Hinweis führt in die '
      'Einstellungen; die Rückkehr prüft neu', (tester) async {
    platform
      ..status = NotificationPermission.notDetermined
      ..grants = false;
    final scheduler = await open(tester);
    await tester.tap(toggle(ReminderKind.training));
    await tester.pumpAndSettle();
    expect(isOn(tester, ReminderKind.training), isFalse);
    expect(repository.preferences.anyEnabled, isFalse);
    expect(find.text(_deniedHint), findsOneWidget);
    await tester.tap(find.text('iOS-Einstellungen öffnen'));
    await tester.pumpAndSettle();
    expect(platform.settingsOpened, 1);

    platform.status = NotificationPermission.authorized;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(_deniedHint), findsNothing);
    await close(tester, scheduler);
  });

  testWidgets('später entzogen: Hinweis, die Wahl bleibt', (tester) async {
    platform.status = NotificationPermission.denied;
    enable(ReminderKind.checkIn);
    final scheduler = await open(tester);
    expect(find.text(_deniedHint), findsOneWidget);
    expect(isOn(tester, ReminderKind.checkIn), isTrue);
    expect(platform.requests, 0);
    await close(tester, scheduler);
  });

  testWidgets('Training ist ohne feste Tage gesperrt, die Wahl bleibt', (
    tester,
  ) async {
    enable(ReminderKind.training);
    repository.availability = ReminderTrainingAvailability.sequence;
    var scheduler = await open(tester);
    expect(find.text('Nur mit festen Tagen oder Zyklus'), findsOneWidget);
    expect(isOn(tester, ReminderKind.training), isFalse);
    expect(
      tester.widget<GainerSwitch>(toggle(ReminderKind.training)).onChanged,
      isNull,
    );
    expect(time(ReminderKind.training), findsNothing);
    expect(scheduler.state.value.activeCount, 0);
    expect(repository.preferences[ReminderKind.training].enabled, isTrue);
    await close(tester, scheduler);

    repository.availability = ReminderTrainingAvailability.noSchedule;
    scheduler = await open(tester);
    expect(find.text('Lege zuerst einen Rhythmus an'), findsOneWidget);
    await close(tester, scheduler);

    repository.availability = ReminderTrainingAvailability.available;
    scheduler = await open(tester);
    expect(isOn(tester, ReminderKind.training), isTrue);
    await close(tester, scheduler);
  });

  testWidgets('scheitert das Speichern, springt der Schalter zurück und die '
      'Seite meldet es, auch beim zweiten Mal', (tester) async {
    final scheduler = await open(tester);
    repository.saveError = StateError('voll');
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.tap(toggle(ReminderKind.checkIn));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(_saveError), findsOneWidget);
      expect(isOn(tester, ReminderKind.checkIn), isFalse);
      await tester.pumpAndSettle(gainerConfirmationDuration * 2);
    }
    await close(tester, scheduler);
  });

  testWidgets('„Uhrzeit“ öffnet die Auswahl, höchstens eine; eine Änderung '
      'gilt sofort und bleibt nach Aus und An', (tester) async {
    enable(ReminderKind.training);
    enable(ReminderKind.checkIn);
    final scheduler = await open(tester);
    await tester.tap(time(ReminderKind.training));
    await tester.pumpAndSettle();
    expect(find.byType(GainerTimeOfDayPicker), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: time(ReminderKind.checkIn),
        matching: find.text('Uhrzeit'),
      ),
    );
    await tester.pumpAndSettle();
    final picker = tester.widget<GainerTimeOfDayPicker>(
      find.byType(GainerTimeOfDayPicker),
    );
    expect(picker.minuteOfDay, 8 * 60);
    picker.onChanged(7 * 60 + 11);
    await tester.pumpAndSettle();
    expect(repository.preferences[ReminderKind.checkIn].minuteOfDay, 431);
    expect(find.text('07:11'), findsWidgets);

    await tester.tap(toggle(ReminderKind.checkIn));
    await tester.pumpAndSettle();
    expect(find.byType(GainerTimeOfDayPicker), findsNothing);
    await tester.tap(toggle(ReminderKind.checkIn));
    await tester.pumpAndSettle();
    expect(find.text('07:11'), findsOneWidget);
    await close(tester, scheduler);
  });

  testWidgets('Stunde und Minute gelten beide, auch wenn die Stunde noch '
      'speichert', (tester) async {
    enable(ReminderKind.checkIn);
    final scheduler = await open(tester);
    await tester.tap(time(ReminderKind.checkIn));
    await tester.pumpAndSettle();
    repository.saveGate = Completer();
    final picker = find.byType(GainerTimeOfDayPicker);
    await tester.tap(find.descendant(of: picker, matching: find.text('17')));
    await tester.pump();
    await tester.tap(find.descendant(of: picker, matching: find.text('30')));
    await tester.pump();
    repository.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(
      repository.preferences[ReminderKind.checkIn].minuteOfDay,
      17 * 60 + 30,
    );
    await close(tester, scheduler);
  });

  testWidgets('die offene Seite folgt dem Rhythmus, auch wenn alles aus ist', (
    tester,
  ) async {
    final scheduler = await open(tester);
    bool locked() =>
        tester.widget<GainerSwitch>(toggle(ReminderKind.training)).onChanged ==
        null;
    expect(locked(), isFalse);
    repository
      ..availability = ReminderTrainingAvailability.sequence
      ..announceChange();
    await tester.pumpAndSettle();
    expect(locked(), isTrue);
    repository.availability = ReminderTrainingAvailability.available;
    scheduler.requestRefresh();
    await tester.pumpAndSettle();
    expect(locked(), isFalse);
    await close(tester, scheduler);
  });

  testWidgets('ein Ladefehler bietet einen neuen Versuch', (tester) async {
    repository.readError = StateError('gesperrt');
    final scheduler = await open(tester);
    expect(
      find.text('Die Erinnerungen konnten nicht geladen werden.'),
      findsOneWidget,
    );
    repository.readError = null;
    await tester.tap(find.byType(GainerPillButton));
    await tester.pumpAndSettle();
    expect(toggle(ReminderKind.training), findsOneWidget);
    await close(tester, scheduler);
  });

  for (final scale in [1.0, 1.45, 2.0, 3.0]) {
    testWidgets('VoiceOver und Textgröße $scale', (tester) async {
      final semantics = tester.ensureSemantics();
      enable(ReminderKind.training);
      platform.status = NotificationPermission.denied;
      final scheduler = await open(tester, textScale: scale);
      expect(tester.takeException(), isNull);
      final row = tester.getSemantics(toggle(ReminderKind.training));
      expect(row.label, 'Training\nNur an geplanten Trainingstagen');
      expect(row.flagsCollection.isToggled, Tristate.isTrue);
      expect(
        find.bySemanticsLabel('Uhrzeit für Training, 17:00'),
        findsOneWidget,
      );
      final text = tester.getRect(find.text('Nur an geplanten Trainingstagen'));
      final control = tester.getRect(toggle(ReminderKind.training));
      expect(control.top >= text.bottom, scale >= 1.5);
      semantics.dispose();
      await close(tester, scheduler);
    });
  }
}
