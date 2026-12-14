# Proposal

## Why

Im PR #1033 endete der Job „iOS Simulator XCTest“ mit `The job has exceeded the maximum execution time of 12m0s`, obwohl jeder Schritt bis einschließlich „Run complete native XCTest suite“ erfolgreich war. Erst „Complete job“ (Aufräumen verwaister Simulator-Prozesse) überschritt das Job-Budget. pr-delivery Schritt 5 nennt nur Meldungen aus den Schritten „Boot iOS 17+ Simulator“ und „Verify the iOS Simulator is ready“; die Diagnose lief von Hand, ein Rerun war grün (Issue #1036).

## What Changes

- `pr-delivery/SKILL.md` Schritt 5 nennt `The job has exceeded the maximum execution time` im Job „iOS Simulator XCTest“ als Infrastruktur, wenn jeder Schritt bis einschließlich „Run complete native XCTest suite“ erfolgreich war, samt Abfrage der Schrittergebnisse über die Job-API.
- Die folgende Diff-Bedingung (`scripts/Verify-Mobile.ps1`, `.github/workflows/mobile.yml`) und „Höchstens ein Rerun je Fehler“ gelten ausdrücklich für alle Simulator-Muster, auch das neue.

Non-Goals: Kein Schritt `xcrun simctl shutdown all` in `mobile.yml` (unbelegte Hypothese), keine Änderung am Job-Budget von 12 min oder an `test_ci_budget.py`, keine Änderung an `merge-gate.md` (verweist bereits allgemein auf die Simulator-Meldungen aus Schritt 5). Keine Breaking Changes, keine Security-Auswirkungen, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agent-Entwicklungsumgebung, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Job-Timeout nach grünen Simulator-Schritten in pr-delivery“ (ADDED), weil die bestehenden Simulator-Anforderungen mit dem neuen Muster über 500 Zeichen wüchsen.

## Impact

- `.agents/skills/pr-delivery/SKILL.md` (Schritt 5)
