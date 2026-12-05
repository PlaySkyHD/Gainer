---
name: deliver-issues
description: Liefere eine begrenzte Menge GitHub-Issues durch wiederholtes deliver-issue. Auch für agent-retro-Backlogs; neue Retro-Issues bleiben außerhalb der laufenden Auswahl.
metadata:
  layer: "5"
  direct_skills: ["complete-parent-issue", "deliver-issue", "read-issue", "refine-issue", "retro"]
  direct_scripts: []
---

# Deliver Issues

Lies [den gemeinsamen Batch-Vertrag](../batch-delivery.md). Unterstütze `--mode hybrid|agentic`, Standard hybrid. Vor jeder Implementierung vollständiges Refinement in beiden Modi verlangen; neue Fragen gemäß Modus behandeln.

Prüfe die ausgewählten Issues vorab über [read-issue](../read-issue/SKILL.md) und [refine-issue](../refine-issue/SKILL.md) ausschließlich im Readiness-Modus. Fehlendes initiales Refinement ergibt in beiden Modi `blocked-needs-refinement`, ohne Klärungsschleife. Nur freigegebene Issues an den L4-Lauf weitergeben; den Modus unverändert vererben.

Bei belegtem `already-done` vor Überspringen über [complete-parent-issue](../complete-parent-issue/SKILL.md) den nativen Parent prüfen. Dieselbe begrenzte Vorfahren-Queue wie pr-delivery verwenden, Ergebnisse und Abschluss-IDs deduplizieren. Kein noch offenes Kind allein wegen eines Statuslabels als erledigt behandeln.

Nach jedem endgültigen Preflight-Ergebnis (auch blockiert oder bereits erledigt) [retro](../retro/SKILL.md) ausführen. Den Abschlussdatensatz mit stabiler Abschluss-ID und Retro-Status gemäß [Abschlussvertrag](../domain-completion.md) an deliver-issue übergeben; dieser verwendet ihn wieder, statt dieselbe Retro erneut auszuführen.

Lies [die Architektur](../architecture.md). Eingabe: explizite Issue-Liste oder Filter mit endlicher Obergrenze. Fehlt bei einem Filter die Grenze, einmalig den aktuellen Trefferbestand als feste Menge einfrieren und vor Beginn zeigen.

Bestimme Abhängigkeiten und Reihenfolge. Arbeite standardmäßig seriell: rufe je Issue [deliver-issue](../deliver-issue/SKILL.md) auf, einschließlich dessen Retro. Jeder Lauf holt origin/main nach vorherigen Merges neu. Ein bereits blockiertes Issue wird nicht blind erneut gestartet. Unabhängige Issues können danach weitergehen; abhängige bleiben mit Grund blockiert.

Session pro Issue: Bietet die Laufzeit Sessions, die der Orchestrator startet, die an einen eigenen Worktree gebunden sind und eigenen PR-Watch haben (in T3, falls verfügbar, `t3_thread_launch` mit `workspaceStrategy` sowie `link_pull_request`/`watch_pull_request`), startet der Orchestrator je Issue eine solche Session mit `deliver-issue <n> --mode <modus>` und der Batch-Lauf-ID auf frischem `origin/main` und eigenem Branch. Seriell bleibt Standard: Die nächste Session startet erst, wenn der PR der vorherigen gemergt und ihr Issue geschlossen ist oder ihr Lauf endgültig blockiert ist. Die Session nutzt `prepare-worktree` mit dem gebundenen Worktree und legt keinen zweiten an; sie registriert und beobachtet ihren PR selbst. Der Orchestrator verknüpft jeden PR zusätzlich bei sich und notiert die Session-IDs in seiner Datei `claims/batch-<lauf-id>.json` (Feld `sessions`, Änderung wie im Batch-Vertrag beschrieben). Wach halten, Stillstand und Folgerunden regelt [der Batch-Vertrag](../batch-delivery.md). Dies ist kein Refinement-Übergang im Sinne der [Architektur](../architecture.md).

Parallelisierung nur auf ausdrücklichen Nutzerauftrag, mit disjunkten Dateibereichen (gemeinsame Hauptspec der Ziel-Capability siehe [Batch-Vertrag](../batch-delivery.md)) und eigenen Worktrees. Delegiere dabei ausschließlich denselben L4-Vertrag. Nutze den Live-Modellkatalog des verfügbaren Orchestrators; keine fest verdrahteten Providernamen. Halte Task-IDs und Status fest. Bei T3-Reviews ist jede neue Review-Runde ein neuer delegierter Task, im `parent_not_active`-Fallback von code-review ein neuer nativer Subagent, mit Originalbrief, bisherigen Befunden, Antworten und offenen Einwänden.

