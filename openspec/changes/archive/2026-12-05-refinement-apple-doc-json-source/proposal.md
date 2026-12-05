# Proposal

## Why

Beim Refinement von #628 lieferten gerenderte Seiten unter `developer.apple.com/documentation/appstoreconnectapi/…` beim Abruf nur den Titel. Erst nach drei Fetch-Runden (etwa 15 % des Session-Gewichts) fand ein Agent die JSON-Quelle unter `developer.apple.com/tutorials/data/documentation/…`. `.agents/skills/refinement-readiness.md` nennt den Quellweg nur für GitHub-Doku, obwohl App Store Connect und TestFlight hier wiederkehren (Issue #638).

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt zum Fremdwerkzeug-Verhalten: nach dem GitHub-Satz ein Hinweis, Apple-Entwicklerdoku über `curl -s --max-time 20 https://developer.apple.com/tutorials/data/documentation/<pfad>.json` zu lesen, mit Ort der Unterschemas (`<pfad>/<name>-data.dictionary.json`) sowie der Pflichtfelder und erlaubten Werte (`primaryContentSections[].items[]`, `required`, `attributes[kind=allowedValues]`).
- Neue Anforderung in `agent-workflows` und ein Strukturtest `tests/skills/test_refinement_readiness.py`.
- Non-Goals: keine Änderung an retro, refine-issue oder anderen Skills; kein Hilfsskript.
- Security: keine Auswirkungen; nur öffentliche Doku, keine Secrets. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Lesen der Apple-Entwicklerdoku aus der JSON-Quelle im Refinement.

## Impact

- Betroffen: `.agents/skills/refinement-readiness.md`, `tests/skills/test_refinement_readiness.py`. Keine Produktkomponenten, APIs oder Datenmodelle.
