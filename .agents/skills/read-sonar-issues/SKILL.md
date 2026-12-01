---
name: read-sonar-issues
description: Lies Sonar-Quality-Gate, offene Issues und Security-Hotspots eines PRs vollständig und ordne sie der aktuellen Analyse zu.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/read-sonar-issues/scripts/read_sonar.py"]
---

# Read Sonar Issues

Lies [die Architektur](../architecture.md). Eingabe: PR-Nummer, Head-SHA und betroffene Projekte aus den aktuellen Sonar-Workflows. Keys in Gainer: `playskyhd_gainer_backend`, `playskyhd_gainer_app`; Nichtbetroffenheit aus Workflow-Pfadfiltern belegen.

Führe pro betroffenem Projekt `python3 .agents/skills/read-sonar-issues/scripts/read_sonar.py --project <key> --pr <n>` aus. Das Skript liest Gate, alle offenen Issues und alle Security-Hotspots, paginiert und mit HTTP-Timeout. Bei geschützten Projekten kann `SONAR_TOKEN` aus der Umgebung genutzt werden, ohne ihn auszugeben. HTTP-/JSON-/Paging-Fehler sind Fehler, keine leeren Befunde.

Das Skript setzt `headShaVerified=false`: Es liest Befunde, verifiziert aber keine Commit-Zuordnung. Diese vor einer grünen Bewertung separat nachweisen:

1. Über `gh api repos/<owner>/<repo>/pulls/<n> --jq .head.sha` den tatsächlichen Remote-Head lesen und mit dem erwarteten Head vergleichen.
2. `gh api --paginate 'repos/<owner>/<repo>/commits/<sha>/check-runs?per_page=100'` vollständig lesen. Den vom Sonar-Anbieter veröffentlichten Check identifizieren, nicht einen beliebigen grünen CI-Job. `head_sha`, Anbieter, Status, Ergebnis, Zeit und `details_url` festhalten; Link muss zum beauftragten Sonar-Projekt/PR führen. Ein Scanner-Workflow ohne Sonar-Check belegt allein kein Gate.
3. Über diesen Link die neueste PR-Analyse in Sonar öffnen und die dort angezeigte analysierte Revision mit der vollständigen Head-SHA vergleichen (bei gekürzter Anzeige die Revision/Commit-Verknüpfung öffnen). Projekt, PR, Analysezeit/-ID und Revision dokumentieren. Eine bloße gleiche PR-Nummer oder zeitliche Nähe genügt nicht. Fehlt ein zugänglicher Revisionsnachweis, bleibt die Zuordnung `unknown/pending`; keine erfundenen API-Felder verwenden.
4. Nach abgeschlossener Analyse Gate, Issues und Hotspots erneut lesen; abschließend Remote-Head erneut prüfen. Bei neuer Revision alle Belege erneuern. Den externen SHA-Nachweis getrennt vom unverändert falschen Skriptfeld berichten.

Bei fehlender/veralteter Analyse Status `unknown/pending`, nicht grün. Lies bei Findings die konkrete Source-Zeile und Regel, nicht nur den Titel. Gate OK ersetzt weder Finding-Triage noch Hotspot-Bewertung. Hotspots getrennt behandeln; sie fehlen in issues/search.

Liefere Projekt, PR, erwartete und nachgewiesene Analyse-SHA, Gate-Bedingungen, Findings/Hotspots mit Regel/Datei/Zeile/Status und Links, sowie konkrete Blocker. Keine Änderungen oder pauschale False-positive-Markierungen. Fixes entscheidet der aufrufende Workflow.
