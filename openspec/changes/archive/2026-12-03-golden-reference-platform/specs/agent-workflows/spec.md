## ADDED Requirements

### Requirement: Referenzplattform der Mobile-Goldens
`apps/mobile/dart_test.yaml` (Tag `golden`), `.agents/instructions/mobile.instructions.md` (Abschnitt „Prüfen“) und `apps/mobile/README.md` (Abschnitt „Golden tests“) SHALL gleichlautend x86-64-Linux (`ubuntu-latest`) als Referenzplattform der Goldens nennen, für macOS und ARM-Linux lokal `flutter test --exclude-tags golden <ordner>` vorgeben und `--update-goldens` nur auf x86-64-Linux erlauben; die Goldens prüft die CI.

#### Scenario: Lokaler Test auf ARM-Linux
- **GIVEN** ein Agent testet `apps/mobile/test/ui/nutrition` auf einem aarch64-Linux-Rechner
- **WHEN** er der Regel folgt und `flutter test --exclude-tags golden test/ui/nutrition` ausführt
- **THEN** scheitert kein Golden an Plattformabweichungen, und die Goldens bleiben der CI überlassen.

#### Scenario: Goldens auf anderer Plattform neu erzeugen
- **GIVEN** ein Agent ändert auf macOS oder ARM-Linux bewusst eine Darstellung mit Golden-Test
- **WHEN** er die Regel liest
- **THEN** erzeugt er die Referenz-PNGs dort nicht neu, sondern überlässt das x86-64-Linux.
