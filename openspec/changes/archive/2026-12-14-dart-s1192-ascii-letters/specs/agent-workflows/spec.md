## ADDED Requirements

### Requirement: Dart-S1192-Ausnahme in der Mobile-Instruction
Der S1192-Teil zu `Verify-Mobile.ps1 -Phase FlutterChecks` in `.agents/instructions/mobile.instructions.md` SHALL die Ausnahmen von `duplicate_literal` so nennen, wie `tools/dart-complexity/lints.dart` sie anwendet: Literale nur aus ASCII-Buchstaben, Ziffern, `_` und `-` sowie Literale unter 5 Zeichen.

#### Scenario: Deutscher UI-Text dreimal in einer Datei
- **GIVEN** eine Datei unter `apps/mobile/lib` enthält das Literal `'Übungen'` dreimal
- **WHEN** ein Agent die Instruction `mobile` liest und `dart tools/dart-complexity/lints.dart apps/mobile` ausführt
- **THEN** nimmt die Instruction das Literal nicht aus, weil `Ü` kein ASCII-Buchstabe ist, und der Check meldet es als `duplicate_literal`
