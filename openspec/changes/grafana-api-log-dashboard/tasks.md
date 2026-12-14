# Tasks

## 1. Dashboard und Logstufe

- [x] 1.1 `deploy/grafana/gainer-api.json`: Kiosk-Dashboard nach design.md. Prüfung: Python-Skript lädt die Datei, verlangt den Input `DS_LOKI`, `${DS_LOKI}` an jedem Panel und Target, `service_name="gainer-api"` in jeder Abfrage, Health-Filter in jeder Request-Abfrage, keine Gruppierung nach `correlation_id` oder `trace_id` und höchstens 26 Rasterzeilen. Die Abfrage des Warnungs-Panels gegen einen lokalen Loki 3.7 mit Beispielzeilen geprüft: Sie liefert nur `<stufe>: <Kategorie>[<EventId>]`. Darstellung per Import in Grafana geprüft (Screenshot im PR).
- [x] 1.2 `src/Gainer.Api/appsettings.Production.json`: `Microsoft.EntityFrameworkCore.Database.Command` auf `Warning`. Prüfung: JSON gültig, `appsettings.Development.json` unverändert, `dotnet build src/Gainer.Api` kopiert die Datei.
- [x] 1.3 `appsettings.Production.json`: Konsolen-Formatter `simple` mit `SingleLine`. Prüfung: API mit `ASPNETCORE_ENVIRONMENT=Production` lokal starten, eine Warnung mit Exception und einen Request auslösen; jede Ausgabe ist eine Zeile, und das Pattern des Dashboards trifft die Request-Zeile.

## 2. Runbook und Validierung

- [x] 2.1 `deploy/RUNBOOK.md`: Abschnitt „Log dashboard (Loki and Grafana)“ unter „Monitoring, incidents, and rollback“, mit Leseweg von Grafana zu Loki, vollständiger Retention-Konfiguration (Löschung nach spätestens 8 Tagen), Hinweis in der Löschvorlage und einzeiligen Logs. Prüfung: Lesen des Abschnitts; `grep -nE '([0-9]{1,3}\.){3}[0-9]{1,3}' | grep -v '127\.0\.0\.1'` findet darin keine IP-Adresse außer Loopback. Die Loki-Konfiguration im Abschnitt ist mit Loki 3.7 `-verify-config` und einem Start geprüft.
- [x] 2.3 `deploy/Caddyfile`: Datenschutzseite um Betriebsprotokolle ergänzen, Aussage zum Zugriffsprotokoll begrenzen. Prüfung: `caddy validate` mit dem Image aus `deploy/Dockerfile.edge`; Edge lokal starten und `GET /datenschutz` enthält die Texte der Szenarien aller drei ios-app-Anforderungen.
- [x] 2.2 `openspec validate grafana-api-log-dashboard --strict` grün.
