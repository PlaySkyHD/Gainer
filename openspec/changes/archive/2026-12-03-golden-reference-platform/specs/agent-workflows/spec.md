## ADDED Requirements

### Requirement: Referenzplattform der Mobile-Goldens
`apps/mobile/dart_test.yaml` (Tag `golden`) und `.agents/instructions/mobile.instructions.md` (Abschnitt „Prüfen“) SHALL gleichlautend x86-64-Linux (`ubuntu-latest`) als Referenzplattform der Goldens nennen und für macOS und ARM-Linux lokal `flutter test --exclude-tags golden <ordner>` vorgeben; die Goldens prüft die CI.

#### Scenario: Lokaler Test auf ARM-Linux
- **GIVEN** ein Agent testet `apps/mobile/test/ui/nutrition` auf einem aarch64-Linux-Rechner
- **WHEN** er der Regel folgt und `flutter test --exclude-tags golden test/ui/nutrition` ausführt
- **THEN** scheitert kein Golden an Plattformabweichungen, und die Goldens bleiben der CI überlassen.
