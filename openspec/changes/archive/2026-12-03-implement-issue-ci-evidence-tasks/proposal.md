## Why

Bei #560 (PR #588) standen Belege, die nur die PR-CI auf macOS liefert, als eigene Task-Checkboxen im Change. `implement-issue` verlangt aber vollständige Tasks und das Archiv vor dem Push. Der PR startete deshalb mit aktivem Change, der Check „OpenSpec archived and valid“ war rund eine Stunde rot und es brauchte zwei Zusatz-Commits sowie eine weitere Review-Runde (Issue #589).

## What Changes

- `.agents/skills/implement-issue/SKILL.md` Schritt 4: Der Satz „Swift-Builds werden durch CI belegt.“ wird durch eine Regel für Belege ersetzt, die erst die PR-CI liefert (Swift-Builds, macOS-/XCTest-Läufe, Workflow-Änderungen): keine eigene Task-Checkbox, CI-Job als Prüfung in der umsetzenden Task nennen, Task nach lokaler Umsetzung abhaken, pr-delivery prüft den CI-Beleg am Head, bei CI-bedingter Planungsänderung gilt die Rücknahmeregel.
- `pr-delivery` bleibt unverändert (Archiv vor dem PR, CI-Beleg unter Schritt 4/5).
- Non-Goals: keine Änderung an CI-Workflows, am OpenSpec-Check oder an pr-delivery. Keine Security-Auswirkungen, keine Breaking Changes. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Workflow-Regel außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, wie Tasks mit reinem PR-CI-Beleg geplant und abgehakt werden.

## Impact

- `.agents/skills/implement-issue/SKILL.md` (Schritt 4).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED-Anforderung).
