# Tasks

## 1. Hinweis bei Sessionstart

- [x] 1.1 `.agents/hooks/stale_checkout_notice.py`: Ereignis lesen, Git-Wurzel aus `cwd`, begrenzter Fetch der festen Refspec ohne Force, Vergleich per `rev-list --count`, JSON-Ausgabe nach Design; Fehler als Warnung, Exit 0. Prüfung: Task 1.3.
- [x] 1.2 `.claude/settings.json` und `.codex/hooks.json`: Helfer als zweiten Handler der vorhandenen SessionStart-Gruppe eintragen, Graphify-Handler bleibt erster Eintrag. Prüfung: `python3 -m unittest discover -s tests/skills -p test_graphify_session_start.py` grün.
- [x] 1.3 `tests/skills/test_stale_checkout_notice.py`: Bare-Remote und Clone; Rückstand N=1, aktuell und main-enthaltender Feature-Branch leer, Divergenz, Snapshot vor/nach (HEAD, Branch, Status, Stash, Reflog), Fetchfehler und -Timeout, fehlendes origin/main, fehlendes Git, Nicht-Repo, ungültiges Ereignis, Unterverzeichnis mit Leerzeichen, beide Clientdefinitionen. Prüfung: `python3 -m unittest discover -s tests/skills -p test_stale_checkout_notice.py` grün.

## 2. Batch-Vertrag und Doku

- [x] 2.1 `.agents/skills/batch-delivery.md`: Abschnitt „Skillbasis vor dem Preflight“ vor „Prüfe für die eingefrorene Auswahl“ mit sicherem Fast-forward, Blockadefällen, Neuladen und `graphify update .`. Prüfung: `grep -n "graphify update" .agents/skills/batch-delivery.md` und Szenarioreview clean/behind, dirty, divergiert, Feature-Branch, Fetchfehler, Refresh nach Fast-forward.
- [x] 2.2 `.agents/hooks/README.md` und `CLAUDE.md`: Helfer, Grenzen, Warnungen und Codex-Freigabe dokumentieren; in CLAUDE.md nur Verweis. Prüfung: Abgleich mit Hook-Code und Batch-Text; `python3 scripts/check_skill_layers.py` grün.
