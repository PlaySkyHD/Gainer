# Tasks

## 1. Ignore-Prüfung

- [x] 1.1 `tests/skills/test_delivery_helpers.py` (`WorktreeTests`): rote Tests für unignoriertes internes Ziel (Exit 1, kein Fetch, kein Branch/Ziel, Status und Nutzeränderung unverändert), ignoriertes internes Ziel mit Leerzeichen, Negation per `!`, Symlink-Auflösung, NUL-Input bei Zeilenumbruch und Werkzeugfehler (Code 128, Timeout) vor Fetch. Prüfung: roter Lauf vor 1.2 festgehalten.
- [x] 1.2 `prepare_worktree.py`: interne Pfadprüfung mit `git check-ignore -q --no-index --stdin -z`, fester argv, `input=`, Timeout und expliziter Fehlerbehandlung vor dem Fetch; CLI fängt Timeout ab. Prüfung: `python3 -m unittest discover -s tests/skills -p test_delivery_helpers.py` grün.
- [x] 1.3 `prepare-worktree/SKILL.md`: Hinweis „innerhalb des Repos nur nachgewiesen ignorierte Ziele, sonst externes Ziel“ ohne Hostpfade. Prüfung: `python3 scripts/check_skill_layers.py` grün.
