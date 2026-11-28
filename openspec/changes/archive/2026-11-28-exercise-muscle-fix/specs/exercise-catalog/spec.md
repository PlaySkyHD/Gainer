## ADDED Requirements

### Requirement: Muskeln eigener Übungen betrieblich korrigieren

Ein einmaliger Befehl im API-Image SHALL die Muskeln eigener Übungen korrigieren. Er MUST nur eigene, nicht archivierte Übungen mit gleichem Namen (getrimmt, ohne Groß-/Kleinschreibung) treffen und jede Änderung wie ein Sync-Push mit neuer Version in den Änderungsfeed schreiben. Ohne `apply` SHALL er denselben Weg gehen und zurückrollen. Ungültige, mehrdeutige, abgelehnte oder nicht gefundene Einträge MUST das Anwenden ganz verhindern. Die Ausgabe MUST NOT E-Mail oder Übungsnamen enthalten.

#### Scenario: Probelauf
- **GIVEN** die eigene Übung „Latzug“ hat Trapez als Hauptmuskel
- **WHEN** der Betreiber den Befehl ohne `apply` mit „latzug“, Latissimus als Haupt- sowie Bizeps und Unterarme als Hilfsmuskeln ausführt
- **THEN** meldet er „#1 matched“ mit alten und neuen Schlüsseln ohne den Namen, und Übung und Änderungsfeed bleiben unverändert

#### Scenario: Korrektur erreicht die Geräte
- **GIVEN** derselbe Auftrag mit `apply`
- **WHEN** der Befehl läuft
- **THEN** hat „Latzug“ die neuen Muskeln in Version 2, der Änderungsfeed enthält sie als neuen Batch, und ein Gerät, das noch Version 1 sendet, erhält `stale_base_version` mit Serverversion 2

#### Scenario: Unbekannter Name
- **GIVEN** der Auftrag mit `apply` nennt zusätzlich „Klimmzug“, den es im Konto nicht gibt
- **WHEN** der Befehl läuft
- **THEN** meldet er „unmatched“, endet mit Fehler und ändert keine Übung

#### Scenario: Archivierte Kategorie
- **GIVEN** „Latzug“ gehört zu einer inzwischen archivierten eigenen Kategorie
- **WHEN** der Betreiber den Probelauf startet
- **THEN** meldet er „rejected“ wie beim Anwenden und endet mit Fehler

#### Scenario: Geräteübergabe läuft
- **GIVEN** eine Geräteübergabe ist offen
- **WHEN** der Befehl läuft, mit oder ohne `apply`
- **THEN** endet er mit „Not applied“ und einem Hinweis, und nichts wird geschrieben

### Requirement: Ausnahme für das Betreiberkonto

Der Befehl wählt das Konto per E-Mail aus einem Secret und weicht damit bewusst von der Regel ab, den Nutzer nur aus der Sitzung abzuleiten. Die Ausnahme MUST eng bleiben: nur das eigene Betreiberkonto mit der Rolle `AccountOperator`, nur die Muskelzuordnung eigener Übungen, nur per manuellem Workflow. Ein anderes Konto MUST abgelehnt werden.

#### Scenario: Fremdes Konto
- **GIVEN** die E-Mail gehört einem Konto ohne Betreiberrolle
- **WHEN** der Befehl läuft
- **THEN** endet er mit Fehler, ohne Übungen dieses Kontos zu lesen oder zu ändern
