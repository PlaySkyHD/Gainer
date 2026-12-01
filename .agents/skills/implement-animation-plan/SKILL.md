---
name: implement-animation-plan
description: Setze einen ausgewählten Animationsplan mit OpenSpec, passenden Prüfungen und abschließendem Motion- und Code-Review um. Für Umsetzung nach einem Animationsaudit.
metadata:
  layer: "3"
  direct_skills: ["animate", "gainer-review", "openspec-apply-change", "openspec-archive-change", "openspec-propose", "openspec-verify-change", "prepare-worktree", "review-animations", "set-issue-status", "tdd"]
  direct_scripts: []
---

# Implement Animation Plan

Bei Issue-Kontext vor tatsächlicher Umsetzung über [set-issue-status](../set-issue-status/SKILL.md) In progress setzen/verifizieren, vorhandenen Besitzbeleg verwenden und bei fremder laufender Arbeit stoppen. Ohne Issue kein künstliches Tracking-Issue erzeugen. Nach reiner Implementierung nicht Done setzen; [Issue-Lifecycle](../issue-lifecycle.md) gilt bis zum belegten Abschluss des gesamten Issues.

Lies [die Architektur](../architecture.md), [den Modusvertrag](../batch-delivery.md) und [den fachlichen Abschlussvertrag](../domain-completion.md). Eingabe: ein ausgewählter Plan, zugehöriger Scope und Implementierungsauftrag, optional bereits vorbereiteter Worktree/Change. Ein Audit allein autorisiert diese Umsetzung nicht.

Wird dieser Skill durch deliver-issue ausgewählt, den vorhandenen Issue-Worktree und Change weiterverwenden. Der Aufrufer legt den Archivierungsverantwortlichen fest: bei pr-delivery als Verantwortlichem keine Archivierung, kein Commit/PR und keinen neuen Worktree erzeugen; nur die Implementierung mit Prüfbelegen zurückgeben. Die konkrete Auswahl steht in [specialist-routing.md](../specialist-routing.md).

1. Lies den Plan und prüfe seine Basis, Dateipfade und Annahmen gegen den aktuellen Zielstand. Nur den ausgewählten Scope implementieren. In hybrid neue materielle Fragen klären; in agentic blocked-needs-refinement liefern, statt eine Produktentscheidung zu erfinden.
2. Wenn kein passender isolierter Arbeitsbereich übergeben wurde, über [prepare-worktree](../prepare-worktree/SKILL.md) einen eigenen Feature-Worktree auf aktuellem origin/main vorbereiten. Bestehende Änderungen und Worktrees erhalten.
3. Vor Produktcode einen passenden Change mit [openspec-propose](../openspec-propose/SKILL.md) anlegen oder den zugehörigen aktiven Change weiterverwenden. Vorhandene fachliche Capabilities verwenden, Scope und Prüfkriterien validieren.
4. Mit [openspec-apply-change](../openspec-apply-change/SKILL.md) und [animate](../animate/SKILL.md) die ausgewählte Bewegung in den vorhandenen Flutter-/Cupertino-Bausteinen implementieren. Beide L1-Verantwortlichkeiten bleiben unter diesem L3-Aufrufer; sie rufen einander nicht auf. TDD nur bei entsprechendem Auftrag über [tdd](../tdd/SKILL.md).
5. Passende Format-/Analyzer-/Bereichstests ausführen und Bewegung, Unterbrechung sowie reduzierte Bewegung kontrollieren. Für visuelle Entscheidungen die Gainer-Vorschau-/Geräteregeln beachten. Fehlende visuelle Evidenz offen ausweisen.
6. Mit [openspec-verify-change](../openspec-verify-change/SKILL.md), [review-animations](../review-animations/SKILL.md) und [gainer-review](../gainer-review/SKILL.md) Code, Scope und Verhalten prüfen. Bestätigte Fehler beheben und betroffene Checks wiederholen.
7. Wenn der Auftrag einen PR-fertigen Abschluss umfasst, den fertigen Change über [openspec-archive-change](../openspec-archive-change/SKILL.md) im selben Branch archivieren und Hauptspecs strikt validieren. Sonst den aktiven Change und verbleibenden Abschluss ausdrücklich übergeben.

Ergebnis: Plan/Change, Worktree/Branch, Diff, Prüfbelege, Review-Abdeckung und Umwege. Ohne gesonderten Auftrag kein PR, Merge oder Deployment. Fachlichen Abschluss an den höheren Aufrufer zurückgeben; die gleichrangige Retro wird dort ausgeführt.
