# Design

## Context

Gemessen am letzten grünen Lauf auf `main` (Dezember 2026): CI 4:20 (Build und Tests), Mobile CI mit iOS-XCTest 8:28 (davon 4:32 Simulator-Start, 0:36 Aufräumen), Flutter in UTC je Shard bis 5:40, SonarQube Backend 8:23 (Build und Tests erneut), SonarQube App je Shard bis 6:44 (Flutter-Tests erneut, in Europe/Berlin), OpenSpec 0:15, Skill architecture 0:18, Backup drill 3:10. Branch-Schutz verlangt keine Checks; `pr_wait.py` und die Skills bewerten die Läufe am Head.

## Goals / Non-Goals

**Goals:**
- Ein Workflow je PR, jeder Test einmal, jeder Job eines PRs höchstens 12 Minuten.
- macOS nur, wenn Swift, Pigeon, Plugins oder die Toolchain sich ändern oder ein signierter Build entsteht.
- Prüfungen statt Regeltext, wo ein Werkzeug entscheiden kann.

**Non-Goals:**
- Keine Änderung an Release, Deploy und TestFlight-Erneuerung außer Rechten und Secrets.
- Keine Pflicht-Checks im Branch-Schutz; das ist eine Repository-Einstellung.

## Decisions

### Ein Workflow, Jobs nach Pfaden

`ci.yml` startet zuerst `changes`. Das Skript `ci_changes.py` liest `git diff --name-only --no-renames` (PR: erster Elternteil des Merge-Commits; Push: `github.event.before`), damit auch der alte Pfad einer Umbenennung zählt, und gibt `backend`, `mobile`, `native`, `backup` und `formal` aus. Unbekannte Pfade zählen als Backend, sodass neue Verzeichnisse geprüft werden, bis eine Regel sie ausnimmt. Prüfungen über das ganze Repository (Medien, RAG-Abhängigkeiten, Log-Aufrufe) laufen im Job `lint`, der immer startet. Ein Schritt mit `secrets.SONAR_TOKEN` setzt `sonar`; Forks und Dependabot erhalten kein Token und laufen ohne Analyse. Übersprungene Jobs gelten für GitHub als erfolgreich.

Verworfen: `paths`-Filter je Workflow. Sie erzeugen die vielen Einträge im Actions-Verlauf, und ein übersprungener Workflow ist für `pr_wait` nicht von einem fehlenden zu unterscheiden.

### Sonar ohne zweiten Testlauf

Der Job `backend` umschließt Build und Tests mit `sonarscanner begin/end` und misst mit `dotnet-coverage`. Die Python-Tests laufen im Job `lint` mit Coverage und laden den Bericht als Artefakt hoch; `backend` lädt ihn vor `end`. Die Flutter-Shards schreiben lcov, `app-analysis` in `mobile.yml` führt sie zusammen. `pull-requests: read` entfällt; der Scanner liest die PR-Daten aus der Event-Datei.

### Eine Flutter-Zeitzone

Europe/Berlin hat Zeitumstellungen und deckt damit die Fehler ab, die UTC nie zeigt; Goldens liefen schon dort. Ein Test, der eine bestimmte Zone braucht, setzt sie selbst.

### iOS nur bei nativen Änderungen

Dart-Code erreicht die XCTests nicht; `flutter analyze` und die Dart-Tests prüfen ihn. Native Pfade, ein signierter Build (immer über `mobile.yml` mit `skip_native` false) und der wöchentliche Lauf von `ci.yml` bauen und testen iOS. Hosted Runner werden nach dem Job verworfen, das Löschen des eigenen Simulators sparte nichts. Für Pull Requests gelten 12 Minuten je iOS-Job; Release- und TestFlight-Aufrufe behalten 45 und 60 Minuten, weil ein Abbruch dort den Release blockiert.

Verworfen: den XCTest-Job erst nach dem Build starten. Direkt nach dem ersten Boot ist der Runner ausgelastet; Tests und Abbau dauerten dann 7 statt 2 Minuten, der Job lag trotzdem über 12 Minuten und ein nativer PR insgesamt bei 16 Minuten.

### Secrets und Rechte

