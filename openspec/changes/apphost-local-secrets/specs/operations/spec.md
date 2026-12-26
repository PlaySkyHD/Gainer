## ADDED Requirements

### Requirement: Lokale Secrets im Entwicklungs-AppHost
Der Entwicklungs-AppHost SHALL lokale Parameter aus den .NET-User-Secrets des Benutzers lesen. Dafür SHALL er eine feste `UserSecretsId` tragen und lokal in der Umgebung `Development` starten. Das Repository SHALL keine Werte dieser Secrets enthalten.

#### Scenario: Kontaktadresse aus User-Secrets
- **GIVEN** ein frischer Checkout, in dem `Parameters:openfoodfacts-contact-email` per `dotnet user-secrets` für den AppHost gesetzt ist
- **WHEN** der AppHost mit `dotnet run --project src/Gainer.AppHost` startet
- **THEN** startet die API mit dieser Adresse als `OpenFoodFacts__ContactEmail`.

#### Scenario: Wiederholter Start
- **GIVEN** der AppHost lief bereits und das Volume `gainer-postgres-data` besteht
- **WHEN** der AppHost erneut startet
- **THEN** gilt das gespeicherte Datenbankpasswort weiter und die API startet.
