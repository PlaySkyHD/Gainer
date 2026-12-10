import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

class PigeonUrlSharePlatform implements UrlSharePlatform {
  PigeonUrlSharePlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<void> shareUrl(Uri url) => _api.shareUrl(url.toString());
}
