import 'package:flutter/cupertino.dart';

import 'data/services/auth/mobile_auth_controller.dart';
import 'ui/core/app.dart';
import 'ui/core/theme/gainer_fonts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  runApp(
    GainerMobileApp(configuration: MobileAppConfiguration.fromEnvironment()),
  );
}
