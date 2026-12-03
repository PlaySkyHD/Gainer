import 'dart:async';
import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_store.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/theme/gainer_color_worlds.dart';

/// Einzige Quelle der Helligkeit (Spec 8.2): Laden vor dem ersten Bild,
/// sofortige Wirkung, Speichern und Plattform danach, Fehler ohne Ausnahme.
void main() {
  group('load', () {
    test(
      'übernimmt die gespeicherte Wahl und meldet sie der Plattform',
      () async {
        final store = _Store(
          const AppearanceSettings(mode: AppearanceMode.dark),
        );
        final platform = _Platform();

        final controller = await AppearanceController.load(
          store: store,
          platform: platform,
        );
        addTearDown(controller.dispose);
        await pumpEventQueue();

        expect(controller.value.mode, AppearanceMode.dark);
        expect(platform.styles, [AppearanceMode.dark]);
      },
    );

    test('wartet nicht auf die Plattform', () async {
      final platform = _Platform(hang: true);

      final controller = await AppearanceController.load(
        store: _Store(const AppearanceSettings(mode: AppearanceMode.light)),
        platform: platform,
      ).timeout(const Duration(seconds: 2));
      addTearDown(controller.dispose);

      expect(controller.value.mode, AppearanceMode.light);
      expect(platform.styles, [AppearanceMode.light]);
    });

    test('ein Fehler der Plattform verhindert den Start nicht', () async {
      final controller = await AppearanceController.load(
        store: _Store(const AppearanceSettings(mode: AppearanceMode.dark)),
        platform: _Platform(fail: true),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();

      expect(controller.value.mode, AppearanceMode.dark);
    });

    test(
      'hängt der Speicher, gelten nach dem Zeitlimit die Standards',
      () async {
        final controller = await AppearanceController.load(
          store: _Store(const AppearanceSettings(), hang: true),
          platform: _Platform(),
          timeout: const Duration(milliseconds: 20),
        ).timeout(const Duration(seconds: 2));
        addTearDown(controller.dispose);

        expect(controller.value, const AppearanceSettings());
      },
    );

    test('ein Fehler beim Laden ergibt die Standards', () async {
      final controller = await AppearanceController.load(
        store: _Store(const AppearanceSettings(), failLoad: true),
        platform: _Platform(),
      );
      addTearDown(controller.dispose);

      expect(controller.value, const AppearanceSettings());
    });
  });

  group('setMode', () {
    test('wirkt sofort, speichert und ruft danach die Plattform', () async {
      final events = <String>[];
      final store = _Store(const AppearanceSettings(), events: events);
      final platform = _Platform(events: events);
      final controller = AppearanceController(store: store, platform: platform);
      addTearDown(controller.dispose);
      final seen = <AppearanceMode>[];
      controller.addListener(() => seen.add(controller.value.mode));

      final done = controller.setMode(AppearanceMode.dark);
      // Die Wahl gilt, bevor Speicher und Plattform fertig sind.
      expect(controller.value.mode, AppearanceMode.dark);
      expect(seen, [AppearanceMode.dark]);
      await done;

      expect(store.saved, [
        const AppearanceSettings(mode: AppearanceMode.dark),
      ]);
      expect(platform.styles, [AppearanceMode.dark]);
      expect(events, ['save', 'platform']);
    });

    test('dieselbe Wahl erneut tut nichts', () async {
      final store = _Store(const AppearanceSettings());
      final platform = _Platform();
      final controller = AppearanceController(store: store, platform: platform);
      addTearDown(controller.dispose);

      await controller.setMode(AppearanceMode.system);

      expect(store.saved, isEmpty);
      expect(platform.styles, isEmpty);
    });

    test('ein Fehler beim Speichern wird nicht geworfen', () async {
      final store = _Store(const AppearanceSettings(), failSave: true);
      final platform = _Platform();
      final controller = AppearanceController(store: store, platform: platform);
      addTearDown(controller.dispose);

      await controller.setMode(AppearanceMode.light);

      expect(controller.value.mode, AppearanceMode.light);
      expect(platform.styles, [AppearanceMode.light]);
    });

    test('ein Fehler der Plattform wird nicht geworfen', () async {
      final store = _Store(const AppearanceSettings());
      final controller = AppearanceController(
        store: store,
        platform: _Platform(fail: true),
      );
      addTearDown(controller.dispose);

      await controller.setMode(AppearanceMode.dark);

      expect(controller.value.mode, AppearanceMode.dark);
      expect(store.saved, [
        const AppearanceSettings(mode: AppearanceMode.dark),
      ]);
    });
  });

  group('setColorWorld', () {
    test('speichert die Welt und lässt die Plattform aus', () async {
      final store = _Store(const AppearanceSettings());
      final platform = _Platform();
      final controller = AppearanceController(store: store, platform: platform);
      addTearDown(controller.dispose);

      await controller.setColorWorld('mitternacht');

      expect(controller.value.colorWorldId, 'mitternacht');
      expect(store.saved, [
        const AppearanceSettings(colorWorldId: 'mitternacht'),
      ]);
      expect(platform.styles, isEmpty);
    });

    test('eine unbekannte Welt fällt beim Darstellen auf Signal', () async {
      final controller = await AppearanceController.load(
        store: _Store(const AppearanceSettings(colorWorldId: 'neon')),
        platform: _Platform(),
      );
      addTearDown(controller.dispose);

      expect(
        GainerColorWorlds.byId(controller.value.colorWorldId),
        same(GainerColorWorlds.standard),
      );
    });
  });

  test('effectiveBrightness: Automatisch folgt iOS, sonst die Wahl', () {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);

    expect(controller.effectiveBrightness(Brightness.light), Brightness.light);
    expect(controller.effectiveBrightness(Brightness.dark), Brightness.dark);

    controller.value = const AppearanceSettings(mode: AppearanceMode.dark);
    expect(controller.effectiveBrightness(Brightness.light), Brightness.dark);
    expect(controller.effectiveBrightness(Brightness.dark), Brightness.dark);

    controller.value = const AppearanceSettings(mode: AppearanceMode.light);
    expect(controller.effectiveBrightness(Brightness.dark), Brightness.light);
  });

  test('In-Memory-Controller startet mit den Standards', () async {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);

    expect(controller.value, const AppearanceSettings());
    await controller.setMode(AppearanceMode.dark);
    expect(controller.value.mode, AppearanceMode.dark);
  });
}

