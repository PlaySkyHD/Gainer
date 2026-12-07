# Proposal

## Why

Die Wochenrückschau (`week-review-v1`) liefert nur Wochensummen, aber nicht, an welchen Tagen trainiert, gegessen oder gelaufen wurde. Der geplante Tagesstreifen Mo–So (Parent #751, UI folgt im Sub-Issue #755) braucht Werte je Tag, und App, Server und MCP müssen sie gleich liefern (#754).

## What Changes

- Kennzahl `week-review-v2`: zusätzlich `days` mit genau sieben Einträgen Montag bis Sonntag (`date`, `workouts`, `kilocalories`, `proteinGrams`, `calories`, `protein`, `steps`, `cardioMinutes`). Fehlende Werte sind `null`, `workouts` 0 heißt kein Training. Alle v1-Wochenwerte und Sätze bleiben unverändert.
- Dart (`computeWeekReview`) und C# (`WeekReviewCalculator`) rechnen die Tageswerte gleich; die gemeinsame Fixture `contracts/fixtures/week-review.json` wird auf v2 gehoben und um Tagesfälle ergänzt.
- MCP `get_week_review` liefert additiv `days` (`calories`/`protein` als `hit|missed|noTarget`) und Version `week-review-v2`; Tool-Beschreibung und Skill `fitness-data-principles` nennen die Tageswerte.
- Keine sichtbare UI-Änderung: die App stellt `days` nur im Modell bereit.

Kein Breaking Change: das MCP-Ergebnis wird nur erweitert; die Versionskennung ändert sich von v1 auf v2.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `week-review`: Version v2, neue Anforderung Tageswerte der Woche, Fixture deckt Tagesfälle ab.
- `ai-connector`: `get_week_review` liefert Version v2 und die Tageswerte.

## Impact

- App: `apps/mobile/lib/domain/models/insights/week_review.dart`, Fixture-Test `test/domain/insights/week_review_fixture_test.dart`.
- Server: `src/Gainer.Core/Insights/WeekReview.cs`, `src/Gainer.Api/Mcp/GainerStatisticsTools.cs` (`WeekReviewResult`), `src/Gainer.Api/Mcp/Skills/fitness-data-principles/SKILL.md`, Tests `tests/Gainer.UnitTests/WeekReviewFixtureTests.cs`, `tests/Gainer.IntegrationTests/ConnectorFlowTests.WeekReview.cs`.
- Vertrag: `contracts/fixtures/week-review.json`. Keine REST-API, kein OpenAPI-, Sync- oder Datenbankänderung.
- Sicherheit und Datenschutz: keine neue Datenkategorie und kein neuer Empfänger; die Tageswerte stammen aus Daten, die das MCP bereits über andere Lesetools liefert. Der Nutzer kommt weiterhin nur aus der authentifizierten Sitzung.
- Journey: private Kernjourney (Rückblick auf die Woche); die Darstellung folgt in #755.

## Non-Goals

- Karte, Sheet, Tagesstreifen und jede sichtbare Änderung (#755).
- Änderungen an Sätzen oder v1-Wochenwerten, Speicherung oder Sync der Rückschau.
