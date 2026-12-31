# Gainer

Gainer ist ein privater, einladungsbasierter Fitness-Tracker für Training, Ernährung und Körperwerte. Die Anwendung ist für den Betreiber und ausgewählte Kollegen gedacht. Jeder Nutzer sieht und verändert ausschließlich seine eigenen Daten.

Gainer besteht aus einer **iOS-App (Flutter)** und einem **ASP.NET-Core-Backend mit PostgreSQL**. Die App arbeitet offline-first und gleicht sich über eine eigene Sync-API mit dem Server ab. Das Backend läuft containerisiert auf einem einzelnen Linux-VPS.

## Funktionen

Die App hat fünf Tabs: **Kalender, Check-in, Essen, Training und Mehr**.

### Training

- Trainingspläne mit Blöcken, Reihenfolge, Duplizieren per langem Drücken und einem Wochenplan im Kalender
- Workout-Erfassung mit Vorwerten, Aufwärmsätzen, Notizen und Zusammenfassung; Workouts lassen sich wiederholen oder als Plan speichern
- Pläne und letztes Training aus Screenshots anderer Apps übernehmen (OpenAI), mit Prüfung vor dem Speichern
- Pausen-Timer mit Tönen, Benachrichtigungen und Live Activity auf dem Sperrbildschirm; Pausenvorgaben für Aufwärm- und normale Sätze (Standard 2:00 und 3:00) gelten auf allen Geräten und lassen sich auch per MCP lesen und ändern
- Deutscher Übungskatalog (1.176 Kraft- und Körpergewichtsübungen, teils aus dem MIT-lizenzierten [exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset)) mit Körperregionen, eigenen Übungen und Zusammenführen von Duplikaten
- Animierte Zeichnungen für 77 Katalogübungen, offline und in den Farben der Farbwelt ([Everkinetic und Workout Guide, CC BY-SA 4.0](THIRD_PARTY_NOTICES.md))
- Eigener, nur lesbarer Katalog für Dehnen, Mobilität und Faszienrolle (78 Einträge, Suche auch unter dem englischen Namen, Filter nach Art und Region)
- Muskelkarte mit Haupt- und Hilfsmuskeln; KI-Vorschlag der Muskeln für eigene Übungen
- Statistiken je Übung, zum Beispiel geschätztes 1RM und Verlauf
- Puls im Krafttraining von Gurt oder Apple Watch aufzeichnen (abschaltbar), mit Kurve, Satzmarken und Anstieg und Erholung je Satz; Export nach Apple Health
- Aktive Energie je Einheit (Krafttraining und Cardio): gemessen, eingetragen oder aus Leistung, Puls, Tempo bzw. Dauer und Körpergewicht geschätzt, mit Herkunft in App und MCP und ohne Doppelzählung neben der Apple Watch nach Apple Health gesichert

### Cardio

- Cardio-Einheiten mit Pulsgurt über Bluetooth oder der Apple Watch als Pulsquelle, Zielzonen, Zonenalarm und Sprachansagen
- Apple-Watch-App: zeigt Puls, Zone und Dauer einer laufenden Cardio-Einheit bzw. Übung, Satz, Vorwert und Pause im Training; Gewicht und Wiederholungen lassen sich mit der Digital Crown einstellen; „Satz erledigt“ und „Beenden“ steuern die Einheit auf dem iPhone; aktive Energie und Distanz der Uhr gehen live in die Einheit
- Vorlagen mit Phasen und Aufwärmen, Live Activity während der Einheit
- Outdoor-Einheiten (Laufen, Gehen, Wandern, Rad draußen) mit GPS-Strecke am iPhone: Live-Karte, Auto-Pause und Kilometeransage, danach Karte, Splits, Höhenprofil und Bestzeiten; Export mit Strecke nach Apple Health und Strava
- HRV-Messung, Fortschrittsdiagramme und Export der Einheiten nach Apple Health
- Automatischer Import von Lauf-, Geh-, Wander-, Rad- und Geräte-Workouts sowie Tagesschritten, aktiver Energie, Schlaf, Ruhepuls und HRV aus Apple Health
- Strava-Export ist implementiert, aber nicht aktiv: Die Strava-API-App braucht ein kostenpflichtiges Strava-Abo

