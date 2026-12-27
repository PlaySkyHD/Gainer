## ADDED Requirements

### Requirement: Geprüfter API-Pfad vor dem Start von gh

`gh_api` in `scripts/pr_wait.py` SHALL nur den Pfad `user` und Pfade unter `repos/` aus Wortzeichen und `. / ? & = + @ # % : , -` an `gh api` übergeben. Jeden anderen Pfad SHALL die Funktion mit `ValueError` ablehnen, bevor `gh` startet. Das gilt für alle Skripte, die sie nutzen.

#### Scenario: Option statt Pfad
- **GIVEN** ein Aufrufer übergibt `--hostname=evil.example`, eine URL oder einen Pfad mit Leerzeichen
- **WHEN** `gh_api` ihn erhält
- **THEN** wirft die Funktion `ValueError`, und `gh` startet nicht

#### Scenario: Zeitstempel in der Abfrage
- **GIVEN** der Pfad `repos/o/r/issues/comments?since=2026-12-01T12:00:00Z&per_page=100`
- **WHEN** `gh_api` ihn erhält
- **THEN** startet `gh api` mit genau diesem Pfad
