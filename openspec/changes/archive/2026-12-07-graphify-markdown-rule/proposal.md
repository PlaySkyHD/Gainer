# Proposal

## Why

Im Refinement von #725 und #736 folgte der Agent der Regel in `CLAUDE.md`, vor dem ersten grep `graphify query` auszuführen. Beide Fragen betrafen Skill- und Instruction-Texte unter `.agents/`; die Antworten enthielten nur fachfremde Code-Knoten, erst `git grep` fand die Stellen. Ursache: Der Graph entsteht code-only (`graphify extract . --code-only` im SessionStart-Hook, `graphify update .` arbeitet AST-only). Keiner der rund 35.700 Knoten stammt aus einer `.md`-Datei. Die Regel in `CLAUDE.md` und der SessionStart-Hinweis „Zur Navigation graphify query verwenden.“ nennen trotzdem keine Ausnahme (Issue #738).

## What Changes

- `CLAUDE.md`, Abschnitt „graphify“: direkt nach der Regel „query zuerst“ eine neue Zeile. Reine Markdown-Fragen (Skills und Regeln unter `.agents/`, Specs unter `openspec/`, READMEs, Runbooks) gehen direkt per `git grep`; gemischte Fragen mit Code beginnen weiter mit `graphify query`. Die bestehende Regel bleibt im Wortlaut unverändert.
- `.agents/hooks/graphify_session_start.py`, Funktion `report`: Die Erfolgsmeldung lautet „Zur Code-Navigation graphify query verwenden; Markdown wie Skills, Regeln und Specs enthält der Graph nicht, dort direkt git grep.“ Die Warnmeldung bleibt unverändert.
- `tests/skills/test_graphify_session_start.py`: Test für den neuen Hinweistext.

Non-Goals: Markdown nicht in den Graph aufnehmen (semantische Extraktion mit LLM-Kosten), keine Änderung am externen PreToolUse-Hinweis von graphify, keine Änderung an der Upstream-Datei `.agents/skills/graphify/SKILL.md`, keine Regel dazu, ob `graphify claude install` den Abschnitt überschreiben darf.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Navigation, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Graph-Navigation nur für Code“.

## Impact

Betroffen sind `CLAUDE.md`, der SessionStart-Hook und sein Test. App, Backend, Datenverarbeitung, Privacy-Artefakte und Oberfläche bleiben unverändert.
