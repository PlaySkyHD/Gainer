# Proposal

## Why

Seit #709 lässt sich die Koffein-Halbwertszeit von Hand zwischen 1,5 und 10 h einstellen (Standard 5 h). Ohne Anhaltspunkt weiß der Nutzer nicht, welcher Wert zu ihm passt. Ein kurzer Assistent schätzt mit zwei Ja/Nein-Fragen einen groben Richtwert und schlägt ihn als Einstellung vor (Issue #712).

## What Changes

- Reine App-Funktion `CaffeineHalfLifeEstimate.estimate` (`caffeine-half-life-estimate-v1`): 5 h × Rauchen 0,65 × Pille 1,5, auf 0,5 h gerundet (x,25/x,75 aufrunden), begrenzt auf 1,5–10 h; Konstanten und Quellen an einer Stelle.
- Im Sheet „Halbwertszeit“ der Koffein-Einstellungen unter dem −/+-Wert eine Taste „Schätzen“ (VoiceOver „Halbwertszeit schätzen“).
- Sheet „Halbwertszeit schätzen“: Einleitung, zwei Fragen ohne Vorauswahl, Ergebnis immer mit Hinweis, aufklappbare Quellen, „Übernehmen“ (erst mit beiden Antworten) und „Abbrechen“.
- „Übernehmen“ speichert nur die Halbwertszeit über das bestehende Profilfeld (wie eine manuelle Änderung, offline über die Outbox) und setzt den Wert im Halbwertszeit-Sheet; die Antworten bleiben nur im Speicher des offenen Sheets.

### Non-Goals

- Weitere Faktoren (Schwangerschaft, Genetik, Alter, Leber, Medikamente, Zigarettenmenge), gespeicherte Antworten, MCP-Tool, Serverberechnung.
- Änderungen an Feld, Grenzen oder Standard der Halbwertszeit.

## Capabilities

### Modified Capabilities

- `body-tracking`: neue Anforderung „Halbwertszeit schätzen“.

## Impact

- App: `lib/domain/models/nutrition/caffeine_half_life_estimate.dart`, `lib/ui/features/profile/caffeine_half_life_estimate_sheet.dart`, `caffeine_settings_section.dart`; Unit-, Widget- und Golden-Tests.
- Kein Backend, keine Migration, kein Vertrag. Datenschutzerklärung und Privacy Manifeste unverändert, weil nur die bestehende Halbwertszeit gespeichert wird.
