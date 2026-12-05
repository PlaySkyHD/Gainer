# Tasks

## 1. Anleitung

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Punkt „Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab …“: nach dem GitHub-Satz den Apple-Hinweis aus Issue #638 anfügen (JSON-Quelle per `curl -s --max-time 20`, Unterschemas unter `<pfad>/<name>-data.dictionary.json`, Pflichtfelder und erlaubte Werte in `primaryContentSections[].items[]`). Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_refinement_readiness.py`: Test, dass der Fremdwerkzeug-Punkt den GitHub-Hinweis und danach den Apple-Hinweis mit `developer.apple.com/tutorials/data/documentation/`, `-data.dictionary.json` und `primaryContentSections` enthält; `python3 -m unittest tests/skills/test_refinement_readiness.py` grün.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate refinement-apple-doc-json-source --strict` grün.
