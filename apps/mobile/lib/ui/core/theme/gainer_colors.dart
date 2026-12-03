import 'package:flutter/cupertino.dart';

import 'gainer_color_worlds.dart';
import 'gainer_world_style.dart';
import 'palettes/graphit.dart';

/// Domänenfarben der Makros (R5 D.2): nur Farbmarke und Balkenfüllung in
/// Ernährungsansichten, nie Aktion, Auswahl, Status oder Text. In allen
/// Welten je Stufe gleich.
@immutable
final class GainerMacroColors {
  const GainerMacroColors({
    required this.protein,
    required this.carbohydrate,
    required this.fat,
  });

  final Color protein;
  final Color carbohydrate;
  final Color fat;

  @override
  bool operator ==(Object other) =>
      other is GainerMacroColors &&
      other.protein == protein &&
      other.carbohydrate == carbohydrate &&
      other.fat == fat;

  @override
  int get hashCode => Object.hash(protein, carbohydrate, fat);
}

/// Rollen des Stils „Tiefe“ (R5 B.2), je Palette fertig aufgelöst: Ist das
/// Stilmerkmal aus, trägt die Rolle ihre neutrale Rückfallfarbe, Widgets
/// verzweigen also nie nach Welt.
@immutable
final class GainerDepthColors {
  const GainerDepthColors({
    required this.accentText,
    required this.kicker,
    required this.doneTint,
    required this.selectionFill,
    required this.selectionFrame,
    required this.gradientStart,
  });

  /// Akzenttext (D.4); Rückfall `primaryText`.
  final Color accentText;

  /// Mono-Kicker über einem Hero-Titel; Rückfall `secondaryText`.
  final Color kicker;

  /// Fläche der erledigten Satzzeile; Rückfall `surface`.
  final Color doneTint;

  /// Fläche der Auswahl (D.7); Rückfall `elevatedSurface`.
  final Color selectionFill;

  /// 1,5-pt-Rahmen der Auswahl, immer gleich [accentText].
  final Color selectionFrame;

  /// Anfang des Verlaufs (Ende ist `signal`); Rückfall `signal`.
  final Color gradientStart;

  @override
  bool operator ==(Object other) =>
      other is GainerDepthColors &&
      other.accentText == accentText &&
      other.kicker == kicker &&
      other.doneTint == doneTint &&
      other.selectionFill == selectionFill &&
      other.selectionFrame == selectionFrame &&
      other.gradientStart == gradientStart;

  @override
  int get hashCode => Object.hash(
    accentText,
    kicker,
    doneTint,
    selectionFill,
    selectionFrame,
    gradientStart,
  );
}

/// Farbrollen der App (Graphit, Spec 3.2, R5 B). Widgets lesen nur Rollen,
/// nie Hex-Werte. Die Werte stehen in `palettes/graphit.dart` und
/// `palettes/mitternacht.dart`; innerhalb einer Familie ändert eine Welt
/// nur das Signal (Iris), Mitternacht hat eigene Neutrale.
///
/// Alle Paletten erfüllen WCAG 2.2 AA (Text 4,5:1, Grafiken 3:1) und die
/// Regeln aus Spec 3.5 und R5 C.6; geprüft in `gainer_contrast_test.dart`
/// über alle Farbwelten und alle acht Paletten.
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
    required this.info,
    required this.macros,
    required this.depth,
    required this.style,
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

  /// Wasser und neutrale Nebenskalen (= [secondaryText]). Makros haben
  /// eigene Domänenfarben ([macros]).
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

  /// Stahlblau: „Zu niedrig“, Ruhepuls-Linie, Info-Hinweise; in allen Welten
  /// je Stufe gleich. Erfolg ist [primaryText].
  final Color info;

  /// Domänenfarben der Makros (Protein, Kohlenhydrate, Fett).
  final GainerMacroColors macros;

  /// Rollen des Stils „Tiefe“, je Palette aufgelöst.
  final GainerDepthColors depth;

  /// Stil dieser Palette.
  final GainerWorldStyle style;

  Color get protein => macros.protein;
  Color get carbohydrate => macros.carbohydrate;
  Color get fat => macros.fat;

  /// Akzenttext (R5 D.4): in Graphit hell und Iris gleich [primaryText].
  Color get accentText => depth.accentText;

  /// Kicker über einem Hero-Titel: farbig wie [accentText], sonst
  /// [secondaryText].
  Color get kicker => depth.kicker;

  /// Fläche der erledigten Satzzeile; ohne Tönung [surface].
  Color get doneTint => depth.doneTint;

  /// Fläche der Auswahl; ohne Tönung [elevatedSurface].
  Color get selectionFill => depth.selectionFill;

  /// Rahmen der Auswahl, gleich [accentText].
  Color get selectionFrame => depth.selectionFrame;

  /// Anfang des Verlaufs; ohne Verlauf [signal].
  Color get gradientStart => depth.gradientStart;

  /// Signal der Farbwelt (= [accentFill]).
  Color get signal => accentFill;

  /// Inhalt auf [signal] (= [onAccentFill]).
  Color get onSignal => onAccentFill;

  /// Zeiger der Skalen (= [primaryText]).
  Color get needle => primaryText;

  /// Dieselbe Palette mit dem Signal [value] einer Farbwelt. Die Kontur
  /// folgt dem Signal nur dort, wo sie ihm gleich ist (dunkel ohne „Kontrast
  /// erhöhen“). Unverändertes Signal liefert dieselbe Instanz. Ein anderes
  /// Signal (Iris) ergibt eine flache Palette: Akzenttext, Kicker, Tönungen
  /// und Rahmen gehören zum Signal der Familie (Graphit dunkel: Limette) und
  /// fallen auf ihre Rückfallrollen zurück (B.2), der Verlauf beginnt beim
  /// neuen Signal. Paletten mit Glow oder Verlauf (Mitternacht) haben eigene
  /// Neutrale und tauschen ihr Signal nie.
  GainerColors withSignal(Color value) {
    if (value == accentFill) return this;
    assert(
      !style.glow && !style.gradient,
      'withSignal gilt nicht für Tiefe-Paletten (R5 B.2).',
    );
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
      info: info,
      macros: macros,
      depth: GainerDepthColors(
        accentText: primaryText,
        kicker: secondaryText,
        doneTint: surface,
        selectionFill: elevatedSurface,
        selectionFrame: primaryText,
        gradientStart: value,
      ),
      style: GainerWorldStyle.flat,
    );
  }

  // Statische Fassade: die Paletten der Standardwelt Graphit. Neue Widgets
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

  /// Rollen der Standardwelt für Hell oder Dunkel; [highContrast] folgt
  /// „Kontrast erhöhen“ in den iOS-Bedienungshilfen.
  static GainerColors forBrightness(
    Brightness brightness, {
    bool highContrast = false,
  }) => GainerColorWorlds.standard
      .palettes(brightness, highContrast: highContrast)
      .page;
}
