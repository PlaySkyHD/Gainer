import 'package:flutter/cupertino.dart';

import 'gainer_color_worlds.dart';
import 'palettes/graphit.dart';

/// Farbrollen der App (Graphit Signal, Spec 3.2). Widgets lesen nur Rollen,
/// nie Hex-Werte. Die Werte stehen in `palettes/graphit.dart`; eine Farbwelt
/// ändert davon nur [signal].
///
/// Alle Paletten erfüllen WCAG 2.2 AA (Text 4,5:1, Grafiken 3:1) und die
/// Graphit-Regeln aus Spec 3.5; geprüft in `gainer_contrast_test.dart` über
/// alle Farbwelten und alle acht Paletten.
@immutable
final class GainerColors {
  const GainerColors({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.separator,
    required this.edge,
    required this.fieldBorder,
    required this.highlight,
    required this.track,
    required this.segmentTrack,
    required this.segmentThumb,
    required this.primaryText,
    required this.secondaryText,
    required this.placeholderText,
    required this.disabledText,
    required this.control,
    required this.accent,
    required this.onAccent,
    required this.accentFill,
    required this.onAccentFill,
    required this.signalEdge,
    required this.macro,
    required this.pressShade,
    required this.warning,
    required this.warningFill,
    required this.onWarningFill,
    required this.destructive,
    required this.destructiveFill,
    required this.onDestructiveFill,
  });

  /// Seite: warm, dunkel fast schwarz, hell Papier.
  final Color background;

  /// Panel, Listenabschnitt und Tableiste; liegt höchstens 1,06:1 über der
  /// Seite, [edge] grenzt es ab.
  final Color surface;

  /// Feld: Eingabe, tonale Taste, Werkzeugtaste, Segmentspur.
  final Color elevatedSurface;

  /// Haarlinie in echten Listen.
  final Color separator;

  /// 1-px-Kante von Panels, Tableiste und Anzeigefenster, in HC auch von
  /// Tasten.
  final Color edge;

  /// Kontur von Feldern: normal transparent, mit „Kontrast erhöhen“ [edge].
  final Color fieldBorder;

  /// Gedrückte Zeile oder gedrücktes Panel, mindestens 1,2:1 zum Panel.
  final Color highlight;

  /// Spur der Skalen.
  final Color track;

  /// Spur und Auswahl der Segment-Steuerung.
  final Color segmentTrack;
  final Color segmentThumb;

  final Color primaryText;
  final Color secondaryText;

  /// Vorwerte wie „zuletzt 82,5“; gelten als Text und erreichen 4,5:1.
  final Color placeholderText;

  /// Deaktivierte Beschriftungen und Symbole: bewusst blass. WCAG nimmt
  /// inaktive Bedienelemente vom Kontrast aus; Hinweise gehören in
  /// [placeholderText].
  final Color disabledText;

  /// Offener Haken, Teilstriche, Chevrons, Kalendermarke „geplant“ (3:1).
  final Color control;

  /// Gleich [primaryText]: Text- und Symbolaktionen und die Fläche der
  /// Umkehrung (Auswahl, „heute“). Nie die Fläche einer Hauptaktion.
  final Color accent;

  /// Inhalt auf der Umkehrung (Seite bzw. Panel).
  final Color onAccent;

  /// Signal der Farbwelt: nur als Fläche für die eine Hauptaktion, laufenden
  /// Fortschritt und das, was gerade läuft. Nie Text oder Symbol.
  /// Neuer Name: [signal].
  final Color accentFill;

  /// Inhalt auf [accentFill], immer Tinte. Neuer Name: [onSignal].
  final Color onAccentFill;

  /// 1-px-Kontur um Signalflächen: hell und mit „Kontrast erhöhen“ in
  /// Textfarbe, sonst gleich [signal] (unsichtbar).
  final Color signalEdge;

  /// Füllung der Makroskalen, einfarbig (= [secondaryText]).
  final Color macro;

  /// Druckschatten der Tasten: gedrückt ist
  /// `Color.lerp(fill, pressShade, 0.08)`. Hell Textfarbe, sonst Schwarz.
  final Color pressShade;

  /// Warnung („über Ziel“, „vor 3 Tagen“), immer mit Warnsymbol.
  final Color warning;

  /// Nur noch für Altfälle; Anhalten ist neutral.
  final Color warningFill;
  final Color onWarningFill;

