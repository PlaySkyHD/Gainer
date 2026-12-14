# Proposal

## Why

Der Job „iOS Simulator XCTest“ scheiterte am 2026-12-10 an sieben PRs vor den XCTests mit `The action 'Boot iOS 17+ Simulator' has timed out`, einmal zusätzlich mit `Could not obtain simulator inventory` im Schritt „Verify the iOS Simulator is ready“ (#859). Beide Meldungen fehlen in pr-delivery Schritt 5. Jeder Fall brauchte eine Diagnose von Hand, obwohl ein Rerun jedes Mal grün war. Ursache des Abbruchs: Die Schrittgrenze von 5 Minuten lässt nur 30 s über dem internen Boot-Budget von 270 s in `scripts/Verify-Mobile.ps1`; das Prozessende kommt auf dem ausgelasteten 3-Kern-Runner später.

## What Changes

- `.github/workflows/mobile.yml`, Schritt „Boot iOS 17+ Simulator“: `timeout-minutes: 5` → `6`, Kommentar zum Puffer von 90 s. Das interne Budget von 270 s bleibt.
- `.agents/skills/pr-delivery/SKILL.md` Schritt 5: vier Simulator-Muster als Infrastruktur, je mit Schritt. Rerun-Regel unverändert.
- Spec `agent-workflows`: zwei neue Anforderungen für die zusätzlichen Muster und den Puffer der Schrittgrenze. Die bestehende Anforderung „Simulator-Infrastrukturfehler in pr-delivery“ bleibt unverändert, weil ein erweiterter Text 500 Zeichen überschritte.

Non-Goals: keine Änderung an `scripts/Verify-Mobile.ps1` (Budget, Ausgabe-Puffer, Managed-Command-Timeouts), am Job-Budget von 12 Minuten, am Runner und kein Muster für den Job-Timeout („exceeded the maximum execution time“), das nicht beobachtet ist.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderungen zu weiteren Simulator-Infrastrukturmustern und zum Puffer der Boot-Schrittgrenze.

## Impact

- Betroffen: `.github/workflows/mobile.yml` (nur Schrittgrenze und Kommentar), `.agents/skills/pr-delivery/SKILL.md`, `openspec/specs/agent-workflows/spec.md`.
- Keine APIs, Datenmodelle oder Backend-Komponenten. Agent-Betrieb, keine Phase der Produkt-Journey.
- Geprüft und unverändert: `.agents/skills/pr-delivery/references/merge-gate.md` (verweist nur auf Schritt 5), `scripts/Verify-Mobile.ps1`, `tests/skills/test_ci_budget.py`.
