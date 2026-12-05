# Proposal

## Why

Im Preflight zu #665 luden Agents Skills aus einem Hauptcheckout, der 666 Commits hinter origin/main lag, und arbeiteten so nach veralteten Regeln (Issue #671). Zu #642 kam hinzu: Nach einem Vorspulen mitten in der Session blieb der lokale Code-Graph alt, weil SessionStart nicht erneut läuft. Weder der vorhandene SessionStart-Hook noch der Batch-Vertrag prüfen, ob die geladene Skillquelle aktuell ist.

## What Changes

- Neuer Helfer `.agents/hooks/stale_checkout_notice.py`: liest das SessionStart-Ereignis, holt `refs/heads/main` von origin ohne Force (20 s Timeout), vergleicht HEAD mit `refs/remotes/origin/main` und gibt bei fehlenden main-Commits einen Kontext-Hinweis mit Anzahl, SHAs und betroffener Skillquelle aus. Fehler ergeben die Warnung „Aktualität nicht bestätigt“, nie Stille. Exit stets 0; kein Merge, Checkout, Reset oder Stash.
- `.claude/settings.json` und `.codex/hooks.json`: den Helfer als zweiten Handler in der vorhandenen SessionStart-Gruppe neben dem Graphify-Hook eintragen.
- `.agents/skills/batch-delivery.md`: verbindlicher Abschnitt zur Skillbasis vor Read/Refinement: frisch holen, vergleichen, nur sauberen `main`-Checkout ohne fremde Arbeit per `git merge --ff-only origin/main` vorspulen, sonst mit Stand blockieren; nach jedem Fast-forward Skills neu laden und `graphify update .` ausführen.
- `CLAUDE.md`: kurzer Verweis im Graphify-Abschnitt; `.agents/hooks/README.md`: Grenzen und Warnungen des neuen Helfers.
- `tests/skills/test_stale_checkout_notice.py`: Offline-Tests mit Bare-Remote und Clone.
- Non-Goals: kein automatisches Aktualisieren eines Checkouts durch einen Hook, kein Update eines anderen Hauptcheckouts aus einem Worktree, keine Toolinstallation, keine Änderung am Graphify-Hook.
- Security: Der Hook gibt keine Remote-URL und keine Git-Fehlerausgabe aus (keine Zugangsdaten im Kontext) und fragt keine Anmeldedaten interaktiv ab. Werte aus dem Ereignis werden nur als Arbeitsverzeichnis verwendet, nicht als Git-Argument. Breaking Changes: keine; Codex verlangt wie bisher eine einmalige Hook-Freigabe über `/hooks`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderungen zum Hinweis auf einen veralteten Checkout bei Sessionstart und zur geprüften Skillbasis vor dem Batch-Preflight.

## Impact

- Betroffen: Agent-Hooks, Client-Hook-Konfiguration, Batch-Vertrag, `CLAUDE.md`, Hook-README und Skill-Tests. Keine Produktkomponenten, APIs oder Datenmodelle. Entwicklerwerkzeug außerhalb der Kernjourney.
