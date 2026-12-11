## MODIFIED Requirements

### Requirement: Backend-Sonar-Analyse für jede indexierte Datei
`scripts/ci_changes.py` SHALL den Job `backend` von `ci.yml` für jede versionierte, vom Backend-Scanner analysierte Datei außerhalb von `sonar.exclusions` starten; ein Offline-Test SHALL das prüfen. Der Sonar-Lesehelfer SHALL Nichtbetroffenheit nur annehmen, wenn kein geänderter Pfad indexiert wird; fehlt die Analyse trotz indexierter Änderung, SHALL das Ergebnis `unknown` sein.

#### Scenario: PR ändert nur eine Composite Action
- **GIVEN** ein PR ändert nur `.github/actions/setup-flutter-linux/action.yml`
- **WHEN** der Job `changes` von `ci.yml` die geänderten Pfade einordnet
- **THEN** läuft „Backend build and test“ mit der Sonar-Analyse und Sonar analysiert den PR-Head.

#### Scenario: Filter wird eingeengt
- **GIVEN** ein Change nimmt `deploy/` in die Pfade auf, die keinen Backend-Job brauchen
- **WHEN** der Agent `python3 -m unittest discover -s tests/skills` ausführt
- **THEN** schlägt `test_ci_changes` mit den nicht abgedeckten Dateien fehl.

### Requirement: Sonar S3776 für Mobile-Dart lokal prüfen
Das Repository SHALL mit `scripts/check_dart_cognitive_complexity.py` und dem gepinnten Werkzeugpaket `tools/dart-complexity` jede Deklaration in nicht generierten Dart-Dateien unter `apps/mobile/lib` mit kognitiver Komplexität über 15 vor dem Push melden. `Verify-Mobile.ps1 -Phase FlutterChecks` SHALL die Werkzeugtests und den Check für das ganze `lib` ausführen. Sonar bleibt verbindlich.

#### Scenario: Grenze 15
- **GIVEN** eine geänderte Datei unter `apps/mobile/lib` enthält eine Funktion mit 15 flachen `if` und eine mit 16
- **WHEN** der Agent `python3 scripts/check_dart_cognitive_complexity.py` ausführt
- **THEN** meldet der Check nur die zweite mit Datei, Zeile, Name und Score 16 und endet mit Exit 1.

#### Scenario: Regression aus PR #681
- **GIVEN** `MobileAuthController._openAccount` im Stand `22f181c0` und im Stand `f453af80`
- **WHEN** die Werkzeugtests laufen
- **THEN** misst der Check 19 und meldet einen Verstoß beziehungsweise bleibt beim Stand mit 13 grün.

#### Scenario: Lokale Änderungen
- **GIVEN** seit `origin/main` geänderte Dart-Dateien in Commits, im Index, im Arbeitsbaum und eine neue ungetrackte Datei, eine umbenannte und eine gelöschte Datei
- **WHEN** der Agent den Check ohne Option ausführt
- **THEN** prüft er den aktuellen Inhalt aller geänderten und neuen Dateien unter dem neuen Namen, liest gelöschte nicht und nennt die Anzahl geprüfter Dateien; ohne Auswahl meldet er „0 Dateien geprüft“ mit Exit 0.

#### Scenario: Generierter Code
- **GIVEN** geänderte Dateien `*.g.dart` oder unter einem Verzeichnis `generated`
- **WHEN** der Check läuft
- **THEN** bleiben sie wie in der Sonar-App-Analyse (`mobile.yml`, Job `app-analysis`) ungeprüft.

#### Scenario: Werkzeugfehler
- **GIVEN** eine ausgewählte Datei mit Syntaxfehler, mit Kommentar `// cognitive_complexity:ignore`, ein Symlink aus `lib` heraus, eine unbekannte `--base` oder ein fehlendes Dart-Setup
- **WHEN** der Check läuft
- **THEN** endet er mit Exit 2 und nennt die Ursache, statt grün zu melden oder auf `--all` auszuweichen.

#### Scenario: Ganzes lib ohne Git-Historie
- **GIVEN** ein flacher Checkout ohne `origin/main`
- **WHEN** `Verify-Mobile.ps1 -Phase FlutterChecks` den Check mit `--all` aufruft
- **THEN** prüft er alle nicht generierten Dart-Dateien unter `apps/mobile/lib`, und ein Verstoß oder Fehler bricht die Phase ab.

