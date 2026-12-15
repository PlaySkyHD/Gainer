## ADDED Requirements

### Requirement: Shell-Skripte wechseln Verzeichnisse ohne CDPATH
`.agents/instructions/shell.instructions.md` SHALL verlangen, jedes `cd` mit möglicherweise relativem Ziel als `CDPATH='' cd -- …` zu schreiben. `scripts/lint.sh` SHALL mit Exit 1 enden, wenn eine geprüfte Shell-Datei eine Befehlsersetzung `$(cd ` ohne vorangestelltes `CDPATH=''` enthält.

#### Scenario: Befehlsersetzung ohne CDPATH
- **GIVEN** eine neue Shell-Datei mit `x="$(cd foo && pwd)"`
- **WHEN** `scripts/lint.sh` läuft
- **THEN** nennt die Ausgabe Datei und Zeile, `Failed:` enthält `cd-cdpath` und der Exit-Code ist 1

#### Scenario: Befehlsersetzung mit CDPATH
- **GIVEN** eine neue Shell-Datei mit `x="$(CDPATH='' cd -- foo && pwd)"`
- **WHEN** `scripts/lint.sh` läuft
- **THEN** besteht der Check `cd-cdpath`

#### Scenario: Relativer Aufruf mit CDPATH
- **GIVEN** `CDPATH` zeigt auf ein Verzeichnis mit eigenem `scripts/`-Unterordner
- **WHEN** ein Skript wie `scripts/check_tla.sh` relativ aus der Repository-Wurzel aufgerufen wird
- **THEN** ermittelt es die eigene Repository-Wurzel und gibt beim Wechsel nichts auf stdout aus
