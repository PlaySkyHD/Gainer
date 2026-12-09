## ADDED Requirements

### Requirement: Pulswerte der Uhr bei ausgeschaltetem Display

Läuft auf dem iPhone eine Einheit mit der Apple Watch als Pulsquelle, SHALL die Watch-App ihre Workout-Sitzung auf das iPhone spiegeln und Pulswerte und Befehle darüber senden, ohne Spiegelung über WatchConnectivity. Das iPhone MUST gespiegelte Sitzungen ab dem App-Start annehmen, auch nach einem Reconnect, und ihre Daten wie WatchConnectivity-Nachrichten prüfen. Die Uhr MUST ihr Workout weiterhin verwerfen.

#### Scenario: Display der Uhr aus

- **GIVEN** eine laufende Ruhemessung mit der Apple Watch als Quelle und Gainer auf dem iPhone im Vordergrund
- **WHEN** das Display der Uhr ausgeht und die Uhr weiter misst
- **THEN** kommen die Pulswerte über die gespiegelte Sitzung weiter auf dem iPhone an, und die Ansicht zeigt kein „Kein Signal“

### Requirement: Verspätete Pulswerte der Uhr

Das iPhone SHALL Uhr-Werte bis 60 s nach ihrer Messzeit annehmen. Werte in der Zukunft oder nicht jünger als der letzte angenommene MUST es verwerfen. Die Uhr MUST als verbunden gelten, solange der letzte Empfang höchstens 15 s zurückliegt. Zonenalarm und Live Activity MUST einen verspäteten Wert zur Empfangszeit auswerten, damit er keinen Signalverlust und keine frühere Phase auslöst.

#### Scenario: Verspäteter Wert

- **GIVEN** die Apple Watch als gewählte Quelle
- **WHEN** ein Pulswert mit einer Messzeit von vor 40 s ankommt und jünger als der letzte angenommene ist
- **THEN** übernimmt das iPhone ihn, und die Quelle gilt als verbunden

#### Scenario: Zu alter Wert

- **GIVEN** die Apple Watch als gewählte Quelle
- **WHEN** ein Pulswert mit einer Messzeit von vor mehr als 60 s ankommt
- **THEN** verwirft das iPhone ihn
