## MODIFIED Requirements

### Requirement: Datenschutzseite nennt Körpermaße

`/datenschutz` und der Einwilligungsbildschirm SHALL Körpermaße unter den gespeicherten Gesundheitsdaten nennen. Die Datenschutzseite MUST die erfassten Maße aufzählen und sagen, dass Gainer sie nur auf Eingabe speichert und die Taille auch aus Apple Health übernimmt.

#### Scenario: Körpermaße auf der Datenschutzseite
- **WHEN** jemand `/datenschutz` öffnet
- **THEN** stehen Umfang von Taille, Hüfte, Brust, Oberarmen und Oberschenkeln unter „Welche Daten Gainer speichert“ und Körpermaße bei der Rechtsgrundlage für Gesundheitsdaten
