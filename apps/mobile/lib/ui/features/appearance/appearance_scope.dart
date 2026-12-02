import 'package:flutter/widgets.dart';

import '../../../data/services/appearance/appearance_controller.dart';

/// Stellt die Darstellungswahl der App bereit (`GainerMobileApp`), etwa für
/// die Zeile „Darstellung“ in Mehr. Baut Abhängige bei jeder Änderung neu.
class AppearanceScope extends InheritedNotifier<AppearanceController> {
  const AppearanceScope({
    required AppearanceController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  /// Controller der App; null ohne `GainerMobileApp` darüber (einzelne
  /// Screens in Tests und Screenshots).
  static AppearanceController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}
