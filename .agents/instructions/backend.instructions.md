---
description: 'Konventionen für das ASP.NET-Core-Backend und seine Tests.'
applyTo: '**/*.cs,src/Gainer.Api/Mcp/Skills/**'
paths:
  - "src/**/*.cs"
  - "tests/**/*.cs"
  - "src/Gainer.Api/Mcp/Skills/**"
---

# Backend

Stack: .NET 10, ASP.NET Core mit Controllern, EF Core mit Npgsql, ASP.NET Core Identity, Aspire nur lokal, MSTest. Keine weiteren Frameworks ohne Begründung im OpenSpec-Design.

## Schichten

- `Core` enthält Domäne, Mutationen, Abfrage-Schnittstellen und fachliche Exceptions. Es kennt weder `Infrastructure` noch `Api` (Architekturtests).
- `Infrastructure` enthält `AppDbContext`, Handler, Queries und externe Adapter. `Api` ist der Composition Root.
- Controller nutzen Primärkonstruktoren und bekommen Core-Schnittstellen; `sealed`, `[Authorize]`, `[ResponseCache(NoStore = true)]` und kein `AppDbContext` prüfen die Architekturtests.
- HTTP-Verträge liegen in `Contracts`. Fehler gehen als `ProblemDetails` mit stabilem `code` hinaus.

## Daten und Sync

- Jede nutzerbezogene Entität implementiert `IUserOwnedEntity`; der globale Query-Filter in `AppDbContext` isoliert die Nutzer. Die `UserId` kommt nur aus `IUserContext`, nie aus Request oder LLM-Aufruf.
- Schreibende Handler prüfen die Basisversion, erhöhen `Version` und melden Abweichungen über die fachliche `*ConflictException`. `SyncMutationProcessor` übersetzt sie in Sync-Codes.
- Ein Unique-Fehler ist nur dann ein Konflikt, wenn wirklich ein anderer Stand existiert. Werden Kindzeilen mit gleichen IDs ersetzt, das Entfernen zuerst mit `SaveChanges` abschließen, beides in einer Transaktion.
- Migrationen: `dotnet ef migrations add` mit Startprojekt `src/Gainer.Infrastructure`, danach `dotnet format` (generierte Dateien haben BOM und Block-Namespace). Hat `main` eine eigene Migration bekommen, nach dem Mergen von `main` die eigene mit `python3 scripts/regenerate_migration.py --name <Name>` neu erzeugen.
- Neue Antwortfelder sind optional. Der Build erzeugt `contracts/openapi/Gainer.Api.json`; die Datei gehört in den Commit.
- Die OpenAPI-Prüfung vergleicht gegen den ersten Elternteil des Merge-Refs, nicht gegen `pull_request.base.sha`. `accepted-breaking-changes.json` erst leeren, wenn alle offenen PRs `main` nach dem Vertragsbruch enthalten. Ein Re-Run nutzt den alten Merge-Commit; für einen neuen Stand pushen oder `main` mergen.

## MCP-Connector