### Requirement: Sonar S107 in Backend- und Mobile-Instructions nennen
Für das Backend SHALL `tests/Gainer.ArchitectureTests` S107 prüfen: höchstens 7 Parameter, explizite Record-Konstruktoren zählen, positionale Records nicht; die Ausnahmen für MCP und OAuth SHALL denen im Job `backend` von `ci.yml` entsprechen. Für die App SHALL `tools/dart-complexity/lints.dart` S107 samt benannter und optionaler Parameter prüfen. `backend.instructions.md` SHALL Bündeln oder eine `With…`-Methode als Abhilfe nennen, `mobile.instructions.md` auf `lints.dart` verweisen.

#### Scenario: Neues optionales achtes Argument
- **GIVEN** ein Agent erweitert eine Backend-Fabrik oder eine Dart-Funktion mit bereits 7 Parametern um ein weiteres optionales Argument
- **WHEN** die Architekturtests bzw. `lints.dart` laufen
- **THEN** meldet der Architekturtest die Methode mit ihrer Parameterzahl, auch bei einem expliziten privaten Record-Konstruktor, `lints.dart` meldet `max_parameters`, und die Backend-Instruction empfiehlt fachliches Bündeln oder eine `With…`-Methode

#### Scenario: Bestehende MCP-/OAuth-Ausnahme
- **GIVEN** ein Agent ändert ein MCP-Tool unter `src/Gainer.Api/Mcp/**` oder `src/Gainer.Api/Controllers/OAuthController.cs` mit mehr als 7 Parametern
- **WHEN** die Architekturtests laufen
- **THEN** akzeptieren sie die Signatur wie die S107-Ausnahmen im Job `backend` von `.github/workflows/ci.yml`, und kein Refactoring wird verlangt

#### Scenario: Lokaler Dart-Check
- **GIVEN** eine Dart-Funktion bekommt einen achten Parameter
- **WHEN** `Verify-Mobile.ps1 -Phase FlutterChecks` läuft
- **THEN** meldet `lints.dart` die Regel `max_parameters` mit Datei und Zeile, und Sonar bleibt verbindlich

### Requirement: Format der MCP-Skill-Eval-Fälle wird geprüft
Ein MCP-Skill-Eval-Fall mit Ordner `files/` SHALL in `prompt.md` mit `Input files: <Dateien>` enden, wobei die Liste genau den Dateien unter `files/` entspricht, in `case.yaml` `scaffold_script: place-files.sh` setzen und ein ausführbares `place-files.sh` haben. Ein Fall ohne `files/` SHALL weder eine `Input files:`-Zeile noch `scaffold_script` enthalten. Ein Test im Job `lint` von `ci.yml` SHALL das für alle Fälle prüfen und bei Verstoß den Fallpfad melden.

#### Scenario: Fall mit Fixture ohne Input-files-Zeile
- **GIVEN** ein Fall unter `tests/mcp-skill-evals/<skill>/evals/<fall>/` hat `files/tool-results.json`
- **WHEN** die letzte nichtleere Zeile von `prompt.md` nicht mit `Input files:` beginnt
- **THEN** scheitert der Test im Job `lint` mit einer Meldung, die den Fallpfad nennt.

#### Scenario: Fall ohne Fixture
- **GIVEN** ein Fall hat keinen Ordner `files/`
- **WHEN** `prompt.md` eine Zeile mit `Input files:` oder `case.yaml` ein `scaffold_script` enthält
- **THEN** scheitert der Test mit dem Fallpfad; ohne beides ist der Fall gültig.

### Requirement: Sonar-Nichtbetroffenheit im PR-Bericht
`scripts/pr_wait.py` SHALL `Sonar: not expected, no Sonar job or check on <sha7>` als Info ausgeben, wenn am Head kein Sonar-Job von `ci.yml` läuft oder ohne Überspringen lief, kein Sonar-Check existiert und keine Checks oder Suites mehr laufen oder fehlen. Die Zeile SHALL das Verdikt nicht ändern. read-sonar-issues SHALL das Verdikt `ready` mit dieser Zeile als Beleg der Nichtbetroffenheit nennen; merge-gate SHALL dafür nur auf read-sonar-issues verweisen.

#### Scenario: Kein Sonar-Workflow und alle Checks fertig
- **GIVEN** ein offener PR, an dessen Head alle Checks grün abgeschlossen sind, beide Sonar-Jobs übersprungen sind oder fehlen und kein Sonar-Check existiert
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` und der Bericht enthält genau die Info-Zeile `Sonar: not expected, no Sonar job or check on <sha7>`

#### Scenario: Checks laufen noch
- **GIVEN** ein offener PR ohne erwartetes Sonar-Projekt, an dessen Head noch Checks laufen oder noch keine Checks gemeldet sind
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` und der Bericht enthält keine Zeile `Sonar: not expected`

