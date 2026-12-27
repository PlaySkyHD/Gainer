# Tasks

## 1. Unerkannte Texte auflisten

- [x] 1.1 `tests/skills/test_gitar_unrecognized.py` anlegen: bekannte Freigabe, offener Befund, jeder Fundort, Gruppierung, laufender Kommentar und Exitcodes. Prüfung: Ohne das Skript scheitert das Modul beim Laden.
- [x] 1.2 `scripts/gitar_unrecognized.py` ausführbar anlegen. Prüfung: `python3 -m unittest tests.skills.test_gitar_unrecognized` ist grün, und `python3 scripts/gitar_unrecognized.py` endet mit Exit 0 und mehr als 0 gelesenen Kommentaren.

## 2. Verweis in `pr_wait.py`

- [x] 2.1 Kommentarzeile über `CLEAN_REVIEW` und `GITAR_NOTICES` ergänzen. Prüfung: `git grep -c -F 'gitar_unrecognized.py' -- scripts/pr_wait.py` ergibt `2`, und `python3 -m unittest tests.skills.test_pr_wait` ist grün.

## 3. Abschluss

- [x] 3.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate list-unrecognized-gitar-texts --strict` melden keinen Befund aus dieser Änderung.
