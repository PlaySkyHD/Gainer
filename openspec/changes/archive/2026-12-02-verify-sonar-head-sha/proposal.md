## Why

`read_sonar.py` setzt `headShaVerified` fest auf false. Die Skill-Anleitung verlangt deshalb einen manuellen Abgleich über Check-Runs und die Sonar-Oberfläche, obwohl `project_pull_requests/list` die analysierte Revision (`commit.sha`) und `analysisDate` liefert und `scripts/pr_wait.py` diesen Abgleich seit #466 bereits nutzt (#442).

## What Changes

- `read_sonar.py` verlangt `--head <volle SHA>`, liest den PR-Eintrag aus `project_pull_requests/list` und gibt `headSha` mit erwarteter und analysierter SHA, Analysezeit und Ergebnis `verified`, `stale` oder `unknown` aus. Nur `verified` setzt `headShaVerified=true`; ein Fehler der Liste beendet das Skript mit Exit 1.
- `scripts/pr_wait.py` nutzt dieselbe Funktion statt eigener Listenauswertung.
- Skill read-sonar-issues und Merge-Gate-Referenz beschreiben den automatisierten Abgleich; der Aufrufer prüft weiterhin den GitHub-Remote-Head.

Non-Goals: keine Änderung an Sonar-Regeln, Gate-Schwellen oder der Pagination von Issues und Hotspots. Keine Produktänderung.

## Capabilities

### Modified Capabilities
- agent-workflows: Sonar-Lesehelfer weist die analysierte Head-SHA nach.
