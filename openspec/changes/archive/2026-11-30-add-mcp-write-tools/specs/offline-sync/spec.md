## MODIFIED Requirements

### Requirement: Selbstheilung eindeutiger Konflikte

Lehnt der Server einen veralteten Zwischenstand ab und ist die Lage eindeutig, SHALL die App den Konflikt ohne Rückfrage lösen. Bei `stale_base_version` MUST der Server die aktuelle Version nur nennen, wenn alle Versionen über der Basis vom selben Gerät stammen. Ist sie neuer als jede gezogene, SHALL das Schreibgerät seinen Stand einmal je Ressource und Version darauf aufsetzen und erneut senden. Echte Doppeländerungen MUST in der Konfliktliste erscheinen.

#### Scenario: Veraltetes aktives Training
- **GIVEN** der Server lehnt „Training anlegen“ mit „anderes Training aktiv“ ab und lokal ist das Training inzwischen beendet
- **WHEN** der Sync die Ablehnung erhält
- **THEN** sendet die App einmal automatisch das beendete Training und es entsteht kein Konflikt

#### Scenario: Verlorene Antwort auf eine Anlage
- **GIVEN** der Server hat „Training anlegen“ gespeichert, die Antwort erreichte die App nicht
- **WHEN** die App das Training erneut sendet und `stale_base_version` mit Serverversion 1 erhält
- **THEN** sendet sie ihren Stand als Speicherung auf Version 1 und es entsteht kein Konflikt

#### Scenario: Direkt übernommen
- **GIVEN** das Gerät hat gerade mit „Übernehmen“ das Schreibrecht erhalten und noch nicht gezogen
- **WHEN** ein Eintrag mit `stale_base_version` und einer unbekannten Serverversion abgelehnt wird
- **THEN** setzt die App nicht auf, sondern der Eintrag wird zum Konflikt, bis der Pull den Serverstand geliefert hat

#### Scenario: Fremde Version beim Senden
- **GIVEN** der Assistent hat einen Eintrag an den Ernährungstag gehängt, den das Telefon mit Basis 3 geändert und noch nicht gesendet hat
- **WHEN** das Telefon seine Änderung sendet
- **THEN** antwortet der Server `stale_base_version` ohne Version, und die App überschreibt den Tag nicht

### Requirement: Begrenzter Mehrgeräte- und Hintergrundbetrieb

Die App MUST kenntlich machen, dass nur ein aktiv schreibendes Gerät pro Nutzer unterstützt wird. Parallele Änderungen eines anderen Geräts oder des Servers SHALL sie nur zusammenführen, wenn sie andere Felder oder Einträge betreffen. Die Anwendung SHALL im Vordergrund, beim Start und nach wiederhergestellter Verbindung synchronisieren, darf aber keinen abgeschlossenen Sync während iOS-Suspendierung versprechen.

#### Scenario: Parallel auf zwei Geräten geändert

- **GIVEN** zwei Geräte ändern dasselbe Feld derselben Ressource ausgehend von derselben Basisversion verschieden
- **WHEN** beide Geräte synchronisieren
- **THEN** wird höchstens eine Änderung direkt akzeptiert und die andere als sichtbarer Konflikt behandelt

#### Scenario: App wird vor dem Sync suspendiert

- **GIVEN** lokale Mutationen stehen aus und die App wird von iOS suspendiert
- **WHEN** kein Hintergrundprozess ausgeführt wird
- **THEN** bleiben die Mutationen lokal ausstehend und der Sync wird beim nächsten geeigneten Vordergrundzeitpunkt erneut versucht

## ADDED Requirements

### Requirement: Fremde Änderungen zusammenführen

Zieht die App eine fremde Änderung einer Ressource mit wartenden Änderungen, SHALL sie Basis, eigenen und neuen Serverstand zusammenführen: Was nur eine Seite geändert hat, gilt, und neue Einträge beider Seiten bleiben. Danach MUST genau eine wartende Änderung mit dem zusammengeführten Stand auf der gezogenen Version stehen und im selben Lauf gesendet werden. Widersprechen sich beide Seiten oder fehlt die Basis, MUST es ein sichtbarer Konflikt bleiben.

#### Scenario: Assistent und Telefon am selben Tag
- **GIVEN** das Telefon hat am Ernährungstag (Version 3) offline den Eintrag „Banane“ hinzugefügt und der Assistent danach „Skyr“ (Version 4)
- **WHEN** das Telefon synchronisiert
- **THEN** enthält der Tag auf dem Server und in der App „Banane“ und „Skyr“, und es bleibt kein Konflikt

#### Scenario: Wasser von beiden Seiten
- **GIVEN** der Server hat 1.000 ml, das Telefon hat offline 250 ml hinzugefügt und der Assistent 500 ml
- **WHEN** das Telefon synchronisiert
- **THEN** stehen 1.750 ml am Tag

#### Scenario: Derselbe Eintrag verschieden geändert
- **GIVEN** das Telefon hat die Menge von „Skyr“ auf 150 g geändert und der Assistent auf 250 g
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Tag in der Konfliktliste mit lokalem und Serverstand

### Requirement: Protokoll 6 mit Zusammenführen

Protokoll 6 SHALL bedeuten, dass die App fremde Änderungen zusammenführt. Es kommt kein Ressourcentyp hinzu; Apps mit Protokoll 5 MUST weiter synchronisieren können.

#### Scenario: App mit Protokoll 5
- **GIVEN** der Server kennt Protokoll 6
- **WHEN** eine App mit Protokoll 5 sich registriert, zieht und sendet
- **THEN** nimmt der Server sie wie bisher an
