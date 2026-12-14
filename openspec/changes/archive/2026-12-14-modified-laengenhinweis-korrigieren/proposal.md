# Proposal

## Why

`implement-issue` Schritt 2 behauptet: „Die Change-Validierung prüft die Länge von MODIFIED-Anforderungen nicht.“ `openspec-archive-change` nennt die Länge als Beispiel für eine fehlende Prüfung. Mit der gepinnten CLI 2.3.0 meldet `openspec validate <change> --strict` eine MODIFIED-Anforderung über 500 Zeichen mit Warnung und Exit 1 (#913, nachgestellt in #834/PR #910 und erneut im Refinement). Die Aussage stammt aus #563 und führt Agenten in die Irre.

## What Changes

- `.agents/skills/implement-issue/SKILL.md` Schritt 2: den falschen Satz streichen. Die 500-Zeichen-Regel und die Pflicht zu eigenen ADDED-Anforderungen bleiben.
- `.agents/skills/openspec-archive-change/SKILL.md`: Begründung für `openspec validate --specs --strict` nach dem Archivieren korrigieren: Die Change-Validierung prüft die Hauptspecs nicht im Stand nach dem Sync. Die Pflicht bleibt.
- `.github/workflows/ci.yml`: Kommentar zum Schritt „Validate merged OpenSpec specs“ trägt dieselbe falsche Begründung; er erhält dieselbe Begründung wie `openspec-archive-change`. Der Schritt selbst bleibt unverändert.
- Spec `agent-workflows`, MODIFIED „Längengrenze von MODIFIED-Anforderungen vor der Implementierung“: verlangt keinen falschen Hinweis mehr; das Szenario nennt beide Validierungen.

Non-Goals: keine Änderung der 500-Zeichen-Regel, von `.agents/instructions/code-review.instructions.md`, der Archiv-Rücknahme in `implement-issue` (#851) oder der Git-Hooks (#922).

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: Anforderung „Längengrenze von MODIFIED-Anforderungen vor der Implementierung“ ohne falschen Hinweis.

## Impact

Nur Agent-Skills, ein CI-Kommentar und Spec; kein App- oder Backend-Code, kein geändertes CI-Verhalten. Phase: Agent-Workflow, keine Kernjourney.
