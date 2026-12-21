## Why

GitHub lehnt einen Tag oder ein Release mit `GITHUB_TOKEN` ab, wenn der Commit unter `.github/workflows/` vom Default-Branch abweicht. `GITHUB_TOKEN` kann das dafür nötige Workflow-Recht nicht bekommen. Beim Release v0.7.0 scheiterte deshalb der Job `publish` mit `POST git/refs` und HTTP 403 (#1135): Der Ziel-Commit `ba9ab71` lag vier Workflow-Dateien hinter `main` (`1e1a926`). Backend und TestFlight waren schon ausgeliefert, das Release blieb Draft ohne Tag, und die Meldung nannte weder Ursache noch Ausweg.

## What Changes

- `scripts/release_guard.py --publish`: Lehnt GitHub `POST git/refs` mit 403 oder 404 ab, endet der Guard mit einer Meldung, die die Ursache (Abweichung unter `.github/workflows/`) und den Weg nennt: Tag mit Betreiber-Token anlegen, dann nur `publish` neu starten. Das Draft wird dann nicht angefasst. Andere Fehler bleiben unverändert.
- `release.yml`, Job `validate`: Ein neuer Schritt warnt, wenn die Ziel-SHA unter `.github/workflows/` von `origin/main` abweicht. Er bricht nie ab.
- Skill `release` Schritt 7: Erkennt der Agent die Guard-Meldung, legt er den Tag lokal mit dem `gh`-Token des Betreibers (Scope `workflow`) an, nur für die zugestimmte Version und SHA, und startet nur `publish` neu.
- `deploy/RUNBOOK.md`, Abschnitt „Release“: Ursache, Warnung und den Weg von Hand beschreiben.

Non-Goals: kein neues Secret, keine GitHub App und kein PAT in Actions; keine Änderung an Deploy-, Mobile- oder TestFlight-Jobs; kein Tag vor dem Deploy.

Security: Es kommt kein Token in Actions hinzu, das Workflows ändern darf. Der Agent legt den Tag nur mit dem lokalen Token des Betreibers an, gedeckt durch dessen Zustimmung zu Version und SHA, und überschreibt nie einen Tag auf einer anderen SHA. Keine Breaking Changes, keine API-, Datenmodell- oder Backend-Änderung.

Phase: Betrieb (Release-Prozess).

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung zum Umgang mit einem von GitHub abgelehnten Release-Tag.

## Impact

`scripts/release_guard.py`, `tests/skills/test_release_guard.py`, `.github/workflows/release.yml`, `.agents/skills/release/SKILL.md`, `deploy/RUNBOOK.md`.
