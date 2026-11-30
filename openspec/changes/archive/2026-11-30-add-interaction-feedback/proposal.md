# Proposal

## Why

Manche Buttons und Zeilen geben kein Feedback. „Einladungslink kopieren“ in der Zugangsverwaltung kopiert still, Listenzeilen und Kacheln im Aktions-Sheet reagieren beim Drücken nicht, und VoiceOver erfährt nichts vom Ergebnis. Das wirkt kaputt. Bevor die Bereiche einzeln nachgezogen werden, braucht es gemeinsame Bausteine, damit nicht jeder Screen eine eigene Variante baut.

## What Changes

- Druck-Feedback beim Aufsetzen des Fingers für alle tippbaren Core-Bausteine: Zeilen heben sich grau hervor wie iOS-Zellen, Buttons und Tabs werden blasser, Kacheln geben leicht nach (bei reduzierter Bewegung nur Abblenden). Neuer Baustein `GainerPressable` mit Button-Semantik, VoiceOver-Aktion für langes Drücken und 44-pt-Trefferfläche.
- `GainerListRow` erhält `enabled`, `isDestructive` und `selected`; Zeilen mit Switch sind ein VoiceOver-Element.
- Kurze Bestätigung `showGainerConfirmation` (Pille oben, Haptik, VoiceOver-Ansage, verschwindet nach 1,5 s). Kopieren läuft nur über `copyWithFeedback` und `GainerCopyRow` mit „Kopiert“ oder „Kopieren fehlgeschlagen“.
- Haptik-Leitlinie `GainerHaptics` (Auswahl, Bestätigen, Löschen, Erfolg, Warnung, Fehler) und Fehlermeldung `GainerErrorText` mit Ansage.
- Wischen zum Löschen ist für VoiceOver als Aktion erreichbar; Sheets und Tableiste beachten reduzierte Bewegung.
- Angewendet auf Einladungslink, MCP-Adresse (Verbundene Apps, Anleitung) und Übergabedaten im Sync.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `app-design`: neue Anforderungen „Druck-Feedback“, „Bestätigung, Fehler und Haptik“, „Zustände von Listenzeilen“ und „Kopieren mit Bestätigung“, geänderte Anforderung „Listenzeilen und Gesten“.

## Impact

Nur App: `lib/ui/core/components` (neu `gainer_pressable.dart`, `gainer_confirmation.dart`, `gainer_clipboard.dart`, `gainer_haptics.dart`, `gainer_error_text.dart`; geändert Listenzeile, Aktions-Sheet, Tableiste, Sheet, Wischen zum Löschen, gruppierte Karte), neue Farbrolle `highlight`, die drei Kopierstellen in `access` und `sync`. Kein Server, kein Endpunkt, keine Daten; der MCP-Server bleibt unverändert, weil keine neuen Inhalte entstehen.
