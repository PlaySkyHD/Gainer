# Proposal

## Why

Je Issue sind höchstens drei Review-Runden erlaubt, danach entscheidet der Nutzer. Startet die dritte Runde, bevor CI und Sonar am Head fertig sind, erzwingt jeder spätere CI- oder Sonar-Fix eine vierte. In PR #1209 startete die dritte Runde an `08c70071`, während die CI lief; danach wurde die Sonar-Analyse der App rot, und der Fix `8a3e429e` brauchte die Entscheidung des Nutzers (Issue #1211).

## What Changes

- `implement-issue`, Absatz „Review-Runden“: neuer Punkt „Vor der dritten Runde“. Mit PR startet sie erst an einem Head ohne Konflikt, mit grüner CI und erledigten Sonar-Befunden. Der Punkt nennt auch den Ausgang bei Ursachen außerhalb des Diffs und die Ausnahme für „iOS Simulator XCTest“ am Job-Limit.
- `pr-delivery` Schritt 3: Verweis auf diesen Punkt als Ausnahme von „direkt“.

Non-Goals: Zahl der Runden, `needs: flutter-tests` in `mobile.yml`, `merge-gate.md`, `scripts/pr_wait.py`, Laufzeit des XCTest-Jobs (#1207). Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „CI und Sonar vor der dritten Review-Runde“; bestehende Anforderungen bleiben unverändert.

## Impact

`.agents/skills/implement-issue/SKILL.md` (Absatz „Review-Runden“), `.agents/skills/pr-delivery/SKILL.md` (Schritt 3); Hauptspec `openspec/specs/agent-workflows/spec.md`.
