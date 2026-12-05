# Proposal

## Why

In #645 / PR #661 scheiterte ein neuer Golden-Test erst im Workflow `goldens.yml` mit `Bad state: No element`: Die Lazy-Liste hatte den Ziel-Link außerhalb des Bildes noch nicht gebaut. Die Mobile-Instructions verlangten `scrollUntilVisible` nur für „Überlauf-Tests“ und auf macOS/ARM-Linux keinen lokalen Lauf neuer Golden-Tests. So fallen reine Laufzeitfehler erst im entfernten Lauf auf (#662).

## What Changes

- Die Lazy-Listenregel in `.agents/instructions/mobile.instructions.md` („Prüfen“) gilt für Prüfen, Tippen und Golden-Aufnahme und erklärt, dass `ensureVisible` allein noch nicht gebaute Zeilen nicht findet. Mehrfach-Scrollable- und Textskalierungsregel bleiben. Der separate Absatz aus #640 zur mittigen Ausrichtung unter der schwebenden Tab-Leiste bleibt unverändert.
- Golden-Absatz der Instructions, `apps/mobile/README.md` („Golden tests“) und Tag-Beschreibung in `apps/mobile/dart_test.yaml` verlangen gleichlautend einen lokalen Smoke-Lauf `flutter test --tags golden <datei>` je neuer oder geänderter Golden-Testdatei vor Push/`goldens.yml`; auf macOS/ARM-Linux sind darin nur plattformbedingte Bildabweichungen oder die fehlende neue Referenz zulässig.

Non-Goals: keine Änderung an `goldens.yml`, Comparator, Toleranzen, PNGs oder Produktcode; kein neuer Plattformvertrag. Keine Security-Auswirkung, kein Breaking Change.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Referenzplattform der Mobile-Goldens“ um den lokalen Smoke-Lauf ergänzt; neue Anforderung zur Lazy-Listenregel.

## Impact

Nur Agent-Regeln und Entwicklerdokumentation: `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md`, `apps/mobile/dart_test.yaml`. Keine APIs, Datenmodelle oder Backend-Komponenten. Agent-Werkzeug, keiner Produktjourney zugeordnet.