- Parität: Was die App zeigt, liefert ein Lese-Tool; was ein Nutzer in der App anlegt, ändert oder löscht, kann ein Schreib-Tool, auch für schon bestehende Eingaben. Neue Daten, Ansichten, Eingaben, Kennzahlen oder Felder bekommen im selben PR ein Tool oder die Erweiterung eines bestehenden, samt Eintrag in der Spec `ai-connector` und einem Fall in `ConnectorFlowTests` mit zwei Nutzern. Ausnahmen gibt es nur diese:
  1. Sicherheit: Kontoverwaltung, Anmeldung, Kontolöschung und Feedback-Sichtung (`security.instructions.md`).
  2. Live-Aufzeichnung auf dem Gerät: laufendes Training, laufende Cardio-Einheit, Ruhe- und HRV-Messung. Abgeschlossenes lässt sich ändern und löschen.
  3. Import aus Apple Health und Health-Freigaben.
  4. Geräte-Einstellungen ohne Sync (Darstellung, Töne, Live Activity, Werte im Widget, Pausentimer-Automatik, Aufwärmhinweis, Cardio-Ansagen, Auto-Pause und gemerkte Wahl „Strecke aufzeichnen“ bei Outdoor-Cardio, Wasser- und Cardio-Wochenziel, Pulszonen, Erinnerungen).
  5. Verknüpfen und Trennen eines Fremdkontos (Strava).
  6. Reihenfolge von Einträgen innerhalb einer Mahlzeit.
  7. Mitgelieferte Übungszeichnungen: Gestaltung der App ohne Nutzerdaten und Kennzahlen, fest an die App-Version gebunden (#1190).
  8. Fortschrittsfotos: Sie verlassen das iPhone nie (Nutzerentscheidung in #1191), deshalb weder Sync noch Tool.

  Eine weitere Ausnahme braucht hier einen Eintrag mit Grund. Liegen Nutzerinhalte nur auf dem Gerät, gehören sie zuerst in den Sync. `ConnectorFlowTests.Parity` prüft jede synchronisierte Datenart (`ResourceKind`).

  Die Parität gilt von der App zum MCP-Server. MCP-eigene Funktionen ohne Gegenstück in der App sind erlaubt (z. B. Cardio nachtragen). Was sie schreiben, zeigt die App wie andere Daten mit sichtbarer Herkunft (Lese-Parität).
- Grundsätze für Assistenten stehen in `GainerMcpGuidance.Instructions` (feste Regeln für jeden Client) und im Skill `Mcp/Skills/fitness-data-principles/SKILL.md` (welches Tool welche Frage beantwortet). Ein neues Tool, das eine typische Nutzerfrage beantwortet, kommt in die Tabelle des Skills; `ConnectorFlowTests` prüft, dass jedes in einer Datei eines Skills genannte Tool existiert.
- Ändert ein Change, was Gainer erfasst, berechnet oder ein Tool liefert, alle Skills unter `src/Gainer.Api/Mcp/Skills/` einschließlich `references/` und `GainerMcpGuidance.Instructions` nach betroffenen Aussagen durchsuchen (`git grep -n -i '<Begriff>' -- src/Gainer.Api/Mcp`) und anpassen, nicht nur die Tabelle in `fitness-data-principles`. Aussagen wie „Gainer does not log …“ werden sonst still falsch; `ConnectorFlowTests` prüft nur Tool-Namen.
- Skills liegen in `src/Gainer.Api/Mcp/Skills/<name>/`. `WithSkillsFromSubdirectories` liefert jede Datei des Ordners rekursiv an verbundene Assistenten aus, symbolische Links sind ein Fehler. Dort liegen nur `SKILL.md` und `references/*.md`; die `SKILL.md` nennt jede Referenz mit ihrem relativen Pfad. Testfälle des Skill-Creators gehören nach `tests/mcp-skill-evals/<name>/evals/`.
- Frontmatter-Werte, die `: ` enthalten, stehen in doppelten Anführungszeichen. Sonst lehnt der YAML-Leser des SDK den Skill ab und die API startet nicht; im Build zeigt sich das nur als Fehler der OpenAPI-Erzeugung und als Abbruch aller `ConnectorFlowTests` (PR #443).
- Ein neuer Skill kommt in `ConnectorFlowTests.ExpectedSkills`. Der Test liest jede Datei über `resources/read` und prüft Referenzpfade und Tool-Namen.
- Lese-Tools liefern eigene Ergebnis-Records ohne Sync-Interna, tragen `ReadOnly = true` und begrenzen Datumsbereiche.
- Schreib-Tools tragen `ReadOnly = false`. Synchronisierte Daten schreiben sie nur über `IConnectorWriter.WriteAsync` (Sperre des Sync-Stands, Abweisen eines Gerätewechsels, ein Batch ohne Ursprungsmutation); nicht synchronisierte wie das Gedächtnis (`IUserMemory`) über ihren eigenen Dienst. `WriteAsync` ohne Protokoll weist nur aktive Schreiber unter Protokoll 6 ab; für Typen, die die App erst später zusammenführt, die Überladung mit `minimumProtocol` verwenden (Training 7, Profil und berechnete Ziele 8, neuer Typ: neue Konstante in `SyncResourceProtocol`).
- Kann ein Pfad des Tools Bestehendes ändern oder löschen, trägt es `Destructive = true` und ruft auf diesem Pfad vor dem Schreiben `ConnectorConfirmations.Check`. Anhängende Tools laufen über `ConnectorWriteDeduplicator.RunOnceAsync` (Liste in der Spec `ai-connector`, „Keine Doppeleinträge durch Wiederholung“). Jedes Schreib-Tool kommt in die Tabelle „Log and change data“ des Skills `fitness-data-principles`; ihre Spalte „Confirmation“ nennt auch bewusste Ausnahmen ohne Bestätigung (Verschieben im Rhythmus, Umsortieren von Plänen).
- Rechnet die App eine Kennzahl selbst, rechnet der Server sie gleich (gemeinsame Fixture unter `contracts/fixtures/`). Bei fachlichen Schwellen enthalten die Fixtures zulässige Werte knapp darunter, genau darauf und knapp darüber; bei Rundung zusätzlich Werte beiderseits und genau auf der relevanten Rundungsgrenze. Die Fixture dokumentiert Präzision, Rundungsmodus und die Reihenfolge von Rundung und Vergleich. Mittel oder Quotienten von Werten mit festen Nachkommastellen rechnet die App in ganzen Einheiten der letzten Stelle (z. B. Hundertstel als `int`) und rundet erst danach, bei Mitteln erst auf diese Stelle, dann auf die Anzeigestelle; in `double` fällt ein exaktes x,xx5 sonst unter die Grenze, während der Server mit `decimal` aufrundet. Die Fixture enthält dafür einen Fall, dessen Mittel genau auf dieser Grenze liegt (Beispiel #753: 167,89 und 35,10 mg → 101,495 → 101,50 → 102 mg). Beispiel #709: 400,2 mg → 400 mg ohne Hinweis, 400,5 mg → 401 mg mit Hinweis.
- Kennzahlen aus nicht endlichen Quotienten (1RM = Gewicht × (30 + Wdh.) / 30, Mittel und Prozentwerte daraus) weder in der App noch auf dem Server als Zwischenwert runden. Erst multiplizieren, dann teilen. Gerundet wird nur das Ergebnis, auf beiden Seiten erst auf 8, dann auf 2 Stellen (`roundToTwoDecimals` in `training_statistics.dart`, `TrainingAnalysis.Percent`). Gleichstand und Bestwert prüft die App mit `compareStatisticsValues`, nie mit `==` oder `>` auf `double`. Ausnahme: Verlangt eine Fachspec das Runden vor dem Vergleich (`training-statistics`, „Vergleich mit dem letzten Mal“), gilt die Fachspec. Eine Anzeige mit zwei Stellen rundet eine solche Kennzahl mit `roundToTwoDecimals`, bevor sie formatiert; eine Anzeige mit einer Stelle rundet nicht vorher auf zwei; `toStringAsFixed(2)` allein macht aus 13,325 „13,32“ (#1149). Für Mittel von Werten mit festen Nachkommastellen gilt weiter die Regel davor.
- Ändert ein Diff eine Rechnung, Rundung oder Schwelle, die App und Server beide haben, vor dem ersten Review beide Seiten differenziell vergleichen: dieselbe erzeugte Eingabedatei mit festem Seed durch die echten Funktionen in Dart und C# schicken und die Ausgaben vergleichen. Die Eingaben enthalten für jede Schwelle Werte, die exakt auf der Rundungsgrenze liegen (als Bruch berechnet), und ihre Nachbarn. Das Skript bleibt temporär; je gefundener Ursache kommt ein Fall in die Fixture. Grund: Bei #1149 fand der Vergleich in einem Lauf, was vorher vier Review-Runden einzeln fanden.
- Prüfen App und Server dieselbe Texteingabe (Pflicht oder Länge nach Trim), trimmen beide dieselben Zeichen. Dart `String.trim` entfernt Unicode-Leerzeichen und U+FEFF, .NET `string.Trim()` kein U+FEFF; der Server trimmt dann wie `CardioTemplateRules.Trim` (`src/Gainer.Core/Training/CardioTemplates.cs`). Die gemeinsame Fixture enthält einen Namen nur aus U+FEFF, U+00A0 und U+2028 (leer) und einen Längenfall genau an der Grenze nach diesem Trim (Vorbild `contracts/fixtures/cardio-templates.json`, „Name nur aus Sonderleerzeichen (BOM, geschütztes Leerzeichen, Zeilentrenner)“ und „Name 100 Zeichen nach Trim von BOM und Sonderleerzeichen“; Beispiel #837).

## Code

- Analyzer: `AnalysisLevel latest-recommended` mit Code-Style im Build (`Directory.Build.props`); Ausnahmen stehen mit Grund in `.editorconfig`. Konventionen (sealed, höchstens 7 Parameter, S3218, keine nicht öffentlichen `const decimal`-Felder, Nutzerisolation im EF-Modell, Schichtabhängigkeiten, Regeln für Integrationstests) prüft `tests/Gainer.ArchitectureTests`. Befunde mit Code-Fix automatisch beheben: `dotnet format style --diagnostics <ID>` bzw. `dotnet format analyzers --diagnostics <ID>`.
- Vor dem Push geänderte C#-Dateien wie der CI-Job „Format, lock files and release artifacts“ (`ci.yml`) prüfen: `dotnet format Gainer.slnx --verify-no-changes --severity info --no-restore --include <geänderte .cs-Dateien>`. Der Build meldet Code-Style-Regeln der Stufe `info` (etwa IDE0090) nicht als Fehler, und der Pre-commit-Hook prüft nur Whitespace. Beheben mit demselben Befehl ohne `--verify-no-changes`.
- NuGet-Versionen nur in `Directory.Packages.props`; `packages.lock.json` mit committen.
- Keine Prompt- oder Response-Inhalte, Tokens oder Fitnessdaten in Logs.
- Sonar-Gate (`playskyhd_gainer_backend`): neuer Code mit mindestens 80 % Coverage, höchstens 3 % Duplikation, Rating A für Zuverlässigkeit, Sicherheit und Wartbarkeit sowie alle Security-Hotspots geprüft. `SonarAnalyzer.CSharp` meldet die Sonar-Regeln für C# im Build der Projekte unter `src/` (`Directory.Build.props`), darunter S3776, S1479, S3358, S1994 und S1144 (`.editorconfig`). Ausnahmen stehen dateibezogen in `.editorconfig` wie in `ci.yml` (`sonar.issue.ignore.multicriteria`); `tests/skills/test_sonar_exclusions_mirror.py` vergleicht beide Listen. Meldet der Architekturtest für S107 eine Fabrik an der Grenze, zusammengehörige Werte fachlich bündeln oder eine passende `With…`-Methode verwenden statt eines weiteren optionalen Arguments (PR #713). Im AppHost (`src/Gainer.AppHost/Program.cs`) führt `AppHostTopologyTests` keine Callbacks aus: Lambdas in `WithArgs`/`WithEnvironment` zählen als nie ausgeführte Zeilen. Werte, auch `ReferenceExpression` und Parameter, direkt an `WithArgs(params object[])` bzw. `WithEnvironment(name, value)` übergeben (PR #536).
- `latest-recommended` meldet die CA-Regeln, die Sonar importiert (etwa CA1822, CA1826, CA1869), und `.editorconfig` setzt die MSTest-Regeln MSTEST0037, MSTEST0049 und MSTEST0068 auf `warning`. Der Build bricht dann lokal wie in Sonar ab (PRs #454, #468, #552, #653, #853). Meldet Sonar eine Analyzer-Regel, die der lokale Build nicht meldet, zuerst in `analysislevel_<n>_recommended.globalconfig` des SDK (`<sdk>/Sdks/Microsoft.NET.Sdk/analyzers/build/config/`) prüfen, ob sie aktiv ist. Nur wenn nicht, in `.editorconfig` auf `warning` setzen. EF-Migrationen bleiben ausgenommen.

## Tests

- Neues Verhalten bekommt einen Test, bevorzugt einen Integrationstest gegen Postgres (`PostgreSqlTestFixture`, Testcontainers). Aufruf: `dotnet test <testprojekt> --filter <klassen> --verbosity quiet --logger "console;verbosity=minimal"`, direkt aufrufen. Scheitert `docker info`, beim Nutzer nachfragen und keinen Workaround bauen (kein lokal installiertes Postgres). `quiet` dämpft die Build-Ausgabe, der Logger zeigt fehlgeschlagene Tests mit Name und Meldung; ohne ihn meldet `quiet` nur „1 failed“ und ein zweiter Lauf ist nötig. Nur die betroffenen Testklassen laufen lassen (`--filter`), die CI prüft den Rest.
- Datenbanktests holen sich mit `PostgreSqlTestFixture.CreateMigratedDatabaseAsync()` eine eigene Datenbank (Kopie der einmal migrierten Vorlage) und laufen parallel. Kein eigener Container je Klasse; nur Migrationstests nehmen `CreateEmptyDatabaseAsync()`. Umgebungsvariablen sind gemeinsamer Zustand und ein Fehler im Test.
- Datenzugriffe prüfen Nutzerisolation mit mindestens zwei Testnutzern.
- Tests nicht auf die Größe des Basiskatalogs bauen (über 1.000 Übungen, nach Name sortiert). Eigene Testübungen bekommen einen eindeutigen Namen und werden per Suche gefunden (z. B. `Search("Movement", …)` in `ExerciseCatalogSyncPersistenceTests`), nicht auf der ersten Seite oder unter den ersten Treffern erwartet. Tests alter Migrationen zählen mit dem festen Stand von damals (`baseExercisesAtTheTime`).
- Nach Änderungen an `contracts/fixtures/*.json` `dotnet test` ohne `--no-build` ausführen; die Fixtures werden beim Build nach `bin/` kopiert, sonst prüft C# die alte Kopie.
- Ein Bugfix-Test schlägt ohne den Fix fehl; den roten Lauf im Bericht nennen.
