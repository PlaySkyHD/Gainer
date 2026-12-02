import '../../../domain/models/appearance/appearance_settings.dart';
import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

/// Setzt `overrideUserInterfaceStyle` aller Fenster über Pigeon.
class PigeonAppearancePlatform implements AppearancePlatform {
  PigeonAppearancePlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<void> setInterfaceStyle(AppearanceMode mode) =>
      _api.setInterfaceStyle(switch (mode) {
        AppearanceMode.system => PlatformInterfaceStyle.unspecified,
        AppearanceMode.light => PlatformInterfaceStyle.light,
        AppearanceMode.dark => PlatformInterfaceStyle.dark,
      });
}
