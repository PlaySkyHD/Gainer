import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

class PigeonExternalUrlPlatform implements ExternalUrlPlatform {
  PigeonExternalUrlPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<void> openExternalUrl(Uri url) => _api.openExternalUrl(url.toString());
}
