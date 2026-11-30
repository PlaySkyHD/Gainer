---
name: read-sonar-issues
description: Lies Sonar-Quality-Gate, offene Issues und Security-Hotspots eines PRs vollständig und ordne sie der aktuellen Analyse zu.
metadata:
  layer: "1"
---

# Read Sonar Issues

Lies [die Architektur](../architecture.md). Eingabe: PR-Nummer, Head-SHA und betroffene Projekte aus den aktuellen Sonar-Workflows. Keys in Gainer: `playskyhd_gainer_backend`, `playskyhd_gainer_app`; Nichtbetroffenheit aus Workflow-Pfadfiltern belegen.

Führe pro betroffenem Projekt `python3 .agents/skills/read-sonar-issues/scripts/read_sonar.py --project <key> --pr <n>` aus. Das Skript liest Gate, alle offenen Issues und alle Security-Hotspots, paginiert und mit HTTP-Timeout. Bei geschützten Projekten kann `SONAR_TOKEN` aus der Umgebung genutzt werden, ohne ihn auszugeben. HTTP-/JSON-/Paging-Fehler sind Fehler, keine leeren Befunde.

Verifiziere über zugehörige Sonar-/GitHub-Analysebelege die Zuordnung zum aktuellen PR-Head. Die PR-Nummer allein und das Skript belegen diese SHA-Zuordnung nicht. Bei fehlender/veralteter Analyse Status `unknown/pending`, nicht grün. Lies bei Findings die konkrete Source-Zeile und Regel, nicht nur den Titel. Gate OK ersetzt weder Finding-Triage noch Hotspot-Bewertung. Hotspots getrennt behandeln; sie fehlen in issues/search.

Liefere Projekt, PR, erwartete und nachgewiesene Analyse-SHA, Gate-Bedingungen, Findings/Hotspots mit Regel/Datei/Zeile/Status und Links, sowie konkrete Blocker. Keine Änderungen oder pauschale False-positive-Markierungen. Fixes entscheidet der aufrufende Workflow.
