# Proposal

## Why

pr-delivery nennt als Infrastrukturfehler nur einen erfundenen Wortlaut („Insufficient internal simulator boot phase budget“), der in keiner echten Meldung vorkommt. Die in PR #724 aufgetretene Meldung `Exact simulator is not Booted` aus dem Schritt „Verify the iOS Simulator is ready“ fehlt ganz. Außerdem begrenzt keine Regel die Zahl der Reruns je Infrastrukturfehler (Issue #725).

## What Changes

- `pr-delivery/SKILL.md` Schritt 5 nennt beide Simulator-Meldungen mit echtem Präfix und Schrittnamen: `Insufficient … boot phase budget` („Boot iOS 17+ Simulator“) und `Exact simulator is not Booted` („Verify the iOS Simulator is ready“).
- Schritt 5 erlaubt dann `gh run rerun <id> --failed` ohne Codeänderung, außer der Diff ändert `scripts/Verify-Mobile.ps1` oder `.github/workflows/mobile.yml`, und verweist für die Rerun-Grenze auf `merge-gate.md`.
- `pr-delivery/references/merge-gate.md` legt an genau einer Stelle fest: höchstens ein Rerun je Infrastrukturfehler; scheitert derselbe Schritt erneut, Ursache mit Run-URL und Meldung melden statt weiter neu zu starten.

Non-Goals: Keine Änderung an `scripts/Verify-Mobile.ps1`, `.github/workflows/mobile.yml` (etwa ein automatischer Retry), `release/SKILL.md` oder `deploy/RUNBOOK.md`; keine weiteren, nicht belegten Simulator-Meldungen. Keine Breaking Changes, keine Security-Auswirkungen, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agent-Entwicklungsumgebung, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Simulator-Infrastrukturfehler in pr-delivery“ (ADDED).

## Impact

- `.agents/skills/pr-delivery/SKILL.md` (Schritt 5)
- `.agents/skills/pr-delivery/references/merge-gate.md`
- `release/SKILL.md` verweist bereits auf merge-gate und übernimmt die Rerun-Grenze ohne eigene Änderung.
