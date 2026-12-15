# Tasks

## 1. pr_wait.py

- [x] 1.1 Fixture `approved_closed_prefix_pr1040.md` anlegen und Tests in `GitarCommentTests` ergänzen: Fixture ist Info „Code Review approved, all 1 findings closed“ mit Exit 0; Varianten ohne Präfix und mit `closed: ` klein bleiben Handlung. Rot vor dem Fix beobachten.
- [x] 1.2 `CLOSED_PREFIX` neben `CLOSED_MARK` ergänzen und in `all_closed` akzeptieren; Tests grün, bestehender Fall `ci_failed_and_approved_pr658.md` bleibt Info.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest tests/skills/test_pr_wait.py` mit Coverage, `scripts/lint.sh` und `openspec validate pr-wait-gitar-closed-prefix --strict` grün.
