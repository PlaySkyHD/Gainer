## MODIFIED Requirements

### Requirement: Gerichtskomponenten über das gemeinsame Hinzufügen-Sheet

Der Gerichtseditor MUST zum Hinzufügen einer Komponente dasselbe Hinzufügen-Sheet mit denselben Wegen wie die Mahlzeiten verwenden, einschließlich gespeicherter Lebensmittel, soweit Netz und Gerät sie unterstützen. Ein bestätigtes Ergebnis MUST als unabhängiger Komponenten-Snapshot in den lokalen Gerichtsentwurf übernommen werden und DARF keinen Ernährungstag verändern. Der Nutzer MUST die Komponenten vor dem Speichern einzeln bearbeiten, entfernen und umordnen können.

#### Scenario: Lebensmittel über Suche zum Gericht hinzufügen

- **GIVEN** ein Nutzer bearbeitet ein Gericht in der eigenständigen Gerichtebibliothek
- **WHEN** er den gemeinsamen Hinzufügen-Dialog öffnet, über Open Food Facts ein Lebensmittel auswählt und Menge sowie Nährwerte bestätigt
- **THEN** erscheint das Lebensmittel als eigenständige bearbeitbare Komponentenzeile im Gerichtsentwurf und es wird kein Ernährungstag angelegt oder verändert

#### Scenario: Lebensmittel manuell zum Gericht hinzufügen

- **GIVEN** ein Nutzer bearbeitet ein Gericht und das gewünschte Lebensmittel ist nicht im Katalog vorhanden
- **WHEN** er im gemeinsamen Dialog die manuelle Erfassung wählt und gültige Werte bestätigt
- **THEN** wird daraus genau eine neue Komponentenzeile im Gerichtsentwurf, die vor dem Speichern weiter bearbeitet werden kann

#### Scenario: Mehrteilige AI-Schätzung zum Gericht hinzufügen

- **GIVEN** ein Nutzer startet aus einem Gerichtsentwurf eine AI-Schätzung und erhält mehrere Komponenten
- **WHEN** er ausgewählte Komponenten prüft, korrigiert und ausdrücklich bestätigt
- **THEN** werden sie als getrennte, geordnete Komponentenzeilen in den Gerichtsentwurf übernommen und weder ein Ernährungstag noch ein persistierter AI-Entwurf erzeugt

#### Scenario: Online-Erfassungsweg ist offline nicht verfügbar

- **GIVEN** der Nutzer bearbeitet ein Gericht ohne Netzwerkverbindung
- **WHEN** er den gemeinsamen Hinzufügen-Dialog öffnet
- **THEN** kennzeichnet die Anwendung Markensuche und AI-Schätzung als online erforderlich und lässt `Zuletzt`, lokale Suche, gespeicherte Lebensmittel, den Barcode-Scan nach gespeicherten Lebensmitteln sowie manuelle Erfassung weiterhin verwenden

#### Scenario: Gespeichertes Lebensmittel als Bestandteil

- **GIVEN** ein Nutzer bearbeitet ein Gericht, und „Skyr natur“ ist gespeichert
- **WHEN** er im Hinzufügen-Sheet „Gespeicherte Lebensmittel“ öffnet, „Skyr natur“ antippt und die Menge übernimmt
- **THEN** steht „Skyr natur“ als Komponenten-Snapshot im Entwurf, und eine spätere Änderung des gespeicherten Lebensmittels ändert ihn nicht

### Requirement: Gericht archivieren mit Rückfrage

„Archivieren“ im Kontext-Sheet eines Gerichts SHALL rot sein und vorher „„Name“ archivieren?“ fragen. Archivierte Gerichte MUST NOT mehr in der „Bibliothek“ stehen, weil sie sich weder übernehmen noch bearbeiten lassen. Bereits eingetragene Mahlzeiten SHALL unverändert bleiben.

#### Scenario: Archivieren bestätigen
- **GIVEN** das Gericht „Porridge“ ist aktiv
- **WHEN** der Nutzer lange drückt, „Archivieren“ wählt und die Rückfrage bestätigt
- **THEN** ist das Gericht archiviert, verschwindet aus der Liste und die Einträge im Tagebuch bleiben

#### Scenario: Archivieren abbrechen
- **GIVEN** die Rückfrage „„Porridge“ archivieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** bleibt das Gericht aktiv
