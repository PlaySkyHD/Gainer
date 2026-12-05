# Proposal

## Why

Der Batch tf628 (2026-12-04/05) lief über Nacht nur stabil, weil der Orchestrator außerhalb der Skills je Issue eine eigene Session startete und einen Heartbeat über einen persistenten Scheduler betrieb. Subagents starben bei Harness-Neustarts, niemand weckte sie, und Sessions beendeten ihren Turn nach einem Teilskill. `deliver-issues` verbietet den Wechsel in einen neuen Top-Level-Thread, und der Batch-Vertrag kennt weder Weckmechanismus noch Stillstandserkennung oder Folgerunden (Issue #699).

## What Changes

- `deliver-issues/SKILL.md`: neuer Absatz „Session pro Issue“ ersetzt das Verbot „Kein automatischer Wechsel in einen neuen Top-Level-Thread“. Der bisherige Subagent-Weg wird als Rückfall gekennzeichnet. Die Brief-Pflichtinhalte nennen das Verbot, den Turn nach einem Teilskill zu beenden.
- `batch-delivery.md`: neue Abschnitte „Heartbeat und Stillstand“ (30 Minuten, persistenter Scheduler, an den Orchestrator gebunden, löscht sich nach dem Endbericht) und „Folgerunden“ (neue Runde nur auf Nutzerwunsch, mit frisch eingefrorener Auswahl und eigener Lauf-ID).
- `deliver-retro-issues/SKILL.md`: übernimmt Session pro Issue, Heartbeat und Folgerunden per Verweis.
- `architecture.md`: grenzt die Regel „keine neue Session automatisch starten“ ausdrücklich auf Refinement-Übergaben ein.
- Alles umgebungsneutral: T3 nur als Beispiel mit „falls verfügbar“, keine Host- oder Pacer-Pfade.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Session pro Issue im Batch“, „Heartbeat bei Batches“, „Folgerunden nach einem Batch“ und „Brief verbietet Turn-Ende nach Teilskill“; MODIFIED „T3-Registrierung delegierter Delivery-Läufe“ (gilt nur noch für den Rückfall ohne eigene Session).

## Impact

- Nur Agent-Regeln unter `.agents/skills/` und die Hauptspec `agent-workflows`. Keine APIs, Datenmodelle, Backend-Komponenten oder App-Funktionen; keine Kernjourney betroffen.
- Non-Goals: kein Skript für Heartbeat oder Pacer im Repo, keine festen Pfade oder Grenzwerte eines Nutzungs-Pacers, keine Parallelisierung als Standard.
- Security: keine Auswirkung; der Heartbeat-Prompt verweist auf den lokalen Laufdatensatz, enthält keine Secrets.
- Breaking Changes: keine; ohne Session- oder Scheduler-Fähigkeit der Laufzeit bleibt der bisherige Subagent-Weg gültig.
