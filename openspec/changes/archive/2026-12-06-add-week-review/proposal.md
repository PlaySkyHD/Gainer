# Proposal

## Why

Gainer sammelt Training, Ernährung, Körperdaten, Cardio, Schritte und Wasser, die Auswertungen liegen aber in getrennten Bereichen. Es fehlt ein kurzer Rückblick, wie eine abgeschlossene Woche insgesamt lief und ob der Nutzer auf Kurs zu seinem Ziel ist (Issue #710). Gehört zur privaten Kernjourney (Übersicht und Statistik).

## What Changes

- Neue Kennzahl `week-review-v1`: eine abgeschlossene Woche (Montag bis Sonntag, lokal) mit Training, Ernährung, Gewicht, Cardio, Schritten und Wasser, Vergleich zur Vorwoche und bis zu drei regelbasierten Sätzen. Bereiche ohne Daten sind `null`, nie 0.
- Gemeinsame Fixture `contracts/fixtures/week-review.json`; App (Dart) und Server (C#) rechnen identisch, ohne Sprachmodell.
- Übersicht: Karte „Deine Woche“ für heute, ab Montag für die Vorwoche, bis geöffnet oder per × geschlossen (lokaler Merker je Gerät).
- Sheet „Wochenrückschau“ mit Blättern bis zur ersten Woche mit Daten, ohne laufende Woche.
- Statistik-Segment im Trainings-Tab: Zeile „Wochenrückschau“, öffnet dasselbe Sheet.
- MCP-Lesetool `get_week_review` (optional `weekStart`, nur abgeschlossene Wochen, Montag Pflicht).
- Core: Protein-Tagesziel neben kcal in der Zieleingabe der Ernährungsdurchschnitte (bestehende Averages unverändert).

Non-Goals: Push- oder lokale Benachrichtigungen, KI-Text, laufende Woche, gespeichertes Archiv, frei wählbarer Wochenbeginn, Teilen/Export, Energiebilanz, Muskelvolumen, Koffein.

Breaking Changes: keine. Kein neuer App-Endpunkt, keine Migration, keine Sync-Änderung.

Security: Das MCP-Tool liest nur Daten des angemeldeten Nutzers (Nutzer aus der Sitzung, Test mit zwei Nutzern). Der lokale Merker enthält nur ein Datum, wird nicht synchronisiert und liegt wie die übrigen lokalen Daten je Konto getrennt.

## Capabilities

### New Capabilities
- `week-review`: Kennzahlen, Sätze und Darstellung der Wochenrückschau (Karte, Sheet) samt gemeinsamer Fixture.

### Modified Capabilities
- `overview`: Karte „Deine Woche“ über den Tagespanels von heute.
- `training-statistics`: Zeile „Wochenrückschau“ im Statistik-Segment.
- `ai-connector`: lesendes Tool `get_week_review`.

## Impact

- Core: `src/Gainer.Core/Insights/WeekReview.cs` (neu), `Nutrition/NutritionAverages.cs` (Protein im Ziel-Input).
- Infrastructure: Abfrage der Wocheneingaben des angemeldeten Nutzers für MCP.
- API: `src/Gainer.Api/Mcp/GainerStatisticsTools.cs` (`get_week_review`), Skill `fitness-data-principles`.
- App: `apps/mobile/lib/domain/models/insights/week_review.dart` (neu), Übersicht (`calendar_screen.dart`), Statistik-Segment, neues Sheet, lokaler Merker in den Telefon-Einstellungen.
- Tests: xUnit/MSTest-Fixturetests, `ConnectorFlowTests`, Dart-Fixturetest, Widget- und Golden-Tests.
