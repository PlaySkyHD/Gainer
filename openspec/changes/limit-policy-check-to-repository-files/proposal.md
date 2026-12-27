# Proposal

## Why

`scripts/Test-ReleaseSafety.ps1 -CheckRepositoryPolicy` durchsucht auch von Git ignorierte Verzeichnisse. Liegt ein graphify-Graph unter `graphify-out/`, scheitern die Prüfung und `scripts/verify.ps1` lokal, obwohl das Repository keinen Verstoß enthält (#1288).

## What Changes

- Die Prüfungen auf verbotene Abhängigkeiten und nicht freigegebene Medien bewerten nur getrackte und neue, nicht ignorierte Dateien.
- Lässt sich die Dateiliste nicht über Git lesen, scheitert die Prüfung.
- Die festen Ausschlusslisten (`node_modules`, `bin`, `obj`, `out`, `artifacts`, `.git`) entfallen; getrackte Dateien in solchen Ordnern werden geprüft.

Non-Goals: Änderungen am Suchmuster, an der Prüfung der Log-Aufrufe, an der Prüfung mit `-ArtifactPaths`, an der Ausgabe mehrerer Verstöße oder an graphify. Keine Breaking Changes. Security: Jede Datei, die ins Repository gelangen kann, bleibt geprüft; keine Nutzerdaten betroffen. APIs, Datenmodelle und Backend-Komponenten sind nicht betroffen. Zuordnung: Betrieb, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung, welche Dateien die Repository-Richtlinie prüft.

## Impact

- `scripts/Test-ReleaseSafety.ps1`; Aufrufer `scripts/verify.ps1` und `.github/workflows/ci.yml` bleiben unverändert.
- `tests/skills/test_release_safety.py` (neu)
