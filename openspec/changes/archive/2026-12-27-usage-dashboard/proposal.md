# Proposal: Dashboard „Gainer Nutzung“ und erweitertes Betriebs-Dashboard

## Why

Das Dashboard „Gainer API“ zeigt Last und Fehler, aber nicht, wie viele Nutzer aktiv sind, welche Funktionen sie nutzen, wie viel die KI verbraucht und ob Strava-Exporte ankommen (#1315). Loki hält Logs nur 7 Tage, Werte für 30 Tage muss deshalb die API liefern.

## What Changes

- Die API schreibt alle 15 Minuten Summen ins Log: Konten und aktive Konten je Zeitfenster sowie Zähler für MCP-Tools, Sync-Mutationen und Strava-Exporte. Ohne Konto-ID und ohne Werte.
- Neues Dashboard `deploy/grafana/gainer-usage.json`.
- `deploy/grafana/gainer-api.json` zeigt zusätzlich Fehlerquote, letzten API-Start, fehlerhafte Endpunkte und Meldungen je Kategorie.
- Die Datenschutzseite nennt die Summen und ihren Zweck.

## Capabilities

### Modified Capabilities

- `operations`: neue Anforderungen „Nutzungssummen im Betriebsprotokoll“, „Feste Namen in Nutzungszählern“, „Dashboard Gainer Nutzung“ und „Fehlerübersicht im API-Dashboard“.
- `ios-app`: neue Anforderung „Datenschutzseite nennt Nutzungssummen“.

## Impact

- `src/Gainer.Core/Usage`, `src/Gainer.Infrastructure/Usage`, `SyncMutationsController`, `GainerConnectorExtensions`, `StravaExportProcessor`.
- `deploy/grafana`, `deploy/Caddyfile`, `deploy/RUNBOOK.md`, `SECURITY.md`.
- Kein neues Datenbankschema, kein geänderter API-Vertrag, keine Änderung an der App.
