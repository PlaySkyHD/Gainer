# Proposal

## Why

Der in der README beschriebene lokale Backend-Start funktioniert nicht (#1289). `dotnet user-secrets set … --project src/Gainer.AppHost` bricht ab, weil dem AppHost die `UserSecretsId` fehlt. Auch mit dieser Kennung würde Aspire die Kontaktadresse nicht lesen: Ohne Launch-Profil läuft der AppHost in der Umgebung `Production`, und .NET lädt User-Secrets nur in `Development`. Die API startet dann nicht.

## What Changes

- `Gainer.AppHost.csproj` erhält die `UserSecretsId` `gainer-apphost`.
- Ein Launch-Profil startet den AppHost lokal in der Umgebung `Development`.
- Die README nennt das Vorgehen für ein Datenbank-Volume, das vor dieser Änderung angelegt wurde.

Non-Goals: Migration der lokalen Datenbank beim Start, `/health/ready` ohne OpenAI-Schlüssel, die lokal erzeugte `aspire.config.json`. Keine Breaking Changes für Produktion oder App.

Security: Die Adresse und generierte Entwicklungspasswörter bleiben außerhalb des Repositorys im Benutzerprofil. Im Repository steht nur die Kennung des Speichers, kein Geheimnis. Zuordnung: lokale Entwicklungsumgebung, keine Produktjourney; keine APIs, Datenmodelle oder Mobile-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung „Lokale Secrets im Entwicklungs-AppHost“.

## Impact

- `src/Gainer.AppHost/Gainer.AppHost.csproj`
- `src/Gainer.AppHost/Properties/launchSettings.json` (neu)
- `tests/Gainer.IntegrationTests/AppHostTopologyTests.cs`
- `README.md`
- `openspec/specs/operations/spec.md` (beim Archivieren)
- Vorhandene lokale Umgebungen: Aspire legt das Datenbankpasswort künftig unter der Kennung statt je Projektpfad ab. Ein älteres Volume `gainer-postgres-data` passt nicht mehr dazu.
