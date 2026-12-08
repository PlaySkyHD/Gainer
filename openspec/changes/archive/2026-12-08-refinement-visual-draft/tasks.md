# Tasks

## 1. Regel ergänzen

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“, den Satz zur Skizze um die Pflicht zum visuellen Entwurf in hybrid (HTML-Seite oder Bild, keine ASCII-Vorschau, Bestätigung mit Datum) und den agentic-Vorbehalt mit Verweis auf Schritt 6 von refinement (ohne Kopie des Entscheidungsabgleichs) ergänzen. Prüfung: `git grep -n "visuellen Entwurf zeigen" -- .agents/skills/refinement-readiness.md` liefert genau einen Treffer mit „keine ASCII-Vorschau“ und „mit Datum“; `RefinementVisualDraftTests` in `tests/skills/test_refinement_readiness.py` prüft Bedingung, Zeitpunkt, Form, Datum und den agentic-Vorbehalt.

## 2. Abgleich

- [x] 2.1 Keine abweichende Fassung unter `.agents`: `git grep -n -i "skizze" -- .agents` zeigt nur „Testskizze“ und den geänderten Satz; `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` einschließlich `test_decision_check_is_not_duplicated_in_readiness_contract` und `openspec validate refinement-visual-draft --strict` grün; Anforderungstext ohne Szenarien unter 500 Zeichen.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
