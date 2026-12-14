## ADDED Requirements

### Requirement: Review-Stand je Runde als Datei sichern
Direkt nach der Triage jeder Review-Runde SHALL der Aufrufer deren Befunde (Kennung, Datei/Zeile, Kurztext, Head) und seine Antworten (behoben mit Commit, belassen mit Grund) in `review-<issue>-prior.md` im Temp-Verzeichnis nach `tempfile.gettempdir()` schreiben, ohne Issue-Nummer `review-<branch>-prior.md` (`/` im Branchnamen als `-`). Runde 1 SHALL die Datei anlegen, jede weitere Runde einen Abschnitt `## Runde <n> (<head>)` anhängen. Die Datei SHALL das `--prior` der nächsten Runde sein.

#### Scenario: Folgerunde nach Kontext-Zusammenfassung
- **GIVEN** der Aufrufer hat Runde 1 triagiert und Befunde und Antworten in `review-<issue>-prior.md` im Temp-Verzeichnis gesichert, danach wurde der Kontext zusammengefasst
- **WHEN** er Runde 2 vorbereitet
- **THEN** erzeugt er den Brief mit `review_brief.py --prior` auf diese Datei, ohne das eigene Transkript zu durchsuchen

#### Scenario: Weitere Runde hängt an
- **GIVEN** die Datei enthält den Stand der Runden 1 und 2
- **WHEN** der Aufrufer Runde 3 triagiert hat
- **THEN** hängt er einen Abschnitt `## Runde 3 (<head>)` mit deren Befunden und Antworten an, ohne die früheren Abschnitte zu ändern
