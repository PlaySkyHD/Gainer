# Proposal

## Why

`openspec archive` hängt neue Anforderungen am Ende der Hauptspec an. Parallele PRs derselben Capability kollidieren deshalb fast immer am Ende von `openspec/specs/agent-workflows/spec.md` (#969, elf belegte Fälle). Die Lösung war jedes Mal, beide Blöcke zu behalten, und kostete je einen Merge-Commit, eine Merge-Nachprüfung und einen CI- und Sonar-Zyklus. Zusätzlich lesen Agents `batch-delivery.md` so, dass sie main auch ohne Konflikt integrieren müssen. Das kostete in PR #1023 zwei volle Runden ohne Konflikt (#1035, hierher gebündelt).

## What Changes

- `.gitattributes` setzt `merge=union` für `openspec/specs/**/spec.md`, nicht für `openspec/changes/**`. Ein lokaler Merge von main löst gleichzeitiges Anhängen damit ohne Konflikt.
- `merge-gate.md` (Punkt „Branch aktuell genug …“): Meldet GitHub `clean`, obwohl main weitergelaufen ist, wird main nicht integriert. Vor dem Merge wird der Merge-Baum geprüft (`git merge-tree --write-tree`, strikte Validierung des Baums), dann mit `--match-head-commit` am geprüften Head gemergt.
- `batch-delivery.md`: Ein späterer PR integriert main nur bei einem von GitHub gemeldeten Konflikt oder roter Validierung des Merge-Baums. Nach einem lokalen Main-Merge mit beidseitig geänderter Hauptspec sind strikte Validierung und die Diff-Prüfung `git diff origin/main HEAD -- openspec/specs` Pflicht. GitHub kennt `merge=union` nicht.
- Neuer Test unter `tests/skills/` belegt den Union-Merge mit der `.gitattributes` des Repos.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: MODIFIED „Hauptspec der Ziel-Capability ist bei paralleler Batch-Delivery ein gemeinsamer Dateibereich“; ADDED „Union-Merge für Hauptspecs“ und „Merge ohne Main-Integration bei konfliktfreiem Merge-Baum“.

## Impact

- Betroffen: `.gitattributes`, `.agents/skills/pr-delivery/references/merge-gate.md`, `.agents/skills/batch-delivery.md`, `tests/skills/`. Keine APIs, Datenmodelle oder Backend-Komponenten; kein Produktverhalten, daher keine Zuordnung zur Kernjourney.
- Non-Goals: `scripts/pr_wait.py`, `openspec archive` selbst, Merge-Treiber für `openspec/changes/**`, `review_brief.py`, Branch-Schutz „require up to date“.
- Security: keine Auswirkungen. Breaking Changes: keine.
- GitHub wertet `merge=union` beim Merge nicht aus (community#9288). Ein PR zeigt den Konflikt am Spec-Ende weiter; ein lokaler Main-Merge löst ihn ohne Handarbeit.
