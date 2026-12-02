## Why

Issue #322 entstand aus einem Review-Befund und wurde ohne Nachstellung als bereit geliefert. Erst der rote Regressionstest in der Umsetzung belegte den Fehler, und das Review fand einen zweiten betroffenen Leser, den das Issue nicht nannte. Der Readiness-Vertrag verlangt nur ein „belegtes Ist“, aber für Bugs weder Nachstellung noch den Stand (SHA) des Belegs noch die Aufzählung aller Leser und Schreiber (#530).

## What Changes

- `.agents/skills/refinement-readiness.md`, Liste unter „Designphase im Refinement“: Bug-Issues halten die Nachstellung mit `origin/main`-SHA fest (bevorzugt roter Test oder Testskizze, sonst Codebeleg Datei:Zeile mit Auslöser), zählen alle Leser und Schreiber der betroffenen Daten auf und schlagen bei nicht nachstellbarem Fehler mit SHA `already-done` vor.
- `.agents/skills/refine-issue/SKILL.md`, Absatz „Prüfe den Vorschlag gegen den aktuellen Zielstand …“: kurzer Verweis darauf. Schreibendes Refinement stellt nach oder prüft einen vorhandenen Beleg; ein Bug ohne Nachstellungsbeleg ist nicht `ready`. Der Delivery-Preflight stellt nicht selbst nach, sondern liefert `blocked-needs-refinement`.

Non-Goals: keine weiteren Dateien, keine automatische Prüfung, keine Nachbearbeitung bestehender Issues.

## Capabilities

### Modified Capabilities
- agent-workflows: Bug-Issues brauchen für die Bereitschaft einen Nachstellungsbeleg mit Stand-SHA und vollständige Leser/Schreiber.
