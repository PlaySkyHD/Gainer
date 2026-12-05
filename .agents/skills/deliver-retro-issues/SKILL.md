---
name: deliver-retro-issues
description: Liefere eine feste Auswahl von agent-retro-Issues im Modus hybrid oder agentic. Jedes Issue durchläuft deliver-issue einschließlich abschließender Retro.
metadata:
  layer: "5"
  direct_skills: ["complete-parent-issue", "deliver-issue", "read-issue", "refine-issue", "retro"]
  direct_scripts: []
---

# Deliver Retro Issues

Lies [die Architektur](../architecture.md) und [den gemeinsamen Batch-Vertrag](../batch-delivery.md). Eingabe: Issue-Liste oder Filter, optional Grenze und `--mode hybrid|agentic` (Standard hybrid).

Wähle ausschließlich Issues des beauftragten Repositories mit Label `agent-retro`. Ohne konkrete Liste den aktuellen offenen Trefferbestand einmal einfrieren und anzeigen. Keine später erzeugten Retro-Issues in diese Runde aufnehmen.

Lies jedes Issue über [read-issue](../read-issue/SKILL.md) und prüfe das vollständige Refinement über [refine-issue](../refine-issue/SKILL.md). Ein Retro-Vorschlag ist eine Hypothese, bis Ursache und vorgeschlagene Regel am aktuellen Code geprüft sind. Vollständiges Refinement ist in beiden Modi erforderlich.

Bei belegtem `already-done` vor Überspringen über [complete-parent-issue](../complete-parent-issue/SKILL.md) den nativen Parent prüfen, mit derselben begrenzten Vorfahren-Queue wie pr-delivery. Ergebnisse und Abschluss-IDs deduplizieren; keine neuen Backlog-Issues in die laufende Auswahl aufnehmen.

Nach jedem endgültigen Preflight-Ergebnis (auch blockiert oder bereits erledigt) [retro](../retro/SKILL.md) ausführen. Eine noch offene Hybrid-Rückfrage beendet den fachlichen Schritt nicht. Den Abschlussdatensatz mit stabiler Abschluss-ID und Retro-Status gemäß [Abschlussvertrag](../domain-completion.md) an deliver-issue übergeben; dieser verwendet ihn wieder, statt dieselbe Retro erneut auszuführen.

Führe pro freigegebenem Issue [deliver-issue](../deliver-issue/SKILL.md) mit demselben Modus aus. Halte jeden Lauf bis Merge und Retro getrennt nach. Für Session pro Issue gilt der gleichnamige Absatz in `deliver-issues/SKILL.md` (nur lesen, kein Aufruf), für Heartbeat und Folgerunden [der Batch-Vertrag](../batch-delivery.md); der Brief enthält dieselben Pflichtinhalte wie dort. Bei neuen Fragen in agentic den betroffenen Lauf blockieren; im Hybrid-Modus gezielt klären. Unabhängige Issues können weiterlaufen.

Berichte die eingefrorene Auswahl, Modus, PR/Merge und Retro je Issue sowie Blocker. Dieser L5-Skill ruft keinen anderen L5-Skill auf.
