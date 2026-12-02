import '../../../domain/models/appearance/appearance_settings.dart';

/// Name eines Erscheinungsbilds auf der Seite „Darstellung“.
String appearanceModeLabel(AppearanceMode mode) => switch (mode) {
  AppearanceMode.system => 'Automatisch',
  AppearanceMode.light => 'Hell',
  AppearanceMode.dark => 'Dunkel',
};

/// Wert der Zeile „Darstellung“ in Mehr, etwa „Automatisch“. Mit den
/// Farbwelten (T2) steht die Welt davor: „Signal · Automatisch“.
String appearanceSummary(AppearanceSettings settings) =>
    appearanceModeLabel(settings.mode);

/// Fußnote unter dem Erscheinungsbild.
const appearanceSystemNote = 'Automatisch folgt der Einstellung von iOS.';

/// Fußnote am Ende der Seite: Beides stellt nur iOS ein, es gibt keinen
/// Schalter in der App.
const appearanceAccessibilityNote =
    '‚Kontrast erhöhen‘ und Textgröße folgen den iOS-Bedienungshilfen.';
