# Proposal

## Why

`scripts/pr_wait.py` meldet für die App `not expected`, obwohl „Mobile / App analysis“ nur wegen eines roten Shards übersprungen wurde (PR #1209, Head `cf90920f`, Issue #1233). `read-sonar-issues` wertet diese Zeile als Beleg der Nichtbetroffenheit. Der Agent hält Sonar dann für erledigt und sieht Befunde erst am nächsten Head.

## What Changes

- `SONAR_NEEDS` in `scripts/pr_wait.py` nennt je Sonar-Projekt die Jobs, von denen sein Sonar-Job direkt oder über den Aufrufer abhängt.
- Endete ein solcher Job nicht erfolgreich, meldet der Bericht für das Projekt `unknown` mit dem Namen des Jobs statt `not expected`. Das Verdikt bleibt gleich.
- Ein Test prüft `SONAR_NEEDS` gegen `ci.yml` und `mobile.yml`.

Non-Goals: `.github/workflows/`, `expected_sonar`, `read_sonar.py`, die Auswertung von Gitar-Kommentaren und die Meldung zu CodeQL (#1253). Keine Security-Auswirkungen: Es werden nur bereits gelesene Check-Namen ausgegeben. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Die beiden Anforderungen zur Sonar-Nichtbetroffenheit im PR-Bericht nehmen Projekte mit Stand `unknown` aus; neue Anforderung „Unbekannter Sonar-Stand nach gescheitertem Vorgängerjob im PR-Bericht“.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
