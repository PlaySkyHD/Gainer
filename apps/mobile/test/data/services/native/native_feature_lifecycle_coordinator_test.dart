import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/native/native_feature_lifecycle_coordinator.dart';
import 'package:gainer_mobile/data/services/native/today_widget_publisher.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../../../ui/calendar/calendar_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('session end tombstones the neutral extension snapshot', () async {
    final session = await _Session.create();

    session.coordinator.activate();
    await session.coordinator.todayWidget.flush();
    await session.coordinator.disposeForSessionEnd();

    final published = session.snapshots.published;
    expect(published, hasLength(1));
    expect(published.single.availableRoutes, {
      'training',
      'checkIn',
      'nutrition',
    });
    expect(session.snapshots.today, hasLength(1));
    expect(
      session.snapshots.cleared.single,
      greaterThan(session.snapshots.today.single.generation),
    );
    await session.dispose();
  });

  test('nothing is published after the session ended', () async {
    final session = await _Session.create();
    final coordinator = session.coordinator..activate();
    await coordinator.todayWidget.flush();

    // Eine Änderung ist beim Abmelden noch vorgemerkt.
    coordinator.onSyncFinished();
    final ending = coordinator.disposeForSessionEnd();
    coordinator.onSyncFinished();
    coordinator.didChangeAppLifecycleState(AppLifecycleState.paused);
    await ending;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(session.snapshots.today, hasLength(1));
    expect(session.snapshots.order.last, 'clear');
    await session.dispose();
  });

  test('returning to the app publishes changed values at once', () async {
    final session = await _Session.create();
    final coordinator = session.coordinator..activate();
    await coordinator.todayWidget.flush();

    await session.calendar.food(LocalDay(2026, 10, 22), kcal: 500);
    coordinator.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await coordinator.todayWidget.flush();

    expect(session.snapshots.today.last.snapshot.energyEatenKcal, 500);
    await coordinator.disposeForSessionEnd();
    await session.dispose();
  });
}

class _Session {
  _Session._(this.calendar, this.database, this.snapshots, this.coordinator);

  final CalendarHarness calendar;
  final LocalDatabase database;
  final _Snapshots snapshots;
  final NativeFeatureLifecycleCoordinator coordinator;

  static Future<_Session> create() async {
    final calendar = await CalendarHarness.create();
    final database = LocalDatabase(NativeDatabase.memory());
    final snapshots = _Snapshots();
    return _Session._(
      calendar,
      database,
      snapshots,
      NativeFeatureLifecycleCoordinator(
        installationDatabase: database,
        body: _Body(),
        nutrition: _Nutrition(),
        snapshots: snapshots,
        haptics: _Haptics(),
        isSessionActive: () => true,
        todayWidget: TodayWidgetPublisher(
          training: calendar.repository,
          nutrition: calendar.nutrition,
          clock: () => calendar.training.now,
        ),
      ),
    );
  }

  Future<void> dispose() async {
    await calendar.dispose();
    await database.close();
  }
}

class _Body extends ChangeNotifier implements BodyViewModel {
  @override
  bool isSaving = false;
  @override
  String? errorMessage;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Nutrition extends ChangeNotifier implements NutritionViewModel {
  @override
  bool isSaving = false;
  @override
  String? errorMessage;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Snapshots implements ExtensionSnapshotPlatform {
  final published = <NeutralExtensionSnapshot>[];
  final today = <({TodayWidgetSnapshot snapshot, int generation})>[];
  final cleared = <int>[];
  final order = <String>[];

  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async =>
      published.add(snapshot);

  @override
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  }) async {
    order.add('today');
    today.add((snapshot: snapshot, generation: generation));
  }

  @override
  Future<void> clearWithoutSession({required int minimumGeneration}) =>
      throw StateError('Der Coordinator beendet immer eine Sitzung.');

  @override
  Future<void> clear({required int minimumGeneration}) async {
    order.add('clear');
    cleared.add(minimumGeneration);
  }
}

class _Haptics implements HapticsPlatform {
  @override
  Future<void> perform(HapticIntent intent) async {}
}
