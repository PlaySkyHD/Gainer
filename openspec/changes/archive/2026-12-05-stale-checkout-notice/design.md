# Design

## Context

Siehe proposal.md. Auf main registrieren beide Clients für SessionStart (Matcher `startup|resume|clear|compact|fork`) nur `graphify_session_start.py`; Tests identifizieren dessen Handler als ersten Eintrag der ersten Gruppe. Claude führt passende Handler parallel aus; eine Reihenfolge ist nicht garantiert.

## Goals / Non-Goals

**Goals:**
- Jede Session erfährt, ob ihr Arbeitsbaum main-Commits fehlen oder ob das nicht bestätigt werden konnte.
- Batches starten den Preflight nur auf einer bestätigten Skillbasis.

**Non-Goals:**
- Kein Hook verändert Checkout, Index oder Arbeitsdateien.
- Kein Blockieren des Clientstarts.

## Decisions

- **Getrennter Helfer statt Erweiterung des Graphify-Hooks.** Der Graph-Hook hat eigene Locks, Timeouts und Tests; der Aktualitätshinweis ist unabhängig und lesend. Beide laufen in derselben Gruppe; keiner setzt die Reihenfolge des anderen voraus. Alternative „Fetch und Fast-forward im Hook“ verworfen: ein Hook darf laufende Arbeit nicht verändern.
- **Fetch mit fester Refspec** `refs/heads/main:refs/remotes/origin/main`, ohne Force, mit `--no-tags` und `--no-write-fetch-head`, `GIT_TERMINAL_PROMPT=0`, stdin geschlossen, Timeout 20 s. So schreibt der Hook ausschließlich den Remote-Tracking-Ref. Ein abgelehnter Nicht-Fast-forward-Update ergibt eine Warnung.
- **Vergleich** über `git rev-list --count HEAD..origin/main` (fehlend) und `origin/main..HEAD` (eigen), je 10 s Timeout. Fehlend 0: keine Ausgabe. Fehlend > 0 und eigen 0: „N Commits hinter origin/main“. Beide > 0: Divergenz mit fehlenden und eigenen Commits, ausdrücklich ohne Fast-forward-Behauptung.
- **Ausgabe** im SessionStart-JSON wie der Graph-Hook: `hookSpecificOutput.additionalContext`; bei Fehlern zusätzlich `systemMessage`. Fehlertexte nennen nur die Art des Fehlers und den Exit-Code, nie stderr oder Remote-URL.
- **Batch-Preflight als Vertrag** in `batch-delivery.md`, nicht im Hook: nur der Batch kennt fremde laufende Arbeit und darf nach Prüfung einen sauberen `main` vorspulen. Danach sind Skills neu zu laden und `graphify update .` auszuführen, weil SessionStart im laufenden Turn nicht erneut läuft.

## Risks / Trade-offs

- [Langsamer oder fehlender Netzzugang verzögert den Start] → 20 s Fetch-Timeout, Warnung statt Blockade; Client-Timeout 60 s.
- [Codex verlangt Freigabe für den neuen Hook] → im README dokumentiert, keine Umgehung.
- [Fetch aktualisiert `origin/main` gleichzeitig mit anderen Worktrees] → Git sperrt Refs; ohne Force kein Zurücksetzen.
