---
name: improve-animations
description: Koordiniere ein lesendes Animationsaudit und priorisierte Umsetzungspläne. Nutze für eine Motion-Bestandsaufnahme; Umsetzung ausgewählter Pläne erfolgt separat.
metadata:
  layer: "2"
  direct_skills: ["audit-animations"]
  direct_scripts: []
---

# Improve Animations

Lies [die Architektur](../architecture.md), den [Modusvertrag](../batch-delivery.md) und den [fachlichen Abschlussvertrag](../domain-completion.md). Eingabe: Bereich und optional quick|standard|deep, plan <Beschreibung> oder reconcile sowie hybrid|agentic.

Nutze [audit-animations](../audit-animations/SKILL.md) für die Untersuchung und Planerstellung. Übernimm dessen vollständige Befunde, bestätige Priorisierung anhand Produktnutzen, Häufigkeit und Aufwand und fasse überlappende Befunde zusammen. Keine Produktdateien ändern, nichts implementieren und keine Commits/PRs erzeugen.

Standardmäßig seriell prüfen. Parallel nur auf ausdrücklichen Nutzerauftrag: abgegrenzte Bereiche an jeweils einen L1-Auditor delegieren, mit eigenem Scope, Rohbelegen und klarer Lesegrenze. Runtime-Katalog, verfügbare Modelle und aktive Parallelitätsgrenzen verwenden; kein fest vorgeschriebenes Modell oder providergebundener Agent-Toolaufruf. Jeder Auditor erhält die passenden Instructions und die Navigationsregeln aus CLAUDE.md. Ergebnisse selbst gegen den Code prüfen; keine unbestätigten Befunde übernehmen.

In hybrid eine Auswahl nur erfragen, wenn sie nicht bereits im Auftrag festliegt. In agentic nur den vorab bestimmten Scope planen; fehlt eine wesentliche Produkt-/Scope-Entscheidung, blocked-needs-refinement zurückgeben. Keine ungefragte Auswahl der obersten fünf Befunde als Implementationserlaubnis deuten.

Ein früherer Aufruf execute <plan> wird nicht hier ausgeführt: die passende Übergabe an den separaten Skill implement-animation-plan empfehlen, ohne ihn aus L2 aufzurufen. Am Ende priorisierte Befunde, Planpfade, Prüfgrenzen und den fachlichen Abschluss samt Umwegen für die Retro an den Aufrufer liefern.
