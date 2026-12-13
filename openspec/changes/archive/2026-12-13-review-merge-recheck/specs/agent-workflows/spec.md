## ADDED Requirements

### Requirement: Merge-Nachprüfung nach Main-Merge
Ist der neue Head ein Merge von main auf einen vollständig geprüften Vor-Head, SHALL `review_brief.py --merge-of <vor-head> --prior <datei>` mechanisch prüfen, ob eine Merge-Nachprüfung möglich ist, und den Delta-Scope berechnen. Die Runde SHALL die Abdeckung des Vor-Heads samt Task-ID übernehmen und nur Delta-Dateien und von main geänderte Pflichtpfade prüfen. Ist eine Voraussetzung verletzt, SHALL der Brief die volle Runde mit Grund verlangen.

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

## MODIFIED Requirements

### Requirement: Regelabdeckung des unabhängigen Reviews
Der Review-Brief SHALL erforderliche Regeldateien einzeln nennen. Der Reviewer SHALL Lesen und Anwendung je Pfad bestätigen; der Aufrufer SHALL die Liste abgleichen. Fehlende Bestätigungen SHALL den Abschluss offen halten. Eine neue unabhängige Runde SHALL fehlende Regeln auf den betroffenen ursprünglichen Diff anwenden. Nur Belege desselben Heads SHALL kombinierbar sein, außer über eine Merge-Nachprüfung. Nachweislich fehlende optionale Einstiegsdateien SHALL keine Pflichtlücke erzeugen.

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

### Requirement: Review-Brief per Skript
Der Code-Review-Skill SHALL den Brief jeder Review-Runde mit `review_brief.py` aus Basis, Head und Level erzeugen. Der Brief SHALL beide SHAs, den vollständigen Diff, die Pflicht zum Lesen jeder geänderten Datei am Head (außer im Abschnitt Merge-Nachprüfung), die Dateiliste und jede Pflicht-Instruction einzeln nennen, deren `paths:` eine geänderte Datei trifft, fehlende Einstiegsdateien mit Existenzvermerk. Folgerunden SHALL ihn mit `--prior` neu erzeugen.

#### Scenario: Mobile-Datei im Diff
- **GIVEN** der Diff zwischen Basis und Head ändert `apps/mobile/lib/a.dart` und `.agents/skills/x/SKILL.md`
- **WHEN** der Agent `review_brief.py --base <basis> --head <head> --level medium` aufruft
- **THEN** nennt der Brief `mobile.instructions.md`, `agent-config.instructions.md`, `code-review.instructions.md` und `security.instructions.md` als Pflichtpfade, nicht aber `backend.instructions.md`, und vermerkt ein fehlendes `AGENTS.md` als „fehlt (geprüft)“

#### Scenario: Folgerunde mit bisherigen Befunden
- **GIVEN** eine Vorrunde hat Befunde geliefert, und der Agent hat sie mit seinen Antworten in einer Datei im Temp-Verzeichnis abgelegt
- **WHEN** er für den neuen Head `review_brief.py --base <basis> --head <neuer-head> --level low --prior <datei>` aufruft
- **THEN** nennt der Brief den vollständigen Diff Basis..neuer Head, verlangt das Lesen jeder Datei der Dateiliste am neuen Head und enthält den Inhalt der Datei unter „Bisherige Befunde und Antworten“

#### Scenario: Ungültige Eingabe
- **GIVEN** eine unbekannte Revision oder eine `--prior`-Datei außerhalb von Arbeits- und Temp-Verzeichnis
- **WHEN** der Agent das Skript aufruft
- **THEN** endet es mit Exit 1 und einer Meldung auf stderr, ohne einen Brief auszugeben

