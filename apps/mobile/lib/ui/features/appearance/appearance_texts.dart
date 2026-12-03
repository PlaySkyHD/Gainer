import '../../../domain/models/appearance/appearance_settings.dart';
import '../../core/theme.dart';

/// Name eines Erscheinungsbilds auf der Seite „Darstellung“.
String appearanceModeLabel(AppearanceMode mode) => switch (mode) {
  AppearanceMode.system => 'Automatisch',
  AppearanceMode.light => 'Hell',
  AppearanceMode.dark => 'Dunkel',
};

/// Wert der Zeile „Darstellung“ in Mehr: Farbwelt und Erscheinungsbild,
/// etwa „Graphit · Automatisch“. Eine alte Id („mint“) zeigt ihre
/// Nachfolgerin, eine unbekannte Welt „Graphit“, wie die App sie auch
/// darstellt.
String appearanceSummary(AppearanceSettings settings) =>
    '${GainerColorWorlds.byId(settings.colorWorldId).name} · '
    '${appearanceModeLabel(settings.mode)}';

/// VoiceOver-Label eines Farbwelt-Panels: Name, dann die Kurzbeschreibung
/// ohne den wiederholten Namen und mit Komma statt „·“, etwa „Mitternacht,
/// Mint auf Blau wie das App-Symbol“ oder „Graphit, Limette, Standard“.
String colorWorldSemanticsLabel(GainerColorWorld world) {
  final prefix = '${world.name} ';
  final summary = world.summary.startsWith(prefix)
      ? world.summary.substring(prefix.length)
      : world.summary;
  return '${world.name}, ${summary.replaceAll(' · ', ', ')}';
}

/// Fußnote unter dem Erscheinungsbild.
const appearanceSystemNote = 'Automatisch folgt der Einstellung von iOS.';

/// Fußnote am Ende der Seite: Beides stellt nur iOS ein, es gibt keinen
/// Schalter in der App.
const appearanceAccessibilityNote =
    '‚Kontrast erhöhen‘ und Textgröße folgen den iOS-Bedienungshilfen.';

/// Fußnote am Ende der Seite: Widgets und Live Activity folgen der
/// Farbwelt nicht und zeigen immer die Standardwelt (Entscheidung des
/// Besitzers, R5 G).
const appearanceWidgetsNote =
    'Widgets und Live Activity zeigen immer die Farbwelt Graphit.';
