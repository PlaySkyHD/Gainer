## ADDED Requirements

### Requirement: Regelabdeckung des unabhängigen Reviews
Der Review-Brief SHALL erforderliche Regeldateien einzeln nennen. Der Reviewer SHALL Lesen und Anwendung je Pfad bestätigen; der Aufrufer SHALL die Liste abgleichen. Fehlende Bestätigungen SHALL den Abschluss offen halten. Eine neue unabhängige Runde SHALL fehlende Regeln auf den betroffenen ursprünglichen Diff anwenden. Nur Belege desselben Heads SHALL kombinierbar sein. Nachweislich fehlende optionale Einstiegsdateien SHALL keine Pflichtlücke erzeugen.

#### Scenario: Vollständige Regel- und Diff-Abdeckung
- **GIVEN** ein unabhängiger Bericht belegt Provider/Modell, Task-ID, aktuellen Head, vollständigen Diff und Befunde
- **WHEN** er Lesen und Anwendung jeder erforderlichen Regeldatei je Pfad bestätigt und der Aufrufer die Pflichtliste abgleicht
- **THEN** ist der Review-Abschluss bei fehlenden offenen Befunden möglich

#### Scenario: Agent-Config ausdrücklich nicht gelesen
- **GIVEN** der Reviewer hat den vollständigen Diff geprüft und meldet keine Befunde, aber Agent-Config ausdrücklich nicht gelesen
- **WHEN** der Aufrufer den Abschluss bewertet
- **THEN** bleibt das Review trotz grüner CI und ergänzendem Eigenreview unvollständig

#### Scenario: Security-Bestätigung fehlt
- **GIVEN** der Bericht erwähnt die erforderliche Security-Datei nicht oder bestätigt die Regeln nur pauschal
- **WHEN** der Aufrufer Pflichtliste und Bericht abgleicht
- **THEN** bleibt die Regelabdeckung offen

#### Scenario: Gezielte unabhängige Nachprüfung am selben Head
- **GIVEN** unabhängige Diff-Abdeckung am Head H liegt vor, aber eine erforderliche Regelbestätigung fehlt
- **WHEN** eine neue read-only Review-Task-Runde mit eigener Task-ID und eigener, bei Retries stabiler Request-ID den Originalbrief, Basis/Head, vollständigen Diff-Scope, bisherige Befunde/Antworten, offene Einwände, Abdeckung und fehlende Regeln erhält
- **THEN** liest sie die fehlenden Regeln und prüft den davon betroffenen Code des ursprünglichen vollständigen Diffs an H; zusammen dürfen die Berichte Pflichtliste und vollständigen Diff abdecken, ohne ein altes Kind fortzusetzen

#### Scenario: Nachlesen allein genügt nicht
- **GIVEN** eine Folgerunde bestätigt nur das Lesen der zuvor fehlenden Regeldatei
- **WHEN** der Aufrufer keine Anwendung auf den betroffenen ursprünglichen Diff belegen kann
- **THEN** bleibt der Abschluss offen

#### Scenario: Neuer Head verhindert zusammengesetzten Abschluss
- **GIVEN** bisherige Abdeckung gilt für Head H
- **WHEN** eine Nachprüfung inzwischen Head H2 prüft
- **THEN** werden Belege von H und H2 nicht zusammengesetzt; die bisherigen Regeln zur erneuten Prüfung am aktuellen Head gelten

#### Scenario: Optionale Einstiegsdatei fehlt nachweislich
- **GIVEN** eine optionale Root-AGENTS-Datei existiert im Repository nicht
- **WHEN** der Brief dies vorab mit Existenzprüfung vermerkt
- **THEN** wird keine Lesebestätigung dieser Datei verlangt; vorhandene und als Pflicht benannte Instructions bleiben erforderlich

#### Scenario: Erforderliche Datei bleibt unlesbar
- **GIVEN** eine tatsächlich erforderliche Regeldatei ist unlesbar
- **WHEN** die Ursache nicht behoben werden kann
- **THEN** bleibt die Lücke als Review-Blocker sichtbar; fehlende Claude-Verfügbarkeit erlaubt ebenfalls keinen Ersatz durch Eigenreview
