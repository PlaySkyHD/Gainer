## ADDED Requirements

### Requirement: Sonar S107 in Backend- und Mobile-Instructions nennen
`.agents/instructions/backend.instructions.md` und `.agents/instructions/mobile.instructions.md` SHALL Sonar S107 mit der Grenze von höchstens 7 Parametern für neue oder erweiterte Deklarationen nennen und fachliches Bündeln zusammengehöriger Werte als Abhilfe angeben. Der Backend-Text SHALL die S107-Ausnahmen für MCP und OAuth in `sonar-backend.yml` als maßgeblich nennen; der Mobile-Text SHALL festhalten, dass der lokale S3776-Check keine Parameterzahl prüft.

#### Scenario: Neues optionales achtes Argument
- **GIVEN** ein Agent will eine Backend-Fabrik oder eine Dart-Funktion mit bereits 7 Parametern um ein weiteres optionales Argument erweitern
- **WHEN** er die Backend- bzw. Mobile-Instruction liest
- **THEN** nennt sie S107 mit Grenze 7, zählt explizite private Record-Konstruktoren bzw. benannte und optionale Dart-Argumente mit und empfiehlt fachliches Bündeln (Backend auch eine `With…`-Methode) statt des achten Parameters

#### Scenario: Bestehende MCP-/OAuth-Ausnahme
- **GIVEN** ein Agent ändert ein MCP-Tool unter `src/Gainer.Api/Mcp/**` oder `src/Gainer.Api/Controllers/OAuthController.cs` mit mehr als 7 Parametern
- **WHEN** er die Backend-Instruction liest
- **THEN** verweist sie auf die S107-Ausnahmen in `.github/workflows/sonar-backend.yml` als maßgeblich und verlangt kein Refactoring dieser Signaturen

#### Scenario: Lokaler Dart-Check
- **GIVEN** `python3 scripts/check_dart_cognitive_complexity.py` ist für eine Dart-Änderung grün
- **WHEN** der Agent die Mobile-Instruction liest
- **THEN** stellt sie klar, dass dieser Check nur S3776 prüft und für S107 Sonar verbindlich bleibt
