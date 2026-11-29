## MODIFIED Requirements

### Requirement: Basiskatalog

Das System MUST einen nur lesbaren Basiskatalog mit stabilen IDs, Typ, Haupt- und Hilfsmuskeln, Equipment und Faktoren bereitstellen. Basisübungen DÜRFEN durch Nutzer nicht verändert oder archiviert werden.

#### Scenario: Basisübung ändern
- **GIVEN** ein Nutzer kennt die ID einer Basisübung
- **WHEN** er versucht, sie umzubenennen oder zu archivieren
- **THEN** wird die Änderung abgelehnt und die Basisübung bleibt unverändert

### Requirement: Eigene Übungen

Der Nutzer SHALL eigene Übungen mit Name (1–160 Zeichen), Typ, Muskeln, Notiz sowie optionalem Körpergewichts- und Zusatzgewichtsfaktor anlegen, bearbeiten und archivieren können. Eigene Übungen MUST nur für ihren Eigentümer sichtbar sein.

#### Scenario: Eigene Übung offline anlegen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer die Übung „Landmine Press“ vom Typ Kraft anlegt
- **THEN** ist sie sofort mit stabiler ID lokal auswählbar und wird später synchronisiert

#### Scenario: Typ einer verwendeten Übung ändern
- **GIVEN** eine eigene Übung mit erfassten Sätzen in früheren Trainings
- **WHEN** der Nutzer ihren Typ ändert
- **THEN** warnt die App, dass bestehende Sätze nach dem neuen Typ ausgewertet werden, und speichert erst nach Bestätigung

#### Scenario: Archivierte Übung in der Historie
- **GIVEN** eine eigene Übung wird in früheren Trainings und einem Plan verwendet
- **WHEN** der Nutzer sie archiviert
- **THEN** wird sie für neue Trainings nicht mehr angeboten, bleibt aber in Historie, Plan und Statistiken auflösbar

### Requirement: Übungsauswahl und Suche

Die Übungsauswahl SHALL nicht archivierte Basis- und eigene Übungen alphabetisch anzeigen, nach Körperregion filtern und nach Namen unabhängig von Groß-/Kleinschreibung und Umlautschreibweise durchsuchen. Zuletzt verwendete Übungen werden zuerst angeboten.

#### Scenario: Suche
- **GIVEN** die Übungen „Kniebeuge“ und „Bulgarische Kniebeuge“
- **WHEN** der Nutzer „kniebeu“ eingibt
- **THEN** erscheinen beide Übungen in den Treffern

#### Scenario: Mehrfachauswahl
- **GIVEN** die Übungsauswahl ist aus einem Training geöffnet
- **WHEN** der Nutzer zwei Übungen markiert und „Als Superset hinzufügen“ wählt
- **THEN** werden beide Übungen als Superset in das Training übernommen

#### Scenario: Nach Region filtern
- **GIVEN** „Klimmzüge im Untergriff“ mit Latissimus und Bizeps als Hauptmuskeln
- **WHEN** der Nutzer die Region „Arme“ wählt
- **THEN** erscheint die Übung in den Treffern, und mit der Region „Beine“ nicht

### Requirement: Deutscher Basiskatalog

Der Basiskatalog SHALL gängige Übungen mit deutschem Namen, Equipment, mindestens einem Hauptmuskel und einer kurzen Anleitung enthalten. Bestehende Basisübungen MUST ihre IDs behalten.

#### Scenario: Basisübung ansehen
- **GIVEN** die Basisübung „Bankdrücken (Langhantel)“
- **WHEN** der Nutzer sie im Katalog öffnet
- **THEN** sieht er Equipment „Langhantel“, eine Anleitung und Brust als Hauptmuskel

#### Scenario: Bisherige Übung
- **GIVEN** ein Training mit der früheren Basisübung „Barbell Bench Press“
- **WHEN** der neue Katalog ausgeliefert ist
- **THEN** zeigt der Katalog dieselbe Übung als „Bankdrücken (Langhantel)“ und das Training behält seinen Namen

#### Scenario: Katalogkorrektur Butterfly
- **GIVEN** die Basisübung „Butterfly (Maschine)“ mit vorderer Schulter als Hilfsmuskel
- **WHEN** die Katalogversion `2026.11.1` ausgeliefert ist
- **THEN** hat sie nur Brust als Hauptmuskel und keine Hilfsmuskeln, und die App zeigt diesen Stand nach dem nächsten Laden des Katalogs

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

#### Scenario: Abgelehnte Änderung
- **GIVEN** die reguläre Prüfung eigener Übungen lehnt die Änderung an „Latzug“ ab
- **WHEN** der Betreiber den Probelauf startet
- **THEN** meldet er „rejected“ wie beim Anwenden und endet mit Fehler

#### Scenario: Geräteübergabe läuft
- **GIVEN** eine Geräteübergabe ist offen
- **WHEN** der Befehl läuft, mit oder ohne `apply`
- **THEN** endet er mit „Not applied“ und einem Hinweis, und nichts wird geschrieben

## ADDED Requirements

### Requirement: Körperregionen

App und Backend SHALL jeden der 18 Muskeln genau einer von sechs Körperregionen zuordnen: Brust, Rücken, Schultern, Arme, Beine und Rumpf. Die Regionen einer Übung MUST nur aus ihren Hauptmuskeln folgen, jede Region einmal in dieser Reihenfolge; Hilfsmuskeln zählen nicht. Ohne bekannten Hauptmuskel SHALL sie unter „Ohne Muskelzuordnung“ stehen. Zuordnung und Fälle stehen in `contracts/fixtures/muscle-regions.json`.

#### Scenario: Übung in mehreren Regionen
- **GIVEN** „Kreuzheben (Langhantel)“ mit Beinbeuger, unterem Rücken und Gesäß als Hauptmuskeln
- **WHEN** der Nutzer die Übungsverwaltung nach Regionen gruppiert ansieht
- **THEN** steht die Übung unter „Rücken“ und unter „Beine“, aber nicht unter „Rumpf“

#### Scenario: Übung ohne Muskeln
- **GIVEN** eine eigene Übung ohne Hauptmuskeln
- **WHEN** der Nutzer die Übungsauswahl öffnet
- **THEN** steht sie unter „Ohne Muskelzuordnung“ und erscheint nach dem Eintragen von Bizeps als Hauptmuskel unter „Arme“

## REMOVED Requirements

### Requirement: Kategorien

**Reason**: Kategorien wurden nicht genutzt und doppelten die Muskelzuordnung. Ersetzt durch Körperregionen, die aus den Hauptmuskeln folgen.

**Migration**: Basis- und eigene Kategorien sowie die Zuordnungen werden per Migration gelöscht; Übungen bleiben unverändert erhalten.
