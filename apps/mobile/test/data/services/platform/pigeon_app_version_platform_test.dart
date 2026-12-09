import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_app_version_platform.dart';

void main() {
  test('returns the version reported by the native side', () async {
    final platform = PigeonAppVersionPlatform(api: _FakeApi());

    expect(await platform.appVersion(), '1.4.0 (212)');
  });
}

class _FakeApi extends MobilePlatformApi {
  @override
  Future<String> appVersion() async => '1.4.0 (212)';
}
