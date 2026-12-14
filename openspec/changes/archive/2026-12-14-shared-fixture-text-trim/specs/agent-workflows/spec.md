## ADDED Requirements

### Requirement: Gemeinsame Fixtures prüfen Trim von Texteingaben
`.agents/instructions/backend.instructions.md` SHALL direkt nach der Fixture-Regel für Kennzahlen verlangen: Prüfen App und Server dieselbe Texteingabe (Pflicht oder Länge nach Trim), trimmen beide dieselben Zeichen. Sie SHALL U+FEFF als Unterschied von Dart `String.trim` und .NET `string.Trim()` nennen, `CardioTemplateRules.Trim` als Vorbild für den Server und in der Fixture einen Namen nur aus U+FEFF, U+00A0 und U+2028 sowie einen Längenfall genau an der Grenze nach diesem Trim.

#### Scenario: Pflicht- und Längenregel für einen Namen
- **GIVEN** ein Agent legt eine Pflicht- oder Längenregel für einen Namen an, den App und Server prüfen
- **WHEN** er die Backend-Instruction liest
- **THEN** trimmt der Server wie `CardioTemplateRules.Trim`, und die Fixture enthält den Fall nur aus U+FEFF, U+00A0 und U+2028 sowie einen Längenfall genau an der Grenze nach diesem Trim

#### Scenario: Zitiertes Vorbild existiert
- **GIVEN** die Instruction nennt `CardioTemplateRules.Trim` und `contracts/fixtures/cardio-templates.json` als Vorbild
- **WHEN** ein Agent `git grep -n 'CardioTemplateRules' -- src/Gainer.Core/Training/CardioTemplates.cs` und `git grep -n 'Sonderleerzeichen' -- contracts/fixtures/cardio-templates.json` ausführt
- **THEN** treffen beide, einschließlich der Fälle „Name nur aus Sonderleerzeichen (BOM, geschütztes Leerzeichen, Zeilentrenner)“ und „Name 100 Zeichen nach Trim von BOM und Sonderleerzeichen“
