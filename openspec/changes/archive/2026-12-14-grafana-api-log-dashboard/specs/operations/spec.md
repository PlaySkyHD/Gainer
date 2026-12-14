## ADDED Requirements

### Requirement: Importierbares Log-Dashboard der API

`deploy/grafana/gainer-api.json` SHALL ein Grafana-Dashboard mit Loki-Datenquelle als Import-Input sein. Jede Abfrage MUST den Stream `service_name="gainer-api"` lesen, Requests nur nach Methode, Routenvorlage, Status und Dauer auswerten und `/health/live` sowie `/health/ready` ausschließen. Alle Panels MUST in 26 Rasterzeilen passen.

#### Scenario: Import

- **GIVEN** ein Grafana mit einer Loki-Datenquelle
- **WHEN** der Betreiber die Datei importiert
- **THEN** fragt Grafana die Loki-Datenquelle ab, und jedes Panel nutzt sie

#### Scenario: Keine Kontodaten

- **WHEN** jemand die Abfragen des Dashboards liest
- **THEN** gruppiert keine Abfrage nach Korrelations-ID, Trace-ID oder Konto, und jede Request-Abfrage filtert die beiden Health-Routen heraus

#### Scenario: Warnungs-Panel ohne Meldungstext

- **GIVEN** eine Warnung, deren Meldung eine Konto-ID oder einen Strava-Antwortausschnitt enthält
- **WHEN** das Panel „Letzte Warnungen und Fehler“ sie anzeigt
- **THEN** zeigt es nur Stufe, Kategorie und Event-ID, nicht die Meldung

### Requirement: SQL-Befehlslogs in Produktion ab Warning

`src/Gainer.Api/appsettings.Production.json` SHALL die Kategorie `Microsoft.EntityFrameworkCore.Database.Command` auf `Warning` setzen. Andere Kategorien und `appsettings.Development.json` SHALL unverändert bleiben.

#### Scenario: Produktion

- **GIVEN** die API läuft mit `ASPNETCORE_ENVIRONMENT=Production`
- **WHEN** sie eine SQL-Abfrage ausführt
- **THEN** schreibt EF Core dafür keine Logzeile auf `Information`

### Requirement: Einzeilige Konsolenlogs in Produktion

`src/Gainer.Api/appsettings.Production.json` SHALL den Konsolen-Formatter `simple` mit `SingleLine` setzen, damit jeder Logeintrag samt Meldung und Exception eine Zeile ist. Die Request-Zeile MUST weiter dem Muster des Dashboards entsprechen.

#### Scenario: Warnung in Loki

- **GIVEN** Alloy liest die Docker-Logs der API zeilenweise
- **WHEN** die API eine Warnung oder einen Fehler mit Exception loggt
- **THEN** enthält ein einziger Loki-Eintrag Stufe, Kategorie, Meldung und Exception

### Requirement: Log-Anbindung im Runbook

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Log dashboard (Loki and Grafana)“ enthalten: Alloy liest nur die Logs des Compose-Service `api` mit Label `service_name="gainer-api"`, der Upload geht über ein privates Netz an einen Proxy, der nur `POST /loki/api/v1/push` mit Basic Auth annimmt, dazu Leseweg, Import und Kiosk-Playlist. Der Abschnitt MUST NOT Hostnamen, IP-Adressen oder Zugangsdaten des Betreibers nennen (Loopback erlaubt).

#### Scenario: Anbindung prüfen

- **WHEN** der Betreiber dem Abschnitt folgt
- **THEN** erhält er ohne Zugangsdaten `401` vom Proxy, mit Zugangsdaten `204`, und sieht danach `{service_name="gainer-api"}` in Grafana Explore

### Requirement: Aufbewahrung in Loki im Runbook

Der Runbook-Abschnitt „Log dashboard (Loki and Grafana)“ SHALL die vollständige Retention-Konfiguration für 7 Tage nennen (`retention_period: 168h`, Compactor mit Retention und `delete_request_store`, Schema `tsdb` `v13` mit 24h-Index) und dass Einträge nach spätestens 8 Tagen gelöscht sind, solange Loki läuft; Loki und Grafana laufen auf Geräten des Betreibers. Die Textvorlage für Löschanfragen MUST nennen, dass Betriebsprotokolle die Kontokennung bis dahin enthalten können.

#### Scenario: Frist passt zur Datenschutzseite

- **WHEN** der Betreiber Loki nach dem Runbook einrichtet
- **THEN** stimmt die dort genannte Löschfrist mit „nach spätestens 8 Tagen“ auf `/datenschutz` überein
