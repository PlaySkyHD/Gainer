# Proposal

## Why

Liefert der KI-Anbieter beim Muskelvorschlag eine Antwort ohne `output`, mit `output` als Objekt oder ohne `content`, wirft das Lesen der Antwort eine unerwartete Ausnahme. Der Client bekommt dann einen 500 statt des fachlichen Fehlers `invalid_provider_response` (502), und die App kann keinen erneuten Versuch anbieten (#942).

## What Changes

- Der Muskelvorschlag liest den Ausgabetext der KI-Antwort über denselben robusten Leser wie die Ernährungs-Adapter. Jede unerwartete Antwortform führt zu 502 `invalid_provider_response`.
- Der gemeinsame Leser wandert aus dem Ernährungs- in einen gemeinsamen KI-Bereich der Infrastruktur, weil Training und Ernährung ihn nutzen. Sein Verhalten bleibt unverändert.
- Gültige Antworten liefern weiterhin dasselbe Ergebnis.

Non-Goals: Validierung der Inhalte des Vorschlags (führt schon zu 502), Änderungen an den Ernährungs-Adaptern über die Verschiebung hinaus, App-Änderungen.

Security: keine Auswirkung; der Nutzer kommt weiter nur aus der Sitzung, Antwortinhalte landen nicht in Logs. Kein Breaking Change.

Phase: private Kernjourney (Übungskatalog, „Mit KI ermitteln“).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: Anforderung „Kontingent und Fehler“ bekommt das Szenario „Unerwartete Antwort der KI“.

## Impact

- API: `POST` des Muskelvorschlags antwortet bei unlesbarer Anbieterantwort mit 502 `invalid_provider_response` statt 500. Vertrag (OpenAPI) unverändert.
- Backend: `OpenAiMuscleSuggester`, `OpenAiOutputText` (Namespace `Gainer.Infrastructure.Ai`), `using` in `OpenAiMealEstimator` und `OpenAiNutritionLabelScanner`.
- Tests: `MuscleSuggestionTests`.
- Keine Datenmodelle, Migrationen, MCP-Tools oder Dependencies betroffen.
