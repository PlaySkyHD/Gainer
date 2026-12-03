## 1. Nachweis

- [x] 1.1 Produktionslog und Code belegen den Ablauf: Rückfrage per MRTR, Wiederholung ohne Zustimmung nach 604 ms, `Declined` ohne Token.
- [x] 1.2 `ConnectorFlowTests.ClientWithElicitationConfirmsThroughTheUser` um `cancel` und `accept` ohne `confirm` erweitert, neuer Test `ConfirmationRoundTripWithoutAnswerFallsBackToToken` für eine Wiederholung ohne Antwort und den RequestState als Token; beide ohne Fix rot (`ConfirmationRequired` erwartet, `Declined` erhalten).

## 2. Umsetzung

- [x] 2.1 `ConnectorConfirmations.Check`: `cancel`, fehlende Antwort und eine Zustimmung zu einer abgelaufenen Rückfrage liefern Vorschau und Token, ausdrückliche Ablehnung bleibt `Declined`.
- [x] 2.2 Log der gesendeten Action (accept, accept ohne confirm, decline, cancel, keine, unlesbar, andere) und ob der RequestState passt, ohne Inhalte (`EventId` 3201).

## 3. Validierung

- [x] 3.1 Betroffene `ConnectorFlowTests` grün, `openspec validate --strict`.
