# Proposal: Abfragen des API-Dashboards an die Quelle binden

## Why

`deploy/grafana/gainer-api.json` erkennt Request-Zeilen und den API-Start nur an Textfragmenten. Eine fremde Logzeile mit passendem Text zählt mit und kann 5xx-Antworten oder Endpunkte vortäuschen (#1320). `gainer-usage.json` verlangt seit #1316 schon Stufe, Kategorie und Event-ID.

## What Changes

- Die Zeilenfilter für Request-Zeilen und API-Start verlangen Stufe, Kategorie und Event-ID am Zeilenanfang.
- Das Runbook nennt diese Bindung.

## Capabilities

### Modified Capabilities

- `operations`: neue Anforderung „Dashboard-Abfragen an die Quelle gebunden“.

## Impact

- `deploy/grafana/gainer-api.json`, `deploy/RUNBOOK.md`. Muster, Gruppierung, Panels und Layout bleiben; kein Code der API. Der Betreiber importiert die Datei neu.
