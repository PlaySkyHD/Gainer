## ADDED Requirements

### Requirement: Reviewer je Runde in der Prior-Datei
Jeder Abschnitt der Prior-Datei SHALL mit `Reviewer: ` beginnen und je Reviewer Provider, Modell und Task- oder Subagent-ID nennen, einen ausgefallenen Reviewer mit Grund. `<head>` in der Überschrift SHALL die volle SHA oder ihre ersten mindestens 7 Zeichen sein. Bei `--fix-of` und `--merge-of` SHALL `review_brief.py` mit Exit 1 enden, wenn der Abschnitt des Vor-Heads oder seine Reviewer-Zeile fehlt.

#### Scenario: Kette über mehrere Runden
- **GIVEN** die Prior-Datei enthält die Abschnitte der Runden 1 bis 3 mit je einer Reviewer-Zeile
- **WHEN** der Agent den Brief mit `--fix-of` oder `--merge-of` und dem Head einer dieser Runden erzeugt
- **THEN** findet das Skript den Abschnitt über die volle oder gekürzte SHA und gibt den Brief mit allen Abschnitten aus

#### Scenario: Vergessene Runde
- **GIVEN** die Prior-Datei enthält keinen Abschnitt mit der SHA des Vor-Heads
- **WHEN** der Agent den Brief mit `--fix-of <vor-head>` oder `--merge-of <vor-head>` erzeugt
- **THEN** endet das Skript mit Exit 1, nennt auf stderr den fehlenden Abschnitt samt Vor-Head und gibt keinen Brief aus

#### Scenario: Abschnitt ohne Reviewer
- **GIVEN** der Abschnitt des Vor-Heads beginnt direkt mit den Befunden
- **WHEN** der Agent den Brief mit `--fix-of <vor-head>` erzeugt
- **THEN** endet das Skript mit Exit 1 und nennt die fehlende Zeile `Reviewer: `

## MODIFIED Requirements

### Requirement: Review-Stand je Runde als Datei sichern
Direkt nach der Triage jeder Review-Runde SHALL der Aufrufer deren Befunde (Kennung, Datei/Zeile, Kurztext, Head) und seine Antworten (behoben mit Commit, belassen mit Grund) in `review-<issue>-prior.md` im Temp-Verzeichnis nach `tempfile.gettempdir()` schreiben, ohne Issue-Nummer `review-<branch>-prior.md` (`/` im Branchnamen als `-`). Jede Runde SHALL einen Abschnitt `## Runde <n> (<head>)` anhängen, Runde 1 dafür die Datei anlegen. Die Datei SHALL das `--prior` der nächsten Runde sein.

#### Scenario: Folgerunde nach Kontext-Zusammenfassung
- **GIVEN** der Aufrufer hat Runde 1 triagiert und Befunde und Antworten in `review-<issue>-prior.md` im Temp-Verzeichnis gesichert, danach wurde der Kontext zusammengefasst
- **WHEN** er Runde 2 vorbereitet
- **THEN** erzeugt er den Brief mit `review_brief.py --prior` auf diese Datei, ohne das eigene Transkript zu durchsuchen

#### Scenario: Weitere Runde hängt an
- **GIVEN** die Datei enthält den Stand der Runden 1 und 2
- **WHEN** der Aufrufer Runde 3 triagiert hat
- **THEN** hängt er einen Abschnitt `## Runde 3 (<head>)` mit deren Befunden und Antworten an, ohne die früheren Abschnitte zu ändern
