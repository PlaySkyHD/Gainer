# Tasks

## 1. pr_wait

- [x] 1.1 Tests in `tests/skills/test_pr_wait.py` ergänzen: grüner Check ohne Sonar ergibt `ready` mit genau `Sonar: not expected, no Sonar workflow or check on <sha7>`; laufender Check ohne Sonar ergibt `pending` ohne die Zeile; bestehender Test mit Sonar-Zustand prüft per `assertNotIn` ihr Fehlen. Vor der Änderung rot beobachten.
- [x] 1.2 In `scripts/pr_wait.py`, `sonar_lines`, die Info-Zeile bei leerem `snapshot.sonar` und leerem `report.pending` anhängen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`.

## 2. Anleitung

- [x] 2.1 `.agents/skills/read-sonar-issues/SKILL.md`: Satz zum Beleg per `pr_wait.py` (Verdikt `ready` mit `Sonar: not expected`, Pfadfilter beider Workflows, `read_sonar.py` dann nicht aufrufen, sonst HTTP 404) anhängen.
- [x] 2.2 `.agents/skills/pr-delivery/references/merge-gate.md`: den Satz zum Beleg per Pfadfiltern durch „Nichtbetroffenheit wie in read-sonar-issues belegen.“ ersetzen. Prüfung: `git grep -n "Pfadfiltern belegen" -- .agents` findet nichts, `python3 scripts/check_skill_layers.py` grün.

## 3. Abgleich

- [x] 3.1 `openspec validate pr-wait-sonar-not-affected --strict` grün; Anforderungstext ohne Szenarien unter 500 Zeichen.
