## ADDED Requirements

### Requirement: Review-Brief per Skript
Der Code-Review-Skill SHALL den Brief jeder Review-Runde mit `review_brief.py` aus Basis, Head und Level erzeugen. Der Brief SHALL beide SHAs, den vollständigen Diff, die Pflicht zum Lesen jeder geänderten Datei am Head, die Dateiliste und jede Pflicht-Instruction einzeln nennen, deren `paths:` eine geänderte Datei trifft, fehlende Einstiegsdateien mit Existenzvermerk. Folgerunden SHALL ihn mit `--prior` neu erzeugen.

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
