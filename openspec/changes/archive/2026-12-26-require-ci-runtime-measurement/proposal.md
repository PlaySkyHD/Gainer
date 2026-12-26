# Proposal

## Why

Das Refinement von #1207 meldete mit einer geschätzten Laufzeit `ready`. PR #1225 setzte das um, durchlief CI, Sonar und Review und scheiterte im zweiten Lauf am selben Job-Limit. Erst Messläufe auf einem Wegwerf-Branch zeigten das Runner-Image als Ursache; die passende Meldung actions/runner-images#15553 war schon offen. `refinement-readiness.md` verlangt bisher weder eine Messung der Wirkung noch einen Blick auf das Runner-Image (#1227).

## What Changes

- Die Designphase verlangt für Issues, die Laufzeit oder Zuverlässigkeit eines CI-Jobs verbessern sollen, vor `ready` zwei Belege: Runner-Image und Version der betroffenen Läufe samt offenen Meldungen in `actions/runner-images` sowie die gemessene Wirkung der Lösung.
- Die Messung umfasst mindestens drei Läufe mit der Änderung und einen Kontrolllauf auf derselben Image-Version gegen eine vorab festgelegte messbare Grenze. Grüne Läufe allein und Schätzungen genügen nicht.
- Wirkt die Änderung erst auf `main`, gilt die Messung als Nachweis nach Merge.

Non-Goals: Änderungen unter `.github/workflows/`, Messskripte, #1207 und PR #1225. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Messung und Runner-Image bei CI-Laufzeitproblemen im Refinement“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
