import 'package:flutter/cupertino.dart';

import 'theme/gainer_color_world.dart';
import 'theme/gainer_color_worlds.dart';
import 'theme/gainer_cupertino_theme.dart';
import 'theme/gainer_design.dart';

export 'theme/gainer_color_world.dart';
export 'theme/gainer_color_worlds.dart';
export 'theme/gainer_colors.dart';
export 'theme/gainer_design.dart';
export 'theme/gainer_fonts.dart';
export 'theme/gainer_metrics.dart';
export 'theme/gainer_status_colors.dart';
export 'theme/gainer_typography.dart';
export 'theme/gainer_world_style.dart';
export 'theme/gainer_year_review_colors.dart';
export 'theme/palettes/graphit.dart' show GainerShadows;

/// Übergangs-API für bestehende Screens. Neue Widgets lesen direkt
/// `GainerDesign.colorsOf(context)`.
abstract final class GainerTheme {
  static Color secondaryText(BuildContext context) =>
      GainerDesign.colorsOf(context).secondaryText;

  /// Textfarbe von Text- und Symbolaktionen (= Textfarbe, Spec 3.2).
  static Color actionColor(BuildContext context) =>
      GainerDesign.colorsOf(context).accent;

  /// Cupertino-Theme der Farbwelt [world]: Text in Geist, Aktionen in
  /// Textfarbe mit Gewicht 600.
  static CupertinoThemeData forWorld(
    GainerColorWorld world,
    Brightness brightness, {
    bool highContrast = false,
  }) => gainerCupertinoTheme(
    world.palettes(brightness, highContrast: highContrast).page,
    brightness,
  );

  /// Fassade auf die Standardwelt.
  static CupertinoThemeData forBrightness(
    Brightness brightness, {
    bool highContrast = false,
  }) => forWorld(
    GainerColorWorlds.standard,
    brightness,
    highContrast: highContrast,
  );

  static final light = forBrightness(Brightness.light);
  static final dark = forBrightness(Brightness.dark);
}
