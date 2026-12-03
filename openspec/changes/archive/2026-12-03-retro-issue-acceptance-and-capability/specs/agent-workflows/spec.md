## ADDED Requirements

### Requirement: Retro-Issues nennen Akzeptanzkriterien und Ziel-Capability
Die Body-Vorlage für `agent-retro`-Issues in `retro` SHALL neben Beobachtung, Ursache, Vorschlag und Kategorie die Abschnitte **Akzeptanzkriterien** (ein bis drei beobachtbare Prüfungen) und **Ziel-Capability** (OpenSpec-Capability des späteren Changes) vorgeben. `create-issue` SHALL für `agent-retro` dieselben Teile nennen. Die Zuordnung der Capability SHALL auf den Abschnitt „OpenSpec“ in `code-review.instructions.md` verweisen, statt sie zu kopieren.

#### Scenario: Retro legt ein Issue für eine Skill-Regel an
- **GIVEN** ein Retro-Befund schlägt eine Änderung an einer Skill-Datei unter `.agents/skills/` vor
- **WHEN** retro das Issue über create-issue anlegt
- **THEN** enthält der Body **Akzeptanzkriterien** mit beobachtbaren Prüfungen und **Ziel-Capability** `agent-workflows`, sodass der Readiness-Preflight beides nicht ableiten muss
