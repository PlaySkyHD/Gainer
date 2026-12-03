# Proposal

## Why

Auf aarch64-Linux scheiterten in Issue #545 (PR #579) sechs Goldens in `test/ui/nutrition` mit 0,28 % Pixeldiff, obwohl der Diff keine Darstellung änderte; die CI (`ubuntu-latest`, x86-64) war grün. Dass die Referenz-PNGs zu x86-64-Linux passen und andere Plattformen leicht abweichen, steht in keiner Regel (Issue #581).

## What Changes

- `apps/mobile/dart_test.yaml`: Die Beschreibung des Tags `golden` nennt x86-64-Linux (`ubuntu-latest`) als Referenzplattform und `--exclude-tags golden` für macOS und ARM-Linux.
- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: dieselbe Aussage als Regel nach dem Punkt „Lokal nur die betroffenen Ordner testen …“.
- `apps/mobile/README.md`, Abschnitt „Golden tests“: „Linux“ zu x86-64-Linux präzisieren und ARM-Linux neben macOS nennen, damit es der Regel nicht widerspricht.
- Alle drei Stellen: `--update-goldens` nur auf x86-64-Linux.

Non-Goals: Goldens plattformunabhängig machen, Toleranzen einführen oder Referenzbilder neu erzeugen. Keine Security-Auswirkung, kein Breaking Change, keine API, kein Datenmodell, kein Backend. Agent-Regel außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Referenzplattform der Mobile-Goldens und zum lokalen Ausschluss auf anderen Plattformen.

## Impact

`apps/mobile/dart_test.yaml` (nur Tag-Beschreibung, kein Verhalten), `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md`. CI unverändert.
