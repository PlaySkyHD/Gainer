# Proposal

## Why

In #1202 (170 Dateien) lasen in Runde 1 beide Reviewer den Diff nicht vollständig, Codex nannte gekürzte Werkzeugausgaben. Runde 2 war deshalb wieder ein volles Review statt einer Fix-Nachprüfung. Der Brief aus `review_brief.py` verlangt vollständiges Lesen, weist aber nur bei den Pflichtpfaden auf gekürzte Ausgaben hin (#1206).

## What Changes

- Der Review-Brief verlangt, Diff und Dateien in Teilen von höchstens 20.000 Bytes zu lesen, den Diff je Datei und nie alles in einem Befehl, und gekürzte Ausgaben nachzulesen.
- Die Vorgabe steht in voller Runde, Fix- und Merge-Nachprüfung, jeweils mit dem passenden Diff-Befehl und eingesetzten SHAs.
- Der Hinweis bei den Pflichtpfaden bleibt im Wortlaut gleich.

Non-Goals: Leseumfang großer Dateien, Berichtsformat, Regeln zur Vollständigkeit des Codex-Reviews und `code-review/SKILL.md`. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Lesen in Teilen im Review-Brief“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `.agents/skills/code-review/scripts/review_brief.py`
- `tests/skills/test_review_brief.py`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