### Ernährung

- Tagebuch mit vier Mahlzeiten, Wischen zum Löschen, Umsortieren und Bearbeiten
- Lebensmittel erfassen:
  - manuell
  - über „Zuletzt verwendet“
  - über die Produktsuche und den Barcode-Scan (Open Food Facts)
  - über den Etiketten-Scan per Foto (OpenAI)
  - über die KI-Schätzung aus Text, Diktat oder Foto
- KI-Schätzung mit Websuche auf Nährwertseiten (fddb.info, naehrwertrechner.de, Open Food Facts, USDA), Quellenangabe und einzeln übernehmbaren Bestandteilen
- Diktat mit Spracherkennung auf dem Gerät, ohne Audio-Upload
- Mengen in Gramm oder Stück (z. B. 4 Eier); das Stückgewicht merkt sich die App
- Kalorien, Eiweiß, Kohlenhydrate, Fett und **Salz**; eigenes Salz („eine Prise“) als eigener Eintrag
- Gespeicherte Gerichte, Zielphasen mit Makros in Gramm oder Prozent und eine Salzgrenze (Standard 6 g)
- Kalorienbedarf am Körperziel berechnen (Mifflin-St Jeor, Alltag und Training aus Schritten und Trainings): Ziele für Trainings- und Ruhetag, vor der Übernahme anpassbar, mit nachlesbarer Herleitung
- Durchschnitte über 7 und 30 Tage

### Check-in und Fortschritt

- Täglicher Check-in mit Gewicht, optional Körperfett und fettfreier Masse, Schlaf, Schritten, Ruhepuls und HRV, vorausgefüllt aus Apple Health
- Körpermaße (Taille, Hüfte, Brust, Oberarme, Oberschenkel) mit Veränderung und Verlauf je Maß
- Automatische Übernahme von Gewicht, Körperfett, fettfreier Masse und Taille aus Apple Health
- Fortschrittsfotos (vorne, Seite, hinten) mit Vergleich zweier Tage, nur auf dem iPhone und in dessen Backup gespeichert
- Körperziele, Gewichtsverlauf und Tagesübersicht

### Teilen

- Teilen-Links für ein beendetes Krafttraining, einen Tag, eine abgeschlossene Woche oder einen Monat: eine öffentliche Nur-Lese-Seite unter `/s/<token>` mit Muskelkarte, Übungen, Bestwerten, Energie und Puls bzw. Kalorienverlauf, Makros, Wasser und Aktivität
- Teilen-Links für Cardio-Einheiten mit Strecke oder Distanz: Kopfwerte, Splits, Höhenprofil, Bestzeiten und die Streckenlinie nach Tempo gefärbt, ohne Karte und mit verdeckten 200 m um Start und Ziel
- Inhalte wählbar (Notizen, Körpergewicht, Mahlzeiten, Puls bei Trainings und Cardio-Einheiten mit Pulsaufzeichnung), gültig 7 oder 30 Tage oder bis zum Beenden; Verwaltung unter „Mehr › Geteilte Links“ und per MCP (`create_share_link`, `list_share_links`, `revoke_share_link`)

### KI-Assistenten (MCP)

- Verbindung mit Claude, ChatGPT und anderen MCP-Clients über OAuth mit Passkey, nur lesend oder mit Schreibrecht und Bestätigung vor jeder Änderung
- Evidenzbasierte Skills für Trainingsgestaltung, Progression, Energie und Makros, Proteinqualität, Supplements, Salz und Trinken sowie für Trainingsplan und persönliches Ziel
- Beobachteter Gesamtumsatz aus vollständig erfassten Tagen und Gewichtstrend, gemischt mit dem Formelwert (`get_energy_expenditure`, auch als API)
- Gespeicherte Lebensmittel lesen, merken, anlegen und archivieren (`list_saved_foods`, `save_saved_food`, `archive_saved_food`); `get_food_by_barcode` und `search_foods` nennen eigene Treffer zuerst, `log_food` trägt sie mit ihrer Standardmenge ein
- Nutzergedächtnis für dauerhafte Angaben (Ausrüstung, Einschränkungen, Vorlieben, Ziele), Teil des Datenexports
- Fehlende Cardio-Einheiten nachtragen (`log_cardio_session`) mit Distanz, Energie und Ø-Puls; in der App als „Nachgetragen“ markiert, ohne automatischen Export nach Apple Health oder Strava und mit Schutz vor Überschneidungen
- Feedback an das Gainer-Team mit `submit_feedback`, nach Bestätigung des genauen Textes, auch bei nur lesender Verbindung

