# Tasks

## 1. Vertrag

- [x] 1.1 Fixture `contracts/fixtures/week-review.json` (Version `week-review-v1`) mit Regeln und allen Fällen aus Kriterium 1; geprüft durch die Fixturetests in 2.3 und 4.2.

## 2. Core

- [x] 2.1 Protein-Tagesziel in `NutritionAverageTargetInput` ergänzen (optional, bestehende Averages unverändert); Test: `NutritionAveragesFixtureTests` bleibt grün.
- [x] 2.2 `WeekReview.Compute` und `WeekReviewText` in `src/Gainer.Core/Insights/WeekReview.cs`.
- [x] 2.3 `WeekReviewFixtureTests` gegen die Fixture.

## 3. Server und MCP

- [x] 3.1 Abfrage der Wocheneingaben des angemeldeten Nutzers in Infrastructure; Integrationstest gegen Postgres.
- [x] 3.2 MCP-Tool `get_week_review` in `GainerStatisticsTools.cs` mit Prüfung Montag/abgeschlossene Woche.
- [x] 3.3 `ConnectorFlowTests`: zwei Nutzer, Standardwoche, Fehler für Nicht-Montag und laufende Woche.
- [x] 3.4 Skill `fitness-data-principles`: Zeile für `get_week_review`; geprüft durch `ConnectorFlowTests`.

## 4. App

- [ ] 4.1 `computeWeekReview` und `weekReviewSummary` in `apps/mobile/lib/domain/models/insights/week_review.dart`.
- [ ] 4.2 Dart-Fixturetest gegen `week-review.json`.
- [ ] 4.3 View-Model aus lokalen Repositories, erste Woche mit Daten, lokaler Merker der gesehenen Woche (je Konto, nicht synchronisiert); Unit-Tests zur Sichtbarkeit (Montag, Sonntag, Wochenwechsel, anderer Tag, Vorwoche ohne Daten).
- [ ] 4.4 Karte „Deine Woche“ in der Übersicht für heute mit × und VoiceOver-Label; Widget-Test.
- [ ] 4.5 Sheet „Wochenrückschau“ mit Blättern, Abschnitten, „Keine Daten“ und Hinweiszeile; Widget-Tests (Blättern, Offline nachgetragen).
- [ ] 4.6 Zeile „Wochenrückschau“ im Statistik-Segment; Widget-Test.
- [ ] 4.7 Goldens (leer, teilweise, voll; Textgröße 1 und 2) über `goldens.yml`.

## 5. Abschluss

- [ ] 5.1 Format, Analyzer und betroffene Tests lokal; `openspec validate add-week-review --strict`.
