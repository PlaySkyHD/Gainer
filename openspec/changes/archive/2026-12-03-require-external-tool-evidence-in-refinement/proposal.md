## Why

Ein Akzeptanzkriterium von #157 („Nach zwei Backups am selben Tag gibt es genau einen Snapshot“) beruhte auf der angenommenen Semantik von `restic forget`, ohne Lauf. restic 0.18.1 behält zusätzlich den ältesten Snapshot, solange ein Aufbewahrungs-Bucket ungefüllt ist; der erste Drill-Lauf in PR #533 war deshalb rot, und das Kriterium musste abweichend vom Issue umgestellt werden. Der Readiness-Vertrag verlangt bisher nur für Bugs eine Nachstellung, aber keinen Beleg für erwartete Ergebnisse, die vom Verhalten eines Fremdwerkzeugs abhängen (#535).

## What Changes

- `.agents/skills/refinement-readiness.md`, Liste unter „Designphase im Refinement“, direkt nach dem Punkt zur Bug-Nachstellung: Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab (etwa restic, pg_restore, Docker Compose), belegt das Refinement es mit einem kurzen Lauf in einem Container (Befehl, Version, Ausgabe) oder zitiert die Doku-Stelle mit Version. Gilt für jedes Issue, nicht nur für Bugs.

Non-Goals: keine Kopie in `refine-issue` (es verweist bereits auf den Readiness-Vertrag), keine automatische Prüfung, keine Nachbearbeitung bestehender Issues.

## Capabilities

### Modified Capabilities
- agent-workflows: Erwartete Ergebnisse, die vom Verhalten eines Fremdwerkzeugs abhängen, brauchen im Refinement einen Lauf- oder Doku-Beleg mit Version.
