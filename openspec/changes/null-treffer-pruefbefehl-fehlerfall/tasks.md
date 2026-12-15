# Tasks

## 1. refinement-readiness

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Designphase, direkt nach dem Punkt zum Fremdwerkzeug-Verhalten den Punkt zum Prüfbefehl mit Null-Treffer-Erfolg einfügen (Fehlerfall belegen, Eingabe zuerst in eine Datei, Exit 0 und nicht leere Datei, sonst unbekannt; `grep -c` gibt auch bei leerer Eingabe `0` aus; Vorbild `pr-delivery` Schritt 5). Prüfung: `git grep -n 'leerer Eingabe' -- .agents/skills/refinement-readiness.md` trifft diesen Punkt direkt nach dem Fremdwerkzeug-Punkt, und er nennt „Exit 0“, „nicht leere Datei“ und „unbekannt“.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `tools/openspec/openspec.sh validate null-treffer-pruefbefehl-fehlerfall --strict` grün; `git diff --stat origin/main` nennt außer dem Change nur `refinement-readiness.md`.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
