## ADDED Requirements

### Requirement: Lokale Sonar-Nachbildung gegen die main-Analyse
Plant ein Issue eine lokale Sonar-Nachbildung wie `scripts/check_sonar_python.py`, SHALL das Refinement ihre Treffer auf `origin/main` gegen die main-Analyse prüfen: `api/issues/search` mit `componentKeys=<key>:<pfad>` und `rules`, Keys `playskyhd_gainer_backend` oder `playskyhd_gainer_app`, Key und Pfad vorher per `api/components/show` belegt, da ein unbekannter Key still `total 0` liefert. Eine Abweichung SHALL es samt Entscheidung im Issue festhalten.

#### Scenario: Nachbildung trifft eine Zeile, die Sonar nicht meldet
- **GIVEN** die geplante Nachbildung trifft auf `origin/main` eine Bestandszeile, die die main-Analyse nicht meldet
- **WHEN** das Refinement die Treffer abgleicht
- **THEN** belegt es Key und Pfad per `api/components/show`, zitiert die leere Antwort von `api/issues/search` und hält Abweichung und Entscheidung im Issue fest
