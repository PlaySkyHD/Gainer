## ADDED Requirements

### Requirement: Gericht archivieren mit Rückfrage

„Archivieren“ im Kontext-Sheet eines Gerichts SHALL rot sein und vorher „„Name“ archivieren?“ fragen. Archivierte Gerichte MUST NOT mehr in „Gerichte und Vorlagen“ stehen, weil sie sich weder übernehmen noch bearbeiten lassen. Bereits eingetragene Mahlzeiten SHALL unverändert bleiben.

#### Scenario: Archivieren bestätigen
- **GIVEN** das Gericht „Porridge“ ist aktiv
- **WHEN** der Nutzer lange drückt, „Archivieren“ wählt und die Rückfrage bestätigt
- **THEN** ist das Gericht archiviert, verschwindet aus der Liste und die Einträge im Tagebuch bleiben

#### Scenario: Archivieren abbrechen
- **GIVEN** die Rückfrage „„Porridge“ archivieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** bleibt das Gericht aktiv
