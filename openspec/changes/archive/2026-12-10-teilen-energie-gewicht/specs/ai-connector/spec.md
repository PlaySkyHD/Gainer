## ADDED Requirements

### Requirement: Geschätzte Energie beim Teilen über den Connector

Die Zusammenfassung von `create_share_link` vor der Bestätigung MUST „geschätzte Energie“ unter „Ausgeblendet“ nennen, wenn die Seite deshalb eine Energie weglässt, an derselben Stelle wie der Fuß der Seite. Die Beschreibung des Tools MUST sagen, dass geschätzte Energie nur mit `includeBodyWeight` erscheint und eine Cardio-Einheit nur gemessene oder eingetragene Energie zeigt.

#### Scenario: Training mit geschätzter Energie teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat ein beendetes Training mit geschätzter Energie (Methode `met`)
- **WHEN** der Assistent `create_share_link` ohne `includeBodyWeight` und ohne Token aufruft, danach mit dem Token
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie“, und die Momentaufnahme des bestätigten Links enthält keine Energie

#### Scenario: Mit Körpergewicht
- **GIVEN** dasselbe Training
- **WHEN** der Assistent `create_share_link` mit `includeBodyWeight = true` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „geschätzte Energie“ nicht

#### Scenario: Regel in der Tool-Beschreibung
- **GIVEN** ein mit dem Connector verbundener Assistent
- **WHEN** er die Tools auflistet
- **THEN** sagt die Beschreibung von `create_share_link`, dass eine Schätzung nur mit `includeBodyWeight` erscheint und eine Cardio-Einheit nur gemessene oder eingetragene Energie zeigt
