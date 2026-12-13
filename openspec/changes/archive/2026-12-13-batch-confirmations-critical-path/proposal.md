# Proposal

## Why

Im Lauf `dlv-20261210-training-feedback` (35 Issues, agentic) warteten #823, #824 und #832 rund 10 Stunden auf Bestätigungen ihrer visuellen Entwürfe. #842, #843 und #844 hängen hart an #824 und standen am Ende ihrer Spur hinter 13 weiteren Issues. Danach lief die Kette #824 → #842 → #843 → #844 9 Stunden allein und bestimmte das Ende des Batches. `.agents/skills/batch-delivery.md` verlangt weder, offene Nutzerbestätigungen vor dem Start gesammelt einzuholen, noch die Reihenfolge nach dem kritischen Pfad; die topologische Ordnung erlaubte, die längste Kette ans Ende zu setzen (#948).

## What Changes

- `.agents/skills/batch-delivery.md`: neuer Absatz nach „Zwischenstand je Issue“. Offene Nutzerbestätigungen der Auswahl (visuelle Entwürfe, Produktentscheidungen) vor dem ersten Issue-Start in einer Nachricht vorlegen; unabhängige bereite Issues dürfen währenddessen starten. Bis zur Bestätigung bleibt das Issue nicht bereit, danach erneut über refine-issue prüfen. Wartende Issues samt hart abhängigen Issues im Feld `waiting` der eigenen Batch-Datei (`{"issue": n, "reason": "<Wartegrund>", "dependents": [..]}`), nicht am Ende einer Spur. Startreihenfolge nach dem kritischen Pfad: die längste Kette hart abhängiger oder wegen geteilter Dateien seriell zu liefernder Issues zuerst, kurze unabhängige Issues füllen freie Plätze. Beispiel aus dem Lauf oben.
- Feldliste der Batch-Datei um das optionale Feld `waiting` ergänzen.

Non-Goals: keine Änderung am Refinement-Ablauf, an claim-issue (erkennt jede Nennung in einer fremden Batch-Datei schon als belegt), deliver-issues, deliver-retro-issues oder den Heartbeat-Regeln.

Security-Auswirkungen: keine (nur Agent-Umgebung). Breaking Changes: keine; `waiting` ist optional.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Bestätigungen vor dem Batch-Start und kritischer Pfad“.

## Impact

`.agents/skills/batch-delivery.md`.
