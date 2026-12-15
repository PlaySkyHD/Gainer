## ADDED Requirements

### Requirement: Fix-Nachprüfung nach Korrektur eines Befunds
Folgt der Head nur aus Fix-Commits ohne Merge auf einen vollständig geprüften Vor-Head bei gleicher Merge-Basis, SHALL `review_brief.py --fix-of <vor-head> --prior <datei>` das mechanisch prüfen und den Diff Vor-Head..Head als Delta-Scope nennen. Claude und Codex SHALL nur dieses Delta prüfen und die Abdeckung des Vor-Heads übernehmen; der Head gilt danach als vollständig geprüft. Ist eine Voraussetzung verletzt, SHALL der Brief die volle Runde mit Grund verlangen.

#### Scenario: Fix-Commit auf geprüften Vor-Head
- **GIVEN** Vor-Head V ist vollständig geprüft, und Head H folgt aus einem Fix-Commit auf V, der eine von mehreren PR-Dateien ändert
- **WHEN** der Agent `review_brief.py --base origin/main --head H --fix-of V --prior <datei>` aufruft
- **THEN** ersetzt der Abschnitt „Fix-Nachprüfung“ den Review-Scope, nennt Vor-Head, Head und genau die Dateien aus `git diff V H` als Delta-Scope, und die übrigen PR-Dateien stehen nicht im Prüfauftrag

#### Scenario: Main-Merge zwischen Vor-Head und Head
- **GIVEN** zwischen V und H liegt ein Merge-Commit, die Merge-Basis hat sich geändert, V ist kein Vorfahr von H oder V ist gleich H
- **WHEN** der Agent `--fix-of V` angibt
- **THEN** verlangt der Brief die volle Runde und nennt im Abschnitt „Fix-Nachprüfung nicht möglich: <Grund>“ die verletzte Voraussetzung

#### Scenario: Fix-Nachprüfung ohne bisherige Befunde oder mit Merge-Nachprüfung
- **GIVEN** der Agent gibt `--fix-of` ohne `--prior` oder zusammen mit `--merge-of` an
- **WHEN** er das Skript aufruft
- **THEN** endet es mit Exit 1 und einer Meldung auf stderr, ohne einen Brief auszugeben

#### Scenario: Main-Merge auf einen per Fix-Nachprüfung geprüften Head
- **GIVEN** Head H ist per Fix-Nachprüfung vollständig geprüft, und H2 merged main in H
- **WHEN** der Agent `--merge-of H` angibt
- **THEN** ist die Merge-Nachprüfung möglich, und ihr Text nennt einen per Merge- oder Fix-Nachprüfung belegten Vor-Head als vollständig geprüft

## MODIFIED Requirements

### Requirement: Regelabdeckung des unabhängigen Reviews
Der Review-Brief SHALL erforderliche Regeldateien einzeln nennen. Der Reviewer SHALL Lesen und Anwendung je Pfad bestätigen; der Aufrufer SHALL die Liste abgleichen. Fehlende Bestätigungen SHALL den Abschluss offen halten. Eine neue unabhängige Runde SHALL fehlende Regeln auf den betroffenen ursprünglichen Diff anwenden. Nur Belege desselben Heads SHALL kombinierbar sein, außer über Merge- oder Fix-Nachprüfung. Nachweislich fehlende optionale Einstiegsdateien SHALL keine Pflichtlücke erzeugen.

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
- **THEN** werden Belege von H und H2 nicht zusammengesetzt; die bisherigen Regeln zur erneuten Prüfung am aktuellen Head gelten; ausgenommen sind eine Merge-Nachprüfung nach „Merge-Nachprüfung nach Main-Merge“ und eine Fix-Nachprüfung nach „Fix-Nachprüfung nach Korrektur eines Befunds“, die die Abdeckung von H übernehmen

#### Scenario: Optionale Einstiegsdatei fehlt nachweislich
- **GIVEN** eine optionale Root-AGENTS-Datei existiert im Repository nicht
- **WHEN** der Brief dies vorab mit Existenzprüfung vermerkt
- **THEN** wird keine Lesebestätigung dieser Datei verlangt; vorhandene und als Pflicht benannte Instructions bleiben erforderlich

#### Scenario: Erforderliche Datei bleibt unlesbar
- **GIVEN** eine tatsächlich erforderliche Regeldatei ist unlesbar
- **WHEN** die Ursache nicht behoben werden kann
- **THEN** bleibt die Lücke als Review-Blocker sichtbar; fehlende Claude-Verfügbarkeit erlaubt ebenfalls keinen Ersatz durch Eigenreview


### Requirement: Review-Brief per Skript
Der Code-Review-Skill SHALL den Brief jeder Review-Runde mit `review_brief.py` aus Basis, Head und Level erzeugen. Der Brief SHALL beide SHAs, den vollständigen Diff, die Pflicht zum Lesen jeder geänderten Datei am Head (außer in Merge- oder Fix-Nachprüfung; mit Vermerk im ausgewiesenen Umfang), die Dateiliste und jede Pflicht-Instruction einzeln nennen, deren `paths:` eine geänderte Datei trifft, fehlende Einstiegsdateien mit Existenzvermerk. Folgerunden SHALL ihn mit `--prior` neu erzeugen.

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

