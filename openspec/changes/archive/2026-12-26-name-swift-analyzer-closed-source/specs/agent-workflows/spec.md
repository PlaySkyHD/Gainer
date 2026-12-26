## MODIFIED Requirements

### Requirement: Sonar-Regelquelle im Refinement
Hängt ein erwartetes Ergebnis vom Verhalten einer Sonar-Regel ab, SHALL das Refinement es aus dem Quellcode des Analyzers belegen, nicht aus einem einzelnen Befund: Plugin-Version aus `api/plugins/installed`, Check-Klasse über die Code-Suche in `SonarSource/sonar-python`, `sonar-dotnet` oder `sonar-analyzer-commons`, zitiert mit Ref und Zeilen. Für Dart und Swift, deren Analyzer nicht quelloffen sind, SHALL es Parameter aus `api/rules/show` lesen und unbelegtes Verhalten als offene Frage führen.

#### Scenario: Regex-Regel aus einem Einzelbefund abgeleitet
- **GIVEN** ein agent-retro-Issue leitet die Regel für `python:S6395` aus einem einzelnen Befund ab
- **WHEN** das Refinement das Verhalten belegt
- **THEN** liest es Check-Klasse und Finder am Ref der laufenden Plugin-Version (bei sonar-python `master` mit SHA und pom-Version), zitiert Pfad und Zeilen und passt die Regel an, wenn der Quellcode mehr oder weniger meldet

#### Scenario: Dart-Regel ohne Quellcode
- **GIVEN** ein Issue erwartet ein bestimmtes Verhalten einer `dart:`-Regel
- **WHEN** `api/rules/show` nur Parameter wie einen Schwellwert liefert und keine beobachteten Befunde das erwartete Verhalten belegen
- **THEN** übernimmt es die Parameter als belegt, führt das Verhalten als offene Frage und setzt das Issue nicht auf `ready`

#### Scenario: Ref aus dem Dateinamen des Plugins
- **GIVEN** `api/plugins/installed` liefert für `csharpenterprise` `version` `10.38 (build 16364)` und `filename` `sonar-csharp-enterprise-plugin-10.38.0.16364.jar`
- **WHEN** das Refinement die Check-Klasse in `SonarSource/sonar-dotnet` liest
- **THEN** nutzt es den Tag `10.38.0.16364` aus `filename` als Ref, nicht `version`

#### Scenario: Swift-Regel über Befunde eines PRs
- **GIVEN** ein Issue erwartet ein bestimmtes Verhalten von `swift:S1186`, und die Befunde bestanden nur in einem PR
- **WHEN** das Refinement das Verhalten belegt
- **THEN** fragt es `api/issues/search` mit `pullRequest=<n>` ab und zitiert die Befunde, auch behobene, mit Datei und Zeile

#### Scenario: Leere Abfrage zu einem PR ohne Analyse
- **GIVEN** `api/issues/search` liefert mit `pullRequest=<n>` `total 0`
- **WHEN** `api/project_pull_requests/list` diesen PR nicht führt
- **THEN** gilt das Verhalten als unbelegt, nicht als „kein Befund“