class _Store implements AppearanceStore {
  _Store(
    this._settings, {
    this.hang = false,
    this.failLoad = false,
    this.failSave = false,
    List<String>? events,
  }) : events = events ?? [];

  AppearanceSettings _settings;
  final bool hang;
  final bool failLoad;
  final bool failSave;
  final saved = <AppearanceSettings>[];

  /// Reihenfolge von Speichern und Plattformaufruf (gemeinsam mit [_Platform]).
  final List<String> events;

  @override
  Future<AppearanceSettings> load() {
    if (hang) return Completer<AppearanceSettings>().future;
    if (failLoad) return Future.error(StateError('kaputt'));
    return Future.value(_settings);
  }

  @override
  Future<void> save(AppearanceSettings settings) async {
    events.add('save');
    if (failSave) throw StateError('voll');
    _settings = settings;
    saved.add(settings);
  }
}

class _Platform implements AppearancePlatform {
  _Platform({this.hang = false, this.fail = false, List<String>? events})
    : events = events ?? [];

  final bool hang;
  final bool fail;
  final List<String> events;
  final styles = <AppearanceMode>[];

  @override
  Future<void> setInterfaceStyle(AppearanceMode mode) {
    events.add('platform');
    styles.add(mode);
    if (hang) return Completer<void>().future;
    if (fail) return Future.error(StateError('kein Handler'));
    return Future.value();
  }
}
