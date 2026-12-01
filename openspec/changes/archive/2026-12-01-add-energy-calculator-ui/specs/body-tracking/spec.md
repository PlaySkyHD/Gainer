## MODIFIED Requirements

### Requirement: Körperziel verwalten

Das System SHALL ein Körperziel mit Zielart, positivem Startgewicht, positivem Zielgewicht, Startdatum und optionalem Zieldatum speichern. Die Zielart MUST `Bulk`, `Maintain` oder `Cut` sein. Nach dem Sichern eines Körperziels SHALL die App „Kalorienziel berechnen?“ mit „Berechnen“ und „Später“ anbieten; bei aktivem Körperziel zeigt dessen Karte die Zeile „Kalorienziel berechnen“.

#### Scenario: Gültiges Ziel anlegen

- **GIVEN** ein authentifizierter Nutzer besitzt kein aktives Körperziel
- **WHEN** er eine gültige Zielart, Start- und Zielgewicht sowie ein gültiges Startdatum übermittelt
- **THEN** wird das Ziel diesem Nutzer zugeordnet und als aktiv gespeichert

#### Scenario: Ungültiges Ziel ablehnen

- **GIVEN** die Zielart ist unbekannt, ein Gewicht ist nicht positiv oder endlich oder das Zieldatum liegt vor dem Startdatum
- **WHEN** das Ziel gespeichert werden soll
- **THEN** wird die gesamte Änderung mit feldbezogenen Fehlern abgelehnt und kein Ziel gespeichert

#### Scenario: Kalorienziel nach dem Sichern anbieten

- **GIVEN** der Nutzer sichert ein neues oder geändertes Körperziel in der App
- **WHEN** das Sheet des Körperziels schließt
- **THEN** fragt ein Sheet „Kalorienziel berechnen?“; „Berechnen“ öffnet den Bedarfsrechner, „Später“ schließt ohne Änderung

#### Scenario: Zeile nur mit aktivem Körperziel

- **GIVEN** der Nutzer hat kein aktives Körperziel
- **WHEN** er den Check-in-Tab öffnet
- **THEN** gibt es die Zeile „Kalorienziel berechnen“ nicht
