## MODIFIED Requirements

### Requirement: Von Sonar importierte CA-Regeln lokal melden
Das Repository SHALL die Roslyn-Regeln CA1822, CA1859, CA1861 und CA1869 sowie die MSTest-Analyzer-Regeln MSTEST0037, MSTEST0049 und MSTEST0068, die Sonar für `playskyhd_gainer_backend` als Verletzungen importiert, in `.editorconfig` für alle C#-Dateien mit Schweregrad `warning` konfigurieren, damit `dotnet build` mit `TreatWarningsAsErrors` sie vor dem Push meldet. Für generierte EF-Migrationen, die Sonar nicht analysiert, SHALL CA1822 und CA1861 ausgeschaltet bleiben.

#### Scenario: Verletzung in einem Testprojekt
- **GIVEN** eine Testmethode übergibt `new JsonSerializerOptions(JsonSerializerDefaults.Web)` direkt an `JsonSerializer.SerializeToElement`
- **WHEN** der Agent `dotnet build Gainer.slnx` ausführt
- **THEN** bricht der Build mit CA1869 ab, bevor Sonar die Verletzung meldet.

#### Scenario: MSTest-Assertion in einem Integrationstest
- **GIVEN** ein neuer Test prüft `Assert.AreEqual(1, values.Count(value => value == 1))`
- **WHEN** der Agent `dotnet build Gainer.slnx` ausführt
- **THEN** bricht der Build mit MSTEST0037 ab, bevor Sonar die Verletzung meldet.

#### Scenario: Generierte Migration
- **GIVEN** eine neue EF-Migration enthält konstante Spaltenlisten wie `new[] { "UserId", "Date" }` und eine Instanzmethode ohne Instanzzugriff
- **WHEN** der Agent `dotnet build Gainer.slnx` ausführt
- **THEN** meldet der Build für diese Datei weder CA1861 noch CA1822.

#### Scenario: Instanzmethode ohne Instanzzugriff
- **GIVEN** eine neue Klasse enthält `internal int Value() => 123;` als Instanzmethode, die keine Instanzmember nutzt
- **WHEN** der Agent `dotnet build Gainer.slnx` ausführt
- **THEN** bricht der Build mit CA1822 ab, bevor Sonar `external_roslyn:CA1822` meldet; als `static` deklariert baut dieselbe Methode ohne Diagnose.
