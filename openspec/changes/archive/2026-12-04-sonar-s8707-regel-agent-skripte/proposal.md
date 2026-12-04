## Why

Sonar (`playskyhd_gainer_backend`) meldete in PR #607 zweimal `pythonsecurity:S8707` („Path Traversal via faulty LLM-supplied CLI arguments“) in `.agents/skills/refinement/scripts/publish_issue_body.py`, weil `--body-file` und `--base-body-file` ungeprüft geöffnet wurden. Lokal meldet nichts davon; die Behebung kostete einen weiteren CI-Zyklus und eine Review-Runde. Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` nennt die verwandte Regel S8705 (argv), aber nicht S8707 (Issue #612).

## What Changes

- `.agents/instructions/agent-config.instructions.md`: in der Sonar-Liste direkt nach `pythonsecurity:S8705` eine Zeile `pythonsecurity:S8707` ergänzen: Dateipfade aus CLI-Argumenten nicht ungeprüft öffnen, per `os.path.realpath` auflösen und nur unterhalb erlaubter Verzeichnisse lesen; Vorbild `safe_path` in `.agents/skills/refinement/scripts/publish_issue_body.py`.
- Beleg: SonarCloud-Befunde von PR #607 (nach Fix `d5540bd4` als FIXED geschlossen).
- Non-Goals: keine Änderung an Skripten, Checks oder CI; keine lokale Sonar-Analyse. Keine Breaking Changes.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass die Sonar-Liste der Agent-Konfiguration S8707 mit Abhilfe nennt.

## Impact

- `.agents/instructions/agent-config.instructions.md` (Sonar-Liste).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED-Anforderung, die bestehende Anforderung „Python-Sonar-Regeln für Agent-Skripte“ bleibt unverändert).
