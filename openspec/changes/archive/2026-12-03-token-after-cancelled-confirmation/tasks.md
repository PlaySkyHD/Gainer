## 1. Nachweis

- [x] 1.1 Produktionslog und Code belegen den Ablauf: Rückfrage per MRTR, Wiederholung ohne Zustimmung nach 604 ms, `Declined` ohne Token.
- [x] 1.2 `ConnectorFlowTests.ClientWithElicitationConfirmsThroughTheUser` um `cancel` erweitert; ohne Fix rot (`ConfirmationRequired` erwartet, `Declined` erhalten).

## 2. Umsetzung

- [x] 2.1 `ConnectorConfirmations.Check`: `cancel` und fehlende Antwort liefern Vorschau und Token, ausdrückliche Ablehnung bleibt `Declined`.
- [x] 2.2 Log der Antwortart ohne Inhalte (`EventId` 3201).

## 3. Validierung

- [x] 3.1 Betroffene `ConnectorFlowTests` grün, `openspec validate --strict`.