Jeder Brief an eine Session oder einen delegierten Lauf enthält Issue/Repository, aktuellen refinementsfähigen Stand, Modus, Batch-Lauf-ID, abgegrenzten Dateibereich, Navigationsregeln aus CLAUDE.md, Basis-/Branchvorgabe, passende Checks, erwartete Übergabe und den Satz: „Beende deinen Turn nie nach einem Teilskill (z. B. `openspec-verify-change`), sondern erst beim Warten auf den PR-Watch oder nach dem Abschlussbericht.“ Für agent-retro die vorgeschlagene Änderung zuvor gegen die tatsächliche Ursache prüfen. Reports enthalten Branch/Head, Diff-Scope, Prüfbelege, Review-Abdeckung und Umwege; „fertig“ ohne diese Belege reicht nicht.

Rückfall ohne solche Sessions sind delegierte Subagents. Ein delegierter Lauf ohne eigenen T3-Thread, etwa ein Subagent über das Agent-Tool: `link_pull_request` scheitert dort („no longer owns an active thread run“), `watch_pull_request` ist für Subagents nicht vorgesehen. Der Brief legt deshalb fest: Der delegierte Lauf meldet die PR-URL sofort nach dem Anlegen an den Orchestrator, sofern es dafür einen Kanal gibt, sonst spätestens in seiner Übergabe. Er versucht weder `link_pull_request`, `watch_pull_request`, `unwatch_pull_request` noch `list_thread_pull_requests`. Er wartet nach dem Fallback ohne T3-Watch in watch-pull-request, mit festem `--since`-Cursor und ohne eigene Prozess-Watcher wie `pgrep -f`-Schleifen. Ein dennoch fehlgeschlagener T3-Aufruf ist ein Umweg, kein Blocker. Der Orchestrator ruft `link_pull_request` für jede gemeldete PR-URL auf; scheitert der Aufruf, wiederholt er ihn einmal nach der nächsten Turn-Grenze und berichtet einen erneuten Fehler. Solange der delegierte Lauf selbst wartet, registriert der Orchestrator keinen zusätzlichen Watch für diesen PR.

Gemeinsame Bausteine und abhängige Issues zuerst liefern, danach abhängige Branches auf dem neuen origin/main beginnen. Jeder PR zielt auf main; keine PRs mit Feature-Branch als Basis und keine gestapelten PRs. Ausnahme nur in hybrid mit ausdrücklicher Nutzerfreigabe für den konkreten PR: per `gh stack link <basis-pr> <branch>` anlegen (gh-Erweiterung `github/gh-stack`; fehlt sie, keine Ausnahme). Die Freigabe hebt für diesen PR den Stopp von deliver-issue wegen der Abhängigkeit vom Issue des Basis-PRs auf; den Worktree wie üblich über prepare-worktree auf origin/main anlegen und den Branch des Basis-PRs hineinmergen. Nie nur per `gh pr create --base <feature-branch>`: die Workflows filtern auf `main` und laufen dann nicht. Mergen erst nach dem Merge des Basis-PRs, wenn die Basis des gestapelten PRs `main` ist; Qualitätsbelege für den dann aktuellen Head. In agentic keine Ausnahme. Unabhängige Issues sind Geschwister über main, kein linearer Stapel. Nach jedem Merge verbleibende PRs auf Konflikte prüfen; Konflikte im eigenen Issue-Branch lösen und Qualitätsbelege erneuern. Bei T3-Watch auf Ereignisse warten, keine eigene Polling-Schleife daneben starten. Übergaben enthalten Issue, Worktree/Branch, OpenSpec-Change, PR/Head, Review/Sonar/Checks, Merge und noch offene fachliche Retros. Auf main nichts implementieren oder direkt pushen.

Steuerung delegierter Agents:

- Bricht ein Agent mit `rate_limit` ab, nach der genannten Reset-Zeit per `SendMessage` an dieselbe Agent-ID fortsetzen, keinen neuen starten. Vorher `git -C <worktree> status` prüfen und offenen Merge oder uncommittete Änderungen im Fortsetzungsauftrag nennen.
- Kein Ersatzagent neben einem scheinbar stehenden Agenten: Ohne laufenden Prozess kann er beim nächsten Turn weiterschreiben. Erst per `SendMessage` fortsetzen oder per `TaskStop` beenden, dann einen neuen auf denselben Dateien starten. Delegierte Läufe starten eigene Subagents nur im Vordergrund und beenden ihren Turn erst nach deren Ergebnis.
- Lange Suiten nicht abwarten: lokal nur betroffene Ordner testen, die gesamte Suite prüft die CI (Zeiten in `mobile.instructions.md`).

Neue Retro-Issues während dieses Batches nicht hinzufügen; das verhindert eine unbegrenzte Selbstverbesserungsschleife. Bereits gemergte Issues beim Wiederanlauf überspringen, ausstehende Retro separat abschließen. Abschluss je Issue: PR/Merge, Qualitätsbelege, Retro oder konkreter Blocker. Eine zusätzliche Batch-Retro nur auf Wunsch, ohne doppelte Findings.

