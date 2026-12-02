---
name: pr-delivery
description: Führe einen implementierten Issue-Branch durch PR, Review, CI und Sonar bis zum geprüften Merge. Repariere Befunde am jeweils aktuellen PR-Commit.
metadata:
  layer: "3"
  direct_skills: ["code-review", "complete-parent-issue", "create-pull-request", "gainer-review", "implement-issue", "merge-pull-request", "openspec-archive-change", "read-pull-request", "read-sonar-issues", "review-animations", "set-issue-status", "watch-pull-request"]
  direct_scripts: ["scripts/pr_wait.py"]
---

# PR Delivery

Native Statuspflege über [set-issue-status](../set-issue-status/SKILL.md) nach [Issue-Lifecycle](../issue-lifecycle.md): nach verknüpftem bereitem PR In review verifizieren/setzen, bei Draft In progress erhalten. Nach vollständigem Merge-/Akzeptanzbeleg Done und closed/completed verifizieren, bei fehlender automatischer Schließung gezielt setzen. Teil- oder Kind-PRs schließen kein unerfülltes Parent-Issue. Vor Writes fremde Zuständigkeit prüfen; bei Blockade/Warten keinen Erfolgsstatus setzen.

Übernimm den Modus unverändert. Neue materielle Fragen in agentic als `blocked-needs-refinement` zurückgeben; in hybrid gezielt klären. Der Ablauf unten verwendet für seine Operationen diese Basis-Skills:

- PR anlegen/wiederverwenden: [create-pull-request](../create-pull-request/SKILL.md).
- Head, Diff, Reviews und Checks erfassen: [read-pull-request](../read-pull-request/SKILL.md).
- Gate, Issues und Hotspots lesen: [read-sonar-issues](../read-sonar-issues/SKILL.md).
- Auf CI-/Review-Ereignisse warten: [watch-pull-request](../watch-pull-request/SKILL.md).
- Den geprüften Head mergen und bestätigen: [merge-pull-request](../merge-pull-request/SKILL.md).

Lies [die Architektur](../architecture.md) und [die Merge-Kriterien](references/merge-gate.md). Eingabe: Issue, Worktree/Branch, Change, Prüfbelege und Auftrag bis Merge. Ohne Merge-Auftrag nur vorbereiten und den konkreten PR zur Freigabe übergeben.

