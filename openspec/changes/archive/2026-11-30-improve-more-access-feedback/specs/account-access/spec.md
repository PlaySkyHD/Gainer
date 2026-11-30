## ADDED Requirements

### Requirement: Abmelden und Deaktivieren nur nach Rückfrage

Abmelden auf diesem Gerät MUST erst nach einer Rückfrage mit roter Aktion erfolgen; die lokalen Einträge bleiben gespeichert. Ein fremdes Konto MUST erst nach roter Rückfrage deaktiviert werden. Abmelde-Zeilen und Trennen SHALL rot erscheinen.

#### Scenario: Abmelden fragt nach
- **GIVEN** ein angemeldeter Nutzer im Tab „Mehr“
- **WHEN** er auf „Abmelden“ tippt
- **THEN** erscheint die Rückfrage „Abmelden?“ mit roter Aktion und erst deren Bestätigung meldet ab

#### Scenario: Konto deaktivieren fragt nach
- **GIVEN** ein Betreiber in der Kontoverwaltung
- **WHEN** er den Schalter eines aktiven fremden Kontos ausschaltet
- **THEN** wird das Konto erst nach Bestätigung der roten Rückfrage deaktiviert, „Abbrechen“ lässt es aktiv

### Requirement: Zugangsaktionen mit Rückmeldung

Hinzufügen und Entfernen eines Passkeys, das Erstellen einer Einladung und das Trennen einer verbundenen App SHALL kurz bestätigt werden (Haptik und VoiceOver-Ansage). Aktionen, die offline nicht gehen, MUST sichtbar deaktiviert sein und den Grund nennen. Während einer Anmeldung SHALL nur der gedrückte Knopf einen Ladezustand zeigen.

#### Scenario: Offline nicht verfügbar
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer „Mehr“ öffnet
- **THEN** ist „Auf allen Geräten abmelden“ blass und für VoiceOver deaktiviert und die Fußnote nennt den Grund

#### Scenario: Leeres Passwort beim Passkey
- **GIVEN** der Server verlangt das Passwort für einen neuen Passkey
- **WHEN** der Nutzer „Weiter“ ohne Eingabe tippt
- **THEN** wird kein Passkey angelegt und ein angesagter Hinweis erklärt, dass das Passwort fehlt
