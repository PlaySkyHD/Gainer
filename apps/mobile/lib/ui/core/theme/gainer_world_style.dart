import 'package:flutter/foundation.dart';

/// Stil einer Palette (R5 B.3): wie viel Tiefe eine Farbwelt zeigt.
///
/// Widgets lesen dafür Rollen (`accentText`, `kicker`, `doneTint`,
/// `selectionFill`, `selectionFrame`, `gradientStart`), die je Palette fertig
/// aufgelöst sind; ist ein Merkmal aus, trägt die Rolle ihre neutrale
/// Rückfallfarbe. Nur Painter fragen [glow] bzw. [gradient], um überhaupt zu
/// zeichnen.
///
/// - [flat]: Iris in allen Paletten, Graphit hell und im Anzeigefenster
///   (Grundsätze unverändert).
/// - [accentDark]: Graphit dunkel auf Seite und Sheet: Akzenttext und Kicker
///   in Limette, erledigte Satzzeile getönt (Council R4 N1).
/// - [accentDarkHighContrast]: Graphit dunkel mit „Kontrast erhöhen“, nur
///   Akzenttext (Limette hält dort 7:1), keine Tönung.
/// - [depthDark]: Mitternacht dunkel, Sheet und Fenster.
/// - [depthLight]: Mitternacht hell, nur Akzenttext.
/// - [depthDarkHighContrast]: Mitternacht dunkel mit „Kontrast erhöhen“,
///   ohne Glow und Verlauf.
/// - [depthLightHighContrast]: Mitternacht hell mit „Kontrast erhöhen“,
///   ganz flach.
@immutable
final class GainerWorldStyle {
  const GainerWorldStyle({
    required this.maxSurfaceStep,
    this.accentText = false,
    this.glowOpacity = 0,
    this.gradient = false,
    this.doneTint = false,
    this.selectionTint = false,
  });

  /// Höchste Flächenstufe Panel/Seite (Kontrastverhältnis).
  final double maxSurfaceStep;

  /// Akzenttext und Kicker farbig.
  final bool accentText;

  /// Deckkraft des Glows im Hellpunkt; 0 heißt kein Glow.
  final double glowOpacity;

  /// Verlauf auf Kalorienbogen und Pausenbalken.
  final bool gradient;

  /// Erledigte Satzzeile getönt.
  final bool doneTint;

  /// Auswahlfläche getönt.
  final bool selectionTint;

  /// Ob die Jetzt-Karte bzw. das Pausenfenster einen Glow trägt.
  bool get glow => glowOpacity > 0;

  static const flat = GainerWorldStyle(maxSurfaceStep: 1.06);

  /// Graphit dunkel: Limette als Akzenttext und 9-%-Tönung der erledigten
  /// Zeile; kein Glow, kein Verlauf, Auswahlfläche bleibt das Feld.
  static const accentDark = GainerWorldStyle(
    maxSurfaceStep: 1.06,
    accentText: true,
    doneTint: true,
  );

  /// Graphit dunkel mit „Kontrast erhöhen“: nur Akzenttext.
  static const accentDarkHighContrast = GainerWorldStyle(
    maxSurfaceStep: 1.06,
    accentText: true,
  );

  static const depthDark = GainerWorldStyle(
    maxSurfaceStep: 1.15,
    accentText: true,
    glowOpacity: 0.12,
    gradient: true,
    doneTint: true,
    selectionTint: true,
  );

  static const depthLight = GainerWorldStyle(
    maxSurfaceStep: 1.06,
    accentText: true,
  );

  static const depthDarkHighContrast = GainerWorldStyle(
    maxSurfaceStep: 1.15,
    accentText: true,
    doneTint: true,
    selectionTint: true,
  );

  static const depthLightHighContrast = GainerWorldStyle(maxSurfaceStep: 1.06);

  @override
  bool operator ==(Object other) =>
      other is GainerWorldStyle &&
      other.maxSurfaceStep == maxSurfaceStep &&
      other.accentText == accentText &&
      other.glowOpacity == glowOpacity &&
      other.gradient == gradient &&
      other.doneTint == doneTint &&
      other.selectionTint == selectionTint;

  @override
  int get hashCode => Object.hash(
    maxSurfaceStep,
    accentText,
    glowOpacity,
    gradient,
    doneTint,
    selectionTint,
  );

  @override
  String toString() =>
      'GainerWorldStyle(maxSurfaceStep: $maxSurfaceStep, '
      'accentText: $accentText, glowOpacity: $glowOpacity, '
      'gradient: $gradient, doneTint: $doneTint, '
      'selectionTint: $selectionTint)';
}
