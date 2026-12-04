import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_external_url_platform.dart';

void main() {
  test('passes the URL to the native page', () async {
    final api = _FakeApi();
    final platform = PigeonExternalUrlPlatform(api: api);

    await platform.openExternalUrl(
      Uri.parse('https://api.gainer.example/datenschutz'),
    );

    expect(api.urls, ['https://api.gainer.example/datenschutz']);
  });
}

class _FakeApi extends MobilePlatformApi {
  final urls = <String>[];

  @override
  Future<void> openExternalUrl(String url) async => urls.add(url);
}
