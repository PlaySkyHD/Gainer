# Spec Delta

## MODIFIED Requirements

### Requirement: Betroffene Flutter-Tests per Skript
`scripts/affected_flutter_tests.py` SHALL aus dem Diff gegen die Basis (Standard `origin/main`) die betroffenen Testdateien und -ordner unter `apps/mobile/test` und ohne `--shards` als letzte Zeile den Testbefehl `TZ=Europe/Berlin flutter test --reporter failures-only <pfade>` ausgeben. Betroffen sind geänderte Tests und solche, die eine geänderte Datei oder einen direkten Nutzer davon importieren. Die Mobile-Instructions SHALL für die Auswahl auf das Skript verweisen.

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

## ADDED Requirements

### Requirement: Lange Auswahl von Flutter-Tests aufteilen
`scripts/affected_flutter_tests.py` SHALL bei mehr als 100 gewählten Testdateien auf den langen Lauf und `--shards <n>` hinweisen. Mit `--shards <n>` SHALL es höchstens so viele Teile bilden, wie es Dateien gibt, und ab zwei Teilen als letzte Zeilen je Teil einen Testbefehl mit eigener Dateiliste und eigenem JSON-Bericht ausgeben. Die Mobile-Instructions SHALL verlangen, die Teile nacheinander zu starten und nach einem Abbruch nur Teile ohne erfolgreiches `done` im Bericht zu wiederholen.

#### Scenario: Auswahl über 100 Dateien
- **GIVEN** die gewählten Pfade enthalten zusammen 101 Testdateien, ohne `test/ui/training` als Ordner
- **WHEN** der Agent das Skript ohne `--shards` ausführt
- **THEN** steht vor dem Testbefehl der Hinweis, im Hintergrund zu starten oder mit `--shards 2` aufzuteilen

#### Scenario: Aufteilung in zwei Teile
- **GIVEN** eine Auswahl mit mindestens zwei Testdateien
- **WHEN** der Agent das Skript mit `--shards 2` ausführt
- **THEN** sind die letzten zwei Zeilen Testbefehle, deren Dateilisten zusammen jede gewählte Testdatei genau einmal enthalten und die je einen eigenen JSON-Bericht schreiben

#### Scenario: Teil nach Abbruch
- **GIVEN** von zwei Teilen endet ein Bericht mit `"type":"done"` und `"success":true`, der andere Lauf wurde am Zeitlimit gestoppt
- **WHEN** der Agent nach den Mobile-Instructions weitermacht
- **THEN** wiederholt er nur den Befehl des gestoppten Teils
