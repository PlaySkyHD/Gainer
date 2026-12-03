import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';
import 'gainer_typography.dart';

/// Cupertino-Theme aus einer Palette: Text vollständig in Geist,
/// `primaryColor` in Textfarbe (Spec 3.7). Cupertino-Standardknöpfe und
/// Rückwärts-Chevrons werden damit Tinte bzw. Papier. Gemeinsame Quelle für
/// `GainerTheme`, „Kontrast erhöhen“ und das Anzeigefenster.
CupertinoThemeData gainerCupertinoTheme(
  GainerColors colors,
  Brightness brightness,
) {
  TextStyle action(TextStyle role) =>
      role.copyWith(fontWeight: FontWeight.w600, color: colors.accent);
  return CupertinoThemeData(
    brightness: brightness,
    primaryColor: colors.accent,
    primaryContrastingColor: colors.onAccent,
    scaffoldBackgroundColor: colors.background,
    barBackgroundColor: colors.background,
    textTheme: CupertinoTextThemeData(
      primaryColor: colors.accent,
      textStyle: GainerTypography.body.copyWith(color: colors.primaryText),
      actionTextStyle: action(GainerTypography.body),
      actionSmallTextStyle: action(GainerTypography.meta),
      navActionTextStyle: action(GainerTypography.body),
      navTitleTextStyle: GainerTypography.title.copyWith(
        color: colors.primaryText,
      ),
      navLargeTitleTextStyle: GainerTypography.display.copyWith(
        color: colors.primaryText,
      ),
      tabLabelTextStyle: GainerTypography.tabLabel.copyWith(
        color: colors.secondaryText,
      ),
      pickerTextStyle: GainerTypography.body.copyWith(
        color: colors.primaryText,
      ),
      dateTimePickerTextStyle: GainerTypography.body.copyWith(
        color: colors.primaryText,
      ),
    ),
  );
}
