import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_url_share_platform.dart';

void main() {
  test('passes the link to the share sheet', () async {
    final api = _FakeApi();
    final platform = PigeonUrlSharePlatform(api: api);

    await platform.shareUrl(
      Uri.parse('https://api.gainer.example/s/abcdefghijklmnopqrstuv'),
    );

    expect(api.urls, ['https://api.gainer.example/s/abcdefghijklmnopqrstuv']);
  });
}

class _FakeApi extends MobilePlatformApi {
  final urls = <String>[];

  @override
  Future<void> shareUrl(String url) async => urls.add(url);
}
