## MODIFIED Requirements

### Requirement: Makroziele beim Teilen über den Connector

Die Zusammenfassung von `create_share_link` vor der Bestätigung MUST „Makroziele“ unter „Ausgeblendet“ nennen, wenn die Seite deshalb Makroziele weglässt, an derselben Stelle wie der Fuß der Seite. Die Beschreibung des Tools MUST sagen, dass Makroziele nur mit `includeBodyWeight` erscheinen, unabhängig von der Herkunft des Ziels.

#### Scenario: Tag mit berechnetem Ziel teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat einen Tag mit Einträgen und einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß
- **WHEN** der Assistent `create_share_link` mit `kind = day` ohne `includeBodyWeight` und ohne Token aufruft, danach mit dem Token
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Momentaufnahme des bestätigten Links enthält das kcal-Ziel, aber kein Eiweißziel

#### Scenario: Tag mit Körpergewicht
- **GIVEN** derselbe Tag
- **WHEN** der Assistent `create_share_link` mit `includeBodyWeight = true` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Makroziele“ nicht

#### Scenario: Tag mit von Hand gesetztem Ziel teilen
- **GIVEN** Nutzer B ist mit Schreibrecht verbunden und hat einen Tag mit Einträgen und einem von Hand gesetzten Ziel
- **WHEN** der Assistent `create_share_link` mit `kind = day` ohne `includeBodyWeight` und ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Liste der Links von Nutzer B enthält keinen Link von Nutzer A

#### Scenario: Regel in der Tool-Beschreibung
- **GIVEN** ein mit dem Connector verbundener Assistent
- **WHEN** er die Tools auflistet
- **THEN** sagt die Beschreibung von `create_share_link`, dass Makroziele nur mit `includeBodyWeight` erscheinen