Die Signier- und App-Store-Connect-Secrets sind Secrets der Environment `ios-beta`, die VPS-Secrets der Environment `production`; Jobs mit Environment lesen sie direkt. `secrets: inherit` reichte nur `SONAR_TOKEN` weiter und entfällt. `mobile.yml` deklariert alle gelesenen Secret-Namen, damit actionlint Tippfehler findet.

### Backend-Analyzer und Architekturtests

`latest-recommended` statt einzelner Regeln, weil neue SDK-Regeln so ohne Pflegeaufwand dazukommen; jede Ausnahme steht mit Grund in `.editorconfig`. `GenerateDocumentationFile` braucht IDE0005 im Build; ein Target in `Gainer.Api.csproj` hält die XML-Kommentare aus dem OpenAPI-Dokument heraus. Architekturtests lesen Reflection, das EF-Modell ohne Datenbank und Roslyn-Syntax der Integrationstests; sie laufen in Sekunden im Job `backend`.

### Mutationstests wöchentlich

Ein voller Core-Lauf dauert 20 bis 40 Minuten und passt nicht ins PR-Budget. Er läuft wöchentlich; die Konfiguration liegt unter `tests/mutation`, weil Stryker neben `Gainer.slnx` in den Lösungsmodus wechselt und die Integrationstests mit Docker einbezieht.

### TLA+ nur für das Sync-Protokoll

Formale Methoden lohnen dort, wo Nebenläufigkeit, verlorene Antworten und mehrere Schreiber zusammenkommen: im Offline-Sync. Das Modell prüft Invarianten wie kein verlorenes Update und höchstens einmalige Anwendung; Gegenproben zeigen, dass jeder Schutz gebraucht wird. Es liest keinen Code, deshalb läuft der Job nur bei Änderungen am Modell, und die Testrichtlinie verlangt, es mit dem Sync-Code nachzuziehen.

### Gelöschte Workflows und ihre Schutzfunktionen

- `openspec.yml`, `skills.yml`: Concurrency-Gruppe; die Prüfungen laufen im Job `lint`. Das Artefakt `skill-graph` entfällt, `check_skill_layers.py` prüft die eingecheckte `docs/skill-graph.html`.
- `sonar-backend.yml`, `sonar-app.yml`: Concurrency, Fork- und Dependabot-Schutz, `paths`-Filter; jetzt Concurrency von `ci.yml`, Token-Prüfung im Job `changes`, Pfade in `ci_changes.py`.
- `backup-drill.yml`: Concurrency, `paths`, wöchentlicher Cron, Dispatch; alles in `ci.yml`.
- `ios-signing-diagnostics.yml`: nur manuell, Environment-Freigabe `ios-beta`, Main-Prüfung und Löschen von Keychain und P12. Lief einmal am 14.10.; der Signier-Job zeigt Importfehler selbst. Kein anderer Aufrufweg bleibt.

## Risks / Trade-offs

- Eine Dart-Änderung, die nur den iOS-Build bricht (etwa ein Plugin ohne `pubspec`-Änderung), fällt erst im wöchentlichen Lauf oder beim Release auf → selten, und ein Release baut iOS immer vor dem Upload.
- Der XCTest-Job dauert Build plus Tests; auf langsamen macOS-Runnern lag etwa jeder fünfte frühere Lauf über 12 Minuten → im PR „Re-run all jobs“; „Re-run failed jobs“ wiederholt nur den XCTest-Job, der dann ohne Überlappung bootet. Für diesen Fall wartet die Bereitschaftsabfrage bis 150 Sekunden, weil `simctl list` direkt nach dem ersten Boot bis zu 90 Sekunden brauchte. Release-Läufe haben mehr Zeit.
- Datums-Fehler, die nur in UTC auftreten, fängt kein eigener Lauf mehr → Tests mit Zonenbezug setzen ihre Zone.
- Der Python-Coverage-Bericht kommt aus einem anderen Job → `backend` wartet bis 3 Minuten darauf und scheitert dann sichtbar.
- `latest-recommended` folgt dem SDK: ein .NET-Update kann neue Regeln bringen → der Build zeigt sie im Update-PR, Ausnahmen mit Grund in `.editorconfig`.
