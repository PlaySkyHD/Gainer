## Why

Nach `issue_linkage.py link` schreibt create-pull-request den Dispatch `gh workflow run issue-linkage.yml … -f pr_number=<pr>` vor. Der Dispatch teilt mit dem `pull_request_target`-Lauf die Concurrency-Gruppe `issue-linkage-<pr>` (`cancel-in-progress: true`) und bricht ihn ab. Sein eigener Job hängt am `main`-Commit, am PR-Head bleibt „Verify issue linkage metadata“ als `cancelled` stehen. Lief der PR-Lauf vor der Verknüpfung, bleibt dort `failure` stehen. `scripts/pr_wait.py` bewertet den jüngsten Job je Name am Head und meldet in beiden Fällen Handlungsbedarf (PRs #482, #487, #491, #503; Issue #483).

## What Changes

- create-pull-request wertet den Metadaten-Check nach einer Link-Änderung am jüngsten `pull_request_target`-Lauf des aktuellen Heads aus: laufend abwarten, bei anderem Ergebnis als `success` neu starten.
- Der Dispatch bleibt nur als Ausweg, wenn für den Head kein PR-Lauf existiert.
- Workflow und `pr_wait.py` bleiben unverändert.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Nachprüfung der manuellen Issue-Zuordnung am PR-Head.

## Impact

`.agents/skills/create-pull-request/SKILL.md`, `openspec/specs/agent-workflows/spec.md`.
