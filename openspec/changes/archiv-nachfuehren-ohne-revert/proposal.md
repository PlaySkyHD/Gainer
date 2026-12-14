# Proposal

## Why

`implement-issue` verlangt heute für jede Nacharbeit an Proposal, Design, Spec-Deltas oder Tasks eines bereits archivierten Changes einen `git revert` des Archiv-Commits, eine Änderung im aktiven Change und eine erneute Archivierung samt strikter Validierung. `openspec archive` synchronisiert aber nur die Spec-Deltas in die Hauptspecs; Proposal, Design und Tasks liegen danach unverändert im Archivordner. Viele Läufe (#816, #831, #835, #836, #819, #921 und weitere des Laufs `retro-20261213a`) haben deshalb Revert und Neuarchivierung nur für Änderungen an `design.md`, `tasks.md` oder `proposal.md` ausgeführt, ohne dass sich die Hauptspecs änderten. Das kostet je Runde zwei Commits, eine Validierung und teils einen `git stash`.

## What Changes

- Die Rücknahmeregel in `.agents/skills/implement-issue/SKILL.md` verlangt den Archiv-Revert nur noch, wenn eine Nacharbeit Spec-Deltas ändert.
- Betrifft eine Nacharbeit nur Proposal, Design oder Tasks, ändert der Agent diese Dateien direkt im Archivordner `openspec/changes/archive/<datum>-<name>/` und hält das als eigenen Commit `docs(openspec): <change> nachführen` fest. Neue Tasks kommen nur abgehakt nach belegtem Ergebnis hinzu. Hauptspecs bleiben unverändert; der Revert-Weg bleibt erlaubt. Ein späterer Archiv-Revert nimmt zuerst vorhandene Nachführ-Commits rückwärts zurück und wendet ihren Inhalt im aktiven Change erneut an.
- Gemischte Nacharbeit (Spec-Deltas plus Proposal, Design oder Tasks) folgt dem Revert-Weg für alles. Folgt aus einer Designänderung eine geänderte Anforderung, ist das eine Änderung an Spec-Deltas.
- Non-Goals: Zeitpunkt der Archivierung (bleibt vor dem Review vor dem Push), Regeln für neue Review-Runden (#950, #877), Pre-commit-Validierung (#922), Änderungen an `pr-delivery`, `code-review.instructions.md` oder CI-Workflows.
- Security: keine Auswirkung, reiner Agent-Workflow ohne Nutzerdaten. Breaking Changes: keine.
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; keine Produktfunktion, daher keine Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities

- `agent-workflows`: „Archivierung vor dem Review vor dem Push“ beschränkt den Revert auf Spec-Deltas; „Tasks mit reinem PR-CI-Beleg“ unterscheidet im CI-Szenario Spec-Deltas und reine Tasks; neue Anforderung „Nachführen von Proposal, Design und Tasks im Archiv“.

## Impact

- `.agents/skills/implement-issue/SKILL.md` (Rücknahmeregel nach Schritt 5).
- `openspec/specs/agent-workflows/spec.md` über den Archiv-Sync.
- Unverändert und weiter stimmig: Schritt 4 in `implement-issue` und Schritt 1 in `pr-delivery` verweisen auf „die Rücknahmeregel“, die nun selbst unterscheidet.
