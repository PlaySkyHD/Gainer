## RENAMED Requirements

- FROM: `### Requirement: Review-Fallback bei parent_not_active`
- TO: `### Requirement: Claude-Review als nativer Subagent in T3`

## MODIFIED Requirements

### Requirement: Claude-Review als nativer Subagent in T3
In T3 SHALL code-review das Claude-Review als nativen Claude-Subagent im Vordergrund ohne Modell-Override starten, wenn das per Live-Katalog gewählte Claude-Modell das Modell der eigenen Sitzung ist oder `delegate_task` mit `parent_not_active` ablehnt, und Methode, Modell-ID und Subagent-ID ausweisen. Sonst SHALL es `delegate_task` mit dem Katalogmodell nutzen. Jede Folgerunde SHALL ein neuer Subagent oder Task sein. `canRunChildTask` SHALL nicht als Verfügbarkeitsbeleg gelten.

#### Scenario: Katalogmodell ist das Sitzungsmodell
- **GIVEN** code-review läuft in T3 und das per Live-Katalog gewählte Claude-Modell ist das Modell der eigenen Sitzung
- **WHEN** eine Review-Runde startet
- **THEN** startet der Workflow zuerst den Codex-Task und danach den nativen Claude-Subagent im Vordergrund ohne Modell-Override; der Bericht nennt Methode, Modell-ID der Sitzung und Subagent-ID

#### Scenario: Katalogmodell weicht vom Sitzungsmodell ab
- **GIVEN** code-review läuft in T3 und das gewählte Claude-Modell ist nicht das Modell der eigenen Sitzung
- **WHEN** eine Review-Runde startet
- **THEN** legt der Workflow den Review-Task über `delegate_task` mit dem Katalogmodell und einer bei Retries stabilen Request-ID an und hält die Task-ID nach

#### Scenario: delegate_task aus nativem Subagent
- **GIVEN** ein Delivery-Lauf läuft als nativer Claude-Subagent eines T3-Threads und `orchestrator_capabilities` meldet `canRunChildTask: true`
- **WHEN** code-review den Review-Task über `delegate_task` anlegt und die Antwort `parent_not_active` lautet
- **THEN** startet der Workflow einen nativen Claude-Subagent mit demselben Brief, weist Methode und Subagent-ID aus und gibt kein Eigenreview als unabhängige Prüfung aus

#### Scenario: Folgerunde im Fallback
- **GIVEN** eine frühere Review-Runde lief als nativer Claude-Subagent, nach der Modellwahl oder als Fallback bei `parent_not_active`
- **WHEN** nach Überarbeitung eine weitere Runde startet
- **THEN** startet ein neuer nativer Subagent mit Originalbrief, bisherigen Befunden, Antworten und offenen Einwänden; der vorherige Subagent wird nicht fortgesetzt, und eine Request-ID ist nur für `delegate_task` nötig

### Requirement: Unabhängiges Claude-Code-Review
Implementierungs- und PR-Workflows SHALL vor dem Push beziehungsweise nach PR-Erstellung ein unabhängiges Claude-Code-Review über den registrierten code-review-Einstieg ausführen. gainer-review SHALL ergänzende Repository-Regeln liefern und diese Prüfung nicht ersetzen. Fehlende Claude-Verfügbarkeit SHALL den Review-Abschluss blockieren.

#### Scenario: Repository-Regeln allein sind kein Review
- **GIVEN** die Gainer-Review-Regeln wurden geladen, aber keine unabhängige Claude-Prüfung abgeschlossen
- **WHEN** der Workflow die Merge-Bereitschaft bewertet
- **THEN** bleibt der Review offen; grüne CI oder ein Eigenreview reichen nicht aus.

#### Scenario: Claude-Prüfung nach Überarbeitung
- **GIVEN** Claude hat einen früheren PR-Head geprüft und der Autor hat Befunde bearbeitet
- **WHEN** eine weitere Review-Runde startet
- **THEN** erhält ein neuer Review-Task oder nativer Subagent den Originalauftrag, bisherigen Befunde, Antworten und offenen Einwände sowie den aktuellen Head; die tatsächliche Abdeckung wird ausgewiesen.

### Requirement: Regelabdeckung des unabhängigen Reviews
Der Review-Brief SHALL erforderliche Regeldateien einzeln nennen. Der Reviewer SHALL Lesen und Anwendung je Pfad bestätigen; der Aufrufer SHALL die Liste abgleichen. Fehlende Bestätigungen SHALL den Abschluss offen halten. Eine neue unabhängige Runde SHALL fehlende Regeln auf den betroffenen ursprünglichen Diff anwenden. Nur Belege desselben Heads SHALL kombinierbar sein, außer über eine Merge-Nachprüfung. Nachweislich fehlende optionale Einstiegsdateien SHALL keine Pflichtlücke erzeugen.

#### Scenario: Vollständige Regel- und Diff-Abdeckung
- **GIVEN** ein unabhängiger Bericht belegt Provider/Modell, Task- oder Subagent-ID, aktuellen Head, vollständigen Diff und Befunde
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
- **WHEN** eine neue read-only Review-Runde mit eigener Task- oder Subagent-ID und, bei `delegate_task`, eigener, bei Retries stabiler Request-ID den Originalbrief, Basis/Head, vollständigen Diff-Scope, bisherige Befunde/Antworten, offene Einwände, Abdeckung und fehlende Regeln erhält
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

