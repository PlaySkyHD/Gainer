# Proposal

## Why

Im PR #1056 endete der Job „iOS Simulator XCTest“ dreimal mit `The job has exceeded the maximum execution time` (Run 49415117214), ohne Testfehler. In zwei Versuchen meldete die Job-API den Testschritt „Run complete native XCTest suite“ als `cancelled`; einmal war die Suite davor schon vollständig grün (`Test Suite 'All tests' passed`). pr-delivery Schritt 5 behandelt das Job-Limit nur dann als Infrastruktur, wenn der Testschritt `success` ist. Für einen abgebrochenen Testschritt ohne Testfehler und für ein erneutes Scheitern nach dem einen Rerun gibt es keinen festgelegten Weg (#1077).

## What Changes

- `pr-delivery/SKILL.md` Schritt 5: Das Job-Limit gilt auch als Infrastruktur, wenn jeder Schritt vor „Run complete native XCTest suite“ `success` ist und dieser Schritt `success` ist oder `cancelled` ohne Testfehler. Testfehler prüft der Befehl `gh api repos/<repo>/actions/jobs/<job-id>/logs > <log>` (Exit 0, Datei nicht leer) und danach `grep -c -E "Test Case '.*' failed|with [1-9][0-9]* failures?" <log>`; er muss `0` liefern; scheitert der Abruf oder ist das Log leer, gilt das Ergebnis als unbekannt und der Testschritt wird diagnostiziert (Codex-Review Runde 1). XCTest schreibt bei einem Fehler `with 1 failure` (Singular), deshalb `failures?`. Dieselbe Diff-Bedingung und genau ein Rerun wie bisher.
- Schritt 5, Option B aus dem Refinement: Scheitert der Job auch im Rerun nur am Job-Limit ohne Testfehler und ändert der Diff weder native Pfade (`NATIVE` in `scripts/ci_changes.py`) noch `scripts/Verify-Mobile.ps1` oder `.github/workflows/mobile.yml`, darf pr-delivery um Merge-Freigabe bitten, nur mit Beleg eines Versuchs am aktuellen Head mit `Test Suite 'All tests' passed` und 0 Fehlern. In hybrid fragt der Agent den Nutzer, in agentic meldet er einen Blocker mit dieser Frage und dem Beleg. Ohne diesen Beleg bleibt es ein Blocker.
- `pr-delivery/SKILL.md` Schritt 8: Das Merge-Verbot bei roten Belegen nennt diese einzige Ausnahme der Merge-Kriterien.
- `references/merge-gate.md`: Die Rerun-Zeile verweist für diesen Fall auf Schritt 5, ohne die Bedingung zu wiederholen. Die Grün-Pflicht für Checks nennt die Ausnahme: ein roter „iOS Simulator XCTest“ blockiert nicht, wenn der Nutzer nach Schritt 5 den Merge für diesen Head freigegeben hat. Dann gelten auch `mergeable_state=unstable` und die `pr_wait`-Meldung zu diesem Check als erfüllt (Claude-Review Runde 1).

Non-Goals: keine Änderung an `.github/workflows/mobile.yml`, am Job-Limit, an `scripts/ci_changes.py` (dass Änderungen an der CI-Definition auch den iOS-Job starten, ist ein eigenes Thema) oder an den Review-Runden in pr-delivery (#950). Ein unterbrochener Lauf ohne vollständige Suite reicht nie für eine Merge-Freigabe (Option C abgelehnt).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Workflow-Regel, keine Produktjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: MODIFIED „Job-Timeout nach grünen Simulator-Schritten in pr-delivery“ (abgebrochener Testschritt ohne Testfehler); ADDED „Merge-Freigabe nach wiederholtem XCTest-Job-Limit“.

## Impact

Betroffen sind `.agents/skills/pr-delivery/SKILL.md` und `.agents/skills/pr-delivery/references/merge-gate.md`. Code, CI-Workflows und Tests bleiben unverändert.
