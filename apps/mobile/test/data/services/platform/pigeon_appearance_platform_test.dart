import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_appearance_platform.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';

void main() {
  test('Automatisch gibt die Wahl an iOS zurück, Hell und Dunkel '
      'erzwingen den Modus', () async {
    final api = _FakeApi();
    final platform = PigeonAppearancePlatform(api: api);

    await platform.setInterfaceStyle(AppearanceMode.system);
    await platform.setInterfaceStyle(AppearanceMode.light);
    await platform.setInterfaceStyle(AppearanceMode.dark);

    expect(api.styles, [
      PlatformInterfaceStyle.unspecified,
      PlatformInterfaceStyle.light,
      PlatformInterfaceStyle.dark,
    ]);
  });
}

class _FakeApi extends MobilePlatformApi {
  final styles = <PlatformInterfaceStyle>[];

  @override
  Future<void> setInterfaceStyle(PlatformInterfaceStyle style) async =>
      styles.add(style);
}
