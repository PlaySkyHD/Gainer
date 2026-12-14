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


### Requirement: Zusätzliches Codex-Review je Runde
code-review SHALL in T3 in jeder Runde parallel zum Claude-Review einen read-only Codex-Task mit demselben Brief starten, das Modell aus dem Live-Katalog ohne feste Modell-ID wählen und erst nach Abschluss beider Reviews die Befunde beider triagieren. Ist Codex nicht verfügbar, SHALL der Grund belegt werden; das blockiert nicht, und das Claude-Review bleibt Pflicht. Der Merge verlangt das Codex-Review am aktuellen Head oder diesen Beleg.

#### Scenario: Codex ist verfügbar
- **GIVEN** der Live-Katalog in T3 enthält einen Codex-Provider, der Child-Tasks ausführen kann
- **WHEN** code-review eine Runde für einen Head startet
- **THEN** laufen Claude- und Codex-Review parallel mit demselben Brief, und der Aufrufer triagiert die Befunde beider erst nach Abschluss beider Reviews

#### Scenario: Codex ist nicht verfügbar
- **GIVEN** kein Codex-Provider ist im Katalog, der Codex-Task scheitert oder delegate_task ist nicht nutzbar
- **WHEN** code-review die Runde abschließt
- **THEN** wird das Fehlen mit Grund belegt, der Merge ist dadurch nicht blockiert, und das Claude-Review bleibt Pflicht

#### Scenario: Neuer Head
- **GIVEN** nach einer Review-Runde entsteht durch Fixes ein neuer Head
- **WHEN** die nächste Runde startet
- **THEN** laufen Claude- und Codex-Review am neuen Head erneut

### Requirement: Merge-Nachprüfung nach Main-Merge
Ist der neue Head ein Merge von main auf einen vollständig geprüften Vor-Head, SHALL `review_brief.py --merge-of <vor-head> --prior <datei>` mechanisch prüfen, ob eine Merge-Nachprüfung möglich ist, und den Delta-Scope berechnen. Die Runde SHALL die Abdeckung des Vor-Heads samt Task- oder Subagent-ID übernehmen und nur Delta-Dateien und von main geänderte Pflichtpfade prüfen. Ist eine Voraussetzung verletzt, SHALL der Brief die volle Runde mit Grund verlangen.

#### Scenario: Konfliktfreier Merge mit gleicher PR-Änderung
- **GIVEN** Head H ist ein konfliktfreier Merge von main in den Vor-Head V, und main hat keine PR-Datei geändert
- **WHEN** der Agent `review_brief.py --base origin/main --head H --merge-of V --prior <datei>` aufruft
- **THEN** ersetzt der Abschnitt „Merge-Nachprüfung“ den Review-Scope, nennt Vor-Head, alte und neue Basis und die von main geänderten Dateien und verlangt nicht, die PR-Dateien erneut zu lesen

#### Scenario: Anhänge-Konflikt in einer Hauptspec
- **GIVEN** PR und main hängen je eine Anforderung an `openspec/specs/<cap>/spec.md` an, der Merge löst den Konflikt mit beiden Blöcken, und eine weitere PR-Datei bleibt unverändert
- **WHEN** der Agent die Merge-Nachprüfung erzeugt
- **THEN** enthält der Delta-Scope nur die Spec-Datei mit den Gründen Remerge-Diff und Main-Änderung; die übrigen PR-Dateien übernehmen die Abdeckung des Vor-Heads

#### Scenario: Binärdatei mit anderem Inhalt
- **GIVEN** der Merge-Commit enthält eine PR-Binärdatei mit anderem Inhalt als der Vor-Head
- **WHEN** der Agent die Merge-Nachprüfung erzeugt
- **THEN** steht die Binärdatei im Delta-Scope

#### Scenario: Fix-Commit nach dem Merge oder Merge eines anderen Branches
- **GIVEN** der Head ist kein Merge-Commit mit Vor-Head als erstem und main-Basis als zweitem Elternteil
- **WHEN** der Agent `--merge-of` angibt
- **THEN** verlangt der Brief die volle Runde und nennt im Abschnitt „Merge-Nachprüfung nicht möglich: <Grund>“ die verletzte Voraussetzung

#### Scenario: Merge-Nachprüfung ohne bisherige Befunde
- **GIVEN** der Agent gibt `--merge-of` ohne `--prior` an
- **WHEN** er das Skript aufruft
- **THEN** endet es mit Exit 1 und einer Meldung auf stderr, ohne einen Brief auszugeben
