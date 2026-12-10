## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` wurde #832 mit den Abhängigkeiten aus der bekannten Kette veröffentlicht. Erst die Duplikatsuche der Retro fand #816, das ändert, wann ein am iPhone getippter Satz als erfasst gilt, und `watch_session_coordinator.dart` als Leser nennt. #832 baut genau auf diesem Erfassungszustand auf; sein Body musste ein zweites Mal veröffentlicht werden. `gh search issues --repo PlaySkyHD/Gainer "watch_session_coordinator.dart"` hätte #816 sofort gezeigt (#849).

`refine-issue/SKILL.md` verlangt, betroffene Produzenten, Aufrufer, Verträge und Tests zu ermitteln, sagt aber nicht, wie offene Issues mit denselben Dateien gefunden werden. Die Paketprüfung in `refinement-readiness.md` (Punkt 6) gilt nur für gemeinsam refinete Issues.

## What Changes

- `.agents/skills/refine-issue/SKILL.md`, Absatz „Prüfe den Vorschlag gegen den aktuellen Zielstand …“: nach dem ersten Satz eine Dateinamensuche im schreibenden Refinement. Für die zentralen Dateien des Designs (höchstens fünf) nacheinander `gh search issues --repo <repo> "<dateiname>" --state open`, bei mehrdeutigen Namen wie `SKILL.md` mit dem Pfad ab dem Elternordner. Ein anderer Treffer, der dieselbe Datei oder dieselbe Spec-Anforderung ändert, kommt unter Abhängigkeiten: als native harte Voraussetzung über link-issue-relations, wenn das Issue seine Leistung nutzt, sonst als empfohlene Reihenfolge mit Grund. Gesuchte Dateien und Ergebnis stehen dort auch ohne Treffer; ein Suchfehler wie HTTP 403 ist kein leeres Ergebnis.
- Neuer Test `tests/skills/test_refine_issue_file_search.py`, der Ort und Inhalt des Satzes prüft.

Non-Goals: keine Änderung an `refinement-readiness.md`; die Paketprüfung bleibt für gemeinsam refinete Issues. Kein neuer Skill-Aufruf, `gh search` ist ein Befehl. Der Delivery-Preflight sucht nicht selbst. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: `refine-issue` sucht offene Issues mit denselben Dateien, ordnet Treffer als Voraussetzung oder empfohlene Reihenfolge ein und hält das Suchergebnis fest.

## Impact

Nur `.agents/skills/refine-issue/SKILL.md` und der neue Test. Die Frontmatter-Metadaten bleiben gleich; `layers.json` und `docs/skill-graph.html` ändern sich nicht.
