# Tasks

## 1. Union-Merge

- [x] 1.1 `.gitattributes` um `openspec/specs/**/spec.md merge=union` mit Kommentar ergänzen; prüfen mit `git check-attr merge` (Hauptspec `union`, Archiv-Delta `unspecified`)
- [x] 1.2 Test unter `tests/skills/` anlegen: Temp-Repo mit der `.gitattributes` des Repos, zwei Branches hängen je eine Anforderung an dieselbe Hauptspec, `git merge-tree --write-tree` endet mit Exit 0 und enthält beide Überschriften; Gegenprobe ohne Attribut mit Konflikt; prüfen mit `python3 -m unittest tests/skills/test_openspec_merge_union.py`

## 2. Regeln

- [x] 2.1 `.agents/skills/pr-delivery/references/merge-gate.md`, Punkt „Branch aktuell genug …“: Merge-Baum-Prüfung bei `clean` und Integration nur bei Konflikt oder roter Baum-Validierung ergänzen; prüfen mit `python3 scripts/check_skill_layers.py`
- [x] 2.2 `.agents/skills/batch-delivery.md`: Satz zur gemeinsamen Hauptspec auf Integration nur bei GitHub-Konflikt oder roter Baum-Validierung (wie merge-gate.md), `merge=union`, Validierungs- und Diff-Pflicht nach lokalem Main-Merge umstellen; prüfen mit `python3 scripts/check_skill_layers.py`

## 3. Prüfung

- [x] 3.1 `openspec validate openspec-merge-union --strict` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün
