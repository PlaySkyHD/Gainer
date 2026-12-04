## Why

Neue oder bewusst geänderte Goldens lassen sich bisher nur lokal auf x86-64-Linux erzeugen. In #596 lief die Umsetzung auf aarch64-Linux; das geplante Golden entfiel. `sonar-app.yml` und der Job `linux-tests` in `mobile.yml` vergleichen Goldens nur und laden keine PNGs hoch (Issue #598).

## What Changes

- Neuer Comparator `ChangedOnlyGoldenComparator` (Unterklasse von `LocalFileComparator`) in `apps/mobile/test/`, aktiviert über eine neue `apps/mobile/test/flutter_test_config.dart`. Sein `update` schreibt nur, wenn die Referenz fehlt oder der Vergleich scheitern würde; `compare` bleibt unverändert.
- `_TolerantComparator` in `test/ui/training/muscle_map_golden_test.dart` erbt von dieser Klasse und nutzt dieselbe Toleranz (0,01 %) für Vergleich und Schreibentscheidung.
- Neues Skript `scripts/stage_changed_goldens.py`: kopiert neue und geänderte PNGs unter `apps/mobile/test/**/goldens/` mit Pfad relativ zu `apps/mobile/` in ein Zielverzeichnis.
- Neuer Workflow `.github/workflows/goldens.yml`: nur `workflow_dispatch` ohne Inputs, `contents: read`, keine Secrets; lädt die PNGs als Artefakt `goldens` hoch, ohne Treffer nur eine Notiz.
- Abholweg gleichlautend in `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md` und `apps/mobile/dart_test.yaml`.
- Non-Goals: kein PR-Trigger, kein Commit durch den Workflow, kein Aufräumen verwaister PNGs, kein Nachholen des Goldens aus #596, keine Änderung an `sonar-app.yml`, `mobile.yml` oder `sonar-backend.yml`.
- Security: Workflow nur lesend (`contents: read`), ohne Secrets, Checkout des auslösenden Refs ohne variablen `ref:`. Keine Produkt-API, kein Datenmodell, kein Backend betroffen. Keine Breaking Changes. Phase: Entwicklungswerkzeug, nicht Teil einer Nutzer-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Golden-Erzeugung ohne x86-64-Linux“ (Workflow-Vertrag, Comparator, Abholweg). Die Anforderung „Referenzplattform der Mobile-Goldens“ bleibt unverändert gültig.

## Impact

- `apps/mobile/test/` (Comparator, `flutter_test_config.dart`, Test), `apps/mobile/test/ui/training/muscle_map_golden_test.dart`.
- `scripts/stage_changed_goldens.py`, `tests/skills/test_stage_changed_goldens.py`, `tests/skills/test_goldens_workflow.py`, `.coveragerc-skills`.
- `.github/workflows/goldens.yml`.
- Doku: `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md`, `apps/mobile/dart_test.yaml`.
