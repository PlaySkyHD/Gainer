# Tasks

## 1. Analyzer-Konfiguration

- [x] 1.1 `.editorconfig`: `dotnet_diagnostic.CA1822.severity = warning` im Sonar-Block unter `[*.cs]`, `dotnet_diagnostic.CA1822.severity = none` im Migrationenabschnitt neben CA1861. Prüfung: `dotnet build Gainer.slnx` grün mit 0 Warnungen.
- [x] 1.2 Negativ-/Positivkontrolle in einer temporären, nicht committeten Probe-Datei in `src/Gainer.Core`: Instanzmethode ohne Instanzzugriff ergibt error CA1822, `static`-Variante baut grün; dieselbe Probe in `tests/Gainer.UnitTests` ergibt ebenfalls error CA1822; eine gleiche Probe unter dem Migrationenpfad baut grün. Probe danach entfernen.

## 2. Regelquellen

- [x] 2.1 `.agents/instructions/backend.instructions.md`: CA1822 in der Roslyn-Aufzählung ergänzen. Prüfung: `python3 scripts/check_skill_layers.py` grün.
- [x] 2.2 OpenAPI-Datei nach dem Build unverändert (`git status` ohne Änderungen außerhalb des Scopes).
