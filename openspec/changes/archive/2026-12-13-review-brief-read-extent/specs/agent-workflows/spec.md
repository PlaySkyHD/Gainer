## ADDED Requirements

### Requirement: Leseumfang im Review-Brief
Der Review-Brief SHALL für Hauptspecs (`openspec/specs/<capability>/spec.md`) unabhängig von ihrer Größe einen Spec-Umfang und für übrige Textdateien mit mindestens 1.500 Zeilen am Head einen Hunk-Umfang an den Eintrag der Dateiliste und des Delta-Scopes schreiben. Gelöschte Dateien behalten nur ihren Löschvermerk, Binärdateien erhalten keinen Größenvermerk. Der ausgewiesene Umfang SHALL als vollständige Diff-Abdeckung gelten; übrige Dateien bleiben ganz zu lesen.

#### Scenario: Hauptspec im Diff
- **GIVEN** der Diff ändert `openspec/specs/x/spec.md` mit mindestens 1.500 Zeilen am Head und eine kleine Datei `a.py`
- **WHEN** der Agent den Brief erzeugt
- **THEN** trägt nur der Spec-Eintrag den Spec-Umfang mit `openspec validate --specs --strict` und keinen Hunk-Umfang, und das Berichtsformat lässt „im Spec-Umfang gelesen“ als vollständige Abdeckung zu

#### Scenario: Große Datei im Diff
- **GIVEN** der Diff ändert eine Textdatei mit 1.500 Zeilen am Head, eine mit 1.499 Zeilen und eine Binärdatei über der Schwelle
- **WHEN** der Agent den Brief erzeugt
- **THEN** trägt nur die erste den Hunk-Umfang mit ihrer Zeilenzahl, und das Berichtsformat lässt „im Hunk-Umfang gelesen“ als vollständige Abdeckung zu

#### Scenario: Gelöschte große Datei
- **GIVEN** der Diff löscht eine Hauptspec und eine Datei, die an der Basis mindestens 1.500 Zeilen hatte
- **WHEN** der Agent den Brief erzeugt
- **THEN** tragen beide Einträge nur „(am Head gelöscht, nur im Diff prüfen)“

## MODIFIED Requirements

### Requirement: Review-Brief per Skript
Der Code-Review-Skill SHALL den Brief jeder Review-Runde mit `review_brief.py` aus Basis, Head und Level erzeugen. Der Brief SHALL beide SHAs, den vollständigen Diff, die Pflicht zum Lesen jeder geänderten Datei am Head (außer im Abschnitt Merge-Nachprüfung; mit Vermerk im ausgewiesenen Umfang), die Dateiliste und jede Pflicht-Instruction einzeln nennen, deren `paths:` eine geänderte Datei trifft, fehlende Einstiegsdateien mit Existenzvermerk. Folgerunden SHALL ihn mit `--prior` neu erzeugen.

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
