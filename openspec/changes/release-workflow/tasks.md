# Tasks

## 1. Wiederverwendbare Workflows

- [x] 1.1 `deploy.yml`: `workflow_call` mit Input `ref` (required) ergänzen; geprüft durch `tests/skills/test_release_workflow.py`.
- [x] 1.2 `mobile.yml`: `workflow_call` mit `build_signed_ipa`, `upload_testflight`, `build_number`, `marketing_version`, `ref`; `marketing_version` auch als Dispatch-Input, `ref` nur für `workflow_call`; vor dem Checkout `inputs.ref` (leer = bisheriger Standard) in Gate-Jobs und `signed-ipa` prüfen, dass `ref` auf `main` liegt; main-Prüfung auf `HEAD`; Concurrency mit `github.workflow`; geprüft durch `test_release_workflow.py`.
- [x] 1.3 `mobile.yml`: Marketing-Version aus Input, sonst höchstem `v*`-Tag, sonst pubspec; geprüft durch einen Test, der den Schritt-Code mit gestubbtem `git` ausführt.

## 2. Release-Workflow und Guard

- [x] 2.1 `scripts/release_guard.py` mit Versions-, SHA-, Tag-, Draft- und Notes-Prüfung, fail closed; Tests in `tests/skills/test_release_guard.py` je Fehlerfall aus AK 2/3 und ein Erfolgsfall.
- [x] 2.2 `.github/workflows/release.yml` mit `validate`, `backend`, `ios`, `publish`, Rechten und Concurrency; Strukturtests in `tests/skills/test_release_workflow.py`.

## 3. Skill `release`

- [x] 3.1 `.agents/skills/release/scripts/collect_release_changes.py`; Tests in `tests/skills/test_collect_release_changes.py` mit temporärem Git-Repository (Bereich mit Changes, leerer Bereich, ohne Tag, Fehler bei unbekanntem Ziel).
- [x] 3.2 `.agents/skills/release/SKILL.md`, Symlink `.claude/skills/release`, `python3 scripts/check_skill_layers.py --write-registry`; geprüft durch `python3 scripts/check_skill_layers.py`.

## 4. Doku und Prüfung

- [x] 4.1 `deploy/RUNBOOK.md`: Abschnitt „Release“ (Ablauf, Guard, Wiederholung, Rollback).
- [x] 4.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate release-workflow --strict` grün.

## Workflow follow-up

- Archivierung, PR, CI (inkl. Mobile CI) und Merge über die Delivery.
- Erster echter Release durch den Nutzer nach dem Merge.
