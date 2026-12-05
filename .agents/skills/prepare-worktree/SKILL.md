---
name: prepare-worktree
description: Erstelle einen isolierten Issue-Worktree mit neuer Branch vom frisch geholten origin/main. Erhalte vorhandene Branches und lokale Änderungen.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/prepare-worktree/scripts/prepare_worktree.py"]
---

# Prepare Worktree

Lies [die Architektur](../architecture.md). Eingabe: bestehender Clone, Issue-Nummer, Branch und noch nicht vorhandener absoluter Worktree-Pfad.

Nutze `python3 .agents/skills/prepare-worktree/scripts/prepare_worktree.py --repo <clone> --branch fix/issue-<n>-<slug> --path <absolut>`. Das Skript holt `origin/main`, pinnt dessen SHA und erstellt dort den Worktree. Bei Fetch-Fehler kein Start auf einem alten Ref. Ein Ziel innerhalb des Repositorys muss nachweislich ignoriert sein (`git check-ignore`); sonst bricht das Skript vor dem Fetch ab. In dem Fall ein externes Ziel wählen, keine `.gitignore` nebenbei ändern. Es wechselt und aktualisiert den lokalen `main` des Aufrufers nicht; der neue Feature-Branch basiert direkt auf dem aktuellen Remote-main.

Arbeite danach ausschließlich im gelieferten Worktree. Lies dort die Instructions, die für die betroffenen Pfade gelten. Prüfe Remote-URL und Zielrepository gegen das Issue. Installiere nur benötigte, gepinnte Projektwerkzeuge. Kein Stash, Reset, Restore, Überschreiben bestehender Branches oder Löschen von Worktrees. Wiederaufnahme eines bestehenden Laufs: Identität, Branch, Status und gespeicherte Basis prüfen, statt das Skript erneut aufzurufen. Liefere Pfad, Branch, Basis-SHA und Git-Status.

