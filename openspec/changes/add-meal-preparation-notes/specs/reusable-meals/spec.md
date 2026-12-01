## MODIFIED Requirements

### Requirement: Nutzergebundene Gerichte verwalten

Die App MUST Gerichte mit stabiler ID, Name, optionaler Beschreibung, optionaler mehrzeiliger Zubereitung (höchstens 4.000 Zeichen), positiver Standardportion und mindestens einer geordneten Komponente verwalten. Jede Komponente MUST Name, positive Menge, Kilokalorien und optionale nichtnegative Makros als Snapshot besitzen. Nutzer SHALL eigene Gerichte anlegen, bearbeiten und archivieren können. Archivierte Gerichte DÜRFEN nicht mehr angeboten werden, bleiben aber in bereits erzeugten Einträgen ohne Rückwirkung auflösbar.

#### Scenario: Gericht aus vorhandenen Lebensmitteln erstellen

- **GIVEN** ein Nutzer wählt eigene Snapshots für Reis, Hähnchen und Gemüse
- **WHEN** er daraus ein gültiges Gericht „Chicken Rice Bowl“ speichert
- **THEN** wird ein ausschließlich für ihn verfügbares Gericht mit stabiler ID und der gewählten Komponentenreihenfolge angelegt

#### Scenario: Ungültige Komponente speichern

- **GIVEN** eine Gerichtskomponente enthält keine positive Menge oder negative Kilokalorien
- **WHEN** der Nutzer das Gericht speichert
- **THEN** lehnt die Anwendung die Änderung mit feldbezogener Fehlermeldung ab und erhält den letzten gültigen Stand

#### Scenario: Gericht archivieren

- **GIVEN** ein Gericht wurde bereits an früheren Ernährungstagen verwendet
- **WHEN** der Nutzer es archiviert
- **THEN** verschwindet es aus der normalen Auswahl und alle zuvor kopierten Ernährungseinträge bleiben unverändert erhalten

#### Scenario: Zubereitung speichern und leeren

- **GIVEN** ein Gericht „Hähnchen-Reis“ ohne Zubereitung
- **WHEN** der Nutzer „190 °C Heißluft“, einen Zeilenumbruch und „26 Min.“ einträgt und speichert
- **THEN** bleibt der Text mit Zeilenumbruch erhalten, auch auf einem zweiten Gerät nach dem Sync
- **AND** nur Leerzeichen oder ein leeres Feld speichern keine Zubereitung

#### Scenario: Zubereitung zu lang

- **GIVEN** eine Zubereitung mit 4.001 Zeichen
- **WHEN** der Nutzer speichert oder ein Sync sie sendet
- **THEN** lehnen App und Server die Änderung mit Fehler am Feld Zubereitung ab


### Requirement: Gericht als atomare Deep Copy hinzufügen

Beim Hinzufügen eines Gerichts MUST der Nutzer Zieltag, eine der vier Mahlzeiten und einen positiven Portionsfaktor wählen können. Die Anwendung MUST jede Gerichtskomponente deterministisch skalieren und mit neuer stabiler ID als selbständigen Snapshot des Ernährungseintrags in die gewählte Mahlzeit kopieren. Die Zubereitung des Gerichts DARF NICHT in Einträge kopiert werden; das Sheet zeigt sie nur an. Es DARF keine Live-Referenz vom Ernährungstag zum Gericht entstehen; die gesamte Übernahme MUST lokal atomar mit der Outbox-Mutation des Ernährungstags gespeichert werden.

#### Scenario: Gericht mit halber Portion hinzufügen

- **GIVEN** ein Gericht enthält 200 g Reis und 150 g Hähnchen pro Standardportion
- **WHEN** der Nutzer es mit Faktor 0,5 zum Abendessen hinzufügt
- **THEN** entstehen unabhängige Einträge für 100 g Reis und 75 g Hähnchen mit deterministisch skalierten Nährwerten

#### Scenario: Eine Komponente kann nicht gespeichert werden

- **GIVEN** ein Gericht besitzt mehrere gültige Komponenten
- **WHEN** die lokale Transaktion bei einer Komponente oder der Outbox-Mutation fehlschlägt
- **THEN** wird keine Komponente als hinzugefügt angezeigt und der Nutzer kann die komplette Übernahme erneut versuchen

#### Scenario: Derselbe Sync wird wiederholt

- **GIVEN** eine Gerichtübernahme wurde serverseitig bereits als Ernährungstag gespeichert und die Bestätigung ging verloren
- **WHEN** dieselbe Mutation-ID erneut gesendet wird
- **THEN** bestätigt der Server denselben Stand und erzeugt weder doppelte Komponenten noch eine doppelte Tagessumme

#### Scenario: Zubereitung beim Eintragen

- **GIVEN** ein Gericht mit Zubereitung
- **WHEN** der Nutzer es zum Mittagessen hinzufügt
- **THEN** zeigt das Sheet die Zubereitung unter der Portionswahl, und die Tagebucheinträge enthalten sie nicht

