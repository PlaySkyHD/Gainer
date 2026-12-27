## ADDED Requirements

### Requirement: Backend baut mit der SDK-Untergrenze
`dotnet build Gainer.slnx` SHALL mit der in `global.json` genannten SDK-Version ebenso fehlerfrei enden wie mit dem SDK der CI. Meldet nur das ältere SDK einen Code-Style-Befund, SHALL die Fundstelle so geändert werden, dass beide SDKs sie annehmen. Dafür SHALL weder die Untergrenze angehoben noch die Regel in `.editorconfig` abgeschwächt oder `EnforceCodeStyleInBuild` abgeschaltet werden. `backend.instructions.md` SHALL diese Regel nennen.

#### Scenario: Build mit der Untergrenze
- **GIVEN** auf einem Rechner ist die in `global.json` genannte Version das neueste 10.0-SDK
- **WHEN** `dotnet build Gainer.slnx` läuft
- **THEN** endet der Build ohne Warnung und Fehler, ohne dass Code-Style-Prüfungen abgeschaltet sind

#### Scenario: Befund nur im älteren SDK
- **GIVEN** das SDK der CI baut fehlerfrei, das ältere SDK meldet IDE0028 für eine Initialisierung mit folgenden `Add`-Aufrufen
- **WHEN** der Agent den Befund nach `backend.instructions.md` behebt
- **THEN** steht dort ein Sammlungsinitialisierer, beide SDKs bauen fehlerfrei, und `global.json` und `.editorconfig` sind unverändert
