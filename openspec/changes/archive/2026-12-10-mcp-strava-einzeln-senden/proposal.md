# Proposal

## Why

In der Cardio-Detailansicht der App kann der Nutzer eine Einheit einzeln an Strava senden, auch ältere oder fehlgeschlagene und unabhängig vom Schalter der Art, und sieht dort ihren Strava-Stand. Über den KI-Connector (MCP) geht beides nicht: `get_strava_status` kennt nur Verbindung und Schalter (#836, Folge-Issue der MCP-Parität #818).

## What Changes

- Neues Schreib-Tool `send_cardio_session_to_strava` (nur mit Schreibrecht): prüft Server-Einrichtung, Verbindung, Einheit und Herkunft; ist der Export der Einheit wie in der App schon unterwegs oder abgeschlossen, liefert es `Unchanged` mit dem Stand (abgeschlossen mit Aktivitäts-ID), sonst (ohne Export oder nach `Failed`) eine Vorschau mit Bestätigungstoken; erst mit Token stößt es über `IStravaIntegrationService.RequestExportAsync` den Versand an. Fehler des Strava-Dienstes werden auf eigene Meldungen abgebildet.
- `get_cardio_session` liefert das neue Feld `strava` (`status`, `activityId`) aus `GetExportAsync`; `null` ohne Verbindung oder ohne angestoßenen Versand. `list_cardio_sessions` bleibt unverändert.
- `GainerMcpGuidance.Instructions` und der Skill `fitness-data-principles` nennen das Tool und grenzen es von „Cardio hat kein Schreib-Tool“ ab.
- Keine Breaking Changes: das Antwortfeld ist neu und optional, Sync, App und HTTP-API bleiben unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: neue Anforderungen „Einzeln an Strava senden über MCP“, „Prüfreihenfolge beim Senden an Strava über MCP“ und „Strava-Stand einer Cardio-Einheit über MCP“.

## Impact

- **MCP/Backend:** neue Tool-Klasse `GainerStravaWriteTools` (Registrierung in `GainerConnectorExtensions`), `GainerCardioTools.GetCardioSession` mit neuem Ergebnisfeld, `GainerMcpGuidance`, `Skills/fitness-data-principles/SKILL.md`. Genutzt werden die bestehenden `ICardioSessionQueries.GetAsync`, `IStravaIntegrationService.GetStatusAsync`, `GetExportAsync` und `RequestExportAsync`; der Export-Worker bleibt unverändert.
- **Datenmodell:** keine Änderung, keine Migration, keine Sync-Protokollerhöhung.
- **Security:** Nutzer aus `IUserContext`; fremde Einheiten verhalten sich wie unbekannte (Query-Filter). Ohne Schreibrecht fehlt das Tool (Filter für Tools ohne `readOnlyHint`). Versand nur nach Bestätigung, weil Daten an einen Drittanbieter gehen. Keine Strava-Fehlertexte, Tokens oder Fitnessdaten in Tool-Fehlern oder Logs.
- **Datenschutz:** kein neuer Empfänger, keine neue Kategorie; die Datenschutzerklärung nennt den Einzelversand schon (`deploy/Caddyfile`, „oder die du einzeln sendest“). Privacy-Manifeste unverändert, die App ändert sich nicht.
- **Non-Goals:** Strava verbinden und trennen per MCP (Ausnahme laut #818), Einzelversand von Krafttrainings (die App kann es nicht), Änderungen am Export-Worker, Versandweg nachgetragener Einheiten (#834).
- **Phase:** private Kernjourney (KI-Connector, Parität zur App).