### Requirement: Fehlende pull_request-Läufe im PR-Bericht

`scripts/pr_wait.py` SHALL am Head eines PR gegen `main` je einen `pull_request`-Lauf von `ci.yml` und `issue-linkage.yml` erwarten. Fehlt einer, SHALL der Bericht `pending` mit einer Zeile ausgeben: bis 5 Minuten nach Erstellung des PR „not created yet; wait“, danach Close/Reopen per REST oder, wenn nur `issue-linkage.yml` fehlt, den Dispatch aus create-pull-request. Mit allen Läufen SHALL der Bericht unverändert bleiben.

#### Scenario: Läufe fehlen am älteren PR
- **GIVEN** ein offener PR, älter als 5 Minuten, mit fertigen CodeQL- und Gitar-Checks und ohne `pull_request`-Lauf am Head
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `pending`, der Bericht enthält „pull_request runs missing on the head“ mit dem Close/Reopen-Hinweis und keine Zeile `Sonar: not expected`

#### Scenario: Läufe fehlen am frischen PR
- **GIVEN** derselbe Stand an einem PR, der jünger als 5 Minuten ist
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` mit „pull_request runs not created yet“ und ohne Close/Reopen-Hinweis

#### Scenario: Alle Läufe vorhanden
- **GIVEN** ein PR mit `pull_request`-Läufen beider Workflows am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** enthält der Bericht keine Zeile zu fehlenden Läufen und ist sonst unverändert

#### Scenario: Nur der Linkage-Lauf fehlt
- **GIVEN** ein PR, älter als 5 Minuten, mit einem Lauf von `ci.yml`, ohne Lauf von `issue-linkage.yml` und ohne Check „Issue linkage“
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` mit dem Befehl `gh workflow run issue-linkage.yml … -f pr_number=<pr>` und ohne Close/Reopen-Hinweis

#### Scenario: Linkage-Dispatch läuft oder ist erledigt
- **GIVEN** derselbe Stand, aber ein Dispatch-Lauf von `issue-linkage.yml` ist noch nicht abgeschlossen oder der Check „Issue linkage“ existiert bereits am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** nennt der Bericht keinen weiteren Dispatch: bei laufendem Dispatch Warten, mit vorhandenem Check keine Zeile zu fehlenden Läufen

#### Scenario: Gestapelter PR
- **GIVEN** ein offener PR, dessen Basis ein anderer Branch als `main` ist, ohne `pull_request`-Läufe am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** enthält der Bericht keine Zeile zu fehlenden Läufen, weil diese Workflows nur gegen `main` laufen

## ADDED Requirements

### Requirement: Ein CI-Workflow für Pull Requests und main
Für Pull Requests gegen `main` und Pushes auf `main` SHALL neben `issue-linkage.yml` nur `ci.yml` laufen. Sein Job `changes` SHALL mit `scripts/ci_changes.py` aus den geänderten Pfaden die nötigen Jobs bestimmen; `lint` SHALL immer laufen. Eine Änderung an der CI-Definition, ein Push ohne bekannte Basis, ein manueller Start und der wöchentliche Lauf SHALL alle Jobs starten. Jeder Test SHALL je Lauf einmal laufen; mit Sonar-Token SHALL derselbe Testlauf die Analyse speisen.

#### Scenario: Skill-Text ändert sich
- **GIVEN** ein PR ändert nur `.agents/skills/tdd/SKILL.md`
- **WHEN** `ci.yml` läuft
- **THEN** laufen `changes` und `lint`; Backend-, App-, Image- und Backup-Jobs sind übersprungen

#### Scenario: Dart-Code ändert sich
- **GIVEN** ein PR ändert nur `apps/mobile/lib/main.dart`
- **WHEN** `ci.yml` läuft
- **THEN** laufen Flutter-Prüfungen und Flutter-Tests, iOS-Build und XCTest sind übersprungen

#### Scenario: Swift-Code ändert sich
- **GIVEN** ein PR ändert eine Datei unter `apps/mobile/ios/`
- **WHEN** `ci.yml` läuft
- **THEN** laufen zusätzlich iOS-Build und XCTest auf macOS

