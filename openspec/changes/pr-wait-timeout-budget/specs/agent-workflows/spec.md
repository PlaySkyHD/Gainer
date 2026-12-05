## MODIFIED Requirements

### Requirement: PR-Wartefallback ohne T3
Ohne T3-Watch SHALL ein Lauf vor dem ersten `scripts/pr_wait.py`-Aufruf einen UTC-Cursor festhalten, jedem Aufruf als `--since` übergeben und nur auf den `--since`-Wert eines Berichts mit bearbeiteten Kommentaren vorrücken. Er SHALL per Hintergrund-Handle, begrenztem Vordergrundlauf oder `--once` mit Übergabe warten, ohne eigene Prozess-Watcher (`pgrep -f`, Shell-Schleife, PID-Datei). Pausen SHALL auf die `--timeout`-Restzeit gekappt sein. Ein Timeout SHALL nie als bereit gelten.

#### Scenario: Kommentar zwischen zwei Warteabschnitten
- **GIVEN** ein erster Warteabschnitt mit `--since t1` endet mit Timeout, danach schreibt ein Reviewer zur Zeit t2 einen Kommentar
- **WHEN** der Lauf den zweiten Abschnitt zur Zeit t3 erneut mit `--since t1` startet
- **THEN** meldet der Helfer den Kommentar als Handlung.

#### Scenario: Agent muss aktiv bleiben
- **GIVEN** ein delegierter Lauf ohne T3 muss bis zum Ende der CI aktiv bleiben
- **WHEN** er wartet
- **THEN** führt er begrenzte Vordergrundläufe mit `--timeout` in ganzen Minuten und festem `--since` aus und sucht keine PID per `pgrep -f`.

#### Scenario: Weder Hintergrund noch Vordergrundlauf möglich
- **GIVEN** die Umgebung unterstützt weder Hintergrundausführung über Aufrufe hinweg noch einen Minutenlauf
- **WHEN** der Lauf auf den PR warten soll
- **THEN** prüft er einmal mit `--once --since <cursor>` und übergibt den wartenden Zustand mit Cursor und Head als Wiederaufnahmepunkt.

#### Scenario: Letzte Pause wird auf die Restzeit gekappt
- **GIVEN** `--timeout 1 --interval 50` und ein PR, dessen Snapshots sofort und dauerhaft pending lesen
- **WHEN** der Helfer wartet
- **THEN** schläft er 50 s und danach 10 s, startet Snapshots bei 0, 50 und 60 s und endet nach dem Snapshot bei 60 s mit dem pending-Bericht und Exit 3.

#### Scenario: Langsamer Snapshot ist der Abschluss
- **GIVEN** `--timeout 1` und ein Snapshot, dessen Lesen bei 0 s beginnt und bei 61 s endet
- **WHEN** er pending liefert
- **THEN** endet der Helfer sofort mit Exit 3, ohne Pause und ohne weiteren Snapshot; liefert derselbe Snapshot frisch bereit oder Handlung, endet er mit Exit 0 beziehungsweise 1.

#### Scenario: Lesefehler an der Deadline
- **GIVEN** `--timeout 1 --interval 50` und ein PR, dessen Lesen dauerhaft fehlschlägt
- **WHEN** der Helfer wartet
- **THEN** versucht er bei 0, 50 und 60 s zu lesen und endet nach dem Fehlversuch bei 60 s mit „not readable“ und Exit 2, ohne weiteren Schlaf oder Retry und ohne einen älteren Snapshot als Antwort.
