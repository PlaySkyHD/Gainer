---
name: read-sonar-issues
description: Lies Sonar-Quality-Gate, offene Issues und Security-Hotspots eines PRs vollständig und ordne sie der aktuellen Analyse zu.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/read-sonar-issues/scripts/read_sonar.py"]
---

# Read Sonar Issues

Lies [die Architektur](../architecture.md). Eingabe: PR-Nummer, Head-SHA und betroffene Projekte aus den Sonar-Jobs von `ci.yml` (`Backend build and test`, `Mobile / App analysis`). Keys in Gainer: `playskyhd_gainer_backend`, `playskyhd_gainer_app`; Nichtbetroffenheit belegen: Kein geänderter Pfad wird vom Projekt indexiert (`scripts/ci_changes.py` und `sonar.exclusions` des Projekts). Ändert der PR indexierte Dateien und fehlt die Analyse, ist Sonar `unknown`, nicht grün. Meldet `python3 scripts/pr_wait.py <pr> --once` am aktuellen Head das Verdikt `ready` mit `Sonar: not expected`, ist die Nichtbetroffenheit belegt: `scripts/ci_changes.py` startet den Sonar-Job für jede indexierte Datei (Backend geprüft durch `tests/skills/test_ci_changes.py`, App über `apps/mobile/**`). `read_sonar.py` dann nicht aufrufen; für einen nie analysierten PR endet es mit HTTP 404. Meldet der Bericht nur für ein einzelnes Projekt `Sonar <key>: not expected`, ist dessen Nichtbetroffenheit ebenso belegt; `read_sonar.py` dann nur für die übrigen Projekte aufrufen.

Lies zuerst über `gh api repos/<owner>/<repo>/pulls/<n> --jq .head.sha` den tatsächlichen Remote-Head und vergleiche ihn mit dem erwarteten Head. Führe danach pro betroffenem Projekt `python3 .agents/skills/read-sonar-issues/scripts/read_sonar.py --project <key> --pr <n> --head <volle-sha>` aus. Das Skript liest Gate, alle offenen Issues und alle Security-Hotspots, paginiert und mit HTTP-Timeout. Bei geschützten Projekten kann `SONAR_TOKEN` aus der Umgebung genutzt werden, ohne ihn auszugeben. HTTP-/JSON-/Paging-Fehler sind Fehler, keine leeren Befunde.

Die Commit-Zuordnung prüft das Skript über `project_pull_requests/list`: `headSha` enthält erwartete SHA, `commit.sha` der neuesten PR-Analyse (`analysed`), `analysisDate` und `result`. Nur `verified` (identische SHA) setzt `headShaVerified=true`. `stale` (andere SHA) und `unknown` (PR oder Commit fehlt) sind nicht grün; ein Fehler der Liste beendet das Skript mit Exit 1. Gate OK belegt nie allein die Zuordnung. Nach abgeschlossener Analyse bei `stale`/`unknown` erneut lesen; abschließend den Remote-Head erneut prüfen und bei neuer Revision alle Belege erneuern.

Bei fehlender/veralteter Analyse Status `unknown/pending`, nicht grün. Lies bei Findings die konkrete Source-Zeile und Regel, nicht nur den Titel. Gate OK ersetzt weder Finding-Triage noch Hotspot-Bewertung. Hotspots getrennt behandeln; sie fehlen in issues/search.

Liefere Projekt, PR, erwartete und nachgewiesene Analyse-SHA, Gate-Bedingungen, Findings/Hotspots mit Regel/Datei/Zeile/Status und Links, sowie konkrete Blocker. Keine Änderungen oder pauschale False-positive-Markierungen. Fixes entscheidet der aufrufende Workflow.
