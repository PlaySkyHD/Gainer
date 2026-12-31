# Tasks

## 1. Gemeinsame Grenzen

- [x] 1.1 `DailyRequestLimits` anlegen und in `TrainingImportQuota`, `MuscleSuggestionQuota`, `MealEstimationQuota` sowie `MealEstimationConfigurationHealthCheck` verwenden; Prüfung: neuer Test, dass alle drei Kontingente ungültige Werte mit `InvalidOperationException` ablehnen, die bestehenden Tests der drei Funktionen und die Suche nach den Zahlen aus dem Issue ohne Treffer

## 2. Readiness

- [x] 2.1 `AiQuotaConfigurationHealthCheck` mit Readiness-Tag registrieren; Prüfung: Tests für jeden Abschnitt und jede Grenze knapp außerhalb, Randwerte, Vorgabewerte und nicht lesbaren Wert über die echte Registrierung
- [x] 2.2 `deploy/RUNBOOK.md` im Punkt „Alert on `/health/ready`“ ergänzen; Prüfung: Abgleich mit der Spec und `scripts/lint.sh`
