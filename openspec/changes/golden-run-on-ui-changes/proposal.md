# Proposal

## Why

Ändert ein Diff einen Screen oder Baustein, den ein **bestehendes** Golden zeigt, fällt die Abweichung erst im roten CI-Lauf auf; danach folgen `goldens.yml`, Download, Commit und ein weiterer CI-Durchlauf (PR #808, PR #906). Die Golden-Regel in `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md` („Golden tests“) und `apps/mobile/dart_test.yaml` verlangt den lokalen Golden-Lauf und `goldens.yml` nur für neue oder geänderte Golden-Testdateien. Die Auswahl „betroffene Ordner“ findet Goldens fremder Ordner nicht zuverlässig: In #906 lag das Golden unter `test/ui/profile`, der geänderte private Screen `_MoreScreen` unter `lib/ui/core/shell` und war nur über Tab-Navigation erreichbar (#811).

## What Changes

- Die drei Regelstellen ergänzen knapp und gleichlautend: Ändert der Diff Dateien unter `apps/mobile/lib/ui/`, werden vor dem PR alle bestehenden Goldens geprüft.
  - Auf x86-64-Linux: aus `apps/mobile` `flutter test --tags golden` (ganzes Tag).
  - Ohne x86-64-Linux: Branch pushen, vor dem Erstellen des PR `goldens.yml` laufen lassen; jede PNG im Artefakt `goldens` prüfen: erwartete Änderung übernehmen, unerwartete als Regression im Code beheben und nicht committen. Kein Artefakt („Keine neuen oder geänderten Goldens“) heißt: bestehende Goldens unverändert.
  - `ci.yml` läuft nur auf `pull_request` und `push` nach `main`; ein gepushter Branch ohne PR löst keinen roten CI-Lauf aus.
- Spec `agent-workflows`, Anforderung „Referenzplattform der Mobile-Goldens“: Text um den Lauf aller Goldens ergänzt (kompakter formuliert, damit er unter 500 Zeichen bleibt), neues Szenario „Geänderter Screen mit bestehendem Golden“; bestehende Szenarien unverändert.

Non-Goals: keine Änderung an `goldens.yml`, `ci.yml` oder am Comparator; kein Skript zur Testauswahl (#916); keine Auslöser außerhalb von `apps/mobile/lib/ui/` (bleiben durch die CI abgedeckt); kein `grep`-Suchbefehl nach betroffenen Tests (verfehlt private und per Tab erreichte Screens).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle, Backend-Komponenten oder Datenschutzartefakte betroffen; nur Agentenregeln und Doku.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Anforderung „Referenzplattform der Mobile-Goldens“ verlangt zusätzlich den Lauf aller Goldens bei Änderungen unter `apps/mobile/lib/ui/`.

## Impact

`.agents/instructions/mobile.instructions.md` (Golden-Regel im Abschnitt „Prüfen“), `apps/mobile/README.md` („Golden tests“), `apps/mobile/dart_test.yaml` (Beschreibung des Tags `golden`), `openspec/specs/agent-workflows/spec.md`.
