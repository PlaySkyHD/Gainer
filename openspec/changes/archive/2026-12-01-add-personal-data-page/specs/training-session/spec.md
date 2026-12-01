## MODIFIED Requirements

### Requirement: Gewichtseinheit

Der Nutzer SHALL kg oder lbs als Anzeigeeinheit unter „Persönliche Daten“ wählen; Training und Check-in MUST sie aus dem Profil lesen, ohne Wahl gilt kg. Die Trainingsmenüs SHALL die Einheit nur zeigen und auf die Seite verweisen. Gewichte MUST kanonisch in kg gespeichert und mit dem Faktor 2,20462 umgerechnet werden. Eingaben gelten in der aktuell gewählten Einheit.

#### Scenario: Eingabe in lbs
- **GIVEN** die Anzeigeeinheit ist lbs
- **WHEN** der Nutzer 225 eingibt
- **THEN** werden etwa 102,06 kg gespeichert und weiterhin 225 lbs angezeigt

#### Scenario: Einheit auf der Seite ändern
- **GIVEN** ein offenes Training in kg
- **WHEN** der Nutzer im Menü „Gewichtseinheit: kg“ tippt und auf „Persönliche Daten“ lbs wählt
- **THEN** zeigen Training und Check-in danach lbs
