# Proposal

## Why

Bei Issue #649 / PR #650 setzte ein Agent einen Implementierungsauftrag direkt im vorhandenen Worktree um, legte das Issue erst danach an, wählte `file-pr` und beendete die Arbeit mit laufender CI. `deliver-issue` regelt Bereitschaft, Worktree, PR-Abschluss und Retro bereits verbindlich. Es fehlt aber eine Auswahlregel für einen gemischten Implementierungs- und PR-Auftrag: Die Description von `file-pr` wirbt allgemein mit „create a PR“, und `.agents/skills/architecture.md` trennt die PR-Wege nur abstrakt (Issue #651).

## What Changes

- `.agents/skills/architecture.md`: neuer Abschnitt „Workflow-Auswahl“ direkt nach dem Absatz zu den tstack-PR-Skills. Auswahl nach dem ursprünglichen Arbeitsziel; ein ausdrücklich ausgelöstes full-send oder full-stop hat Vorrang (eigener Implementierungsweg außerhalb der Issue-Delivery). Drei Beispiele: Implementierung mit späterem PR, eigenständiger PR für einen vorbereiteten Branch, offener PR während autorisierter Issue-Delivery.
- `CLAUDE.md`: der vorhandene Satz zum Agent-Workflow zeigt zusätzlich auf diesen Abschnitt; keine zweite Regel.
- `.agents/skills/file-pr/SKILL.md`: Description und Einstieg auf eigenständiges Filing eines vorbereiteten Branches begrenzen. Ist der PR nur Teil eines laufenden Implementierungs- oder Issue-Auftrags, gibt file-pr die Routing-Korrektur an den Aufrufer zurück und ruft deliver-issue nicht selbst auf. Die Pflicht-Issue-Verknüpfung für eigenständige PRs bleibt; das nachträgliche Anlegen des Issues ersetzt keine Issue-Delivery. Ein Aufruf aus full-send als dessen Filing-Schritt bleibt eigenständiges Filing.
- `.agents/skills/deliver-issue/SKILL.md`: Description nennt den positiven Einsatzbereich (Implementierungsaufträge mit gewünschtem PR, sobald ein refinetes Issue vorliegt), ohne Readiness oder Befugnisse zu erweitern.
- Neue Anforderung in `agent-workflows` und Strukturtest `tests/skills/test_workflow_routing.py`.
- Entscheidung: kein design.md; die Änderung betrifft nur Regeltexte. Verworfen: Readiness-, CI- oder Review-Regeln in file-pr kopieren (Dopplung zu deliver-issue/pr-delivery); eine globale Lessons-Datei.
- Non-Goals: keine Änderung an full-send, full-stop, babysit-pr, pr-delivery oder an Skill-Schichten und -Kanten; keine neuen Merge- oder Deployment-Rechte.
- Security: keine Auswirkungen. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Workflow-Auswahl nach dem ursprünglichen Arbeitsziel.

## Impact

- Betroffen: `.agents/skills/architecture.md`, `CLAUDE.md`, `.agents/skills/file-pr/SKILL.md`, `.agents/skills/deliver-issue/SKILL.md`, `tests/skills/test_workflow_routing.py`, gegebenenfalls die generierte Registry `.agents/skills/layers.json`. Keine Produktkomponenten, APIs oder Datenmodelle.
