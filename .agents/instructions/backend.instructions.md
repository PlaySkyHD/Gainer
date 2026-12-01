---
description: 'Konventionen für das ASP.NET-Core-Backend und seine Tests.'
applyTo: '**/*.cs'
paths:
  - "src/**/*.cs"
  - "tests/**/*.cs"
---

# Backend

Stack: .NET 10, ASP.NET Core mit Controllern, EF Core mit Npgsql, ASP.NET Core Identity, Aspire nur lokal, MSTest. Keine weiteren Frameworks ohne Begründung im OpenSpec-Design.

## Schichten

- `Core` enthält Domäne, Mutationen, Abfrage-Schnittstellen und fachliche Exceptions. Es kennt weder `Infrastructure` noch `Api` (Architekturtests).
- `Infrastructure` enthält `AppDbContext`, Handler, Queries und externe Adapter. `Api` ist der Composition Root.
- Controller sind `sealed`, nutzen Primärkonstruktoren, tragen `[Authorize]` und `[ResponseCache(NoStore = true)]` und bekommen nie den `AppDbContext`, sondern Core-Schnittstellen.
- HTTP-Verträge liegen in `Contracts`. Fehler gehen als `ProblemDetails` mit stabilem `code` hinaus.

## Daten und Sync

- Jede nutzerbezogene Entität implementiert `IUserOwnedEntity`; der globale Query-Filter in `AppDbContext` isoliert die Nutzer. Die `UserId` kommt nur aus `IUserContext`, nie aus Request oder LLM-Aufruf.
- `UserOwnedEntity.UserId` behält `private set`: EF Core mappt per Konvention nur Properties mit Setter, sonst hängt die Nutzerisolation am expliziten Mapping jeder Entität. Sonar S1144 ist dafür in `sonar-backend.yml` ausgenommen.
- Schreibende Handler prüfen die Basisversion, erhöhen `Version` und melden Abweichungen über die fachliche `*ConflictException`. `SyncMutationProcessor` übersetzt sie in Sync-Codes.
- Ein Unique-Fehler ist nur dann ein Konflikt, wenn wirklich ein anderer Stand existiert. Werden Kindzeilen mit gleichen IDs ersetzt, das Entfernen zuerst mit `SaveChanges` abschließen, beides in einer Transaktion.
- Migrationen: `dotnet ef migrations add` mit Startprojekt `src/Gainer.Infrastructure`, danach `dotnet format`.
- Neue Antwortfelder sind optional. Der Build erzeugt `contracts/openapi/Gainer.Api.json`; die Datei gehört in den Commit.

## MCP-Connector

- Was die App zeigt oder erfasst, muss auch der MCP-Server (`src/Gainer.Api/Mcp/`) lesen bzw. schreiben können. Neue Daten, Ansichten, Eingaben, Kennzahlen oder Felder bekommen im selben PR ein Tool oder die Erweiterung eines bestehenden, samt Eintrag in der Spec `ai-connector` und einem Fall in `ConnectorFlowTests` mit zwei Nutzern.
- Grundsätze für Assistenten stehen in `GainerMcpGuidance.Instructions` (feste Regeln für jeden Client) und im Skill `Mcp/Skills/fitness-data-principles/SKILL.md` (welches Tool welche Frage beantwortet). Ein neues Tool, das eine typische Nutzerfrage beantwortet, kommt in die Tabelle des Skills; `ConnectorFlowTests` prüft, dass jedes dort genannte Tool existiert.
- Lese-Tools liefern eigene Ergebnis-Records ohne Sync-Interna, tragen `ReadOnly = true` und begrenzen Datumsbereiche.
- Schreib-Tools schreiben nur über `IConnectorWriter.WriteAsync` (Sperre des Sync-Stands, Abweisen eines Gerätewechsels und eines aktiven Schreibers unter dem Mindestprotokoll des Typs, ein Batch ohne Ursprungsmutation) und tragen `ReadOnly = false`. Ändern oder löschen sie Bestehendes: `Destructive = true` und `ConnectorConfirmations.Check` vor dem Schreiben. Reines Anhängen läuft über `ConnectorWriteDeduplicator.RunOnceAsync`. Jedes Schreib-Tool kommt in die Tabelle „Log and change data“ des Skills `fitness-data-principles`.
- Rechnet die App eine Kennzahl selbst, rechnet der Server sie gleich (gemeinsame Fixture unter `contracts/fixtures/`).

## Code

- File-scoped Namespaces, `sealed` als Standard, Nullable aktiv, `CancellationToken` durchreichen.
- NuGet-Versionen nur in `Directory.Packages.props`; `packages.lock.json` mit committen.
- Keine Prompt- oder Response-Inhalte, Tokens oder Fitnessdaten in Logs.
- Sonar-Gate (`playskyhd_gainer_backend`): neuer Code mit mindestens 80 % Coverage, höchstens 3 % Duplikation, Rating A für Zuverlässigkeit, Sicherheit und Wartbarkeit sowie alle Security-Hotspots geprüft. Regel S3776 (kognitive Komplexität je Methode höchstens 15) hat in PR #233 das Gate rot gemacht. Neue `decimal`-Konstanten als lokale `const` in der Methode anlegen, nicht als Feld: Ein `const decimal`-Feld zählt als nie ausgeführte Zeile (PR #233).

## Tests

- Neues Verhalten bekommt einen Test, bevorzugt einen Integrationstest gegen Postgres (`PostgreSqlTestFixture`, Testcontainers). Aufruf: `sg docker -c 'dotnet test <testprojekt> --filter <klassen> --verbosity quiet --logger "console;verbosity=minimal"'`. `quiet` dämpft die Build-Ausgabe, der Logger zeigt fehlgeschlagene Tests mit Name und Meldung; ohne ihn meldet `quiet` nur „1 failed“ und ein zweiter Lauf ist nötig. Nur die betroffenen Testklassen laufen lassen (`--filter`), die CI prüft den Rest.
- Datenbanktests holen sich mit `PostgreSqlTestFixture.CreateMigratedDatabaseAsync()` eine eigene Datenbank (Kopie der einmal migrierten Vorlage) und laufen parallel. Kein eigener Container je Klasse, kein `[DoNotParallelize]`, kein `MigrateAsync` im Test-Setup; nur Migrationstests nehmen `CreateEmptyDatabaseAsync()`. Gemeinsamer Zustand zwischen Tests (statische Felder, Umgebungsvariablen) ist ein Fehler im Test.
- Datenzugriffe prüfen Nutzerisolation mit mindestens zwei Testnutzern.
- Ein Bugfix-Test schlägt ohne den Fix fehl; den roten Lauf im Bericht nennen.