#### Scenario: CI-Definition ändert sich
- **GIVEN** ein PR ändert `.github/workflows/ci.yml`
- **WHEN** `ci.yml` läuft
- **THEN** laufen alle Jobs einschließlich iOS und Backup-Drill

#### Scenario: Fork ohne Sonar-Token
- **GIVEN** ein PR aus einem Fork oder von Dependabot, der keine Repository-Secrets erhält
- **WHEN** `ci.yml` läuft
- **THEN** laufen Build und Tests ohne Sonar-Schritte, und der Job „Mobile / App analysis“ ist übersprungen
- **AND** `pr_wait.py` erwartet keine Sonar-Analyse, weil der Schritt „Begin SonarQube Cloud analysis“ übersprungen ist

### Requirement: Kein ungeprüfter Push auf main
Nur ein neuer Push auf denselben Pull Request SHALL einen Lauf von `ci.yml` abbrechen. Läufe auf `main` SHALL weder abgebrochen noch ersetzt werden, auch nicht ihre Aufrufe von `mobile.yml`, weil der Job `changes` nur den eigenen Push vergleicht.

#### Scenario: Zwei Pushes auf main kurz nacheinander
- **GIVEN** Push A ändert Backend-Code, Push B nur Markdown, während der Lauf von A noch läuft
- **WHEN** der Lauf von B startet
- **THEN** läuft der Lauf von A mit Backend-Jobs zu Ende, und der Lauf von B prüft nur die Änderungen von B

### Requirement: Laufzeitbudget je CI-Job
Jeder Job von `ci.yml` und der von ihm aufgerufenen Workflows, der für einen Pull Request laufen kann, SHALL `timeout-minutes` von höchstens 12 setzen. Aufrufe mit `build_signed_ipa` oder `upload_testflight`, die `ci.yml` nie setzt, SHALL mehr Zeit erhalten dürfen. Ausgenommen SHALL die Jobs von `mobile.yml` sein, die nur bei `workflow_dispatch` oder `schedule` auf `main` laufen (`dispatch-guard`, `signed-ipa`, `testflight-external`). `tests/skills/test_ci_budget.py` SHALL das prüfen.

#### Scenario: Job ohne Grenze
- **GIVEN** ein neuer Job in `ci.yml` ohne `timeout-minutes` oder mit 20
- **WHEN** die Python-Tests laufen
- **THEN** schlägt `test_ci_budget` mit Workflow und Jobnamen fehl

#### Scenario: Release-Job
- **GIVEN** `signed-ipa` in `mobile.yml` mit `timeout-minutes: 60`
- **WHEN** die Python-Tests laufen
- **THEN** bleibt `test_ci_budget` grün, solange seine Bedingung `workflow_dispatch` verlangt

#### Scenario: iOS-Job im Release
- **GIVEN** `ios-simulator` in `mobile.yml` mit `${{ (inputs.build_signed_ipa || inputs.upload_testflight) && 60 || 12 }}`
- **WHEN** die Python-Tests laufen
- **THEN** bleibt `test_ci_budget` grün, solange `ci.yml` keinen der beiden Inputs setzt

### Requirement: Statische Analyse für Python, Shell und Workflows
`scripts/lint.sh` SHALL die versionierten Python-Dateien mit Ruff, Mypy und complexipy (kognitive Komplexität höchstens 15), die Shell-Skripte mit shellcheck, die Workflows mit actionlint und zizmor und die Skill-Schichten prüfen, jede Prüfung ausführen und scheitern, wenn eine scheitert. Die Werkzeuge SHALL mit Hashes in `tools/lint/requirements.txt` gepinnt sein; der Job `lint` von `ci.yml` SHALL das Skript ausführen.

#### Scenario: Unformatierte Python-Datei
- **GIVEN** eine geänderte Python-Datei, die `ruff format` umformatieren würde
- **WHEN** der Job `lint` läuft
- **THEN** scheitert er, und die Ausgabe nennt danach auch die Ergebnisse von Mypy, shellcheck, actionlint und zizmor

#### Scenario: Unsichere Workflow-Interpolation
- **GIVEN** ein Workflow-Schritt setzt `${{ github.actor }}` direkt in ein `run`-Skript
- **WHEN** `scripts/lint.sh` läuft
- **THEN** meldet zizmor `template-injection`, und das Skript endet mit Exit 1

