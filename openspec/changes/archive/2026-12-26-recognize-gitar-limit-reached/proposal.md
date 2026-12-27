# Proposal

## Why

Ist das Monatslimit eines Autors erreicht, schreibt Gitar statt eines Reviews nur „Monthly PR review limit reached for this author, resets January 1. …“ (PR #1242). `scripts/pr_wait.py` kennt den Text nicht, meldet `action needed` und beendet das Warten, während die CI noch läuft (Issue #1247). Bis zum Monatswechsel trifft das jeden neuen PR desselben Autors.

## What Changes

- `NO_REVIEW_NOTICES` in `scripts/pr_wait.py` erhält einen dritten Eintrag mit dem Grund `monthly review limit reached, no review`. Nur das Datum darf abweichen.
- Der Hinweis zählt nicht als Review. Zusätzlicher Text, andere Adresse, anderer Text statt Datum, offener Befund daneben, anderer Autor und Inline-Kommentar bleiben Handlung.

Non-Goals: Freigabeformeln (#1240), Tags in Inline-Code (#1243), die ältere Vorwarnung ohne „Contact sales“. Keine Security-Auswirkungen: Nur Top-Level-Kommentare von `gitar-bot[bot]` können Info werden, ihr Text bleibt Daten. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Gitar-Nutzungshinweise ohne Review sind Info“ nennt auch das erreichte Monatslimit und erhält ein Szenario.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`, eine Fixture unter `tests/skills/fixtures/gitar/`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
