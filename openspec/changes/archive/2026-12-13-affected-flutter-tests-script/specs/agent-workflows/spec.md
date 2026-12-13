## ADDED Requirements

### Requirement: Betroffene Flutter-Tests per Skript
`scripts/affected_flutter_tests.py` SHALL aus dem Diff gegen die Basis (Standard `origin/main`) die betroffenen Testdateien und -ordner unter `apps/mobile/test` und als letzte Zeile einen fertigen Testbefehl `TZ=Europe/Berlin flutter test --reporter failures-only <pfade>` ausgeben. Betroffen sind Tests, die eine geänderte Datei oder einen direkten Nutzer davon importieren, und geänderte Tests. Die Mobile-Instructions SHALL für die Auswahl auf das Skript verweisen.

#### Scenario: Nutzer in fremdem Ordner
- **GIVEN** eine geänderte Datei unter `lib/ui/features/nutrition`, die ein Test unter `test/ui/nutrition` importiert
- **WHEN** der Agent `python3 scripts/affected_flutter_tests.py` ausführt
- **THEN** nennt die Ausgabe `test/ui/nutrition`, und der Testbefehl in der letzten Zeile enthält diesen Ordner

#### Scenario: Keine Dart-Änderung
- **GIVEN** der Diff gegen die Basis ändert keine Dart-Datei unter `apps/mobile/lib` oder `apps/mobile/test`
- **WHEN** der Agent das Skript ausführt
- **THEN** meldet es „keine Dart-Tests betroffen“ und endet mit Exit 0

#### Scenario: Unbekannte Basis
- **GIVEN** ein Basis-Ref, der sich nicht zu einem Commit auflösen lässt
- **WHEN** der Agent das Skript mit `--base <ref>` ausführt
- **THEN** endet es mit Exit 2 und einer Fehlermeldung, ohne einen Testbefehl auszugeben
