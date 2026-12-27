# Delta: meal-tracking

## ADDED Requirements

### Requirement: Aufnahme endet mit dem Formular

Schließt der Nutzer das Hinzufügen-Sheet oder das Formular „Eigenes Lebensmittel“, während Kamera, Mediathek oder Scanner noch kein Ergebnis geliefert haben, SHALL die App die dort begonnene Aufnahme aufgeben. Foto, Etikett und Barcode MUST danach sofort wieder nutzbar sein. Ein später eintreffendes Foto MUST NOT gesendet werden. Eine schon laufende Anfrage an den Server läuft weiter.

#### Scenario: Neuer Versuch, während iOS noch lädt
- **GIVEN** der Nutzer hat für eine Schätzung ein Foto gewählt, das iOS erst aus iCloud lädt, und das Sheet geschlossen
- **WHEN** er es erneut öffnet und ein Foto wählt oder einen Barcode scannt
- **THEN** startet die neue Aufnahme sofort

#### Scenario: Foto kommt nach dem Schließen
- **GIVEN** das Sheet ist geschlossen, und iOS lädt das gewählte Foto noch
- **WHEN** das Foto eintrifft
- **THEN** sendet die App es nicht und zeigt keine Schätzung

#### Scenario: Zweiter Tipp bei offener Aufnahme
- **GIVEN** das Sheet ist offen, und die Aufnahme läuft
- **WHEN** der Nutzer eine weitere startet
- **THEN** läuft die erste unverändert weiter
