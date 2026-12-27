# Tasks

## 1. Summen in der API

- [x] 1.1 `UsageCounters`, `UsageAccounts` und `UsageReportWorker`. Prüfung: `UsageReportTests` (Zeitfenster, mehrere Sitzungen, gesperrte und eingeladene Konten, Zurücksetzen, Schreiben beim Beenden, Datenbankfehler).
- [x] 1.2 Zählen in MCP-Filter, `SyncMutationsController` und `StravaExportProcessor`. Prüfung: Fälle in `ConnectorFlowTests`, `SyncClientApiTests` und `StravaExportTests`.
- [x] 1.3 `SyncOperations` stimmt mit `SyncMutationExecutor` überein. Prüfung: Test ruft den Executor mit jedem Namen auf.

## 2. Dashboards

- [x] 2.1 `gainer-api.json` erweitern und `gainer-usage.json` anlegen. Prüfung: Import in Grafana, jede Abfrage gegen Loki 3.7.0 mit Zeilen der laufenden API ohne Fehler, höchstens 26 Rasterzeilen.

## 3. Texte

- [x] 3.1 `deploy/Caddyfile`. Prüfung: `caddy validate`, `GET /datenschutz` enthält die Texte des Szenarios.
- [x] 3.2 `deploy/RUNBOOK.md` und `SECURITY.md`. Prüfung: `git grep -n 'gainer-usage.json' -- deploy/RUNBOOK.md` und `git grep -n 'Nutzungssummen' -- SECURITY.md` treffen.
