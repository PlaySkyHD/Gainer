# Tasks

## 1. Tests zuerst

- [x] 1.1 Fixture `tests/skills/fixtures/gitar/approved_checked_dependencies_pr885.md` aus dem echten Kommentar ablegen (`gh api repos/PlaySkyHD/Gainer/issues/comments/7580131165 --jq .body`, nachgestellte Leerzeichen gekürzt); Nachweis: Datei vorhanden, enthält `Dependencies 7/7 checked` und „Approved; no issues were found.“.
- [x] 1.2 In `tests/skills/test_pr_wait.py` Fixture-Test (`ready` mit Info `comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`, ohne `--since`) und Handlungstest je `subTest` (Kind `6/7`, Kind und Eltern `6/7`, Eltern `7/8`, geprüfter Block ohne Elternzähler, `1 advisory`, `Not checked` im geprüften Block, fehlendes und vertauschtes Badge, Zusatztext, `No known advisories` an einem `0/<N>`-Block) ergänzen; Nachweis: Fixture-Test vor dem Fix rot.

## 2. Umsetzung

- [x] 2.1 `DEPENDENCY_*`-Konstanten, `is_dependency_line`, `dependency_total` sowie Paarvergleich und Docstring in `verification_reason` wie in Issue #891 („Lösung“) umsetzen; Nachweis: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` grün, alle bisherigen Tests unverändert.
- [x] 2.2 `scripts/lint.sh` und Skill-Test-Coverage wie Job `lint` grün; `openspec validate pr-wait-gitar-checked-dependencies --strict` grün.

## Workflow follow-up

- Archivieren mit Sync nach `openspec/specs/agent-workflows/spec.md`, danach `openspec validate --specs --strict`.