  /// Löschen und Fehler; Fehler immer mit Fehlersymbol.
  final Color destructive;

  /// Volle rote Fläche, etwa beim Wischen zum Löschen, mit
  /// [onDestructiveFill] als Schrift (mindestens 4,5:1).
  final Color destructiveFill;
  final Color onDestructiveFill;

  /// Signal der Farbwelt (= [accentFill]).
  Color get signal => accentFill;

  /// Inhalt auf [signal] (= [onAccentFill]).
  Color get onSignal => onAccentFill;

  /// Zeiger der Skalen (= [primaryText]).
  Color get needle => primaryText;

  @Deprecated('Makros sind einfarbig: macro nutzen. Entfernung in Paket Z.')
  Color get protein => macro;

  @Deprecated('Makros sind einfarbig: macro nutzen. Entfernung in Paket Z.')
  Color get carbohydrate => macro;

  @Deprecated('Makros sind einfarbig: macro nutzen. Entfernung in Paket Z.')
  Color get fat => macro;

  /// Dieselbe Palette mit dem Signal [value] einer Farbwelt. Die Kontur folgt
  /// dem Signal nur dort, wo sie unsichtbar ist (dunkel ohne „Kontrast
  /// erhöhen“). Unverändertes Signal liefert dieselbe Instanz.
  GainerColors withSignal(Color value) {
    if (value == accentFill) return this;
    return GainerColors(
      background: background,
      surface: surface,
      elevatedSurface: elevatedSurface,
      separator: separator,
      edge: edge,
      fieldBorder: fieldBorder,
      highlight: highlight,
      track: track,
      segmentTrack: segmentTrack,
      segmentThumb: segmentThumb,
      primaryText: primaryText,
      secondaryText: secondaryText,
      placeholderText: placeholderText,
      disabledText: disabledText,
      control: control,
      accent: accent,
      onAccent: onAccent,
      accentFill: value,
      onAccentFill: onAccentFill,
      signalEdge: signalEdge == accentFill ? value : signalEdge,
      macro: macro,
      pressShade: pressShade,
      warning: warning,
      warningFill: warningFill,
      onWarningFill: onWarningFill,
      destructive: destructive,
      destructiveFill: destructiveFill,
      onDestructiveFill: onDestructiveFill,
    );
  }

  // Statische Fassade: die Paletten der Standardwelt Signal. Neue Widgets
  // lesen Rollen über `GainerDesign.colorsOf(context)`.
  static const dark = GraphitPalettes.dark;

  /// Dunkle Sheets liegen eine Stufe heller als die Seite.
  static const darkElevated = GraphitPalettes.darkSheet;
  static const light = GraphitPalettes.light;

  /// „Kontrast erhöhen“ (iOS-Bedienungshilfen): Fließtext mindestens 7:1,
  /// Platzhalter 5,5:1, Kanten und Trennlinien 3:1.
  static const lightHighContrast = GraphitPalettes.lightHighContrast;
  static const darkHighContrast = GraphitPalettes.darkHighContrast;
  static const darkElevatedHighContrast = GraphitPalettes.darkSheetHighContrast;

  /// Helle Sheets nutzen dieselben Rollen wie Seiten.
  static const lightElevated = light;
  static const lightElevatedHighContrast = lightHighContrast;

  /// Anzeigefenster: in Hell und Dunkel dieselbe dunkle Palette.
  static const window = GraphitPalettes.window;
  static const windowHighContrast = GraphitPalettes.windowHighContrast;

  /// Rollen für eine Ebene über der Seite (Sheets, Dialoge), nachgeschlagen
  /// über alle Farbwelten.
  @Deprecated('GainerPaletteSet.sheet nutzen. Entfernung in Paket Z.')
  GainerColors get elevated {
    for (final world in GainerColorWorlds.all) {
      for (final brightness in Brightness.values) {
        for (final highContrast in const [false, true]) {
          final set = world.palettes(brightness, highContrast: highContrast);
          if (identical(this, set.page)) return set.sheet;
        }
      }
    }
    return this;
  }

  /// Rollen der Standardwelt für Hell oder Dunkel; [highContrast] folgt
  /// „Kontrast erhöhen“ in den iOS-Bedienungshilfen.
  static GainerColors forBrightness(
    Brightness brightness, {
    bool highContrast = false,
  }) => GainerColorWorlds.standard
      .palettes(brightness, highContrast: highContrast)
      .page;
}
