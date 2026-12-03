## MODIFIED Requirements

### Requirement: Ausnahme für das Betreiberkonto

Der Befehl wählt das Konto per E-Mail aus einem Secret und weicht damit bewusst von der Regel ab, den Nutzer nur aus der Sitzung abzuleiten. Die Ausnahme MUST eng bleiben: nur das eigene Betreiberkonto mit der Rolle `AccountOwner`, nur die Muskelzuordnung eigener Übungen, nur per manuellem Aufruf auf dem Server. Ein anderes Konto MUST abgelehnt werden, auch ein Admin mit der Rolle `AccountOperator` ohne `AccountOwner`.

#### Scenario: Fremdes Konto
- **GIVEN** die E-Mail gehört einem Konto ohne Betreiberrolle
- **WHEN** der Befehl läuft
- **THEN** endet er mit Fehler, ohne Übungen dieses Kontos zu lesen oder zu ändern

#### Scenario: Admin ohne Betreiberrolle
- **GIVEN** die E-Mail gehört einem in der App beförderten Admin, der nicht Betreiber ist
- **WHEN** der Befehl läuft
- **THEN** endet er mit Fehler, ohne Übungen dieses Kontos zu lesen oder zu ändern
