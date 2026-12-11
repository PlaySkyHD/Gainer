## ADDED Requirements

### Requirement: Makroziele beim Teilen über den Connector

Die Zusammenfassung von `create_share_link` vor der Bestätigung MUST „Makroziele“ unter „Ausgeblendet“ nennen, wenn die Seite deshalb Makroziele weglässt, an derselben Stelle wie der Fuß der Seite. Die Beschreibung des Tools MUST sagen, dass die Makroziele eines berechneten Ziels nur mit `includeBodyWeight` erscheinen.

#### Scenario: Tag mit berechnetem Ziel teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat einen Tag mit Einträgen und einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß
- **WHEN** der Assistent `create_share_link` mit `kind = day` ohne `includeBodyWeight` und ohne Token aufruft, danach mit dem Token
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Momentaufnahme des bestätigten Links enthält das kcal-Ziel, aber kein Eiweißziel

#### Scenario: Tag mit Körpergewicht
- **GIVEN** derselbe Tag
- **WHEN** der Assistent `create_share_link` mit `includeBodyWeight = true` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Makroziele“ nicht

#### Scenario: Regel in der Tool-Beschreibung
- **GIVEN** ein mit dem Connector verbundener Assistent
- **WHEN** er die Tools auflistet
- **THEN** sagt die Beschreibung von `create_share_link`, dass die Makroziele eines berechneten Ziels nur mit `includeBodyWeight` erscheinen
