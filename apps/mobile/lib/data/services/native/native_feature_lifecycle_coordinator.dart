import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../domain/models/widget/today_widget_snapshot.dart';
import '../../../ui/features/body/body_view_model.dart';
import '../../../ui/features/nutrition/nutrition_view_model.dart';
import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart';
import 'extension_snapshot_generation.dart';
import 'today_widget_publisher.dart';

/// Veröffentlicht die neutralen Routen und über [todayWidget] den Stand des
/// Widgets „Heute“ (Plan-Text, Kalorien, Protein) in der App Group. Konto,
/// Zugangsdaten, Übungen und Mahlzeiten gelangen nie dorthin. Am Ende der
/// Sitzung löscht er beides und sperrt spätere Aufrufe dieses Kontos.
class NativeFeatureLifecycleCoordinator with WidgetsBindingObserver {
  NativeFeatureLifecycleCoordinator({
    required this.installationDatabase,
    required this.body,
    required this.nutrition,
    required this.snapshots,
    required this.haptics,
    required this.isSessionActive,
    required this.todayWidget,
  }) {
    WidgetsBinding.instance.addObserver(this);
    body.addListener(_onBodyChanged);
    nutrition.addListener(_onNutritionChanged);
  }

  final LocalDatabase installationDatabase;
  final BodyViewModel body;
  final NutritionViewModel nutrition;
  final ExtensionSnapshotPlatform snapshots;
  final HapticsPlatform haptics;
  final bool Function() isSessionActive;

  /// Stand des Widgets „Heute“ und sein Schalter unter „Mehr“.
  final TodayWidgetPublisher todayWidget;
  late final _generation = ExtensionSnapshotGeneration(installationDatabase);
  Future<void> _pending = Future<void>.value();
  bool _active = true;
  bool _bodySaving = false;
  bool _nutritionSaving = false;

  void activate() {
    _chain(_publishNeutralSnapshot);
    todayWidget.start(_publishToday);
  }

  /// Nach einem Sync: Gezogene Änderungen melden sich nicht als lokale.
  void onSyncFinished() => todayWidget.scheduleRefresh();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(todayWidget.refresh());
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        unawaited(todayWidget.flush());
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _chain(Future<void> Function() action) {
    _pending = _pending.then((_) async {
      if (!_active || !isSessionActive()) return;
      try {
        await action();
      } catch (_) {
        // Extension features are optional. Local workouts remain usable.
      }
    });
  }

  void _onBodyChanged() {
    final wasSaving = _bodySaving;
    _bodySaving = body.isSaving;
    if (wasSaving && !_bodySaving && body.errorMessage == null) {
      _performHaptic(HapticIntent.commit);
    }
  }

  void _onNutritionChanged() {
    final wasSaving = _nutritionSaving;
    _nutritionSaving = nutrition.isSaving;
    if (wasSaving && !_nutritionSaving && nutrition.errorMessage == null) {
      _performHaptic(HapticIntent.commit);
    }
  }

  void _performHaptic(HapticIntent intent) {
    if (!_active || !isSessionActive()) return;
    haptics.perform(intent).catchError((Object _) {});
  }

  Future<void> _publishNeutralSnapshot() async {
    if (!_active || !isSessionActive()) return;
    final generation = await _generation.next();
    if (!_active || !isSessionActive()) return;
    await snapshots.publish(
      NeutralExtensionSnapshot(
        schemaVersion: 1,
        generation: generation,
        updatedAtUtc: DateTime.now().toUtc(),
        availableRoutes: const {'training', 'checkIn', 'nutrition'},
      ),
    );
  }

  /// Anders als die übrigen Aufrufe meldet er Fehler an den Publisher, damit
  /// der Schalter zurückspringen kann.
  Future<void> _publishToday(TodayWidgetSnapshot snapshot) async {
    if (!_active || !isSessionActive()) return;
    final generation = await _generation.next();
    if (!_active || !isSessionActive()) return;
    await snapshots.publishToday(
      snapshot,
      generation: generation,
      updatedAtUtc: DateTime.now().toUtc(),
    );
  }

  Future<void> disposeForSessionEnd() async {
    if (!_active) return;
    _active = false;
    WidgetsBinding.instance.removeObserver(this);
    body.removeListener(_onBodyChanged);
    nutrition.removeListener(_onNutritionChanged);
    // Erst danach vergibt clear die Sperrgeneration.
    await todayWidget.close();
    await _pending;
    final generation = await _generation.next();
    try {
      await snapshots.clear(minimumGeneration: generation);
    } catch (_) {}
  }
}
