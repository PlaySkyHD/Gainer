# Tasks

## 1. Anleitung

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Punkt „Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab …“: nach dem Satz zur Apple-JSON-Quelle (`… <pfad>.json` lesen.) den Hinweis aus Issue #839 anfügen (bei 404 JSON der Elternseite lesen, Pfad aus `references[].url` ohne führendes `/documentation/` übernehmen, Beispiel `healthkit/hkhealthstore/delete(_:withcompletion:)-17hzm`). Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_refinement_readiness.py`: Test, dass der Fremdwerkzeug-Punkt nach dem Apple-JSON-Hinweis und vor dem Unterschema-Satz `references[].url` und den Beispielpfad mit Suffix `-17hzm` enthält; vor der Anleitung rot, danach `python3 -m unittest tests/skills/test_refinement_readiness.py` grün.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate refinement-apple-doc-overload-suffix --strict` grün.
