## 1. Regel in der Designphase

- [x] 1.1 Test `RefinementCalculationRulesTests` in `tests/skills/test_refinement_calculation_rules.py`: findet in `refinement-readiness.md` genau einen Punkt, der mit „- Rechenregeln, die Messwerte in Ziele, Budgets oder Empfehlungen übersetzen“ beginnt. Prüft, dass er im Abschnitt „Designphase im Refinement“ steht, direkt nach dem Punkt „- Gewählte Lösung mit Begründung“ und direkt vor „- Ändert ein Issue Datenkategorien“; dass er „je Regel und Konstante eine fachliche Quelle (Studie oder Review mit Jahr) oder die bestehende Spec-Anforderung“, „systematischen Versatz“, „`max(0, …)`“, „Median statt Mittelwert bei additiven Größen“, „`tdee-observed-v1`“, „„Auslöser Rate verfehlt““ und „Einen gewollten Versatz mit Größe und Begründung festhalten.“ enthält; dass `openspec/specs/nutrition-targets/spec.md` `tdee-observed-v1` und die Anforderung „Auslöser Rate verfehlt“ enthält. Prüfung: Test rot vor 1.2.
- [x] 1.2 `refinement-readiness.md`: Punkt aus dem Vorschlag von #826 nach „Gewählte Lösung mit Begründung …“ einfügen. Prüfung: Test aus 1.1 grün, `tests/skills/test_refinement_sync_counter.py` und die übrigen `test_refinement_*.py` bleiben grün.

## 2. Validierung

- [x] 2.1 `openspec validate refinement-rechenregeln-quellen --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
