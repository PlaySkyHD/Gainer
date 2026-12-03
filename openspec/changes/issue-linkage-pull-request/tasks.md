## 1. Workflow und Regeln

- [x] 1.1 `.github/workflows/issue-linkage.yml`: `pull_request_target` durch `pull_request` ersetzen (gleiche Branches und Typen).
- [x] 1.2 `create-pull-request/SKILL.md` und `file-pr/SKILL.md`: `--event pull_request`, „PR-Lauf“ statt `pull_request_target`; Hinweis auf dauerhaften Dispatch pro Push entfernen.
- [x] 1.3 `scripts/pr_wait.py`: Zusatz `(PR run did not start)`; `tests/skills/test_pr_wait.py` angleichen.
- [x] 1.4 `tests/skills/test_issue_linkage_workflow.py`: Test, dass der Trigger `pull_request` ist, `pull_request_target` nicht aktiv ist und kein `actions/checkout` vorkommt (rot gegen den alten Workflow).

## 2. Prüfung

- [x] 2.1 `git grep -n pull_request_target origin/main -- . ':!openspec/changes/archive'` nach der Änderung im Branch ohne Treffer außer in Spec-Szenarien zum Trigger.
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` grün; Change archivieren, `openspec validate --specs --strict` grün.
