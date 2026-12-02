import 'package:flutter/cupertino.dart';

import 'data/services/appearance/appearance_controller.dart';
import 'data/services/appearance/appearance_store.dart';
import 'data/services/auth/mobile_auth_controller.dart';
import 'data/services/platform/pigeon_appearance_platform.dart';
import 'data/services/platform/platform_ports.dart';
import 'ui/core/app.dart';
import 'ui/core/theme/gainer_fonts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  runApp(
    await loadGainerApp(
      configuration: MobileAppConfiguration.fromEnvironment(),
      store: FileAppearanceStore(),
      platform: PigeonAppearancePlatform(),
    ),
  );
}

/// Lädt die Darstellungswahl vor dem ersten Bild (Spec 8.2): Sonst blitzte
/// im ersten Frame die falsche Helligkeit auf. Das Laden wartet höchstens
/// 300 ms und nie auf die native Seite.
Future<GainerMobileApp> loadGainerApp({
  required MobileAppConfiguration? configuration,
  required AppearanceStore store,
  required AppearancePlatform platform,
}) async {
  final appearance = await AppearanceController.load(
    store: store,
    platform: platform,
  );
  return GainerMobileApp(configuration: configuration, appearance: appearance);
}
