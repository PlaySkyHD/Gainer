# Proposal

## Why

Ein neues Konto startet mit leeren Seiten. Was zuerst zu tun ist, verteilt sich auf vier Bereiche, und ohne Plan lässt sich kein Rhythmus anlegen (#1153). Künftig führt eine Karte „Erste Schritte“ durch den Anfang, und drei fertige Startpläne ersetzen das leere Blatt. Teil der privaten Kernjourney (Training, Körper, Ernährung).

## What Changes

- Neue Karte „Erste Schritte“ in der Übersicht von heute, nur für neue Konten, mit vier Schritten, deren Haken sich aus den Daten ergeben.
- Neue Seite „Startplan wählen“ mit drei Studio-Programmen samt Vorschau; erreichbar aus der Karte und dauerhaft unter Training → Pläne.
- Übernahme legt alle Pläne eines Programms zusammen an, ohne vorhandenen Rhythmus zusätzlich die Reihenfolge.
- Die einzeilige Hinweiskarte zu persönlichen Daten entfällt, solange „Erste Schritte“ dort steht.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-plans`: neue Anforderung „Startpläne übernehmen“.
- `overview`: neue Anforderung „Karte Erste Schritte“.
- `body-tracking`: „Hinweis bei fehlenden persönlichen Daten“ berücksichtigt die Karte „Erste Schritte“.

## Impact

- App: `starter_plans.dart` (Domäne), `first_steps.dart` (Daten), Seite, Karte und ViewModel; Erweiterungen in `local_sync_store.dart`, `training_log_repository.dart`, `training_schedule_repository.dart`, Übersicht, Pläne und Check-in.
- Backend, API, Datenmodell, Sync-Protokoll: keine Änderung. Übernommene Pläne sind normale Pläne; ältere Apps zeigen sie an.
- MCP: `list_training_plans`, `get_training_plan` und `save_training_plan` lesen und ändern die Pläne wie bisher.
- Datenschutz: gleiche Datenarten und Empfänger, nur ein lokaler Merker je Konto.
- Keine Breaking Changes.

### Non-Goals

- Pläne für zu Hause, Fragebogen, KI-Auswahl, Startgewichte, automatische Steigerung.
- Änderungen an Registrierung, Einwilligungen und Hinweisen.
- Ein strukturiertes Feld für Wiederholungsbereiche, Startpläne über MCP oder vom Server.