### Konto und Sync

- „Persönliche Daten“ unter Mehr an einer Stelle: Geburtsdatum, Größe, Geschlecht, Herzdaten für die Cardio-Zonen und Gewichtseinheit, synchronisiert auf alle Geräte
- Erscheinungsbild unter „Mehr › Darstellung“: Automatisch, Hell oder Dunkel und die Farbwelt Graphit, Mitternacht oder Iris, nur auf dem Gerät gespeichert; der Modus gilt auch für Tastatur und Systemdialoge
- Einladungen statt öffentlicher Registrierung: Der Einladungslink öffnet die App, die Person legt nur ihr Passwort fest und ist angemeldet; Anmeldung mit Passwort oder Passkey
- Kontoverwaltung für mehrere Admins: einladen, deaktivieren, Adminrechte vergeben und entziehen; mindestens ein aktiver Admin bleibt
- Feedback senden unter „Mehr“ (Fehler, Wunsch, Frage, mit Diktat); Admins sichten es in der Kontoverwaltung und übernehmen es von Hand als GitHub-Issue ohne persönliche Angaben
- Offline-first mit lokaler Datenbank (Drift) und Outbox; der Server ist führend
- Ein Gerät pro Konto schreibt; der Gerätewechsel ist eine geführte Übergabe
- Homescreen-Widget und App-Kurzbefehle

## Architektur

```text
iOS-App (Flutter, Cupertino)              VPS (Docker Compose)
  Drift-DB + Outbox  ──/api/v1──▶  edge (Caddy) ─▶ api (ASP.NET Core) ─▶ PostgreSQL
  Pigeon ⇄ Swift (HealthKit,                         │
  Kamera, Bluetooth, Live Activities,                ├─▶ OpenAI (KI-Schätzung, Etikett, Muskeln, Import)
  Spracherkennung, Passkeys)                         ├─▶ Open Food Facts
                                                     └─▶ Strava
  migrator (EF-Migrationen) · backup (Restic)
```

