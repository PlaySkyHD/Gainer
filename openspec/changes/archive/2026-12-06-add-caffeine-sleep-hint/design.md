# Design

## Context

Siehe proposal.md – Why. Das Sheet (`CaffeineSheet`) bekommt die `CaffeineCurve` des angezeigten Tags; `bedtimeMilligrams` und `overTolerance` sind dort bereits gerundet und gegen die Fixture `contracts/fixtures/caffeine-curve.json` geprüft. `get_caffeine` liefert `hints.overTolerance` aus `Gainer.Core.Nutrition.CaffeineCurve.OverTolerance`.

## Goals / Non-Goals

- Ziel: Satzauswahl rein und ohne Flutter testbar; Texte und Studienwerte an einer Stelle mit Quelle im Kommentar.
- Kein neuer Zustand außerhalb des offenen Sheets, keine Änderung an Kurve, Fixture-Formel oder Serverberechnung.

## Decisions

- **Satzlogik als reine Funktion** `caffeineBedtimeSentence(milligrams, tolerance, past)` liefert Text und `exceeds` in `lib/domain/models/nutrition/caffeine_sleep.dart`, zusammen mit den Studienkonstanten. Alternative: Logik im Widget – schwerer testbar.
- **Vergangen** heißt: angezeigter Tag liegt vor dem heutigen lokalen Kalendertag (`localDateOf(repository.clock())`). Das ViewModel liefert `caffeineDayIsPast`; `showCaffeineSheet` reicht es als `past` an `CaffeineSheet`. Heute und künftige Tage gelten als „voraussichtlich“, wie im Issue.
- **Infobereich** als `StatefulWidget` mit lokalem `bool` (startet eingeklappt, wird bei jedem neuen Sheet neu gebaut) und `GainerListRow(expanded: …)` als Kopf: drehender Chevron und `Semantics(expanded:)` sind dort schon gelöst. Alternative: eigener Disclosure-Baustein – unnötig.
- **MCP-Feld umbenennen** statt duplizieren: `hints.overTolerance` → `hints.exceedsToleranceAtBedtime`. Core-Name `OverTolerance` und Fixture bleiben, damit App und Server weiter gegen dieselbe Fixture laufen.

## Risks / Trade-offs

- [Längere Texte bei Textgröße 2] → Sheet scrollt bereits; Widget-Test bei 1,3/1,5/2,0 und Goldens beider Zustände.
- [Assistent nennt trotzdem Minuten] → Tool-Beschreibung und Skill verbieten es ausdrücklich.

## Migration Plan

Keine Datenmigration. Rückweg: Revert des PRs.
