import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// WCAG 2.x Kontrastverhältnis wie in `gainer_contrast_test.dart`.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + .05) / (darker + .05);
}

/// Seiten- und Sheet-Paletten, in denen Übungskarte, Satzzeile und
/// Auswahlquadrate liegen.
const _pagePalettes = {
  'light': GainerColors.light,
  'dark': GainerColors.dark,
  'darkSheet': GainerColors.darkElevated,
  'lightHighContrast': GainerColors.lightHighContrast,
  'darkHighContrast': GainerColors.darkHighContrast,
  'darkSheetHighContrast': GainerColors.darkElevatedHighContrast,
};

/// Anzeigefenster: Pausenleiste, Timer-Sheet, minimiertes Training.
const _windowPalettes = {
  'window': GainerColors.window,
  'windowHighContrast': GainerColors.windowHighContrast,
};

/// Zusammengesetzte Flächen des Trainings (Spec 12.1, Punkt 1): Text auf
/// einer Fläche mindestens 4,5:1, Grafik (Rahmen, Haken, Kontur) 3:1, in
/// Hell, Dunkel, Sheet, Fenster und mit „Kontrast erhöhen“.
void main() {
  group('Satzzeile und Übungskarte', () {
    for (final MapEntry(key: name, value: c) in _pagePalettes.entries) {
      test('Satznummer, Felder und Haken ($name)', () {
        // Aktuelle Satznummer: Ziffer in Textfarbe auf dem Feld, Rahmen in
        // Textfarbe (R5 E #4).
        expect(
          _contrast(c.primaryText, c.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(c.primaryText, c.surface), greaterThanOrEqualTo(3));
        // Entwurf im aktuellen Satz: Textfarbe auf dem Feld.
        expect(
          _contrast(c.primaryText, c.elevatedSurface),
          greaterThanOrEqualTo(7),
        );
        // Offene Satznummer: Sekundärtext auf Feld.
        expect(
          _contrast(c.secondaryText, c.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        // Vorwert als Platzhalter im Satzfeld gilt als Text.
        expect(
          _contrast(c.placeholderText, c.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        // Erledigter Haken: Tintenhaken auf Signal; das Quadrat grenzt sich
        // über Signal (dunkel) bzw. seine Kontur (hell, HC) vom Panel ab.
        expect(_contrast(c.onSignal, c.signal), greaterThanOrEqualTo(3));
        final squareEdge = c.signalEdge == c.signal ? c.signal : c.signalEdge;
        expect(_contrast(squareEdge, c.surface), greaterThanOrEqualTo(3));
        // Offener Haken in Steuerfarbe, aktueller in Textfarbe.
        expect(_contrast(c.control, c.surface), greaterThanOrEqualTo(3));
        expect(_contrast(c.primaryText, c.surface), greaterThanOrEqualTo(3));
      });

      test('Auswahl und Rahmen-Chips ($name)', () {
        // Gewähltes Auswahlquadrat und Superset-Buchstabe: Umkehrung.
        expect(_contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        // Primärer Muskel-Chip: Auswahlfläche mit Rahmen (R5 D.7).
        expect(
          _contrast(c.primaryText, c.selectionFill),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(c.selectionFrame, c.surface), greaterThanOrEqualTo(3));
        // Sekundärer Muskel-Chip: Text und Rahmen in Textfarbe auf Panel.
        expect(_contrast(c.accent, c.surface), greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('Anzeigefenster', () {
    for (final MapEntry(key: name, value: c) in _windowPalettes.entries) {
      test('Fenstertasten und Kennungen ($name)', () {
        // Neutrale Fenstertaste: Symbol oder „+15 s“ auf Fenster-Feld.
        expect(
          _contrast(c.primaryText, c.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        // Deaktiviert bleibt sie erkennbar.
        expect(
          _contrast(c.disabledText, c.elevatedSurface),
          greaterThanOrEqualTo(1.5),
        );
        // Signaltaste ▶ „Start“.
        expect(_contrast(c.onSignal, c.signal), greaterThanOrEqualTo(4.5));
        // Kennung „PAUSE · VON 3:00“ und „ALS NÄCHSTES“.
        expect(
          _contrast(c.secondaryText, c.background),
          greaterThanOrEqualTo(4.5),
        );
        // Gewählte Schnellwahl mit Auswahlfläche und Rahmen (R5 D.7): Text
        // auf der Fläche, Rahmen gegen Fläche und Fenster-Feld.
        expect(
          _contrast(c.primaryText, c.selectionFill),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(c.selectionFrame, c.selectionFill),
          greaterThanOrEqualTo(3),
        );
        expect(
          _contrast(c.selectionFrame, c.elevatedSurface),
          greaterThanOrEqualTo(3),
        );
        // Haarlinie über „Als Nächstes“ ist dekorativ; das Fenster selbst
        // grenzt sich über seine Kante ab.
        expect(c.separator, isNot(c.background));
      });
    }
  });
}
