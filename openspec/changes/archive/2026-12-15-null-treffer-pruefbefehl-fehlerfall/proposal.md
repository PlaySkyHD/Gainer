# Proposal

## Why

Bei #1077 (PR #1092) legte das Refinement als Prüfbefehl `gh api repos/<repo>/actions/jobs/<id>/logs | grep -c -E "…"` = `0` fest und belegte ihn nur an echten Logs. Erst das Codex-Review fand: Scheitert der Abruf ohne Ausgabe, liefert `grep -c` trotzdem `0`, ein unbekanntes Ergebnis zählt dann als „keine Treffer“. Der Fix kostete eine weitere Review-Runde. `printf '' | grep -c x` und `false | grep -c x` geben beide `0` aus (Exit 1). `.agents/skills/refinement-readiness.md` verlangt Belege für Fremdwerkzeuge, aber keinen Beleg dieses Fehlerfalls (#1093).

## What Changes

- `.agents/skills/refinement-readiness.md`, Designphase: direkt nach dem Punkt zum Fremdwerkzeug-Verhalten ein neuer Punkt. Schließt ein festgelegter Prüfbefehl aus null Treffern oder leerer Ausgabe auf Erfolg, belegt das Design auch den Fehlerfall: Eingabe zuerst in eine Datei holen, Exit 0 und eine nicht leere Datei prüfen, sonst gilt das Ergebnis als unbekannt. Vorbild `pr-delivery` Schritt 5.

Verworfen: `set -o pipefail` allein erkennt keinen leeren Abruf mit Exit 0; eine Prüfung erst im Delivery-Preflight kommt zu spät, der Prüfbefehl entsteht in der Designphase.

Non-Goals: keine Änderung an `pr-delivery/SKILL.md` (bereits sicher), an Code-Skripten oder an Sonar-Abfragen mit `total 0` (#1083).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Produktjourneys betroffen; reine Agent-Workflow-Regel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Prüfbefehl mit Null-Treffer-Erfolg belegt den Fehlerfall“.

## Impact

Betroffen ist nur `.agents/skills/refinement-readiness.md`. Code, CI-Workflows und Tests bleiben unverändert.
