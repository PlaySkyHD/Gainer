## 1. Regel

- [x] 1.1 `refinement-readiness.md`: nach dem Punkt zur Bug-Nachstellung einen eigenen Punkt zum Beleg erwarteter Fremdwerkzeug-Ergebnisse ergänzen, nicht auf Bugs beschränkt. Prüfung: Abgleich mit den Nachbarpunkten, kein Widerspruch; `grep -rn "Fremdwerkzeug" .agents` findet nur diese Stelle.

## 2. Validierung

- [ ] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate --strict` grün; Change im selben PR archivieren und `openspec validate --specs --strict` grün.
