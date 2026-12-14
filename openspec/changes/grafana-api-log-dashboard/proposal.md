# Proposal: Grafana-Dashboard für API-Logs in Loki

## Why

Die Logs der produktiven API lassen sich nur per `docker logs` auf dem Server lesen (#1044). Für Last, Fehlerquote, Antwortzeiten und genutzte Endpunkte fehlt eine Übersicht, die ein Betreiber auch auf einem Kiosk-Monitor laufen lassen kann. Außerdem schreibt EF Core in Produktion jede SQL-Abfrage auf Stufe `Information` ins Log. Das bläht ein zentrales Log ohne Nutzen auf.

## What Changes

- Neue Datei `deploy/grafana/gainer-api.json`: Import-Dashboard mit Loki-Datenquelle als Import-Input. Es wertet die vorhandene Logzeile `HTTP <method> <route> completed <status> in <ms> ms` des Streams `service_name="gainer-api"` aus. Health-Checks bleiben außen vor. Das Layout passt ohne Scrollen auf einen 1080p-Monitor.
- Neue Datei `src/Gainer.Api/appsettings.Production.json`: `Microsoft.EntityFrameworkCore.Database.Command` auf `Warning` und einzeilige Konsolenlogs (`SingleLine`), damit Warnungen samt Meldung als ein Loki-Eintrag ankommen.
- `deploy/Caddyfile`: Die Datenschutzseite nennt Betriebsprotokolle (Inhalt, Konto-ID, Auswertung beim Betreiber, Löschung nach spätestens 8 Tagen, Verbleib nach Kontolöschung) und begrenzt die Aussage zum Zugriffsprotokoll auf Protokolle mit IP-Adressen.
- `deploy/RUNBOOK.md`: Abschnitt „Log dashboard (Loki and Grafana)“ zur Anbindung über Alloy und einen privaten Log-Proxy, zum Leseweg von Grafana, zum Import und zur Kiosk-Playlist. Ohne Hostnamen, IP-Adressen oder Zugangsdaten des Betreibers; nur die Loopback-Adresse in der Loki-Konfiguration.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderungen „Datenschutzseite nennt Betriebsprotokolle“ und „Datenschutzseite nennt Auswertung und Frist der Betriebsprotokolle“ und „Rechtsgrundlage der Betriebsprotokolle“.
- `operations`: neue Anforderungen „Importierbares Log-Dashboard der API“, „SQL-Befehlslogs in Produktion ab Warning“, „Einzeilige Konsolenlogs in Produktion“, „Log-Anbindung im Runbook“ und „Aufbewahrung in Loki im Runbook“.

## Impact

- `deploy/grafana/gainer-api.json`, `src/Gainer.Api/appsettings.Production.json`, `deploy/Caddyfile`, `deploy/RUNBOOK.md`.
- Die Logstufe wirkt mit dem nächsten Deploy der API. Loki, Alloy und Grafana gehören nicht zum Deployment; der Betreiber richtet sie nach dem Runbook selbst ein.