1. Vor dem PR: Implementierung und Tasks müssen vollständig sein. Archiviere mit [openspec-archive-change](../openspec-archive-change/SKILL.md) im selben Branch inklusive Spec-Sync und danach `openspec validate --specs --strict`. Der Delivery-Auftrag umfasst diesen normalen Abschluss; keine Rückfrage nur für den bereits beauftragten Sync. Keine unvollständigen Tasks oder übergangenen Validierungsfehler.
2. Committe nur den zugehörigen Diff mit Conventional Commit. Pushe den Feature-Branch, niemals direkt nach main. Erzeuge einen PR pro Issue gegen main, mit Problem, Ergebnis, OpenSpec-Change, Prüfungen und normalem `Issue: #<n>`-Verweis im Body. create-pull-request stellt anschließend die manuelle schließende Development-Verknüpfung her und verifiziert sie; keine automatische Body-Keyword-Zuordnung vorschalten. Verwende strukturierte Tools oder `--body-file`. Registriere jeden bearbeiteten PR sofort mit T3 `link_pull_request`, wenn verfügbar; ein delegierter Lauf ohne eigenen Thread meldet die URL stattdessen dem Orchestrator (siehe deliver-issues). Wiederaufnahme: existierenden PR suchen und weiterführen.
3. Direkt nach PR-Erstellung und nach relevanter Überarbeitung den vollständigen aktuellen PR-Diff unabhängig durch Claude über [code-review](../code-review/SKILL.md) prüfen lassen. [gainer-review](../gainer-review/SKILL.md) ergänzt die Repository-Regeln und ersetzt die Claude-Prüfung nicht. Ändert der aktuelle Diff Motion-Verhalten, zusätzlich [review-animations](../review-animations/SKILL.md) nach [specialist-routing.md](../specialist-routing.md) ausführen. Bei neuem Head relevante Review-Belege erneuern; frühere Nichtbetroffenheit nicht pauschal übernehmen. Fehlende Claude-Verfügbarkeit blockiert den Review-Abschluss; kein stiller Ersatz durch Eigenreview und keine automatischen Genehmigungen im Namen eines anderen Reviewers.
4. Lies CI-Fehler, Review-Threads und Sonar-Gate, offene Findings sowie Security-Hotspots für die betroffenen Projekte. Ein erfolgreicher Scanner-Job allein beweist kein grünes Sonar-Gate. Jede Diagnose dem aktuellen Head-SHA zuordnen.
5. Belegte Fehler beheben, gegebenenfalls über [implement-issue](../implement-issue/SKILL.md), passende Checks ausführen, committen und pushen. Fixes, Main-Merges und Spec-Änderungen machen ältere Review-/CI-/Sonar-Belege ungültig. Wiederhole die Prüfung am neuen Head. Unabhängige Erweiterungen nicht als Vorbedingung erfinden; begründete Ablehnungen dokumentieren.
6. Konflikte: origin frisch holen, main im Issue-Branch integrieren, Konflikte fachlich lösen, testen und pushen. Keine Force-Pushes oder Branchschutz-Umgehung.
7. Warte über T3 `watch_pull_request`, wenn verfügbar: Watch registrieren, Fortschritt speichern und den Turn beenden; nach Wake-up hier fortfahren. Kein paralleler eigener Watcher. Nach jedem Wake-up und vor jeder Bereit-Meldung `python3 scripts/pr_wait.py <pr> --once` ausführen und jede gemeldete Handlung (CI, Sonar, Konflikt, Rückstand, Kommentar) erledigen. Ohne T3-Watch, auch in einem delegierten Lauf ohne eigenen Thread, `python3 scripts/pr_wait.py <pr> --timeout 110` nur mit unterstützter Hintergrundausführung verwenden; andernfalls Status speichern und später gezielt wiederaufnehmen, nicht endlos pollen.
8. Erst nach sämtlichen [Merge-Kriterien](references/merge-gate.md) `gh pr merge <n> --merge --match-head-commit <sha>` oder gleichwertiges API mit erwarteter Head-SHA ausführen. Kein `--admin`, kein Merge bei ausstehenden, unbekannten oder roten Belegen. Merge-SHA und geschlossenen Issue-Zustand anschließend über GitHub bestätigen.
9. Bei vollständig erledigtem Issue über [complete-parent-issue](../complete-parent-issue/SKILL.md) den nativen Parent fachlich prüfen und bei belegter Erfüllung abschließen. Read-only und engere Auftragsgrenzen unverändert weitergeben. Die deduplizierte Vorfahren-Queue umfasst höchstens zehn Parents einschließlich des ersten; bei `candidate`, `not-ready` oder Blocker stoppen. Bereits geschlossene Parents nicht ändern; deren nächsten Parent nur prüfen, wenn der Scope und die Kind-Erfüllung weiterhin belegt sind. Keine neue Implementierung, kein ganzer Backlog-Scan. Parent-Ergebnisse und vorgemerkte fachliche Abschluss-IDs an den Retro-Aufrufer zurückgeben. Kind-Abschluss und Parent-Ergebnis getrennt berichten: ein blockierter Parent macht den belegten Kind-Merge samt erfüllter Kind-Akzeptanz nicht rückgängig und verhindert dessen `delivered` nach eigener Retro nicht; niemals den blockierten Parent als erledigt darstellen.

Speichere bei Warten/Blockade den Wiederaufnahmepunkt gemäß Architektur. Fehlende Credentials, Rechte, externe Freigaben oder ein wiederholt identischer Fehler ohne neue Diagnose sind `blocked`, niemals ein grüner Abschluss. Vor Handback T3-Verknüpfungen mit `list_thread_pull_requests` prüfen und `unwatch_pull_request` ausführen; ein delegierter Lauf ohne eigenen Thread überlässt beides dem Orchestrator. Ergebnis: PR-URL, geprüfte Head-SHA, Merge-SHA, Checks/Sonar/Review-Belege und Umwege.

