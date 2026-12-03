# Proposal

## Why

Seit dem 2. Dezember 2026 blockiert GitHub `pull_request_target` in öffentlichen Repositories standardmäßig. Die Run-Seite meldet „GitHub restricts `pull_request_target` on public repositories by default“. Deshalb endet jeder PR-Lauf von `issue-linkage.yml` mit `startup_failure`, und jeder Push braucht einen manuellen Dispatch (Issue #584).

## What Changes

- `.github/workflows/issue-linkage.yml`: Trigger `pull_request` statt `pull_request_target`, mit denselben Branches und Typen. Die Helfer kommen weiter nur von `main`, der PR-Head wird nie ausgecheckt. Concurrency und Dispatch bleiben gleich.
- `.agents/skills/create-pull-request/SKILL.md` und `.agents/skills/file-pr/SKILL.md`: `--event pull_request` und „PR-Lauf“ statt `pull_request_target`.
- `scripts/pr_wait.py`: Der Zusatz beim Dispatch-Hinweis lautet `(PR run did not start)`; Test angepasst.

Entscheidung des Maintainers (Kommentar in #584): `pull_request` statt einer Freigabe per Actions-Policy. GitHub empfiehlt `pull_request`, wenn keine Secrets nötig sind.

Security:
- Für Branches im Repository erhält der Token weiter nur `checks: write` und Leserechte.
- Fork-PRs bekommen einen Lesetoken. Der Check scheitert dort sichtbar statt grün.
- Die Workflow-Datei kommt jetzt aus dem PR-Branch. Das ist akzeptiert, denn nur Collaborators mit Schreibrecht legen Branches an.

Non-Goals: Actions-Policy ändern, Fork-PRs unterstützen. Kein Breaking Change für PRs aus Repository-Branches. Keine API, kein Datenmodell, kein Backend. Agent-Workflow außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Die Anforderungen „Manuelle Issue-Zuordnung eines PRs“ (PR-Lauf über `pull_request`, Szenarien zu Trigger und Fork) und „PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung“ (Zusatztext) ändern sich.

## Impact

`.github/workflows/issue-linkage.yml`, `create-pull-request`, `file-pr`, `scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`.
