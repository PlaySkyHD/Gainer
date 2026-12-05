# Design

## Kontext

`prepare_worktree()` löst Repository (`rev-parse --show-toplevel`) und Ziel mit `resolve()` auf und holt danach origin/main. Ein Ziel unter der Wurzel, das nicht ignoriert ist, erscheint im Nutzercheckout als unversionierter Ordner.

## Entscheidungen

- **Prüfzeitpunkt:** nach den bestehenden Pfad- und Branchprüfungen, vor dem Fetch. So entstehen bei Ablehnung weder Fetch, Branch noch Ziel.
- **Bereich:** nur Ziele, deren aufgelöster Pfad relativ zur aufgelösten Git-Wurzel liegt (`Path.relative_to`). Symlinks sind durch `resolve()` bereits aufgelöst; ein Symlink im Repo auf ein externes Ziel gilt als externes Ziel, ein externer Symlink auf ein internes Ziel wird geprüft. Externe Ziele brauchen keine Prüfung.
- **Abfrage:** `git check-ignore -q --no-index --stdin -z` mit festem argv, Pfad als `input=<rel>\0`, 20 s Timeout. `--no-index` prüft nur die Ignore-Regeln, auch für nicht existierende Pfade. Belegtes Verhalten mit Git 2.47.3: `.worktrees/issue-1` bei Regel `.worktrees/` → 0, `other` → 1, ein noch nicht vorhandenes `.worktrees` selbst → 1. Deshalb wird kein Verzeichnis angelegt, um das Ergebnis zu verbessern; ein nicht bestätigtes Ziel wird abgewiesen.
- **Fehler:** Exit 0 gibt frei. Exit 1 ergibt `ValueError` mit „Worktree path inside the repository must be git-ignored“. Andere Codes ergeben `CalledProcessError`, Timeout `TimeoutExpired`, fehlendes Git `OSError`; die CLI meldet alle mit Exit 1 ohne Traceback. Kein Fehler gilt als Freigabe.

## Risiken

- Aufrufer, die bisher unignorierte interne Ziele nutzten, müssen ein externes oder ignoriertes Ziel wählen; das ist der gewollte Effekt.
