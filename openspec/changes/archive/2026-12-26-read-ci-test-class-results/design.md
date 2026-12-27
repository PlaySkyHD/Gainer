# Design

## Context

Das Artefakt `test-reports` enthält je Testprojekt eine TRX-Datei. `UnitTestResult` nennt nur den Methodennamen; die Klasse steht in `UnitTest/TestMethod/@className` und ist über `testId` = `id` zuzuordnen. Im grünen Lauf 51968366363 (PR #1282) sind 2 Tests `NotExecuted`.

## Goals / Non-Goals

- Ziel: ein Befehl belegt für PR und Testklasse jedes Ergebnis am aktuellen Head.
- Kein Ziel: Workflow-Änderungen, andere Testarten, Läufe auf main.

## Decisions

- **PR-Nummer statt Run-ID:** Das Skript findet den neuesten `pull_request`-Lauf von `ci.yml` über `head.sha`. Eine falsche Run-ID ergäbe einen Beleg für einen anderen Head.
- **Wiederholter Lauf:** Ein Rerun ohne Backend-Job behält das Artefakt des früheren Versuchs; bei mehreren zählt die höchste ID.
- **Klassenname:** exakter letzter Namensteil oder voller Name. Mehrere passende Klassen ergeben Exit 2 mit den vollen Namen. Geschachtelte Klassen (`Outer+Inner`) zählen nicht zu `Outer`.
- **Ausgänge:** Jede Zeile eines datengetriebenen Tests zählt. Alles außer `Passed` und eine Klasse ohne Ergebnis ergeben Exit 1; fehlender Lauf, fehlendes oder abgelaufenes Artefakt und unlesbare Berichte ergeben Exit 2.
- **Vertrauensgrenze:** Nichts wird auf die Platte entpackt, die entpackte Größe ist begrenzt, DOCTYPE wird abgelehnt. Klasse, Testname, Ausgang und Fehlertexte werden gekürzt; Meldungen und Ausgaben der Tests erscheinen nie.
- **Wiederverwendung:** Der Abruf kommt aus `scripts/pr_wait.py`.
- **Jeder Lesefehler ist Exit 2:** Das Skript fängt jede Ausnahme ab statt einer Liste von Klassen. Eine übersehene (etwa `LookupError` bei unbekannter Kodierung) endete sonst mit Exit 1 und sähe wie ein Befund aus.
- **Verworfen:** `gh run download` mit `grep` (Klasse und Ergebnis stehen getrennt), Tests im CI-Log (nennt auch dort nur den Methodennamen), Auswertung als CI-Schritt (derselbe Parser, läuft bei jedem PR).

## Risks / Trade-offs

- [Das Artefakt läuft nach 14 Tagen ab] → Exit 2, der Beleg gilt als unbekannt.
