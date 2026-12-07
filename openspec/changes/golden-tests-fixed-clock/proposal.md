# Proposal

## Why

In PR #731 scheiterte der CI-Job „App analysis“ ab dem 07.12.2026 an `test/ui/body/health_review_screen_test.dart`, ohne dass der Diff den Bildschirm berührte: Der Golden-Test übergab keine Uhr, die relative Datumsbeschriftung („27. Nov.“ → „1. Dez.“) änderte täglich ihre Länge, und beide Goldens wichen um 0,09 % ab. Der Test ist in `36038f74` behoben, aber `.agents/instructions/mobile.instructions.md` verlangt für Golden-Tests bisher keine feste Uhr, sodass neue Goldens denselben Fehler wiederholen können.

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: direkt nach dem Plattform-Punkt („Goldens passen zu x86-64-Linux …“) eine Regel ergänzen, dass Golden-Tests nie mit der echten Uhr rendern. Jeder Baustein mit Uhr-Parameter (`clock`, `now`, `today`) bekommt denselben festen Zeitpunkt, mittags; Beispiel `_goldenNow` in `test/ui/body/health_review_screen_test.dart`.

Non-Goals: kein Abgleich der übrigen Golden-Tests, keine Änderung an Golden-Tests oder Referenz-PNGs, keine Änderung an `apps/mobile/README.md` („Golden tests“), keine Lint- oder Testprüfung auf fehlende Uhren.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung, dass die Mobile-Instructions für Golden-Tests einen festen Zeitpunkt an allen Uhr-Parametern verlangen.

## Impact

Betroffen ist nur `.agents/instructions/mobile.instructions.md`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
