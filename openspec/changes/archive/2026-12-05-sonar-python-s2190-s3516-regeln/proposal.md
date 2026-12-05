## Why

Zwei Deliveries fanden Python-Sonar-Befunde erst im Gate nach lokal grünen Prüfungen und Review: `python:S2190` in `scripts/pr_wait.py` (PR #684, Rekursion in einer Comprehension über Kinderblöcke, Fix per Arbeitsliste) und `python:S3516` in `.agents/hooks/stale_checkout_notice.py` (PR #686, `main` mit zwei `return 0`, Fix per `main` ohne Wert-Rückgabe). Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` nennt beide Regeln nicht (Issue #685).

## What Changes

- `.agents/instructions/agent-config.instructions.md`: in der Sonar-Liste direkt nach `python:S8786`/`python:S6019` zwei Punkte ergänzen:
  - `python:S2190`: Rekursion braucht einen erkennbaren Abbruch; bei Baum-Durchläufen mit rekursiven Comprehensions eine iterative Arbeitsliste bevorzugen. Vorbild `nested_blocks` in `scripts/pr_wait.py`.
  - `python:S3516`: mehrere `return` mit demselben Wert vermeiden; reine SessionStart-Hooks mit Exit 0 schreiben `main` ohne Wert-Rückgabe und rufen nur `main()` auf, Exit 0 per Subprozess prüfen. Vorbild `main` in `.agents/hooks/stale_checkout_notice.py`. Benötigte Rückgabewerte und unterschiedliche CLI-Exitcodes bleiben erhalten.
- Non-Goals: keine Änderung an Skriptlogik, Hooks oder Tests; kein lokaler Scanner, keine Sonar-Suppression, kein allgemeines `sys.exit`-Verbot. Keine Breaking Changes.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Python-Sonar-Regeln für Agent-Skripte“ nennt zusätzlich S2190 und S3516 mit Abhilfe und Grenzen.

## Impact

- `.agents/instructions/agent-config.instructions.md` (Sonar-Liste).
- Spec `openspec/specs/agent-workflows/spec.md` (MODIFIED „Python-Sonar-Regeln für Agent-Skripte“; „Sonar-Regel S8707 für Dateipfade in Agent-Skripten“ bleibt unverändert).
