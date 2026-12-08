# Proposal

## Why

Bei PR #759 legte GitHub die `pull_request`-Läufe von CI, OpenSpec, Skill architecture und Issue linkage am Head zunächst nicht an; nur CodeQL und Gitar liefen. `scripts/pr_wait.py` wertet nur vorhandene Checks aus und meldete deshalb kein Fehlen. Wären keine Kommentare offen gewesen, hätte es „ready“ samt „Sonar: not expected“ gemeldet (#761). Erst Schließen und Wiederöffnen des PR startete die Läufe.

## What Changes

- `pr_wait.py` kennt die Workflows, die bei jedem PR gegen `main` laufen (`ci.yml`, `openspec.yml`, `skills.yml`, `issue-linkage.yml`), und prüft am Head je einen Lauf mit `event == "pull_request"`.
- Fehlen Läufe, steht eine pending-Zeile im Bericht: in den ersten 5 Minuten nach Erstellung des PR „not created yet; wait“, danach Close/Reopen per REST oder, wenn nur `issue-linkage.yml` fehlt, der Dispatch aus create-pull-request Schritt 4. Damit entfallen „ready“ und „Sonar: not expected“.
- `create-pull-request` beschreibt den Fall fehlender PR-Läufe samt Abwarten verspäteter Originalläufe und grenzt Schritt 4 auf „nur Linkage fehlt“ ein.
- Ein Offline-Test hält die Workflowliste mit `.github/workflows` synchron.

Non-Goals: `mergeable_state` `unstable`, Sonderbehandlung abgebrochener Concurrency-Jobs, automatisches Close/Reopen durch `pr_wait.py` (bleibt lesend). Keine Breaking Changes. Security: nur lesende GitHub-API-Aufrufe, keine Fitnessdaten. Zuordnung: Agent-Tooling, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Fehlende pull_request-Läufe im PR-Bericht“; „Sonar-Nichtbetroffenheit im PR-Bericht“ bleibt unverändert.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`
- `.agents/skills/create-pull-request/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
