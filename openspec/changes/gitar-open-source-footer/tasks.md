# Tasks

## 1. Fußzeile erkennen

- [x] 1.1 Kommentar aus PR #1183 als Fixture ablegen und Tests in `GitarCommentTests` ergänzen: Freigabe `ready`, geänderte Fußzeile und offener Befund `action needed`. Prüfung: der Freigabefall ist vor 1.2 rot.
- [x] 1.2 Die Fußzeile wörtlich in `GITAR_BOILERPLATE` in `scripts/pr_wait.py` aufnehmen. Prüfung: `python3 -m unittest discover -s tests/skills -p test_pr_wait.py` grün.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh` und `openspec validate gitar-open-source-footer --strict` grün.
