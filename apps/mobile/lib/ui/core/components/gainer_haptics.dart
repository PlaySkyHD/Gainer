import 'package:flutter/services.dart';

/// Haptik-Leitlinie der App. Screens rufen nur diese Funktionen auf, nie
/// `HapticFeedback` direkt, damit gleiche Ereignisse gleich spürbar sind.
///
/// Haptik nur für bedeutsame Momente und im selben Frame wie die sichtbare
/// Rückmeldung. Normales Antippen, Navigieren und Scrollen bleiben ohne
/// Haptik.
abstract final class GainerHaptics {
  /// Ein Wert oder eine Auswahl wechselt (Segment, Picker, Umschalter,
  /// Einrasten beim Ziehen).
  static Future<void> selection() => HapticFeedback.selectionClick();

  /// Eine Aktion hat sofort gegriffen (Kopieren, Satz abhaken, Hinzufügen).
  static Future<void> confirm() => HapticFeedback.lightImpact();

  /// Kartenwechsel im Jahresrückblick. Nur dort ist auch Blättern spürbar.
  static Future<void> cardStep() => HapticFeedback.selectionClick();

  /// Höhepunkt einer Karte im Jahresrückblick.
  static Future<void> cardHighlight() => HapticFeedback.mediumImpact();

  /// Aufprall beim Auflösen der Schätzkarte im Jahresrückblick.
  static Future<void> cardImpact() => HapticFeedback.heavyImpact();

  /// Löschen wurde ausgelöst oder bestätigt.
  static Future<void> delete() => HapticFeedback.mediumImpact();

  /// Ein längerer Vorgang ist erfolgreich abgeschlossen (Training gespeichert,
  /// Gerätewechsel fertig).
  static Future<void> success() => HapticFeedback.successNotification();

  /// Ein Hinweis, der Aufmerksamkeit braucht, aber kein Fehler ist.
  static Future<void> warning() => HapticFeedback.warningNotification();

  /// Eine Aktion ist fehlgeschlagen.
  static Future<void> error() => HapticFeedback.errorNotification();
}
