# Design

## Context

Motivation: siehe proposal.md. `TrainingImportQuota`, `MuscleSuggestionQuota` und `MealEstimationQuota` prüfen dieselben Grenzen erst beim Erzeugen des Singletons; `MealEstimationConfigurationHealthCheck` wiederholt sie für `MealEstimation`. Betroffen sind nur API und Betrieb; UI, lokale Persistenz, Sync, Fachdaten, Analytics und RAG nicht.

## Goals / Non-Goals

**Goals:**
- Eine Quelle der Grenzen für Kontingente und Health-Checks.
- Ein Konfigurationsfehler fällt vor dem Umschalten im Deploy auf.

**Non-Goals:**
- Änderung am Verhalten der Kontingente oder an ihren Fehlertexten.

## Decisions

- **„Nicht bereit“ statt `Degraded`:** ASP.NET Core antwortet bei `Degraded` mit 200, niemand bemerkt es. „Nicht bereit“ entspricht dem bestehenden Vertrag im Runbook (Nutzerentscheidung vom 2026-12-31).
- **Eigener Check `ai-quota-configuration`** statt Erweiterung von `meal-estimation-configuration`: Name und Meldung passen zum Fehler.
- **`DailyRequestLimits.FindError`** (`src/Gainer.Infrastructure/Ai`) liefert `null` oder den Fehlertext mit dem Abschnitt. Die Kontingente werfen damit weiter `InvalidOperationException`, die Checks melden `Unhealthy`. Alternative `IValidateOptions`: ändert den Zeitpunkt und den Typ der Ausnahme, ohne den Readiness-Check zu ersetzen.
- **Nicht lesbare Werte** werfen beim Binden; der Health-Check-Dienst wertet eine Ausnahme als `Unhealthy`. Kein eigener Fang.

## Risks / Trade-offs

- [Eine heute laufende Instanz mit ungültiger Grenze wird beim nächsten Deploy nicht bereit] → gewollt; ohne gesetzte Umgebungsvariablen gelten die gültigen Vorgabewerte aus `deploy/compose.yaml` und den Options-Klassen.
