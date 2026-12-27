# Proposal

## Why

Die Messregel für CI-Laufzeitprobleme verlangt Messläufe und Kontrolllauf auf derselben Image-Version. Besteht die Lösung aus einem anderen Runner-Image, ist das unmöglich; ein solches Issue würde wörtlich gelesen nie `ready` (#1246, gemeldet im Review von PR #1245).

## What Changes

- `refinement-readiness.md` und die Spec regeln den Image-Wechsel per `runs-on`: Messläufe untereinander auf derselben Version des neuen Images, Kontrolllauf auf dem bisherigen Image, Image und Version jedes Laufs im Issue.
- Weitere Änderungen, die der Wechsel nicht erfordert, werden getrennt auf derselben Image-Version gemessen.
- Für alle anderen Lösungen bleibt die Regel unverändert, ebenso die vorab feste Messgrenze und der Nachweis nach Merge.

Non-Goals: keine Änderung an Workflows, kein tatsächlicher Image-Wechsel, keine Arbeit an #1207 oder PR #1225. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Messung und Runner-Image bei CI-Laufzeitproblemen im Refinement“ erhält den Fall des Image-Wechsels und zwei Szenarien.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
