## ADDED Requirements

### Requirement: Review-Brief als Datei an den Reviewer
Der Aufrufer SHALL die Ausgabe von `review_brief.py` per Umleitung in `review-<issue>-brief-round<n>.md` im Temp-Verzeichnis schreiben, ohne Issue-Nummer in `review-<branch>-brief-round<n>.md`, und Ergänzungen ans Dateiende anhängen. Der Reviewer-Prompt SHALL nur den Dateipfad nennen und `cat <datei>` als ersten Schritt verlangen. Vor dem Start SHALL der Aufrufer prüfen, dass der Prompt weder `$(` noch spitze Platzhalter enthält. Das gilt für den nativen Subagent und für `delegate_task`.

#### Scenario: Runde mit Brief-Datei starten
- **GIVEN** der Aufrufer startet Runde n eines nativen Claude-Subagents oder eines `delegate_task`
- **WHEN** er den Reviewer-Prompt schreibt
- **THEN** liegt der Brief samt Ergänzungen in `review-<issue>-brief-round<n>.md` im Temp-Verzeichnis, der Prompt nennt den Pfad mit `cat` als erstem Schritt und enthält weder den Brieftext noch `$(`

#### Scenario: Prompt mit Shell-Substitution
- **GIVEN** ein entworfener Reviewer-Prompt enthält `$(Brief folgt)`
- **WHEN** der Aufrufer ihn vor dem Start prüft
- **THEN** startet er die Runde nicht mit diesem Prompt, sondern ersetzt die Stelle durch den Pfad der Brief-Datei

#### Scenario: Codex-Review derselben Runde
- **GIVEN** in derselben Runde laufen Claude- und Codex-Review
- **WHEN** der Aufrufer den Codex-Task startet
- **THEN** nennt dessen Prompt dieselbe Brief-Datei wie der Claude-Prompt

### Requirement: Bot-Befund zu Werkzeugverhalten vor dem Fix nachstellen
Ein Befund eines PR-Bots SHALL erst nach eigener Prüfung als bestätigt gelten. Behauptet er ein Verhalten eines Werkzeugs, etwa einen git-Konflikt, eine CLI-Ausgabe oder eine Eigenschaft einer GitHub Action, SHALL der Aufrufer es vor jedem Fix in einem Temp-Klon oder per kurzem Lauf nachstellen und Befehl samt Ergebnis in seiner Antwort nennen. Lässt es sich nicht nachstellen, SHALL er den Befund mit diesem Beleg ablehnen.

#### Scenario: Behaupteter git-Konflikt lässt sich nicht nachstellen
- **GIVEN** ein Bot meldet, ein späterer `git revert` des Archiv-Commits ende in einem modify/delete-Konflikt
- **WHEN** der Aufrufer den Revert in einem Temp-Klon nachstellt und kein Konflikt entsteht
- **THEN** lehnt er den Befund mit Befehl und Ergebnis ab, und es entsteht kein Fix-Commit

#### Scenario: Behauptetes Werkzeugverhalten bestätigt sich
- **GIVEN** ein Bot meldet eine fehlerhafte CLI-Ausgabe
- **WHEN** der Aufrufer den Aufruf nachstellt und die Ausgabe wie gemeldet ausfällt
- **THEN** behebt er den Fehler und nennt Befehl und Ergebnis in seiner Antwort