- **Backend:** modularer Monolith. `Core` enthält Domäne und Anwendungsfälle. `Infrastructure` enthält EF Core, Identity und die externen Adapter. `Api` ist der Composition Root.
- **Sync:** Die App sendet Mutationen mit Basisversion und holt einen Änderungs-Feed. Bei Konflikten übernimmt der Nutzer in der App den Serverstand oder erzwingt den lokalen Stand.
- **API-Vertrag:** Ein Backend-Build erzeugt [`contracts/openapi/Gainer.Api.json`](contracts/openapi/Gainer.Api.json). Die CI lehnt nicht regenerierte oder inkompatible Änderungen ab (siehe [API-Vertrag](#api-vertrag)).
- **Nativer iOS-Code** liegt unter `apps/mobile/ios/Runner/native` und ist über [Pigeon](apps/mobile/pigeons/mobile_platform_api.dart) angebunden.

## Struktur

```text
apps/mobile/                     Flutter-iOS-App, Swift-Code, Widget-Extension, Apple-Watch-App
src/Gainer.Api/                  HTTP-API, Authentifizierung, Composition Root
src/Gainer.Core/                 Domänenmodell und Anwendungsfälle
src/Gainer.Infrastructure/       EF Core, Npgsql, Identity, Sync, OpenAI, Open Food Facts, Strava
src/Gainer.Contracts/            HTTP-Verträge
src/Gainer.Migrator/             Datenbankmigrationen als eigener Container
src/Gainer.AppHost/              Aspire-Modell für die lokale Entwicklung
src/Gainer.ServiceDefaults/      Health Checks, Service Discovery, OpenTelemetry
tests/Gainer.UnitTests/          Domänen- und Anwendungsfalltests
tests/Gainer.IntegrationTests/   API- und PostgreSQL-Tests (Testcontainers)
tests/Gainer.ArchitectureTests/  Modul- und Abhängigkeitsregeln
contracts/openapi/               Generierter OpenAPI-Vertrag
deploy/                          Dockerfiles, Compose, Caddy, Skripte, Runbook
scripts/                         Verifikations- und Prüfskripte
openspec/                        Fachliche Specs (specs/) und Changes (changes/)
docs/                            Hinweise für die Arbeit am Repo
```

## Voraussetzungen

- .NET SDK gemäß [`global.json`](global.json) (.NET 10)
- Docker für PostgreSQL, Integrationstests (Testcontainers) und Container-Builds
- PowerShell 7 für die Skripte unter `scripts/`
- Flutter in der Version aus [`apps/mobile/.flutter-version`](apps/mobile/.flutter-version). Für iOS-Builds braucht es macOS mit Xcode; die App wird in der CI gebaut.

## Lokal entwickeln

Backend mit PostgreSQL über Aspire starten:

```powershell
dotnet user-secrets set "Parameters:openfoodfacts-contact-email" "operator@example.invalid" --project src/Gainer.AppHost
dotnet run --project src/Gainer.AppHost
```

- **Ältere lokale Datenbank:** Meldet PostgreSQL ein falsches Passwort, stammt das Volume `gainer-postgres-data` aus der Zeit vor dem gemeinsamen Secrets-Speicher des AppHosts. AppHost beenden und das Volume mit `docker volume rm gainer-postgres-data` löschen. Die lokalen Daten gehen dabei verloren.
- **Open Food Facts** braucht keinen API-Schlüssel, verlangt aber einen identifizierenden User-Agent mit Kontaktadresse. Direkt gestartete API-Prozesse nutzen `OpenFoodFacts__ContactEmail`.
- **OpenAI:** Die KI-Funktionen brauchen `OpenAI__ApiKey` oder `OpenAI__ApiKeyFile`. Ohne gültige OpenAI-Konfiguration meldet `/health/ready` „nicht bereit“.
- **Strava:** Optional über `Strava__ClientId`, `Strava__ClientSecret` und `Strava__CallbackUrl`.

### Erstes Konto

Die Anwendung hat keine Standardzugangsdaten. Für eine leere, migrierte Datenbank legt ein einmaliger Start mit einer externen JSON-Datei (`email`, `password`) das Betreiberkonto an:

```powershell
$env:Provisioning__AccountOperatorSecretPath = "C:\secure\gainer-operator.json"
dotnet run --project src/Gainer.Api -- --provision-account-operator
```

- Das Betreiberkonto erhält die Rollen `AccountOwner` (Betreiber, nur per Server-Befehl) und `AccountOperator` (Admin). Admins verwalten nur Konten, Einladungen und Adminrechte und haben keinen Zugriff auf Fitnessdaten anderer Nutzer. Weitere Admins vergibt ein Admin in der App.
- Die Provisionierung verweigert eine nicht leere Identity-Datenbank.

## Prüfen

Backend:

```powershell
pwsh ./scripts/verify.ps1          # Restore, Format, Build, Tests
dotnet test Gainer.slnx            # einzeln; Integrationstests brauchen Docker
```

- NuGet-Versionen stehen zentral in [`Directory.Packages.props`](Directory.Packages.props). Die `packages.lock.json`-Dateien sind eingecheckt.
- Nach `dotnet ef migrations add` immer `dotnet format` ausführen. Startprojekt für EF ist `src/Gainer.Infrastructure`.

App (in `apps/mobile`):

```bash
flutter analyze
flutter test
dart format --set-exit-if-changed lib test pigeons
tool/preview_goldens.sh test/ui/<bereich>   # Goldens mit lesbarer Schrift
```

- Nach Änderungen an `pigeons/mobile_platform_api.dart` den Pigeon-Code neu erzeugen und die generierte Dart-Datei formatieren.
- Swift-Code wird nur in der CI kompiliert.
- Details zur Toolchain und zum Simulator stehen in [`apps/mobile/README.md`](apps/mobile/README.md).

## API-Vertrag

ASP.NET OpenAPI ist die einzige Vertragsquelle.
- Neue Antwortfelder müssen optional sein, sonst meldet [`scripts/Test-OpenApiCompatibility.ps1`](scripts/Test-OpenApiCompatibility.ps1) einen Bruch.
- Bewusste Brüche werden mit Begründung in `contracts/openapi/accepted-breaking-changes.json` eingetragen. Nach dem Merge wird die Liste wieder geleert.

## CI und Auslieferung

| Workflow | Zweck |
| --- | --- |
| `ci.yml` | Einziger Workflow für Pull Requests und `main`: statische Analyse (`scripts/lint.sh`), OpenSpec, Backend-Build und -Tests, Container, Backup-Drill, App über `mobile.yml`, SonarCloud (u. a. 80 % Abdeckung neuer Zeilen). `scripts/ci_changes.py` wählt die Jobs nach den geänderten Pfaden; jeder Job endet in höchstens 12 Minuten |
| `mobile.yml` | App: Analyse, Tests mit Goldens, iOS-Build und XCTest nur bei nativen Änderungen; manuell oder aus `release.yml` signierter Build und TestFlight-Upload |
| `issue-linkage.yml` | Prüft, dass ein PR ein Issue schließt |
| `mutation.yml` | Wöchentlich Stryker.NET über `Gainer.Core`: zeigt Tests, die keinen Fehler fangen |
| `release.yml` | Release `vX.Y.Z`: Backend-Deploy und TestFlight-Upload vom selben Commit, danach Tag und GitHub-Release |
| `deploy.yml` | Produktions-Deploy einer Revision aus `main` auf den VPS; auch Teil von `release.yml` |

Ausgeliefert wird über ein Release. Der Agent-Skill `release` sammelt die Änderungen, schreibt die Release Notes und startet `release.yml` erst nach Zustimmung; der Ablauf steht in [`deploy/RUNBOOK.md`](deploy/RUNBOOK.md#release). Auch ein Hotfix läuft normalerweise als Patch-Release.

Die manuellen Wege bleiben für Sonderfälle:

```bash
# Rollback oder Notfall: eine Revision ohne Release deployen
gh workflow run deploy.yml --ref main -f ref=<commit>
# Interner Testbuild für TestFlight, kein Release
gh workflow run mobile.yml --ref main -f build_signed_ipa=false -f upload_testflight=true
```

- Ein manueller Deploy zeigt in der Job-Zusammenfassung, ob er dem letzten Release entspricht oder davon abweicht.
- Einen manuellen TestFlight-Upload nicht mit der Version eines anstehenden Release starten: Seine Build-Nummer kann den Upload des Release blockieren (siehe Runbook).

- Einrichtung, Secrets, Deploy, Backup und Wiederherstellung stehen in [`deploy/RUNBOOK.md`](deploy/RUNBOOK.md).
- Welche Daten an Drittanbieter gehen, steht in [`deploy/THIRD_PARTY_POLICY.md`](deploy/THIRD_PARTY_POLICY.md).
- Backups gehen per restic in einen S3-Bucket (Backblaze B2), angestoßen von einem systemd-Timer aus `deploy/systemd/`.

## Mitwirken

- Der aktuelle Stand der App steht in den fachlichen Specs unter [`openspec/specs`](openspec/specs).
- Jede Änderung ist ein OpenSpec-Change unter [`openspec/changes`](openspec/changes) (`openspec validate <change> --strict`) mit einem eigenen PR. Vor dem Merge archiviert derselbe PR den Change (`openspec archive <change> -y`), damit seine Deltas in den Specs landen. Der Workflow „OpenSpec“ lehnt PRs mit offenen Changes ab.
- Gemergt wird erst, wenn alle Checks grün sind.
- Arbeitsweise, Definition of Done und Commit-Konventionen stehen in [`CONTRIBUTING.md`](CONTRIBUTING.md).
- Es gilt der [Verhaltenskodex](CODE_OF_CONDUCT.md). Sicherheitslücken bitte vertraulich nach [`SECURITY.md`](SECURITY.md) melden. Unseren Anspruch an Barrierefreiheit beschreibt [`ACCESSIBILITY.md`](ACCESSIBILITY.md).
- Regeln für Agents stehen pfadbezogen in [`.agents/instructions`](.agents/instructions) und in den Skills unter [`.agents/skills`](.agents/skills).
