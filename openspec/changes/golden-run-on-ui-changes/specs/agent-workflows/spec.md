## MODIFIED Requirements

### Requirement: Referenzplattform der Mobile-Goldens
Tag `golden` in `apps/mobile/dart_test.yaml`, `.agents/instructions/mobile.instructions.md` („Prüfen“) und `apps/mobile/README.md` („Golden tests“) SHALL gleichlautend x86-64-Linux als Referenz nennen, für macOS/ARM-Linux `--exclude-tags golden` vorgeben, `--update-goldens` nur auf x86-64-Linux erlauben, vor `goldens.yml` je neuer oder geänderter Golden-Testdatei `flutter test --tags golden <datei>` verlangen und bei Änderungen unter `apps/mobile/lib/ui/` alle Goldens vor dem PR prüfen.

#### Scenario: Lokaler Test auf ARM-Linux
- **GIVEN** ein Agent testet `apps/mobile/test/ui/nutrition` auf einem aarch64-Linux-Rechner
- **WHEN** er der Regel folgt und `flutter test --exclude-tags golden test/ui/nutrition` ausführt
- **THEN** scheitert kein Golden an Plattformabweichungen, und die Goldens bleiben der CI überlassen.

#### Scenario: Goldens auf anderer Plattform neu erzeugen
- **GIVEN** ein Agent ändert auf macOS oder ARM-Linux bewusst eine Darstellung mit Golden-Test
- **WHEN** er die Regel liest
- **THEN** erzeugt er die Referenz-PNGs dort nicht neu, sondern überlässt das x86-64-Linux.

#### Scenario: Laufzeitfehler im lokalen Smoke-Lauf
- **GIVEN** ein Agent auf aarch64-Linux hat einen neuen Golden-Test geschrieben, dessen Finder `Bad state: No element` wirft
- **WHEN** er vor `gh workflow run goldens.yml` `flutter test --tags golden <datei>` ausführt und den gesamten Output liest
- **THEN** behebt er den Laufzeitfehler vor dem Push, statt ihn als Pixelabweichung abzutun.

#### Scenario: Nur Bildabweichung im lokalen Smoke-Lauf
- **GIVEN** der lokale Smoke-Lauf auf macOS oder ARM-Linux scheitert nur am Bildvergleich oder an der noch fehlenden neuen Referenz-PNG
- **WHEN** der Agent den Output geprüft hat
- **THEN** startet er `goldens.yml` beziehungsweise überlässt den Vergleich der CI auf x86-64-Linux und schreibt lokal keine Referenz.

#### Scenario: Geänderter Screen mit bestehendem Golden
- **GIVEN** ein Agent auf aarch64-Linux ändert einen Screen unter `apps/mobile/lib/ui/`, dessen Golden in einem anderen Testordner liegt
- **WHEN** er der Regel folgt
- **THEN** startet er `goldens.yml` vor dem Erstellen des PR, und das Artefakt `goldens` enthält das geänderte Golden; eine unerwartete PNG darin behebt er als Regression im Code, statt sie zu committen.
