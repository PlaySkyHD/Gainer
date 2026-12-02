---
name: claim-issue
description: Prüfe die Zuständigkeit eines GitHub-Issues und übernimm ein freies Issue für Delivery durch Selbstzuweisung. Stoppe bei fremder oder konkurrierender Arbeit.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

# Claim Issue

Lies [Architektur](../architecture.md) und [Issue-Lifecycle](../issue-lifecycle.md). Eingabe: Repository/Issue, Lauf-ID (im Batch die Batch-Lauf-ID), Modus und Wiederaufnahmedatensatz. Kein anderer Skill-Aufruf; Status setzt der höhere Workflow separat.

1. Authentifizierten Login über `gh api user --jq .login` ermitteln. Issue frisch über `gh api repos/<owner>/<repo>/issues/<n>` lesen: Assignees, state/status sowie verknüpfte Branches/PRs über Development/Timeline prüfen. Geschlossene Issues nicht übernehmen oder öffnen.
2. Jeder fremde Assignee oder andere aktive Lauf blockiert als blocked-owned. Bei In progress/In review oder aktivem PR nur einen nachgewiesen eigenen Lauf mit passender Lauf-ID, Worktree und Branch/PR wiederaufnehmen. Gleicher Login allein reicht nicht. Keine fremden Assignees entfernen; Übergabe braucht explizite Autorisierung. Hybrid darf klären, agentic hält an.
3. Vor dem Schreiben unter dem absoluten Git-Common-Dir alle `agent-delivery/claims/batch-*.json` lesen ([Batch-Reservierung](../batch-delivery.md)): Nennt eine Datei, deren `run_id` nicht der eigenen Lauf-ID entspricht, das Issue, oder ist eine Datei unlesbar, blocked-owned mit Dateipfad liefern. Danach lokal exklusiv reservieren: unter dem absoluten Git-Common-Dir `agent-delivery/claims/<issue>.lock` atomar mit mkdir anlegen und Lauf-ID/Worktree darin festhalten. Existierende Sperre nur für belegte Wiederaufnahme desselben Laufs benutzen, nie blind löschen. Der Aufrufer gibt ausschließlich seine eigene Sperre bei endgültigem Abschluss/Abbruch frei, auch bei fehlgeschlagener Übernahme. Beim CI-Warten bleibt sie bestehen.
4. Issue nochmals prüfen und nur bei freiem/eigenem Issue den Login additiv zuweisen: `gh api --method POST repos/<owner>/<repo>/issues/<n>/assignees -f 'assignees[]=<login>'`. Bestehende eigene Zuweisung nicht erneut schreiben. Danach unabhängig neu lesen und tatsächliche Zuweisung sowie fehlende Konkurrenz verifizieren; GitHub kann unzulässige Assignees ignorieren.

Bei Konkurrenz/Fehler stoppen, nichts fremd zurückrollen und Teiländerungen berichten. Vor Wiederaufnahme/weiteren Mutationen Besitz erneut prüfen. Assignee-/Status-Updates sind keine atomare verteilte Sperre über verschiedene Rechner; erkennbar konkurrierende Arbeit bleibt ein Blocker.

Liefere Login, Assignees vorher/nachher, aktuellen Status, Lauf-ID, lokale Reservierung, Branch/PR-Beleg und claimed|resumed|blocked-owned|blocked.