### Requirement: App-Konventionen als Prüfung
`tools/dart-complexity/lints.dart` SHALL in `apps/mobile/lib` Importgrenzen der Schichten, Material-Importe, direktes Kopieren und direkte Haptik, Schreibzugriffe auf synchronisierte Tabellen außerhalb des Sync-Codes, Sonar S3358, S107 mit Baseline und unerreichbare Dateien melden und mit Exit 1 enden. Ausnahmen SHALL begründet im Werkzeug stehen; eine unnötige Ausnahme SHALL scheitern. `Verify-Mobile.ps1 -Phase FlutterChecks` SHALL die Prüfung ausführen.

#### Scenario: Domain importiert UI
- **GIVEN** eine Datei unter `apps/mobile/lib/domain` importiert eine Datei aus `lib/ui`
- **WHEN** `dart tools/dart-complexity/lints.dart apps/mobile` läuft
- **THEN** meldet es `layer_import` mit Datei und Zeile und endet mit Exit 1

#### Scenario: Neue Funktion mit acht Parametern
- **GIVEN** eine neue Funktion in `lib` mit acht Parametern, die nicht in `parameter_baseline.dart` steht
- **WHEN** die Prüfung läuft
- **THEN** meldet sie `max_parameters`; ein Eintrag der Baseline, der schrumpft, verlangt eine kleinere Zahl

### Requirement: Backend-Konventionen als Prüfung
Das Backend SHALL mit `AnalysisLevel latest-recommended` und Code-Style im Build bauen; Warnungen SHALL den Build abbrechen, Ausnahmen SHALL mit Grund in `.editorconfig` stehen. `tests/Gainer.ArchitectureTests` SHALL versiegelte Klassen, S3218, nicht öffentliche `const decimal`-Felder, den privaten Setter und Query-Filter von `UserId`, Schichtabhängigkeiten, `NoStore` an Controllern und Regeln für Integrationstests prüfen und jeden Verstoß mit Typ oder Datei melden.

#### Scenario: Nutzerbezogene Entität ohne Query-Filter
- **GIVEN** eine Entität mit `UserId` ist im EF-Modell nicht durch einen Query-Filter auf `UserId` isoliert, etwa weil sie `IUserOwnedEntity` nicht implementiert, und steht nicht auf der Ausnahmeliste der Anmeldung und Kontoverwaltung
- **WHEN** `dotnet test tests/Gainer.ArchitectureTests` läuft
- **THEN** schlägt ein Test fehl und nennt die Entität

#### Scenario: Ungenutzte Using-Direktive
- **GIVEN** eine Datei unter `src/` außerhalb der Migrationen enthält eine ungenutzte `using`-Direktive
- **WHEN** `dotnet build Gainer.slnx` läuft
- **THEN** bricht der Build mit IDE0005 ab, und `dotnet format style --diagnostics IDE0005` entfernt sie

### Requirement: Wöchentliche Mutationstests
`.github/workflows/mutation.yml` SHALL wöchentlich und manuell Stryker.NET mit der Konfiguration aus `tests/mutation/stryker-config.json` über `Gainer.Core` mit den Unit-Tests ausführen, den Bericht in die Job-Zusammenfassung schreiben und als Artefakt hochladen. Der Workflow SHALL keinen Pull Request blockieren.

#### Scenario: Überlebende Mutanten
- **GIVEN** der wöchentliche Lauf endet mit überlebenden Mutanten
- **WHEN** ein Mitwirkender die Job-Zusammenfassung liest
- **THEN** sieht er Datei, Zeile und Mutation jedes Überlebenden und schärft oder löscht den betroffenen Test

### Requirement: TLA+-Modell des Sync-Protokolls
`formal/sync` SHALL den Offline-Sync als TLA+-Modell beschreiben. `scripts/check_tla.sh` SHALL jede Konfiguration ohne Verletzung und Deadlock prüfen, für jeden abgeschalteten Schutz die erwartete Verletzung verlangen und bekannte Befunde als erwartete Verletzung führen. Der Job `formal` von `ci.yml` SHALL das Skript ausführen, wenn sich `formal/**` oder das Skript ändert.

#### Scenario: Schutz prüft nichts mehr
- **GIVEN** eine Modelländerung macht einen Schutzschalter wirkungslos
- **WHEN** `scripts/check_tla.sh` läuft
- **THEN** meldet die Gegenprobe dieses Schalters eine Abweichung und das Skript endet mit Exit 1

#### Scenario: Befund behoben
- **GIVEN** der Code und das Modell beheben einen bekannten Befund
- **WHEN** das Skript läuft
- **THEN** scheitert der erwartete Befundlauf, bis er aus dem Skript entfernt ist
