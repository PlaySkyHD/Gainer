import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/appearance/appearance_settings.dart';
import '../platform/platform_ports.dart';
import 'appearance_store.dart';

/// Einzige Quelle der Helligkeit der App (Spec 8.2).
///
/// Mit gesetztem `overrideUserInterfaceStyle` meldet iOS denselben Wert als
/// Plattformhelligkeit; [effectiveBrightness] wendet die Wahl deshalb nie
/// doppelt an.
final class AppearanceController extends ValueNotifier<AppearanceSettings> {
  AppearanceController({
    required this._store,
    required this._platform,
    AppearanceSettings initial = const AppearanceSettings(),
  }) : super(initial);

  /// Nur im Speicher und ohne native Wirkung: für Tests und Umgebungen ohne
  /// App, etwa einzelne Screens in Widget-Tests.
  factory AppearanceController.inMemory([
    AppearanceSettings initial = const AppearanceSettings(),
  ]) => AppearanceController(
    store: InMemoryAppearanceStore(initial),
    platform: const _NoAppearancePlatform(),
    initial: initial,
  );

  final AppearanceStore _store;
  final AppearancePlatform _platform;

  /// Lädt die Wahl vor dem ersten Bild, damit keine falsche Helligkeit
  /// aufblitzt. Nach [timeout] gelten die Standards. Die native Seite wird
  /// ohne `await` benachrichtigt: Ein fehlender Handler darf den Start nicht
  /// verzögern.
  static Future<AppearanceController> load({
    required AppearanceStore store,
    required AppearancePlatform platform,
    Duration timeout = const Duration(milliseconds: 300),
  }) async {
    var settings = const AppearanceSettings();
    try {
      settings = await Future.sync(store.load)
          .timeout(timeout, onTimeout: () => const AppearanceSettings());
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Darstellung laden: ${error.runtimeType}');
    }
    final controller = AppearanceController(
      store: store,
      platform: platform,
      initial: settings,
    );
    unawaited(controller._applyPlatform(settings.mode));
    return controller;
  }

  /// Wirkt sofort auf die ganze App; danach speichern und die nativen
  /// Oberflächen umstellen. Fehler werden geloggt, nicht geworfen.
  Future<void> setMode(AppearanceMode mode) async {
    if (mode == value.mode) return;
    value = value.copyWith(mode: mode);
    await _save();
    await _applyPlatform(mode);
  }

  /// Wirkt sofort; native Oberflächen kennen keine Farbwelt.
  Future<void> setColorWorld(String id) async {
    if (id == value.colorWorldId) return;
    value = value.copyWith(colorWorldId: id);
    await _save();
  }

  /// Automatisch gibt [platform] zurück, sonst den erzwungenen Wert.
  Brightness effectiveBrightness(Brightness platform) => switch (value.mode) {
    AppearanceMode.system => platform,
    AppearanceMode.light => Brightness.light,
    AppearanceMode.dark => Brightness.dark,
  };

  Future<void> _save() async {
    try {
      await _store.save(value);
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Darstellung speichern: ${error.runtimeType}');
    }
  }

  Future<void> _applyPlatform(AppearanceMode mode) async {
    try {
      await _platform.setInterfaceStyle(mode);
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Darstellung nativ: ${error.runtimeType}');
    }
  }
}

final class _NoAppearancePlatform implements AppearancePlatform {
  const _NoAppearancePlatform();

  @override
  Future<void> setInterfaceStyle(AppearanceMode mode) async {}
}
