# Tasks

## 1. Test

- [x] 1.1 `tests/skills/test_dependabot_config.py` mit eingebetteten Beispielkonfigurationen: fehlender Eintrag, `weekly`, Gruppe mit `major`, `ignore` für Majors schlagen fehl; gültiger Eintrag besteht. Gegen die aktuelle `.github/dependabot.yml` vorher rot gesehen.

## 2. Konfiguration

- [x] 2.1 `npm`-Eintrag für `/tools/openspec` mit Begründungskommentar in `.github/dependabot.yml`; Test gegen die aktuelle Datei grün, YAML per `python3 -c 'import yaml…'` oder Ruby/Node-Parser lesbar. Gültigkeit für Dependabot belegt die PR-CI bzw. der Nachweis nach Merge.

## 3. Prüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
