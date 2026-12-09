import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

class PigeonAppVersionPlatform implements AppVersionPlatform {
  PigeonAppVersionPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<String> appVersion() => _api.appVersion();
}
