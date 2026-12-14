# Design

## Datenquelle

Die API schreibt pro Request die Zeile `HTTP <method> <route> completed <status> in <ms> ms; correlation <id>; trace <id>`. Die Route ist die Routenvorlage (etwa `/api/v1/sync/clients/{clientId:guid}`), nicht der konkrete Pfad. Das Dashboard zerlegt die Zeile mit dem LogQL-Ausdruck `pattern` und gruppiert nur nach `method` und `route`. Konto-IDs, Korrelations-IDs und Trace-IDs erscheinen in keiner Auswertung. Die API braucht keine neuen Metriken.

Alloy auf dem API-Host liest die Docker-Logs des Compose-Service `api` und vergibt das Label `service_name="gainer-api"`. Der Upload geht über ein privates Netz an einen Proxy, der nur `POST /loki/api/v1/push` mit Basic Auth annimmt. Loki selbst lauscht nur lokal. Diese Komponenten laufen außerhalb des Repos; das Runbook beschreibt Rollen und Prüfschritte.

## Kiosk-Layout

Höchstens 26 Rasterzeilen, damit das Dashboard im Grafana-Kiosk-Modus auf 1080p ohne Scrollen passt: oben vier Kennzahlen (Requests, HTTP-5xx, p95-Dauer, Warnungen und Fehler), in der Mitte Requests nach Statusklasse als gestapelte Balken und die Antwortzeit (p95, Median), unten die meistgenutzten und die langsamsten Endpunkte als Tabellen sowie die letzten Warnungen und Fehler. Keine Legenden mit einem Eintrag je Route. Standardzeitraum 24 Stunden, Aktualisierung jede Minute.

## Einzeilige Logs

Der Standard-Konsolen-Formatter schreibt jeden Eintrag zweizeilig: `warn: <Kategorie>[<EventId>]`, darunter eingerückt die Meldung. Docker und Alloy machen daraus zwei Loki-Einträge, das Warnungs-Panel sähe nur die Kopfzeile. Produktion setzt deshalb `SingleLine`; Meldung und Exception landen in derselben Zeile. Die Request-Zeile bleibt für das Pattern `<_>HTTP …` lesbar, weil `<_>` das Präfix aufnimmt. Eine Multiline-Stufe in Alloy wäre die Alternative, hinge aber an der Konfiguration jedes Betreibers.

## Leseweg

Der Log-Proxy nimmt nur Uploads an. Grafana fragt Loki direkt ab, am einfachsten auf demselben Host über Loopback. Läuft Grafana anderswo, braucht es einen eigenen privaten Leseweg.

## Datenschutz

Die Logs enthalten nicht die IP-Adresse der Anfrage. Die Korrelations-ID stammt aus dem Header `X-Correlation-ID`, den Gainers Apps nicht senden; ohne ihn erzeugt die API einen Zufallswert. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f (Betrieb und Fehlersuche). Aussagen zur Kontolöschung beziehen sich auf die Datenbank, Betriebsprotokolle sind die benannte Ausnahme. Neben Request-Zeilen, Warnungen und Fehlern schreibt die API Betriebsmeldungen auf `Information`; einzelne davon enthalten Konto-GUIDs (etwa `AccountDeletionService` bei Kontolöschungen). Das Warnungs-Panel läuft auf einem Kiosk-Monitor und zeigt deshalb nur Stufe, Kategorie und Event-ID (`regexp` und `line_format`), nie den Meldungstext: Der kann Konto-IDs, Korrelations- und Trace-IDs oder Ausschnitte von Strava-Antworten enthalten. Details liest der Betreiber in Grafana Explore. Mit Alloy liegt eine zweite Kopie beim Betreiber. Empfänger bleibt der Betreiber selbst, die Übertragung läuft über ein privates Netz, Loki löscht nach 7 Tagen; weil der Compactor Chunks verzögert entfernt (Standard 2 h), sagt die Datenschutzseite „spätestens 8 Tage“. Die Seite und die Löschvorlage im Runbook nennen, dass Einträge mit Konto-ID eine Kontolöschung bis dahin überdauern. Die Datenschutzseite nennt diese Betriebsprotokolle im Abschnitt „Wie lange Gainer Daten speichert“ (Entscheidung des Betreibers im Review von #1044); die Aussage zum Zugriffsprotokoll wird auf Protokolle mit IP-Adressen begrenzt.

## SQL-Logs

`Microsoft.EntityFrameworkCore.Database.Command` loggt jede ausgeführte Abfrage auf `Information`. In Produktion genügt `Warning`; Development behält seine eigene Konfiguration.

## Privacy-Manifeste

Die Änderung betrifft nur Server und Betrieb. Runner, WidgetExtension und GainerWatch erheben dadurch keine neuen Daten, nutzen keine neuen Required-Reason-APIs und tracken nicht; ihre `PrivacyInfo.xcprivacy` bleiben unverändert.
