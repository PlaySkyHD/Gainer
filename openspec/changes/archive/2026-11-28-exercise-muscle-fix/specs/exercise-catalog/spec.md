## ADDED Requirements

### Requirement: Muskeln eigener Übungen betrieblich korrigieren

Ein einmaliger Befehl im API-Image SHALL die Muskeln eigener Übungen eines Kontos korrigieren. Er MUST nur eigene, nicht archivierte Übungen mit gleichem Namen (getrimmt, ohne Groß-/Kleinschreibung) treffen und jede Änderung wie ein Sync-Push mit neuer Version in den Änderungsfeed schreiben. Ohne `apply` SHALL er nur berichten. Ungültige, mehrdeutige oder nicht gefundene Namen MUST das Anwenden ganz verhindern. Die E-Mail MUST NOT in der Ausgabe stehen.

#### Scenario: Probelauf
- **GIVEN** die eigene Übung „Latzug“ hat Trapez als Hauptmuskel
- **WHEN** der Betreiber den Befehl ohne `apply` mit „latzug“, Latissimus als Haupt- sowie Bizeps und Unterarme als Hilfsmuskeln ausführt
- **THEN** meldet er „matched“ mit alten und neuen Schlüsseln, und Übung und Änderungsfeed bleiben unverändert

#### Scenario: Korrektur erreicht die Geräte
- **GIVEN** derselbe Auftrag mit `apply`
- **WHEN** der Befehl läuft
- **THEN** hat „Latzug“ die neuen Muskeln in Version 2, der Änderungsfeed enthält sie als neuen Batch, und ein Gerät, das noch Version 1 sendet, erhält `stale_base_version` mit Serverversion 2

#### Scenario: Unbekannter Name
- **GIVEN** der Auftrag mit `apply` nennt zusätzlich „Klimmzug“, den es im Konto nicht gibt
- **WHEN** der Befehl läuft
- **THEN** meldet er „unmatched“, endet mit Fehler und ändert keine Übung
