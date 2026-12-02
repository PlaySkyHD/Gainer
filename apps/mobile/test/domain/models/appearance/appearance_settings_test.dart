import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';

/// Erscheinungsbild und Farbwelt (Spec 8.2): JSON-Rundlauf und tolerantes
/// Lesen, damit eine defekte oder fremde Datei nie den Start verhindert.
void main() {
  test('Standard folgt iOS mit der Farbwelt Signal', () {
    const settings = AppearanceSettings();

    expect(settings.mode, AppearanceMode.system);
    expect(settings.colorWorldId, 'signal');
  });

  test('JSON-Rundlauf behält Modus und Farbwelt', () {
    for (final mode in AppearanceMode.values) {
      final settings = AppearanceSettings(mode: mode, colorWorldId: 'mint');

      final restored = AppearanceSettings.fromJson(settings.toJson());

      expect(restored, settings);
    }
  });

  test('speichert den Modus unter seinem Namen', () {
    const settings = AppearanceSettings(mode: AppearanceMode.dark);

    expect(settings.toJson(), {'mode': 'dark', 'colorWorldId': 'signal'});
  });

  test('unbekannte oder fehlende Werte ergeben die Standards', () {
    expect(
      AppearanceSettings.fromJson({'mode': 'sepia', 'colorWorldId': 42}),
      const AppearanceSettings(),
    );
    expect(AppearanceSettings.fromJson(const {}), const AppearanceSettings());
    expect(
      AppearanceSettings.fromJson({'mode': null, 'colorWorldId': ''}),
      const AppearanceSettings(),
    );
    expect(AppearanceSettings.fromJson('dark'), const AppearanceSettings());
    expect(AppearanceSettings.fromJson(null), const AppearanceSettings());
  });

  test('ein gültiger Modus bleibt, auch wenn die Farbwelt fehlt', () {
    expect(
      AppearanceSettings.fromJson({'mode': 'light'}),
      const AppearanceSettings(mode: AppearanceMode.light),
    );
  });

  test('copyWith ändert nur das Genannte', () {
    const settings = AppearanceSettings(mode: AppearanceMode.dark);

    expect(
      settings.copyWith(colorWorldId: 'iris'),
      const AppearanceSettings(mode: AppearanceMode.dark, colorWorldId: 'iris'),
    );
    expect(
      settings.copyWith(mode: AppearanceMode.light).colorWorldId,
      'signal',
    );
  });
}
