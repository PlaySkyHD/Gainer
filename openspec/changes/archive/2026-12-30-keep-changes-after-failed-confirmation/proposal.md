# Proposal: Rückblick behält fremde Änderungen nach einem Speicherfehler

## Why

Scheitert im offenen Jahresrückblick „Stimmt so“ oder „Rückgängig“, während eine andere Änderung gespeichert wird, zeigt er den anderen Satz bis zum Neuöffnen falsch (#1353). Gespeichert ist alles richtig.

## What Changes

- Nach einer gescheiterten eigenen Änderung zeigt der offene Rückblick für alle anderen Sätze den gespeicherten Stand.
- Ohne überlappende Änderung lädt er nach einem Speicherfehler weiterhin nicht neu.
- Ein Test sichert, dass ein älteres Ladeergebnis eine Bestätigung nicht überschreibt.

**Non-Goals:** Änderungen an Speicherformat, Satzregel, Oberfläche oder Übersichtskarte. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `year-review`: neue Anforderung „Gleichzeitige Änderungen an Bestätigungen“.

## Impact

- `YearReviewViewModel` in `apps/mobile/lib/ui/features/year_review/year_review_view_model.dart` und seine Tests. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit und Datenschutz: keine neuen Daten oder Empfänger; Bestätigungen bleiben je Konto auf dem Gerät.
- Einordnung: Fehlerbehebung an der privaten Kernjourney.
