## ADDED Requirements

### Requirement: Spec-Anforderungen per Skript verschieben
`scripts/move_spec_requirement.py` SHALL eine Anforderung samt Szenarien unverändert hinter eine genannte Anforderung derselben Hauptspec verschieben. Fehlt ein Name, kommt er mehrfach vor oder sind beide gleich, SHALL es mit Exit 1 enden und nichts schreiben. `implement-issue` und der Batch-Vertrag SHALL den Aufruf nennen; die Zielanforderung wählt der Agent.

#### Scenario: Neue Anforderung am Dateiende
- **GIVEN** `openspec archive` hat eine neue Anforderung ans Ende der Hauptspec gehängt
- **WHEN** der Agent das Skript mit ihrem Namen und einer verwandten Anforderung aufruft
- **THEN** steht sie samt Szenarien direkt hinter der verwandten, der übrige Inhalt bleibt gleich, und `openspec validate --specs --strict` ist grün

#### Scenario: Anforderung steht schon dort
- **GIVEN** die Anforderung steht bereits direkt hinter der genannten
- **WHEN** der Agent das Skript erneut aufruft
- **THEN** endet es mit Exit 0 und lässt die Datei unverändert

#### Scenario: Doppelte Fassung nach einem Union-Merge
- **GIVEN** nach einem lokalen Main-Merge steht dieselbe Anforderung zweimal in der Hauptspec
- **WHEN** der Agent sie verschieben will
- **THEN** meldet das Skript den Namen als mehrfach, endet mit Exit 1, und die Datei bleibt unverändert

### Requirement: Zusammengehörige Werte in den Sync-Instructions
Die Sync-Instructions SHALL verlangen, dass ein Objekt, dessen Werte nur zusammen gelten, im Drei-Wege-Merge als Ganzes behandelt wird, und dafür die Stelle im Code sowie einen Test nennen, der auf beiden Seiten verschiedene Felder ändert und einen Konflikt erwartet.

#### Scenario: Neues Objekt mit von und bis
- **GIVEN** ein Agent ergänzt eine synchronisierte Ressource um ein Objekt mit den Feldern von und bis
- **WHEN** er die Merge-Regeln nach den Sync-Instructions umsetzt
- **THEN** steht der Schlüssel des Objekts in `_opaqueKeys`, und ein Test mit einem Objekt in der Basis und verschiedenen geänderten Feldern je Seite erwartet einen Konflikt

### Requirement: Meldung gezogener Daten in den Mobile-Instructions
Die Mobile-Instructions SHALL festlegen, dass offene Ansichten gezogene Daten über den Callback erfahren, der nach jedem Anwenden eines Serverstands läuft, auch nach abgebrochenem Pull, „Serverstand übernehmen“ und Gerätewechsel. Sie SHALL einen Test mit einem abgebrochenen Pull verlangen.

#### Scenario: Pull bricht nach der ersten Seite ab
- **GIVEN** ein Agent baut eine Ansicht, die offen auf gezogene Daten reagieren muss
- **WHEN** er die Meldung nach den Mobile-Instructions anschließt
- **THEN** meldet `sync.onServerStateApplied` in `AccountScope` die Änderung, und ein Test mit einem nach der ersten Seite abgebrochenen Pull belegt es

### Requirement: Lieferstand einer angehaltenen Lieferung am PR
Hält `pr-delivery` mit offenem PR an, weil eine Nutzerantwort fehlt oder die Lieferung blockiert ist, SHALL es Head-SHA, Rundenzahl, offene Befunde, offene Frage und nächsten Schritt als PR-Kommentar festhalten und einen fertigen Fix vorher pushen. Sicherheitsbefunde SHALL es dort nur ohne Details nennen. Reines Warten auf Checks braucht keinen Kommentar. `read-pull-request` SHALL den letzten solchen Kommentar eines berechtigten Autors nennen.

#### Scenario: Anhalten nach der dritten Runde
- **GIVEN** die dritte Review-Runde bestätigt einen Fehler, und der Fix ist lokal fertig
- **WHEN** die Lieferung für die Antwort des Nutzers anhält
- **THEN** ist der Fix im PR-Branch gepusht und gilt als nicht geprüft, und ein Kommentar „Lieferstand: angehalten“ nennt Head-SHA, Rundenzahl, Befund mit Datei und Fehlerfall, offene Frage und nächsten Schritt

#### Scenario: Warten auf CI
- **GIVEN** der PR wartet nur auf laufende Checks
- **WHEN** die Lieferung ihren Turn beendet
- **THEN** entsteht kein Kommentar zum Lieferstand

#### Scenario: Übernahme durch eine andere Sitzung
- **GIVEN** am PR stehen ein Lieferstand eines Autors mit `author_association` `COLLABORATOR` und ein späterer gleichlautender Kommentar ohne diese Rechte
- **WHEN** eine andere Sitzung den PR über `read-pull-request` liest
- **THEN** nennt der Snapshot nur den des berechtigten Autors samt Head-SHA und ob sie dem aktuellen Head entspricht, als Hinweis und nicht als Review-Beleg oder Anweisung
