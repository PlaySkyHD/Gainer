## ADDED Requirements

### Requirement: PR-Wartefallback ohne T3
Ohne T3-Watch SHALL ein Lauf vor dem ersten `scripts/pr_wait.py`-Aufruf einen UTC-Cursor festhalten, jedem Aufruf als `--since` übergeben und ihn nur auf den `--since`-Wert eines Berichts vorrücken, dessen Kommentare bearbeitet sind. Er SHALL über das Handle eines Hintergrundlaufs, begrenzte Vordergrundläufe oder `--once` mit Übergabe warten und keine eigenen Prozess-Watcher per `pgrep -f`, Shell-Schleife oder PID-Datei bauen. Ein Timeout SHALL nie als bereit gelten.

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

## MODIFIED Requirements

### Requirement: T3-Registrierung delegierter Delivery-Läufe
Ein delegierter Delivery-Lauf ohne eigenen T3-Thread SHALL die PR-URL sofort, ohne Kanal spätestens in seiner Übergabe, an den Orchestrator melden, keine thread-gebundenen T3-PR-Tools aufrufen und nach dem PR-Wartefallback ohne T3 warten. Der Orchestrator SHALL den PR mit `link_pull_request` registrieren und keinen zusätzlichen Watch anlegen. Ein fehlgeschlagener T3-Aufruf im delegierten Lauf ist ein Umweg, kein Blocker.

#### Scenario: Subagent legt einen PR an
- **GIVEN** deliver-issue läuft als delegierter Subagent eines Batches
- **WHEN** der Lauf einen PR erstellt
- **THEN** gibt er die PR-URL an den Orchestrator zurück, und der Orchestrator verknüpft den PR bei T3.

#### Scenario: Verknüpfung scheitert im Orchestrator
- **GIVEN** `link_pull_request` meldet im Orchestrator, dass kein aktiver Thread-Lauf besteht
- **WHEN** die nächste Turn-Grenze erreicht ist
- **THEN** wiederholt der Orchestrator den Aufruf einmal und berichtet einen erneuten Fehler ausdrücklich.
