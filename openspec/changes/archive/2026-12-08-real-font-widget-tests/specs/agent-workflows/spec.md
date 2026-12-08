## ADDED Requirements

### Requirement: Breitenabhängige Layouts mit echter Schrift testen

`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ festhalten, dass Widget-Tests mit der Testschrift messen. Hängt ein Layout von gemessener Textbreite ab, SHALL ein Test beide Pfade mit echter Schrift prüfen: `loadGainerFonts()` aus `test/ui/core/real_fonts.dart` in `setUpAll`, kein eigener `FontLoader`, und Tests mit Testschrift in einer anderen Datei.

#### Scenario: Regel zur Testschrift im Abschnitt „Prüfen“
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n loadGainerFonts -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer, und er liegt im Abschnitt „Prüfen“ mit der Testschrift-Falle, `setUpAll` und dem Verbot eines eigenen `FontLoader`

#### Scenario: Week-Review-Tests ohne eigenen FontLoader
- **GIVEN** die Widget-Tests unter `apps/mobile/test/ui/week_review`
- **WHEN** `git grep -n FontLoader -- apps/mobile/test/ui/week_review` läuft
- **THEN** gibt es keinen Treffer, und der Test „390-pt-Telefon mit Geist“ lädt die Schrift über `setUpAll(loadGainerFonts)` in einer eigenen Datei
